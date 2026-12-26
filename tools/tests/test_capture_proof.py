import contextlib
import io
import json
import os
import re
import stat
import subprocess
import sys
import tempfile
import time
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import capture_proof  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]


class ToolDeclaration(unittest.TestCase):
    """Format de `docs/tools.md` de Brigade : {"tools": [{name, command, hosts}]}."""

    def setUp(self):
        self.data = json.loads((ROOT / ".brigade" / "tools.json").read_text())

    def test_shape(self):
        self.assertEqual(set(self.data), {"tools"})
        for tool in self.data["tools"]:
            self.assertEqual(set(tool), {"name", "command", "hosts"})
            self.assertRegex(tool["name"], r"^[a-z0-9._-]+$")
            self.assertIsInstance(tool["hosts"], list)

    def test_capture_hosts_open_the_godot_download_for_the_worktree_setup(self):
        # The pass prepares the folder through the worktree setup, "through the gate opened for the
        # tool's hosts": with no host on `capture`, the Godot download got a 403 (#209).
        (tool,) = [t for t in self.data["tools"] if t["name"] == "capture"]
        self.assertTrue(
            {"github.com", "objects.githubusercontent.com", "release-assets.githubusercontent.com"}
            <= set(tool["hosts"])
        )

    def test_capture_is_a_repository_file_without_network(self):
        (tool,) = [t for t in self.data["tools"] if t["name"] == "capture"]
        command = tool["command"]
        self.assertNotIn(" ", command)  # le fichier seul, pas de shell
        self.assertFalse(command.startswith("/"))
        self.assertNotIn("..", command.split("/"))
        path = ROOT / command
        self.assertTrue(path.is_file())
        self.assertTrue(path.stat().st_mode & stat.S_IXUSR, "the command must be executable")

    def test_kitchen_links_scenes_to_the_capture_proof(self):
        kitchen = json.loads((ROOT / ".brigade" / "kitchen.json").read_text())
        reviews = [r for r in kitchen["reviews"] if r["proof"] == "capture"]
        self.assertTrue(reviews)
        self.assertIn("scenes/", reviews[0]["paths"])
        # The pass judges screens; the second brings only the epics' visual choices to the chef
        # (chef's decision, 2026-12-24: no stop on every pull request).
        self.assertEqual(reviews[0]["judge"], "pass")

    def test_npm_install_declares_the_download_hosts_of_the_worktree_setup(self):
        """The pass only opens the network for the setup through the tool named npm-install."""
        (tool,) = [t for t in self.data["tools"] if t["name"] == "npm-install"]
        self.assertEqual(tool["command"], ".claude/brigade/worktree-setup.sh")
        setup = (ROOT / tool["command"]).read_text()
        self.assertIn("github.com/godotengine/godot-builds", setup)
        self.assertIn("github.com", tool["hosts"])
        # GitHub redirects release downloads to these asset hosts.
        self.assertIn("release-assets.githubusercontent.com", tool["hosts"])
        self.assertIn("objects.githubusercontent.com", tool["hosts"])


class ScreenNames(unittest.TestCase):
    def test_lower_case_without_spaces(self):
        self.assertEqual(capture_proof.screen_name("scenes/UI/Main Menu.tscn"), "scenes_ui_main_menu.png")
        for scene in capture_proof.all_scenes(ROOT):
            self.assertRegex(capture_proof.screen_name(scene), r"^[a-z0-9_-]+\.png$")

    def test_scene_list_is_fixed_and_sorted(self):
        scenes = capture_proof.all_scenes(ROOT)
        self.assertEqual(scenes, sorted(scenes))


class RenderSize(unittest.TestCase):
    """Le contrat d'un outil de preuve : un PNG fait 1 Mo au plus (#48)."""

    def _render_writing(self, size):
        def fake_run(cmd, *a, **kw):
            Path(cmd[-2]).write_bytes(b"x" * size)
            return 0

        with tempfile.TemporaryDirectory() as d, mock.patch.object(capture_proof, "run_bounded", side_effect=fake_run):
            return capture_proof.render("godot", ROOT, "scenes/a.tscn", Path(d) / "a.png"), fake_run

    def test_png_over_one_megabyte_is_a_failure(self):
        self.assertFalse(self._render_writing(1_048_577)[0])

    def test_png_within_the_limit_passes(self):
        self.assertTrue(self._render_writing(900_000)[0])

    def test_the_limit_is_handed_to_godot_which_shrinks_the_image(self):
        seen = []

        def fake_run(cmd, *a, **kw):
            seen.append(cmd)
            Path(cmd[-2]).write_bytes(b"x")
            return 0

        with tempfile.TemporaryDirectory() as d, mock.patch.object(capture_proof, "run_bounded", side_effect=fake_run):
            capture_proof.render("godot", ROOT, "scenes/a.tscn", Path(d) / "a.png")
        self.assertEqual(seen[0][-1], str(capture_proof.MAX_BYTES))
        self.assertLessEqual(capture_proof.MAX_BYTES, 1_048_576)


class BrokenScenes(unittest.TestCase):
    """#95: a scene that hangs or does not load is named and costs seconds, not the 600 s budget."""

    def tearDown(self):
        capture_proof._deadline = None

    def test_timeout_is_short_and_the_scene_is_named_on_stderr(self):
        seen = {}

        def hang(cmd, cwd, timeout):
            seen["timeout"] = timeout
            return None

        err = io.StringIO()
        with tempfile.TemporaryDirectory() as d, mock.patch.object(capture_proof, "run_bounded", side_effect=hang), \
                contextlib.redirect_stderr(err):
            self.assertFalse(capture_proof.render("godot", ROOT, "scenes/broken.tscn", Path(d) / "a.png"))
        self.assertLessEqual(seen["timeout"], 20)
        self.assertIn("scenes/broken.tscn", err.getvalue())

    def test_overall_deadline_skips_remaining_scenes_and_names_them(self):
        capture_proof._deadline = time.monotonic() - 1
        err = io.StringIO()
        with tempfile.TemporaryDirectory() as d, mock.patch.object(capture_proof, "run_bounded") as run, \
                contextlib.redirect_stderr(err):
            self.assertFalse(capture_proof.render("godot", ROOT, "scenes/late.tscn", Path(d) / "a.png"))
            run.assert_not_called()
        self.assertIn("scenes/late.tscn", err.getvalue())

    def test_budget_is_well_under_the_kitchen_limit_and_covers_the_import(self):
        self.assertLessEqual(capture_proof.TOTAL_BUDGET, 480)
        self.assertLessEqual(capture_proof.IMPORT_TIMEOUT, capture_proof.TOTAL_BUDGET)
        capture_proof._deadline = time.monotonic() + 100
        with mock.patch.object(capture_proof, "run_bounded") as run:
            run.return_value = 0
            capture_proof.import_project("godot", ROOT)
        self.assertLessEqual(run.call_args.args[2], 100)

    def test_godot_child_holding_the_output_does_not_outlive_the_timeout(self):
        """#108: with piped output, a Godot child that outlives the killed Godot kept `run` waiting
        past the kitchen's 600 s. Fake Godot: spawns a sleeping child and sleeps itself."""
        with tempfile.TemporaryDirectory() as d:
            fake = Path(d) / "godot"
            fake.write_text("#!/bin/sh\\nsleep 30 &\\nsleep 30\\n".replace("\\n", "\n"))
            fake.chmod(0o755)
            capture_proof._deadline = time.monotonic() + 100
            start = time.monotonic()
            with mock.patch.object(capture_proof, "SCENE_TIMEOUT", 1), contextlib.redirect_stderr(io.StringIO()):
                ok = capture_proof.render(str(fake), ROOT, "scenes/hang.tscn", Path(d) / "a.png")
            self.assertFalse(ok)
            self.assertLess(time.monotonic() - start, 10)

    def test_each_step_is_announced_on_stderr_before_it_runs(self):
        """#108: when the kitchen stops the tool, stderr must say which step was running."""
        order = []
        err = io.StringIO()

        def fake_run(cmd, cwd, timeout):
            order.append(err.getvalue())
            return 0

        capture_proof._deadline = time.monotonic() + 100
        with tempfile.TemporaryDirectory() as d, mock.patch.object(capture_proof, "run_bounded", side_effect=fake_run), \
                contextlib.redirect_stderr(err):
            capture_proof.import_project("godot", ROOT)
            capture_proof.render("godot", ROOT, "scenes/a.tscn", Path(d) / "a.png")
        self.assertIn("importing", order[0])
        self.assertIn("scenes/a.tscn", order[1])

    def test_scene_script_quits_at_once_on_load_failure_and_has_a_watchdog(self):
        gd = (ROOT / "tools" / "capture_scene.gd").read_text()
        self.assertIn("create_timer(WATCHDOG_SECONDS)", gd)
        self.assertIn("WATCHDOG_SECONDS := 10", gd)
        self.assertRegex(gd, r"if scene == null:\n[^\n]*\n\s*quit\(1\)")
        self.assertRegex(gd, r"if instance == null:\n[^\n]*\n\s*quit\(1\)")


class HungGodot(unittest.TestCase):
    """#107: a Godot that never quits, even with a child holding its output, is killed on time."""

    def test_a_process_group_that_ignores_the_deadline_is_killed_without_waiting(self):
        if os.name != "posix":
            self.skipTest("process groups")
        cmd = ["sh", "-c", "sleep 60 & sleep 60"]
        start = time.monotonic()
        self.assertIsNone(capture_proof.run_bounded(cmd, ROOT, 1))
        self.assertLess(time.monotonic() - start, 10)

    def test_exit_code_is_returned(self):
        self.assertEqual(capture_proof.run_bounded([sys.executable, "-c", "raise SystemExit(3)"], ROOT, 20), 3)

    def test_no_scene_ever_rendering_gives_up_early_as_no_display(self):
        calls = []

        def never(godot, root, scene, png):
            calls.append(scene)
            return False

        if len(capture_proof.all_scenes(ROOT)) <= capture_proof.GIVE_UP_AFTER:
            self.skipTest("needs more scenes")
        with tempfile.TemporaryDirectory() as d:
            with mock.patch.object(capture_proof, "has_display", return_value=True), \
                    mock.patch.object(capture_proof, "find_godot", return_value="godot"), \
                    mock.patch.object(capture_proof, "import_project", return_value=True), \
                    mock.patch.object(capture_proof, "render", side_effect=never):
                self.assertEqual(capture_proof.main(["--gallery", d]), 0)
            self.assertEqual(os.listdir(d), ["no-display.txt"])
        self.assertEqual(len(calls), capture_proof.GIVE_UP_AFTER)


class Gallery(unittest.TestCase):
    def test_no_display_writes_one_line_reason_and_exits_zero(self):
        with tempfile.TemporaryDirectory() as d, mock.patch.object(capture_proof, "has_display", return_value=False):
            code = capture_proof.main(["--gallery", d])
            self.assertEqual(code, 0)
            self.assertEqual(os.listdir(d), ["no-display.txt"])
            lines = (Path(d) / "no-display.txt").read_text().splitlines()
            self.assertEqual(len(lines), 1)
            self.assertTrue(lines[0])

    def test_renders_with_fake_godot_only_pngs_and_same_bytes_twice(self):
        def fake_render(godot, root, scene, png):
            png.write_bytes(b"png:" + scene.encode())
            return True

        outs = []
        for _ in range(2):
            with tempfile.TemporaryDirectory() as d:
                with mock.patch.object(capture_proof, "has_display", return_value=True), \
                        mock.patch.object(capture_proof, "find_godot", return_value="godot"), \
                        mock.patch.object(capture_proof, "import_project", return_value=True), \
                        mock.patch.object(capture_proof, "render", side_effect=fake_render):
                    self.assertEqual(capture_proof.main(["--gallery", d]), 0)
                outs.append({f: (Path(d) / f).read_bytes() for f in os.listdir(d)})
        self.assertEqual(outs[0], outs[1])
        self.assertTrue(outs[0])
        for name in outs[0]:
            self.assertTrue(re.fullmatch(r"[a-z0-9_-]+\.png", name), name)

    def test_one_scene_failing_still_exits_zero_and_keeps_the_other_screens(self):
        calls = []

        def flaky(godot, root, scene, png):
            calls.append(scene)
            if len(calls) == 1:
                return False
            png.write_bytes(b"x")
            return True

        if len(capture_proof.all_scenes(ROOT)) < 2:
            self.skipTest("needs two scenes")
        with tempfile.TemporaryDirectory() as d:
            with mock.patch.object(capture_proof, "has_display", return_value=True), \
                    mock.patch.object(capture_proof, "find_godot", return_value="godot"), \
                    mock.patch.object(capture_proof, "import_project", return_value=True), \
                    mock.patch.object(capture_proof, "render", side_effect=flaky):
                with contextlib.redirect_stderr(io.StringIO()) as err:
                    self.assertEqual(capture_proof.main(["--gallery", d]), 0)
                self.assertIn("could not be rendered", err.getvalue())
                self.assertEqual(len(os.listdir(d)), len(calls) - 1)

    def test_import_runs_before_first_render(self):
        order = []

        def fake_import(godot, root):
            order.append("import")
            return True

        def fake_render(godot, root, scene, png):
            order.append("render")
            png.write_bytes(b"x")
            return True

        with tempfile.TemporaryDirectory() as d:
            with mock.patch.object(capture_proof, "has_display", return_value=True), \
                    mock.patch.object(capture_proof, "find_godot", return_value="godot"), \
                    mock.patch.object(capture_proof, "import_project", side_effect=fake_import), \
                    mock.patch.object(capture_proof, "render", side_effect=fake_render):
                capture_proof.main(["--gallery", d])
        self.assertEqual(order[0], "import")
        self.assertEqual(order.count("import"), 1)
        self.assertIn("render", order)

    def test_import_failure_is_a_non_zero_exit_without_rendering(self):
        with tempfile.TemporaryDirectory() as d:
            with mock.patch.object(capture_proof, "has_display", return_value=True), \
                    mock.patch.object(capture_proof, "find_godot", return_value="godot"), \
                    mock.patch.object(capture_proof, "import_project", return_value=False), \
                    mock.patch.object(capture_proof, "render") as render:
                self.assertNotEqual(capture_proof.main(["--gallery", d]), 0)
                render.assert_not_called()

    def test_import_command_is_headless_import(self):
        with mock.patch.object(capture_proof, "run_bounded") as run:
            run.return_value = 0
            self.assertTrue(capture_proof.import_project("godot", ROOT))
            cmd = run.call_args[0][0]
            self.assertEqual(cmd[0], "godot")
            self.assertIn("--headless", cmd)
            self.assertIn("--import", cmd)
            run.return_value = 1
            self.assertFalse(capture_proof.import_project("godot", ROOT))

    def test_command_line_without_display_on_linux(self):
        if sys.platform != "linux":
            self.skipTest("the display variables only matter on Linux")
        env = {k: v for k, v in os.environ.items() if k not in ("DISPLAY", "WAYLAND_DISPLAY")}
        with tempfile.TemporaryDirectory() as d:
            r = subprocess.run([str(ROOT / "tools" / "capture_proof.py"), "--gallery", d], env=env)
            self.assertEqual(r.returncode, 0)
            self.assertEqual(os.listdir(d), ["no-display.txt"])


if __name__ == "__main__":
    unittest.main()
