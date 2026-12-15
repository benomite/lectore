import hashlib
import json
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
        payload = "chapeau\nvoiceX\neleven_multilingual_v2\nstability=0.50;similarity=0.75"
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


if __name__ == "__main__":
    unittest.main()
