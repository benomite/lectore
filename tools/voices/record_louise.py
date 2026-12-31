"""Enregistre les répliques de Louise, avec leur jeu, dans assets/voice/louise/ (docs/07)."""
import hashlib
import json
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from voice_cache import fetch_elevenlabs, load_data, read_key, voice_of

ROOT = Path(__file__).resolve().parent.parent.parent
FOLDER = ROOT / "assets/voice/louise"
TAKES = FOLDER / "takes.json"
STABILITY = 0.35
AT_ONCE = 3


def take_of(line, cfg):
    return hashlib.sha1("\n".join([line["played"], cfg["voice_id"], cfg["model"], "%.2f" % cfg["stability"]]).encode()).hexdigest()


def lines_to_record(lines, cfg, takes, folder):
    return {name: line for name, line in lines.items() if takes.get(name) != take_of(line, cfg) or not (folder / (name + ".mp3")).is_file()}


def main(again=()):
    lines = load_data(ROOT / "data/mill/texts.json")["louise"]
    cfg = dict(voice_of(load_data(ROOT / "data/voice.json"), "louise"), stability=STABILITY)
    FOLDER.mkdir(parents=True, exist_ok=True)
    takes = load_data(TAKES) if TAKES.is_file() else {}
    wanted = lines_to_record(lines, cfg, {name: take for name, take in takes.items() if name not in again}, FOLDER)
    key = read_key()
    with ThreadPoolExecutor(AT_ONCE) as studio:
        for name, sound in zip(wanted, studio.map(lambda line: fetch_elevenlabs(line["played"], cfg, key), wanted.values())):
            (FOLDER / (name + ".mp3")).write_bytes(sound)
            takes[name] = take_of(lines[name], cfg)
            TAKES.write_text(json.dumps(takes, indent=2, sort_keys=True) + "\n")
    print("%d réplique(s) enregistrée(s)" % len(wanted))


if __name__ == "__main__":
    main(sys.argv[1:])
