#!/usr/bin/env python3
"""Écrit tests/fixtures/round_texts.json : une semaine de 10 mots et les textes que `round_texts` en tire.

Le test Python (tests/test_voice_cache.py) et le test GUT (tests/unit/core/test_round_texts.gd) comparent
tous deux leur liste à ce fichier : si une règle de textes change, relancer
`python3 tools/voices/round_texts_fixture.py` et relire le diff."""
import json
import sys
from pathlib import Path

from voice_cache import reader_texts, villager_texts

ROOT = Path(__file__).resolve().parent.parent.parent
FIXTURE = ROOT / "tests/fixtures/round_texts.json"

WEEK = {"version": 1, "week": "2026-W52", "words": [
    {"id": "chapeau", "text": "chapeau", "display": "le chapeau", "syllables": ["cha", "peau"], "distractors": ["chapo"]},
    {"id": "gateau", "text": "gâteau", "display": "le gâteau", "syllables": ["gâ", "teau"],
     "meaning": "Le boulanger sort un gâteau tout chaud du four.", "tip": "Un chapeau sur le a, et eau à la fin."},
    {"id": "cheval", "text": "cheval", "syllables": ["che", "val"]},
    {"id": "bateau", "text": "bateau", "syllables": ["ba", "teau"]},
    {"id": "oiseau", "text": "oiseau", "display": "l'oiseau", "syllables": ["oi", "seau"]},
    {"id": "petit", "text": "petit", "syllables": ["pe", "tit"]},
    {"id": "beaucoup", "text": "beaucoup", "syllables": ["beau", "coup"]},
    {"id": "toujours", "text": "toujours", "syllables": ["tou", "jours"]},
    {"id": "il_faut", "text": "il faut", "syllables": ["il", "faut"]},
    {"id": "maison", "text": "maison", "display": "la maison", "syllables": ["mai", "son"]},
]}


def build():
    return {"week": WEEK, "texts": reader_texts(ROOT, WEEK), "villagers": villager_texts(ROOT, WEEK)}


if __name__ == "__main__":
    data = build()
    FIXTURE.write_text(json.dumps(data, ensure_ascii=False, indent=1) + "\n")
    print("%d textes, %d caractères" % (len(data["texts"]), sum(len(t) for t in data["texts"])), file=sys.stderr)
