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

    def test_village_growth_file_is_checked(self):
        self.assertIn("village_growth.json", run().stdout)
        growth = json.loads((ROOT / "data" / "village_growth.json").read_text(encoding="utf-8"))
        self.assertEqual(run("--kind", "village_growth", self.write(growth, "g.json")).returncode, 0)
        growth["steps"][0]["kind"] = "garden"
        res = run("--kind", "village_growth", self.write(growth, "g2.json"))
        self.assertEqual(res.returncode, 1, res.stdout)
        self.assertIn("kind", res.stdout)

    def test_postcards_file_is_checked(self):
        res = run()
        self.assertIn("postcards.json", res.stdout)
        cards = json.loads((ROOT / "data" / "postcards.json").read_text(encoding="utf-8"))
        self.assertEqual(run("--kind", "postcards", self.write(cards, "p.json")).returncode, 0)
        del cards["postcards"][0]["riddle"]
        res = run("--kind", "postcards", self.write(cards, "p2.json"))
        self.assertEqual(res.returncode, 1, res.stdout)
        self.assertIn("riddle", res.stdout)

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

    def house_context(self, **changes):
        ctx = {"version": 1, "id": "maison_test", "place": "maison", "character": "mme_farine",
               "templates": ["find_address"], "parcel": "lettre",
               "lines": {"greeting": "Bonjour facteur !", "intro": "a", "hint": "b", "error": ["c"], "success": ["d"]}}
        ctx.update(changes)
        return ctx

    def test_house_context_needs_a_known_inhabitant_a_greeting_and_short_lines(self):
        ok = run("--kind", "context", self.write(self.house_context(), "c.json"))
        self.assertEqual(ok.returncode, 0, ok.stdout)
        unknown = run("--kind", "context", self.write(self.house_context(character="personne"), "c.json"))
        self.assertEqual(unknown.returncode, 1)
        self.assertIn("n'existe pas", unknown.stdout)
        no_greeting = self.house_context()
        del no_greeting["lines"]["greeting"]
        res = run("--kind", "context", self.write(no_greeting, "c.json"))
        self.assertEqual(res.returncode, 1)
        self.assertIn("salut", res.stdout)
        long_line = self.house_context()
        long_line["lines"]["greeting"] = "un deux trois quatre cinq six sept huit neuf dix onze"
        res = run("--kind", "context", self.write(long_line, "c.json"))
        self.assertEqual(res.returncode, 1)
        self.assertIn("dépasse 10 mots", res.stdout)

    def test_the_repository_has_three_inhabitants_and_enough_house_contexts(self):
        characters = list((ROOT / "data" / "characters").glob("*.json"))
        self.assertGreaterEqual(len(characters), 3)
        contexts = [json.loads(p.read_text(encoding="utf-8")) for p in (ROOT / "data" / "contexts").glob("*.json")]
        houses = [c for c in contexts if c["place"] == "maison"]
        self.assertGreaterEqual(len(houses), 6)
        for template in ("find_address", "parcel_count", "fix_label"):
            self.assertGreaterEqual(sum(template in c["templates"] for c in houses), 3, template)
        self.assertGreaterEqual(len({c["character"] for c in houses}), 3)

    def test_a_village_inhabitant_needs_syllables_for_the_word_he_asks_to_read(self):
        leon = json.loads((ROOT / "data" / "characters" / "leon_pecheur.json").read_text(encoding="utf-8"))
        self.assertEqual(run("--kind", "character", self.write(leon, "leon.json")).returncode, 0)
        broken = copy.deepcopy(leon)
        broken["speech"]["word"]["syllables"] = ["poi", "son"]
        res = run("--kind", "character", self.write(broken, "leon.json"))
        self.assertEqual(res.returncode, 1)
        self.assertIn("ne redonne pas", res.stdout)
        unplaced = copy.deepcopy(leon)
        del unplaced["spot"]
        self.assertEqual(run("--kind", "character", self.write(unplaced, "leon.json")).returncode, 1)

    def test_every_inhabitant_has_a_short_party_line_that_says_a_word_of_the_week(self):
        for path in (ROOT / "data" / "characters").glob("*.json"):
            inhabitant = json.loads(path.read_text(encoding="utf-8"))
            self.assertIn("{word}", inhabitant.get("party", ""), path.name)
            self.assertEqual(run("--kind", "character", self.write(inhabitant, "i.json")).returncode, 0, path.name)
        leon = json.loads((ROOT / "data" / "characters" / "leon_pecheur.json").read_text(encoding="utf-8"))
        without_word = dict(leon, party="Bravo pour cette semaine !")
        self.assertEqual(run("--kind", "character", self.write(without_word, "i.json")).returncode, 1)
        too_long = dict(leon, party="Un deux trois quatre cinq six sept huit neuf dix {word}")
        res = run("--kind", "character", self.write(too_long, "i.json"))
        self.assertEqual(res.returncode, 1)
        self.assertIn("dépasse 10 mots", res.stdout)

    def test_inhabitants_call_the_postman_by_the_placeholder_never_facteur(self):
        lines = []
        for path in (ROOT / "data" / "contexts").glob("*.json"):
            ctx = json.loads(path.read_text(encoding="utf-8"))["lines"]
            for value in ctx.values():
                lines += [value] if isinstance(value, str) else value
        self.assertEqual([l for l in lines if "facteur" in l.lower()], [])
        self.assertGreaterEqual(sum("{prenom}" in l for l in lines), 5)
        for path in (ROOT / "data" / "contexts").glob("maison_*_adresse.json"):
            self.assertIn("{prenom}", json.loads(path.read_text(encoding="utf-8"))["lines"]["greeting"])

    def test_no_first_name_is_written_in_the_game_data_or_code(self):
        written = ("Roro",)
        for folder in ("data", "scripts", "scenes", "tools", "tests"):
            for path in (ROOT / folder).rglob("*"):
                if path.suffix not in (".json", ".gd", ".py", ".tscn") or path == Path(__file__).resolve():
                    continue
                text = path.read_text(encoding="utf-8")
                for first_name in written:
                    self.assertNotIn(first_name, text, f"{path.relative_to(ROOT)} écrit le prénom {first_name}")

    def test_the_postman_placeholder_reads_naturally_without_a_name(self):
        import sys
        sys.path.insert(0, str(ROOT / "tools" / "voices"))
        from voice_cache import fill_postman
        self.assertEqual(fill_postman("Tout le courrier est trié ! {prenom} part en tournée."),
                         "Tout le courrier est trié ! Le facteur part en tournée.")
        self.assertEqual(fill_postman("Salut {prenom} !"), "Salut le facteur !")
        self.assertEqual(fill_postman("Léon et {prenom} ___ un seau."), "Léon et le facteur ___ un seau.")
        self.assertEqual(fill_postman("Salut {prenom} !", "Zéphyr"), "Salut Zéphyr !")

    def test_rule_items_follow_their_domain_schema(self):
        rule = {"version": 1, "id": "pluriel_s_x", "title": "t", "domain": "accords_gn",
                "templates": ["parcel_count"], "explanation": "e",
                "items": [{"singular": "chat", "plural": "des chats"}]}
        res = run("--kind", "rule", self.write(rule, "r.json"))
        self.assertEqual(res.returncode, 1, res.stdout)
        self.assertIn("$.items[0].singular", res.stdout)

    def conjugation_rule(self, **item_changes):
        item = {"pronoun": "nous", "infinitive": "finir", "form": "finissions",
                "syllables": ["fi", "nis", "sions"], "distractors": ["finissaient", "finissiez"]}
        item.update(item_changes)
        return {"version": 1, "id": "imparfait_test", "title": "t", "domain": "conjugaison",
                "templates": ["wet_letter"], "explanation": "e", "items": [item]}

    def test_the_imparfait_rule_is_accepted(self):
        path = ROOT / "data" / "rules" / "imparfait_2e_groupe.json"
        res = run("--kind", "rule", str(path))
        self.assertEqual(res.returncode, 0, res.stdout)

    def test_the_etre_avoir_rule_is_accepted(self):
        path = ROOT / "data" / "rules" / "etre_avoir_present.json"
        res = run("--kind", "rule", str(path))
        self.assertEqual(res.returncode, 0, res.stdout)

    def test_a_gap_sentence_needs_one_gap_inside_the_sentence(self):
        for text in ["Zoé est contente.", "___ est contente.", "Zoé ___ contente ___."]:
            rule = self.conjugation_rule()
            rule["templates"] = ["missing_word"]
            rule["gaps"] = {"hints": {"est": "h"}, "sentences": [{"text": text, "answer": "est", "decoys": ["a"]}]}
            res = run("--kind", "rule", self.write(rule, "r.json"))
            self.assertEqual(res.returncode, 1, text)
            self.assertIn("$.gaps.sentences[0].text", res.stdout)

    def test_conjugation_item_is_accepted_with_its_syllables(self):
        res = run("--kind", "rule", self.write(self.conjugation_rule(), "r.json"))
        self.assertEqual(res.returncode, 0, res.stdout)

    def test_conjugation_item_without_syllables_is_rejected(self):
        rule = self.conjugation_rule()
        del rule["items"][0]["syllables"]
        res = run("--kind", "rule", self.write(rule, "r.json"))
        self.assertEqual(res.returncode, 1, res.stdout)
        self.assertIn("syllables", res.stdout)
        empty = self.conjugation_rule(syllables=[])
        self.assertEqual(run("--kind", "rule", self.write(empty, "r.json")).returncode, 1)

    def test_conjugation_syllables_must_give_back_the_form_and_distractors_differ(self):
        wrong = self.conjugation_rule(syllables=["fi", "nis", "sion"])
        res = run("--kind", "rule", self.write(wrong, "r.json"))
        self.assertEqual(res.returncode, 1, res.stdout)
        self.assertIn("ne redonnent pas", res.stdout)
        same = self.conjugation_rule(distractors=["finissions"])
        self.assertEqual(run("--kind", "rule", self.write(same, "r.json")).returncode, 1)


if __name__ == "__main__":
    unittest.main()
