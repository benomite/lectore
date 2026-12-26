import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

TOOLS = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(TOOLS))
import check_secrets  # noqa: E402,F401

# Built at runtime so this file itself holds no key-shaped string.
ANTHROPIC = "sk-ant-" + "api03-Ab1Cd2Ef3Gh4Ij5Kl6Mn7Op8Qr9"
OPENAI = "sk-" + "proj-Zq8Wx7Vc6Bn5Mm4Lk3Jh2Gf1Dr9"
ELEVEN = "sk_" + "3f9a1c7b5d2e8f4a6b0c9d1e7f3a5b2c8d4e6f10"


def run_in_repo(files: dict, track: bool = True):
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        subprocess.run(["git", "init", "-q"], cwd=root, check=True)
        for name, content in files.items():
            (root / name).write_text(content)
        if track:
            subprocess.run(["git", "add", "-A"], cwd=root, check=True)
        return subprocess.run(
            [sys.executable, str(TOOLS / "check_secrets.py"), str(root)],
            capture_output=True, text=True)


class CheckSecretsTest(unittest.TestCase):
    def test_real_shapes_fail_naming_file_and_line_without_value(self):
        for key in (ANTHROPIC, OPENAI, ELEVEN):
            result = run_in_repo({"a.py": f"x = 1\nTOKEN = '{key}'\n"})
            self.assertEqual(result.returncode, 1, key)
            self.assertIn("a.py:2:", result.stdout)
            self.assertNotIn(key, result.stdout + result.stderr)

    def test_elevenlabs_header_with_hex_value_fails(self):
        result = run_in_repo({"d.md": "xi-api-key: " + "a1b2c3d4" * 4 + "\n"})
        self.assertEqual(result.returncode, 1)

    def test_placeholders_pass(self):
        text = "\n".join([
            "sk-ant-…", "sk-ant-xxxxxxxxxxxxxxxxxxxxxxxx", "test-key",
            "sk-your-key-goes-here-please", "sk_" + "0" * 40,
            "ELEVENLABS_API_KEY=<your key>",
        ])
        self.assertEqual(run_in_repo({"doc.md": text}).returncode, 0)

    def test_untracked_file_is_not_scanned(self):
        self.assertEqual(
            run_in_repo({"k.key": ANTHROPIC}, track=False).returncode, 0)

    def test_this_repository_is_clean(self):
        r = subprocess.run(
            [sys.executable, str(TOOLS / "check_secrets.py"), str(TOOLS.parent)],
            capture_output=True, text=True)
        self.assertEqual(r.returncode, 0, r.stdout)


if __name__ == "__main__":
    unittest.main()
