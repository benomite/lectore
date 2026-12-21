import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import capture_proof  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]


class ToolDeclaration(unittest.TestCase):
    def test_capture_is_declared_without_network(self):
        data = json.loads((ROOT / ".brigade" / "tools.json").read_text())
        (tool,) = [t for t in data["tools"] if t["name"] == "capture"]
        self.assertEqual(tool["hosts"], [])
        script = tool["command"].split()[-1]
        self.assertTrue((ROOT / script).is_file())


class SceneSelection(unittest.TestCase):
    def test_changed_scene_and_scene_using_changed_shader(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            (root / "scenes" / "a").mkdir(parents=True)
            (root / "scenes" / "a" / "x.tscn").write_text("[gd_scene]")
            (root / "scenes" / "a" / "y.tscn").write_text('path="res://shaders/w.gdshader"')
            (root / "scenes" / "a" / "z.tscn").write_text("[gd_scene]")
            got = capture_proof.scenes_to_render(root, ["scenes/a/x.tscn", "shaders/w.gdshader", "README.md"])
            self.assertEqual(got, ["scenes/a/x.tscn", "scenes/a/y.tscn"])
            self.assertEqual(len(capture_proof.scenes_to_render(root, None)), 3)


class NoDisplay(unittest.TestCase):
    def test_writes_one_line_reason_and_exits_zero(self):
        with tempfile.TemporaryDirectory() as d, mock.patch.object(capture_proof, "has_display", return_value=False):
            code = capture_proof.main(["--out", d])
            self.assertEqual(code, 0)
            lines = (Path(d) / "no-display.txt").read_text().splitlines()
            self.assertEqual(len(lines), 1)
            self.assertTrue(lines[0])
            self.assertFalse((Path(d) / "review.json").exists())

    def test_command_line_without_display_on_linux(self):
        if sys.platform != "linux":
            self.skipTest("the display variables only matter on Linux")
        env = {k: v for k, v in os.environ.items() if k not in ("DISPLAY", "WAYLAND_DISPLAY")}
        with tempfile.TemporaryDirectory() as d:
            r = subprocess.run([sys.executable, str(ROOT / "tools" / "capture_proof.py"), "--out", d], env=env)
            self.assertEqual(r.returncode, 0)
            self.assertTrue((Path(d) / "no-display.txt").is_file())


if __name__ == "__main__":
    unittest.main()
