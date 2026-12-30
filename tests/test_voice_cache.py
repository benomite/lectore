import contextlib
import hashlib
import io
import json
import os
import re
import sys
import tempfile
import unittest
import urllib.error
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools/voices"))
import voice_cache as vc  # noqa: E402
import choose_voice as cv  # noqa: E402

CFG = dict(json.loads((ROOT / "data/voice.json").read_text()), voice_id="voiceX")
KEY = "sk_secretkey123"


class VoiceCacheTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.dir = self.tmp.name
        self.texts = vc.week_texts(json.loads((ROOT / "data/week_sample.json").read_text()))

    def tearDown(self):
        self.tmp.cleanup()

    def test_week_words_are_spoken_with_and_without_determiner(self):
        self.assertEqual(len(self.texts), 6)
        self.assertIn("gâteau", self.texts)
        self.assertIn("le gâteau", self.texts)

    def test_cache_key_format_is_the_one_speech_gd_computes(self):
        payload = "chapeau\nvoiceX\neleven_v4\nfr\nstability=0.50;similarity=0.75"
        self.assertEqual(vc.cache_key("Chapeau ", CFG), hashlib.sha1(payload.encode()).hexdigest())

    def test_word_generated_once_is_never_generated_again(self):
        calls = []

        def fetch(t, cfg, key):
            calls.append(t)
            return b"mp3"

        vc.generate(self.texts, CFG, self.dir, fetch=fetch, key=KEY)
        self.assertEqual(len(calls), 6)
        missing, cached = vc.generate(self.texts, CFG, self.dir, fetch=fetch, key=KEY)
        self.assertEqual(missing, [])
        self.assertEqual(len(cached), 6)
        self.assertEqual(len(calls), 6)
        self.assertEqual(vc.generate(self.texts, CFG, self.dir, dry_run=True)[0], [])

    def test_dry_run_lists_without_calling_or_writing(self):
        def boom(*a):
            raise AssertionError("appel réseau en dry run")

        missing, _ = vc.generate(self.texts, CFG, self.dir, dry_run=True, fetch=boom)
        self.assertEqual(missing, self.texts)
        self.assertEqual(list(Path(self.dir).iterdir()), [])

    def test_changing_voice_regenerates(self):
        vc.generate(["chapeau"], CFG, self.dir, fetch=lambda *a: b"x", key=KEY)
        other = dict(CFG, voice_id="voiceY")
        self.assertEqual(vc.generate(["chapeau"], other, self.dir, dry_run=True)[0], ["chapeau"])

    def test_without_key_generation_fails_cleanly(self):
        with self.assertRaises(RuntimeError):
            vc.generate(self.texts, CFG, self.dir, fetch=lambda *a: b"x", key="")

    def test_key_never_written_to_cache_or_index(self):
        vc.generate(self.texts, CFG, self.dir, fetch=lambda *a: b"mp3", key=KEY)
        for f in Path(self.dir).iterdir():
            self.assertNotIn(KEY.encode(), f.read_bytes())

    def test_no_key_in_repository(self):
        pat = re.compile(r"sk_[0-9a-f]{32,}")
        for p in ROOT.rglob("*"):
            if p.is_file() and ".git" not in p.parts and p.suffix in {".gd", ".py", ".json", ".md", ".tscn", ".godot", ".yml"}:
                self.assertIsNone(pat.search(p.read_text(errors="ignore")), str(p))

    def test_http_error_message_has_no_key(self):
        err = urllib.error.HTTPError("https://x", 401, "no", {"xi-api-key": KEY}, None)
        with mock.patch("urllib.request.urlopen", side_effect=err):
            with self.assertRaises(RuntimeError) as cm:
                vc.fetch_elevenlabs("a", CFG, KEY)
        self.assertNotIn(KEY, str(cm.exception))


WEEK = json.loads((ROOT / "data/week_sample.json").read_text())


class RoundVoicesTest(unittest.TestCase):
    """Une tournée entière se lit à la voix ElevenLabs : chaque clip qu'elle peut dire est généré."""

    @classmethod
    def setUpClass(cls):
        cls.clips = set(vc.normalize(c) for c in vc.round_texts(ROOT, WEEK))

    def assertSpoken(self, text):
        for clip in vc.split_clips(text):
            self.assertIn(vc.normalize(clip), self.clips, "clip jamais généré : %r (dans %r)" % (clip, text))

    def test_split_clips_matches_the_shared_fixture_speech_gd_is_tested_on(self):
        for case in json.loads((ROOT / "tests/fixtures/voice_clips.json").read_text()):
            self.assertEqual(vc.split_clips(case["text"]), case["clips"], case["text"])

    def test_round_texts_match_the_shared_fixture_round_texts_gd_is_tested_on(self):
        fixture = json.loads((ROOT / "tests/fixtures/round_texts.json").read_text())
        self.assertEqual({"texts": vc.reader_texts(ROOT, fixture["week"]), "villagers": vc.villager_texts(ROOT, fixture["week"])},
                         {"texts": fixture["texts"], "villagers": fixture["villagers"]},
                         "relancer python3 tools/voices/round_texts_fixture.py")

    def test_every_round_line_is_covered_with_every_stamp_count_and_reward(self):
        lines = json.loads((ROOT / "data/round.json").read_text())["lines"]
        data = json.loads((ROOT / "data/rewards.json").read_text())
        rewards = [r["text"] for r in data["rewards"]]
        for line in vc._lines_of(lines):
            action = vc._button_action_of(line)
            for button in vc.action_buttons(ROOT, action) if action else []:
                self.assertSpoken(vc.fill_postman(line.replace("{%s}" % action, button)))
            for n in range(2, vc.MAX_STAMPS + 1) if "{notable}" not in line and not action else []:
                for reward in rewards:
                    self.assertSpoken(line.replace("{n}", str(n)).replace("{reward}", reward))
            for notable in data["notable"] if "{notable}" in line else []:
                self.assertSpoken(line.replace("{notable}", notable["text"]))
        # L'étiquette de la récompense, lue seule par le bouton de lecture.
        for reward in rewards:
            self.assertSpoken(reward[0].upper() + reward[1:])
        # Ce que RoundReturn lit d'un trait : titre, tampons, récompense.
        self.assertSpoken(" ".join([lines["return_title"], lines["stamp_one"], lines["reward"].replace("{reward}", rewards[0])]))

    def test_every_context_line_is_covered_with_every_week_word(self):
        for path in (ROOT / "data/contexts").glob("*.json"):
            for line in vc._lines_of(vc.load_data(path)["lines"]):
                for w in WEEK["words"]:
                    for form in (w["text"], w["display"]):
                        self.assertSpoken(line.replace("{word}", form))

    def test_every_inhabitant_greeting_name_and_reaction_is_covered(self):
        for path in (ROOT / "data/characters").glob("*.json"):
            self.assertSpoken(json.loads(path.read_text())["name"])
        greetings = 0
        for path in (ROOT / "data/contexts").glob("maison_*.json"):
            lines = vc.load_data(path)["lines"]
            self.assertSpoken(lines["greeting"])
            greetings += 1
            for line in lines["error"] + lines["success"]:
                self.assertSpoken(line)
        self.assertGreaterEqual(greetings, 6)

    def test_parcel_count_sentences_and_hints_are_covered_for_every_count(self):
        rule = json.loads((ROOT / "data/rules/pluriel_s_x.json").read_text())
        self.assertSpoken(rule["explanation"])
        self.assertSpoken("Le facteur livre un chapeau.")
        self.assertSpoken("Le facteur livre 5 gâteaux.")
        self.assertSpoken("Écoute bien : 3 oiseaux.")
        # Ce que parcel_count lit d'un trait : consigne + phrase.
        self.assertSpoken("Compte les colis. Choisis la bonne étiquette. Le facteur livre une maison.")

    def test_wet_letter_prompts_forms_and_hints_are_covered(self):
        rule = json.loads((ROOT / "data/rules/imparfait_2e_groupe.json").read_text())
        self.assertSpoken(rule["explanation"])
        self.assertSpoken("Le verbe finir, avec nous.")
        for item in rule["items"]:
            self.assertSpoken("Le verbe %s, avec %s." % (item["infinitive"], item["pronoun"]))
            for form in [item["form"]] + item["distractors"]:
                self.assertSpoken("%s %s" % (item["pronoun"], form))  # étiquette et bonne réponse
            self.assertSpoken("Écoute bien : %s %s." % (item["pronoun"], item["form"]))  # indice après une erreur
            self.assertSpoken(vc.lesson_line(item))  # la règle de la personne, dite après une erreur
        self.assertSpoken("La pluie a mouillé la lettre. Choisis le bon mot.")

    def test_riddle_lines_choices_and_guesses_are_covered(self):
        riddles = vc.load_data(ROOT / "data/rules/etre_avoir_present.json")["riddles"]
        self.assertSpoken(riddles["opening"])
        self.assertSpoken(riddles["hint"])
        for creature in riddles["creatures"]:
            for line in (creature["avoir"], creature["être"]):
                for word in [line["answer"]] + line["decoys"]:
                    self.assertSpoken(line["text"].replace("___", word))
            self.assertSpoken(creature["guess"]["text"].replace("___", creature["name"]))
        self.assertSpoken("J'ai des moustaches. Je suis très doux. Qui est-ce ? C'est \u2026.")

    def test_missing_word_sentences_choices_and_hints_are_covered(self):
        gaps = vc.load_data(ROOT / "data/rules/etre_avoir_present.json")["gaps"]
        for sentence in gaps["sentences"]:
            self.assertSpoken(sentence["text"].replace("___", "\u2026"))  # avant : le trou en suspens
            for word in [sentence["answer"]] + sentence["decoys"]:
                self.assertSpoken(sentence["text"].replace("___", word))  # étiquette de choix, phrase complète
            self.assertSpoken(gaps["hints"][sentence["answer"]])
        self.assertSpoken("Un petit mot s'est envolé. Lequel va dans le trou ? Papi Gaston … un grand potager.")

    def test_fix_label_default_lines_are_covered(self):
        self.assertSpoken("Recolle l'étiquette du colis : le gâteau.")
        self.assertSpoken("Regarde, voilà le bon mot : le gâteau.")
        self.assertSpoken("Je retire un morceau en trop. Je te donne le début.")
        self.assertSpoken("Appuie pour recoller l'étiquette.")
        self.assertSpoken("Oh ! Mon colis a un drôle de nom !")

    def test_typewriter_buttons_and_dial_keys_are_covered(self):
        for text in ("Réécouter", "Accents", "Lettres", "Effacer", "a", "z", "é", "ç", "Écoute le mot, puis écris-le sur la machine."):
            self.assertSpoken(text)

    def test_every_letter_sentence_of_the_big_delivery_is_covered_with_every_week_word(self):
        letter = json.loads((ROOT / "data/letters/lettre.json").read_text())
        self.assertSpoken(letter["done"])
        for kind, kind_words in vc.letter_words_by_kind(WEEK).items():
            templates = [letter[kind]["first"], letter[kind]["last"]] + letter[kind]["frames"]
            for template in templates:
                for w in kind_words:
                    self.assertSpoken(template.replace("{word}", w["text"]))

    def test_parcel_count_choice_labels_and_blank_sentence_are_covered(self):
        for text in ("bateau", "bateaux", "bateaus", "chat", "chats", "chatx", "cadeaus"):
            self.assertSpoken(text)
        for text in ("Le facteur livre 3 ___.", "Le facteur livre un ___.", "Le facteur livre une ___.",
                     "Le facteur livre 5 ___."):
            self.assertSpoken(text)

    def test_fix_label_pieces_and_decoys_are_covered_on_a_week_with_distractors(self):
        week = json.loads((ROOT / "data/wordlists/exemple/semaine-exemple.json").read_text())
        clips = set(vc.normalize(c) for c in vc.round_texts(ROOT, week))
        for piece in ("cha", "peau", "gâ", "teau", "il", "faut",  # bons morceaux
                      "po", "pau",  # distractors du parent : chapo, chapau
                      "tau", "to"):  # intrus de graphie (teau -> tau / to)
            self.assertIn(piece, clips, piece)
        for w in week["words"]:
            for piece in vc.fix_label_pieces(w):
                self.assertIn(vc.normalize(piece), clips, piece)

    def test_syllable_typewriter_lines_pieces_and_letters_are_covered(self):
        self.assertSpoken("Complète la lettre. Cher facteur, apporte-moi le gâteau.")
        self.assertSpoken("Oh ! Ma machine a éternué !")
        self.assertSpoken("Merci ! Ma lettre est parfaite.")
        self.assertSpoken("Appuie pour finir la lettre.")
        self.assertSpoken("Je retire une touche en trop.")
        for piece in ("teau", "to", "tô", "tau"):  # les puces de « teau »
            self.assertIn(vc.normalize(piece), self.clips, piece)
        for letter in vc.LETTER_DECOYS:
            self.assertIn(letter, self.clips, letter)
        petit = {"text": "petit", "syllables": ["pe", "tit"]}
        for piece in vc.syllable_typewriter_pieces(petit):
            self.assertTrue(piece)
        self.assertIn("ti", vc.syllable_typewriter_pieces(petit))
        self.assertIn("t", vc.syllable_typewriter_pieces(petit))

    def test_every_letter_stamp_is_read_as_its_letter(self):
        # letter_stamps : les lettres du mot (accents compris) et tous les tampons intrus a-z.
        week = {"words": [{"id": "gateau", "text": "gâteau", "display": "le gâteau", "syllables": ["gâ", "teau"]}]}
        clips = set(vc.normalize(c) for c in vc.round_texts(ROOT, week))
        for letter in "abcdefghijklmnopqrstuvwxyzâ":
            self.assertIn(letter, clips, letter)

    def test_the_new_spelling_templates_have_lines_for_every_week_word(self):
        for name in ("poste_intrus", "poste_piege", "poste_tampons"):
            lines = json.loads((ROOT / "data/contexts" / ("%s.json" % name)).read_text())["lines"]
            for line in vc._lines_of(lines):
                for w in WEEK["words"]:
                    self.assertSpoken(line.replace("{word}", w["display"]))

    def test_sort_mail_pigeonhole_labels_and_lines_are_covered(self):
        # Une case porte la première syllabe d'un mot de la semaine, ou un son (SortMailPlan.SOUNDS).
        for text in ("cha", "gâ", "che", "on", "an", "in", "ou", "oi", "ch"):
            self.assertSpoken(text)
        for w in WEEK["words"]:
            self.assertSpoken(w["syllables"][0])
        # Les répliques du tri : consignes, indice, case montrée, fin du tri.
        for text in ("Range chaque colis dans la case qui commence comme lui.",
                     "Range chaque colis dans la case du bon son.",
                     "Choisis une case.", "Écoute le début : chapeau.", "Écoute bien le son : gâteau.",
                     "Regarde, il va dans cette case : cheval.",
                     "Tout le courrier est trié ! Le facteur part en tournée."):
            self.assertSpoken(text)

    def test_week_words_are_in_the_list(self):
        for text in vc.week_texts(WEEK):
            self.assertSpoken(text)


class OneCommandTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.cfg = Path(self.tmp.name) / "voice.json"
        self.cfg.write_text(json.dumps(CFG))
        self.args = [str(ROOT / "data/week_sample.json"), "--config", str(self.cfg),
                     "--cache-dir", str(Path(self.tmp.name) / "cache")]

    def tearDown(self):
        self.tmp.cleanup()

    def run_main(self):
        out = io.StringIO()
        with mock.patch.dict(os.environ, {"ELEVENLABS_API_KEY": KEY}), \
                mock.patch.object(vc, "fetch_elevenlabs", return_value=b"mp3") as fetch, \
                contextlib.redirect_stdout(out):
            code = vc.main(self.args)
        return code, out.getvalue(), fetch.call_count

    def clips_of_every_voice(self):
        return len(vc.reader_texts(ROOT, WEEK)) + sum(len(texts) for texts in vc.villager_texts(ROOT, WEEK).values())

    def test_first_run_generates_everything_and_says_how_many(self):
        total = self.clips_of_every_voice()
        code, out, calls = self.run_main()
        self.assertEqual(code, 0)
        self.assertEqual(calls, total)
        self.assertIn("%d clips générés" % total, out)
        self.assertIn("0 venus du cache", out)

    def test_second_run_generates_nothing(self):
        total = self.clips_of_every_voice()
        self.run_main()
        code, out, calls = self.run_main()
        self.assertEqual(code, 0)
        self.assertEqual(calls, 0)
        self.assertIn("0 clips générés", out)
        self.assertIn("%d venus du cache" % total, out)


class ChooseVoiceTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()

    def tearDown(self):
        self.tmp.cleanup()

    def test_three_candidates_give_three_samples_to_listen_to(self):
        voices = [{"voice_id": "v%d" % i, "name": "Voix %d" % i,
                   "labels": {"language": "fr" if i >= 2 else "en"}} for i in range(5)]
        picked = cv.pick_candidates(sorted(voices, key=lambda v: v["labels"]["language"] != "fr"))
        self.assertEqual([v for v, _ in picked], ["v2", "v3", "v4"])
        used = []

        def fetch(text, cfg, key):
            used.append(cfg["voice_id"])
            return b"mp3-" + cfg["voice_id"].encode()

        samples = cv.make_samples(picked, CFG, self.tmp.name, KEY, fetch=fetch)
        self.assertEqual(used, ["v2", "v3", "v4"])
        self.assertEqual(len(set(p for _, _, p in samples)), 3)
        for _, _, path in samples:
            self.assertTrue(path.is_file())

    def test_choice_is_recorded_in_voice_json_and_nothing_else_changes(self):
        path = Path(self.tmp.name) / "voice.json"
        path.write_text((ROOT / "data/voice.json").read_text())
        cv.choose("abc123", path)
        saved = json.loads(path.read_text())
        self.assertEqual(saved["voice_id"], "abc123")
        self.assertEqual({k: v for k, v in saved.items() if k != "voice_id"},
                         {k: v for k, v in json.loads((ROOT / "data/voice.json").read_text()).items() if k != "voice_id"})

    def test_a_lone_letter_is_said_by_its_name_and_a_word_as_it_is_written(self):
        cfg = {"spoken_as": {"t": "té"}}
        self.assertEqual(vc.spoken_form("T", cfg), "té")
        self.assertEqual(vc.spoken_form("tarte", cfg), "tarte")

    def test_a_blank_is_a_pause_and_never_read_as_underscores(self):
        self.assertEqual(vc.spoken_form("Le facteur livre une ___", {}), "Le facteur livre une \u2026")


if __name__ == "__main__":
    unittest.main()
