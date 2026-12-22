import configparser
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def presets():
    cfg = configparser.RawConfigParser(strict=False)
    cfg.optionxform = str
    cfg.read(ROOT / "export_presets.cfg", encoding="utf-8")
    out = {}
    for section in cfg.sections():
        if section.endswith(".options"):
            continue
        name = cfg[section]["name"].strip('"')
        out[name] = (cfg[section], cfg[section + ".options"])
    return out


class ExportPresets(unittest.TestCase):
    def test_windows_and_mac_presets_exist(self):
        p = presets()
        self.assertEqual(p["Windows"][0]["platform"].strip('"'), "Windows Desktop")
        self.assertEqual(p["macOS"][0]["platform"].strip('"'), "macOS")

    def test_architectures(self):
        p = presets()
        self.assertEqual(p["Windows"][1]["binary_format/architecture"].strip('"'), "x86_64")
        self.assertEqual(p["macOS"][1]["binary_format/architecture"].strip('"'), "universal")

    def test_windows_is_a_single_exe(self):
        self.assertEqual(presets()["Windows"][1]["binary_format/embed_pck"], "true")

    def test_exports_go_to_the_ignored_build_dir(self):
        for name, (preset, _) in presets().items():
            path = preset["export_path"].strip('"')
            self.assertTrue(path.startswith("build/"), name)
            ignored = subprocess.run(["git", "check-ignore", "-q", path], cwd=ROOT)
            self.assertEqual(ignored.returncode, 0, f"{path} doit être ignoré par git")

    def test_no_secret_nor_dev_files_in_builds(self):
        # Invariant n°7 : aucun secret dans le build.
        for name, (preset, _) in presets().items():
            exclude = preset["exclude_filter"]
            for pattern in ("*.key", ".env*", "tests/*", "tools/*", "addons/gut/*"):
                self.assertIn(pattern, exclude, f"{name} doit exclure {pattern}")

    def test_mac_has_a_bundle_identifier(self):
        ident = presets()["macOS"][1]["application/bundle_identifier"].strip('"')
        self.assertRegex(ident, r"^[a-z0-9-]+(\.[a-z0-9-]+)+$")

    def test_gamepad_is_bound_to_every_prototype_action(self):
        # Le pad est reconnu par Godot (base SDL intégrée) ; il reste à lier chaque action du prototype.
        project = (ROOT / "project.godot").read_text(encoding="utf-8")
        for action in ("move_left", "move_right", "move_forward", "move_back", "interact", "read_aloud"):
            block = project.split(f"\n{action}=", 1)[1].split("\n}\n", 1)[0]
            self.assertRegex(block, r"InputEventJoypad(Motion|Button)", action)
            self.assertIn('"device":-1', block, f"{action} doit accepter n'importe quelle manette")


if __name__ == "__main__":
    unittest.main()
