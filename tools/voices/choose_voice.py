#!/usr/bin/env python3
"""Choisir la voix du jeu : écouter 3 candidates, puis en enregistrer une dans data/voice.json.

  python tools/voices/choose_voice.py                      # 3 voix candidates, 3 extraits à écouter
  python tools/voices/choose_voice.py --candidates ID1 ID2 ID3
  python tools/voices/choose_voice.py --choose <voice_id>  # écrit le choix dans data/voice.json

Les extraits (mp3) vont dans le dossier `voice_samples/` à côté du cache, jamais dans le dépôt.
La clé ElevenLabs reste sur cette machine (ELEVENLABS_API_KEY ou ~/.config/lectore/elevenlabs.key).
"""
import json
import sys
import urllib.error
import urllib.request
from pathlib import Path

from voice_cache import default_cache_dir, fetch_elevenlabs, read_key

SAMPLE_TEXT = "Bonjour ! Je suis le facteur. Trouve la maison du chapeau, le gâteau t'attend."
HOW_MANY = 3


def list_voices(key):
    """Les voix du compte, celles qui parlent français d'abord."""
    req = urllib.request.Request("https://api.elevenlabs.io/v1/voices", headers={"xi-api-key": key})
    try:
        with urllib.request.urlopen(req, timeout=60) as resp:
            voices = json.loads(resp.read())["voices"]
    except urllib.error.HTTPError as e:
        raise RuntimeError("ElevenLabs a répondu HTTP %d" % e.code) from None

    def speaks_french(v):
        labels = v.get("labels") or {}
        langs = [str(x.get("language", "")) for x in v.get("verified_languages") or []]
        return labels.get("language") == "fr" or "fr" in langs

    return sorted(voices, key=lambda v: not speaks_french(v))


def pick_candidates(voices, how_many=HOW_MANY):
    return [(v["voice_id"], v.get("name", v["voice_id"])) for v in voices[:how_many]]


def make_samples(candidates, cfg, out_dir, key, fetch=None):
    """Un extrait par voix. Renvoie [(voice_id, nom, chemin)]."""
    fetch = fetch or fetch_elevenlabs
    out_dir = Path(out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)
    out = []
    for voice_id, name in candidates:
        path = out_dir / ("candidate-%s.mp3" % voice_id)
        path.write_bytes(fetch(SAMPLE_TEXT, dict(cfg, voice_id=voice_id), key))
        out.append((voice_id, name, path))
    return out


def choose(voice_id, config_path):
    config_path = Path(config_path)
    cfg = json.loads(config_path.read_text())
    cfg["voice_id"] = voice_id
    config_path.write_text(json.dumps(cfg, ensure_ascii=False, indent=2) + "\n")


def main(argv=None):
    import argparse
    p = argparse.ArgumentParser(description="Écouter 3 voix candidates, puis choisir.")
    p.add_argument("--config", default="data/voice.json")
    p.add_argument("--samples-dir", default=None)
    p.add_argument("--candidates", nargs=HOW_MANY, metavar="VOICE_ID")
    p.add_argument("--choose", metavar="VOICE_ID", help="enregistre cette voix dans data/voice.json")
    a = p.parse_args(argv)
    if a.choose:
        choose(a.choose, a.config)
        print("Voix choisie : %s (écrite dans %s). Lance generate_week.py pour la générer." % (a.choose, a.config))
        return 0
    key = read_key()
    if not key:
        print("Erreur : pas de clé ElevenLabs (ELEVENLABS_API_KEY ou ~/.config/lectore/elevenlabs.key)", file=sys.stderr)
        return 1
    cfg = json.loads(Path(a.config).read_text())
    out_dir = a.samples_dir or Path(default_cache_dir()).parent / "voice_samples"
    try:
        candidates = [(v, v) for v in a.candidates] if a.candidates else pick_candidates(list_voices(key))
        if len(candidates) < HOW_MANY:
            raise RuntimeError("Le compte ElevenLabs a moins de %d voix : passe --candidates" % HOW_MANY)
        samples = make_samples(candidates, cfg, out_dir, key)
    except RuntimeError as e:
        print("Erreur : %s" % e, file=sys.stderr)
        return 1
    for voice_id, name, path in samples:
        print("%s (%s) : %s" % (name, voice_id, path))
    print("Écoute les 3 extraits, puis : python tools/voices/choose_voice.py --choose <voice_id>")
    return 0


if __name__ == "__main__":
    sys.exit(main())
