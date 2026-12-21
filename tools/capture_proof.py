#!/usr/bin/env python3
"""Outil Brigade `capture` : rend avec Godot les scènes modifiées et écrit `review.json`.

Usage : python3 tools/capture_proof.py [--out <dossier>] [--base <réf git>]

- Sortie : `.brigade-proof/` (ou `$BRIGADE_PROOF_DIR`) : une image PNG par scène + `review.json`.
- Scènes rendues : les `.tscn` modifiés depuis la base (`--base`, `$BRIGADE_BASE`, sinon
  `origin/main` puis `main`), plus ceux qui référencent un fichier modifié sous `shaders/`.
  Sans base lisible, toutes les scènes sous `scenes/`.
- Sans affichage : une ligne de raison dans `no-display.txt`, code de sortie 0.
- Aucun accès réseau. Le rendu passe par `tools/capture_scene.gd` (vraie fenêtre, pas --headless).
"""

from __future__ import annotations

import argparse
import json
import os
import platform
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SIZE = "1280x720"


def git_lines(*args: str, cwd: Path) -> list[str] | None:
    r = subprocess.run(["git", *args], cwd=cwd, capture_output=True, text=True)
    if r.returncode != 0:
        return None
    return [line for line in r.stdout.splitlines() if line.strip()]


def all_scenes(root: Path) -> list[str]:
    return sorted(p.relative_to(root).as_posix() for p in (root / "scenes").rglob("*.tscn"))


def changed_files(root: Path, base: str | None) -> list[str] | None:
    """Fichiers modifiés depuis la base, ou None si aucune base n'est lisible."""
    for ref in [base] if base else ["origin/main", "main"]:
        files = git_lines("diff", "--name-only", "--diff-filter=d", f"{ref}...HEAD", cwd=root)
        if files is not None:
            return files
    return None


def scenes_to_render(root: Path, changed: list[str] | None) -> list[str]:
    scenes = all_scenes(root)
    if changed is None:
        return scenes
    picked = {f for f in changed if f.startswith("scenes/") and f.endswith(".tscn")}
    touched = [f for f in changed if f.startswith("shaders/")]
    for scene in scenes:
        text = (root / scene).read_text(errors="replace")
        if any(f"res://{t}" in text for t in touched):
            picked.add(scene)
    return sorted(s for s in picked if (root / s).exists())


def find_godot() -> str | None:
    env = os.environ.get("GODOT")
    if env and shutil.which(env):
        return shutil.which(env)
    found = shutil.which("godot")
    if found:
        return found
    cache = Path(os.environ.get("GODOT_CACHE_DIR", Path.home() / ".cache" / "lectore-godot"))
    for cand in sorted(cache.glob("*/bin/godot"), reverse=True):
        if os.access(cand, os.X_OK):
            return str(cand)
    return None


def has_display() -> bool:
    """Sous Linux il faut un serveur graphique ; ailleurs on le saura au premier rendu."""
    if platform.system() == "Linux":
        return bool(os.environ.get("DISPLAY") or os.environ.get("WAYLAND_DISPLAY"))
    return True


def no_display(out: Path, reason: str) -> int:
    out.mkdir(parents=True, exist_ok=True)
    (out / "no-display.txt").write_text(reason.strip().splitlines()[0] + "\n")
    print(f"capture : {reason}")
    return 0


def render(godot: str, root: Path, scene: str, png: Path) -> bool:
    cmd = [godot, "--path", str(root), "--resolution", SIZE, "-s", "res://tools/capture_scene.gd",
           "--", f"res://{scene}", str(png)]
    try:
        r = subprocess.run(cmd, cwd=root, capture_output=True, text=True, timeout=120)
    except subprocess.TimeoutExpired:
        return False
    return r.returncode == 0 and png.exists()


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=os.environ.get("BRIGADE_PROOF_DIR", str(ROOT / ".brigade-proof")))
    ap.add_argument("--base", default=os.environ.get("BRIGADE_BASE"))
    args = ap.parse_args(argv)
    out = Path(args.out)

    if not has_display():
        return no_display(out, "no display available (no DISPLAY or WAYLAND_DISPLAY)")
    godot = find_godot()
    if godot is None:
        print("capture : Godot not found (set GODOT, or run .claude/brigade/worktree-setup.sh)", file=sys.stderr)
        return 1

    scenes = scenes_to_render(ROOT, changed_files(ROOT, args.base))
    out.mkdir(parents=True, exist_ok=True)
    source = (git_lines("rev-parse", "HEAD", cwd=ROOT) or [""])[0]
    screens, failed = [], []
    for scene in scenes:
        name = scene.removesuffix(".tscn").replace("/", "_") + ".png"
        if render(godot, ROOT, scene, out / name):
            screens.append({"name": scene, "note": f"Godot, {SIZE}", "before": None, "after": name})
        else:
            failed.append(scene)
    if scenes and not screens:
        return no_display(out, "the window could not be opened (no display for Godot)")
    (out / "review.json").write_text(json.dumps({"source": source, "screens": screens}, indent=2) + "\n")
    for scene in failed:
        print(f"capture : {scene} could not be rendered, skipped", file=sys.stderr)
    print(f"capture : {len(screens)} scene(s) rendered in {out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
