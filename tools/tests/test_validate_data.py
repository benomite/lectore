import copy
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "tools" / "validate_data.py"
VALID_WEEK = ROOT / "data" / "wordlists" / "exemple" / "semaine-exemple.json"


def run(*args):
    return subprocess.run([sys.executable, str(SCRIPT), *args], capture_output=True, text=True)


class ValidateData(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.week = json.loads(VALID_WEEK.read_text(encoding="utf-8"))

    def write(self, data, name="semaine.json"):
        path = Path(self.tmp.name) / name
        path.write_text(data if isinstance(data, str) else json.dumps(data), encoding="utf-8")
        return str(path)

    def assert_week_fails(self, data, fragment):
        res = run("--kind", "week", self.write(data))
        self.assertEqual(res.returncode, 1, res.stdout)
        self.assertIn(fragment, res.stdout)

    def test_repository_data_is_valid(self):
        res = run()
        self.assertEqual(res.returncode, 0, res.stdout)

    def test_rewards_file_is_checked_with_its_notable_section(self):
        res = run()
        self.assertIn("rewards.json", res.stdout)
        rewards = json.loads((ROOT / "data" / "rewards.json").read_text(encoding="utf-8"))
        self.assertEqual(run("--kind", "rewards", self.write(rewards, "r.json")).returncode, 0)
        del rewards["notable"]
        res = run("--kind", "rewards", self.write(rewards, "r2.json"))
        self.assertEqual(res.returncode, 1, res.stdout)
        self.assertIn("notable", res.stdout)

    def test_valid_week_passes(self):
        self.assertEqual(run("--kind", "week", self.write(self.week)).returncode, 0)

    def test_broken_json_fails(self):
        self.assert_week_fails('{"version": 1, "words": [', "JSON illisible")

    def test_missing_field_fails(self):
        del self.week["words"][0]["syllables"]
        self.assert_week_fails(self.week, "syllables")

    def test_wrong_version_fails(self):
        self.week["version"] = 2
        self.assert_week_fails(self.week, "version")

    def test_unknown_field_fails(self):
        self.week["words"][0]["typo"] = 1
        self.assert_week_fails(self.week, "champ inconnu")

    def test_empty_word_list_fails(self):
        self.week["words"] = []
        self.assert_week_fails(self.week, "au moins 1")

    def test_syllables_must_rebuild_text(self):
        self.week["words"][0]["syllables"] = ["cha", "po"]
        self.assert_week_fails(self.week, "ne redonnent pas")

    def test_duplicate_id_fails(self):
        self.week["words"].append(copy.deepcopy(self.week["words"][0]))
        self.assert_week_fails(self.week, "en double")

    def test_tricky_out_of_word_fails(self):
        self.week["words"][0]["tricky"] = [3, 99]
        self.assert_week_fails(self.week, "tricky")

    def test_invalid_file_in_data_dir_fails(self):
        data_dir = Path(self.tmp.name) / "data"
        (data_dir / "wordlists").mkdir(parents=True)
        (data_dir / "wordlists" / "cassee.json").write_text("{}", encoding="utf-8")
        res = run("--data-dir", str(data_dir))
        self.assertEqual(res.returncode, 1, res.stdout)

    def test_rule_and_context_schemas(self):
        rule = {"version": 1, "id": "pluriel_s_x", "title": "t", "domain": "accords_gn",
                "templates": ["parcel_count"], "explanation": "e",
                "items": [{"singular": "un chat", "plural": "des chats"}]}
        ctx = {"version": 1, "id": "boulangerie_gateau", "place": "boulangerie",
               "character": "mme_farine", "templates": ["fix_label"], "parcel": "carton_rond",
               "lines": {"intro": "a", "hint": "b", "error": ["c"], "success": ["d"]}}
        self.assertEqual(run("--kind", "rule", self.write(rule, "r.json")).returncode, 0)
        self.assertEqual(run("--kind", "context", self.write(ctx, "c.json")).returncode, 0)
        del rule["items"]
        del ctx["lines"]["hint"]
        self.assertEqual(run("--kind", "rule", self.write(rule, "r.json")).returncode, 1)
        self.assertEqual(run("--kind", "context", self.write(ctx, "c.json")).returncode, 1)

    def test_rule_items_follow_their_domain_schema(self):
        rule = {"version": 1, "id": "pluriel_s_x", "title": "t", "domain": "accords_gn",
                "templates": ["parcel_count"], "explanation": "e",
                "items": [{"singular": "chat", "plural": "des chats"}]}
        res = run("--kind", "rule", self.write(rule, "r.json"))
        self.assertEqual(res.returncode, 1, res.stdout)
        self.assertIn("$.items[0].singular", res.stdout)


if __name__ == "__main__":
    unittest.main()
