import os
import platform
import re
import shutil
import subprocess
import tempfile
import unittest
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
VERSION = (ROOT / ".godot-version").read_text().strip()
SETUP = ROOT / ".claude" / "brigade" / "worktree-setup.sh"


def fake_release(base: Path) -> Path:
    """Builds a fake godot-builds release for this platform; returns the archive path."""
    if platform.system() == "Darwin":
        arch = "arm64" if platform.machine() == "arm64" else "x86_64"
        name, member = f"Godot_v{VERSION}_macos.{arch}.zip", "Godot.app/Contents/MacOS/Godot"
    else:
        arch = "x86_64" if platform.machine() == "x86_64" else "arm64"
        name = f"Godot_v{VERSION}_linux.{arch}.zip"
        member = f"Godot_v{VERSION}_linux.{arch}"
    (base / VERSION).mkdir(parents=True)
    path = base / VERSION / name
    with zipfile.ZipFile(path, "w") as z:
        z.writestr(member, f"#!/bin/sh\necho {VERSION.replace('-stable', '')}.stable.fake\n")
    return path


class GodotInstall(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        tmp = Path(self.tmp.name)
        self.release = fake_release(tmp / "releases")
        self.env = {
            **os.environ,
            "GODOT_CACHE_DIR": str(tmp / "cache"),
            "GODOT_DOWNLOAD_BASE": (tmp / "releases").as_uri(),
        }

    def run_setup(self):
        return subprocess.run(
            ["bash", str(SETUP), "1", self.tmp.name], capture_output=True, text=True, env=self.env
        )

    def test_setup_exports_a_path_where_godot_answers_4_8(self):
        res = self.run_setup()
        self.assertEqual(res.returncode, 0, res.stderr)
        lines = res.stdout.strip().splitlines()
        self.assertEqual(len(lines), 1, res.stdout)
        self.assertRegex(lines[0], r'^export PATH="[^"]+:\$PATH"$')
        out = subprocess.run(
            ["bash", "-c", lines[0] + "; godot --version"],
            capture_output=True, text=True, env=self.env,
        )
        self.assertRegex(out.stdout, r"^4\.8")

    def test_second_worktree_does_not_download_again(self):
        self.assertEqual(self.run_setup().returncode, 0)
        self.release.unlink()  # a second download would now fail
        res = self.run_setup()
        self.assertEqual(res.returncode, 0, res.stderr)
        self.assertNotIn("Downloading", res.stderr)

    def test_interrupted_download_is_resumed_not_fatal(self):
        # A curl that breaks the first time (exit 18, partial file), then behaves.
        real = shutil.which("curl")
        fake = Path(self.tmp.name) / "fakebin"
        fake.mkdir()
        counter = Path(self.tmp.name) / "calls"
        script = fake / "curl"
        script.write_text(
            "#!/bin/bash\n"
            f'if [ ! -e "{counter}" ]; then\n'
            f'  touch "{counter}"\n'
            '  url="${@: -1}"; out=""\n'
            '  while [ $# -gt 0 ]; do [ "$1" = -o ] && out="$2"; shift; done\n'
            '  head -c 10 "${url#file://}" > "$out"\n'
            "  echo 'curl: (18) Transferred a partial file' >&2; exit 18\n"
            "fi\n"
            f'exec "{real}" "$@"\n'
        )
        script.chmod(0o755)
        self.env["PATH"] = f"{fake}{os.pathsep}{self.env['PATH']}"
        res = self.run_setup()
        self.assertEqual(res.returncode, 0, res.stderr)
        self.assertTrue(counter.exists())
        self.assertIn("resuming", res.stderr)

    def test_version_is_single_sourced_and_4_8(self):
        self.assertRegex(VERSION, r"^4\.8(\.\d+)?-stable$")
        ci = (ROOT / ".github" / "workflows" / "ci.yml").read_text()
        self.assertIn(".godot-version", ci)
        self.assertIsNone(re.search(r"4\.8(\.\d+)?-stable", ci), "CI must not hardcode the version")
        self.assertIn('"4.8"', (ROOT / "project.godot").read_text())


if __name__ == "__main__":
    unittest.main()
