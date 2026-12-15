"""Cache de voix ElevenLabs : clé de cache, plan, génération (docs/07).

La clé de cache DOIT rester identique à celle de scripts/core/speech.gd :
sha1("\n".join([texte normalisé, voice_id, modèle, "stability=0.50;similarity=0.75"])).
"""
import hashlib
import json
import os
import sys
import urllib.error
import urllib.request
from datetime import datetime, timezone
from pathlib import Path


def normalize(text):
    return " ".join(text.lower().split())


def settings_string(cfg):
    return "stability=%.2f;similarity=%.2f" % (cfg["stability"], cfg["similarity"])


def cache_key(text, cfg):
    payload = "\n".join([normalize(text), cfg["voice_id"], cfg["model"], settings_string(cfg)])
    return hashlib.sha1(payload.encode("utf-8")).hexdigest()


def week_texts(week):
    """Textes à dire pour une liste hebdo : mot seul et avec déterminant."""
    seen, out = set(), []
    for w in week["words"]:
        for t in (w["text"], w.get("display")):
            if t and normalize(t) not in seen:
                seen.add(normalize(t))
                out.append(t)
    return out


def default_cache_dir():
    env = os.environ.get("LECTORE_VOICE_DIR")
    if env:
        return Path(env)
    home = Path.home()
    if sys.platform == "darwin":
        base = home / "Library/Application Support/Godot/app_userdata/Lectore"
    elif sys.platform == "win32":
        base = Path(os.environ.get("APPDATA", str(home))) / "Godot/app_userdata/Lectore"
    else:
        base = home / ".local/share/godot/app_userdata/Lectore"
    return base / "voice"


def read_key():
    key = os.environ.get("ELEVENLABS_API_KEY", "").strip()
    if key:
        return key
    path = Path.home() / ".config/lectore/elevenlabs.key"
    if path.is_file():
        return path.read_text().strip()
    return ""


def fetch_elevenlabs(text, cfg, key):
    body = json.dumps({
        "text": text,
        "model_id": cfg["model"],
        "voice_settings": {"stability": cfg["stability"], "similarity_boost": cfg["similarity"]},
    }).encode("utf-8")
    req = urllib.request.Request(
        "https://api.elevenlabs.io/v1/text-to-speech/%s?output_format=mp3_44100_128" % cfg["voice_id"],
        data=body,
        headers={"xi-api-key": key, "Content-Type": "application/json", "Accept": "audio/mpeg"},
    )
    try:
        with urllib.request.urlopen(req, timeout=60) as resp:
            return resp.read()
    except urllib.error.HTTPError as e:
        # Jamais d'en-têtes ni de requête dans le message : la clé y est.
        raise RuntimeError("ElevenLabs a répondu HTTP %d" % e.code) from None


def generate(texts, cfg, cache_dir, dry_run=False, fetch=None, key=""):
    """Génère uniquement ce qui manque. Renvoie (a_generer, deja_en_cache)."""
    cache_dir = Path(cache_dir)
    missing, cached = [], []
    for t in texts:
        (cached if (cache_dir / (cache_key(t, cfg) + ".mp3")).is_file() else missing).append(t)
    if dry_run or not missing:
        return missing, cached
    if not key:
        raise RuntimeError("Pas de clé ElevenLabs (ELEVENLABS_API_KEY ou ~/.config/lectore/elevenlabs.key)")
    if not cfg["voice_id"]:
        raise RuntimeError("voice_id vide dans data/voice.json")
    fetch = fetch or fetch_elevenlabs
    cache_dir.mkdir(parents=True, exist_ok=True)
    index_path = cache_dir / "index.json"
    index = json.loads(index_path.read_text()) if index_path.is_file() else {}
    for t in missing:
        h = cache_key(t, cfg)
        (cache_dir / (h + ".mp3")).write_bytes(fetch(t, cfg, key))
        index[h] = {"text": normalize(t), "voice": cfg["voice_id"],
                    "date": datetime.now(timezone.utc).isoformat()}
        index_path.write_text(json.dumps(index, ensure_ascii=False, indent=2))
    return missing, cached


def main(argv=None):
    import argparse
    p = argparse.ArgumentParser(description="Génère les voix de la semaine (cache, jamais deux fois).")
    p.add_argument("week", help="fichier JSON de la liste hebdo")
    p.add_argument("--config", default="data/voice.json")
    p.add_argument("--cache-dir", default=None)
    p.add_argument("--dry-run", action="store_true", help="liste ce qui serait généré et son coût")
    a = p.parse_args(argv)
    cfg = json.loads(Path(a.config).read_text())
    texts = week_texts(json.loads(Path(a.week).read_text()))
    cache_dir = a.cache_dir or default_cache_dir()
    try:
        missing, cached = generate(texts, cfg, cache_dir, a.dry_run, key=read_key())
    except RuntimeError as e:
        print("Erreur : %s" % e, file=sys.stderr)
        return 1
    verb = "à générer" if a.dry_run else "générés"
    print("%d déjà en cache, %d %s (%d caractères)" % (
        len(cached), len(missing), verb, sum(len(t) for t in missing)))
    for t in missing:
        print("  - %s" % t)
    return 0


if __name__ == "__main__":
    sys.exit(main())
