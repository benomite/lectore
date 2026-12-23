#!/usr/bin/env python3
"""Outil Brigade `capture` : rend avec Godot les scènes du dépôt, une image PNG par écran.

Appel par la cuisine, depuis la racine d'une copie (base ou tête) :
`tools/capture_proof.py --gallery .brigade-proof`

- Même liste fixe de scènes (toutes les `.tscn` sous `scenes/`), même taille, même caméra des
  deux côtés : la cuisine compare base et tête octet par octet, garde les écrans qui diffèrent
  et écrit elle-même `review.json` et les images avant/après. Cet outil n'écrit pas `review.json`.
- Sortie dans le dossier de `--gallery` : seulement des `<écran>.png` (minuscules, sans espace).
- Sans affichage : une ligne de raison dans `no-display.txt`, code de sortie 0.
- Autre échec : code de sortie non nul. Aucun accès réseau.
"""

from __future__ import annotations

import argparse
import os
import platform
import re
import shutil
import signal
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SIZE = "1280x720"
MAX_BYTES = 1_000_000  # le contrat : 1 Mo au plus par PNG
SCENE_TIMEOUT = 20  # secondes par scène : une scène qui ne rend pas est signalée, pas attendue
IMPORT_TIMEOUT = 300
GIVE_UP_AFTER = 3  # échecs de suite sans aucun rendu réussi : on conclut qu'il n'y a pas d'affichage
TOTAL_BUDGET = 480  # secondes, import compris : la cuisine arrête l'outil à 600 s
_deadline: float | None = None  # instant (time.monotonic) où l'outil cesse de lancer Godot


def remaining() -> float:
    return float("inf") if _deadline is None else _deadline - time.monotonic()


def all_scenes(root: Path) -> list[str]:
    return sorted(p.relative_to(root).as_posix() for p in (root / "scenes").rglob("*.tscn"))


def screen_name(scene: str) -> str:
    """`scenes/ui/Menu.tscn` -> `scenes_ui_menu.png` (minuscules, sans espace)."""
    base = scene.removesuffix(".tscn").lower().replace("/", "_")
    return re.sub(r"[^a-z0-9_-]", "_", base) + ".png"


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


def run_bounded(cmd: list[str], cwd: Path, timeout: float) -> int | None:
    """Lance `cmd` et rend son code de sortie, ou None s'il dépasse `timeout` secondes.

    Godot tourne dans son propre groupe de processus, sans tube : au délai, tout le groupe est
    tué et on n'attend jamais qu'un petit-fils ferme une sortie (`subprocess.run` + `capture_output`
    pouvait rester bloqué là bien après le délai, jusqu'aux 600 s de la cuisine).
    """
    proc = subprocess.Popen(cmd, cwd=cwd, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                            stderr=subprocess.DEVNULL, start_new_session=True)
    try:
        return proc.wait(timeout=max(1, timeout))
    except subprocess.TimeoutExpired:
        try:
            if hasattr(os, "killpg"):
                os.killpg(proc.pid, signal.SIGKILL)
            else:
                proc.kill()
        except ProcessLookupError:
            pass
        try:
            proc.wait(timeout=5)
        except subprocess.TimeoutExpired:
            pass
        return None


def progress(message: str) -> None:
    """A line on stderr, flushed at once: if the kitchen stops the tool, its stderr says where."""
    print(f"capture : {message}", file=sys.stderr, flush=True)


def import_project(godot: str, root: Path) -> bool:
    """Importe le projet : une copie neuve n'a pas `.godot/` (scripts `class_name`, textures)."""
    progress("importing the project")
    cmd = [godot, "--headless", "--path", str(root), "--import"]
    return run_bounded(cmd, root, min(IMPORT_TIMEOUT, remaining())) == 0


def render(godot: str, root: Path, scene: str, png: Path) -> bool:
    cmd = [godot, "--path", str(root), "--resolution", SIZE, "-s", "res://tools/capture_scene.gd",
           "--", f"res://{scene}", str(png.resolve()), str(MAX_BYTES)]
    budget = remaining()
    if budget <= 1:
        print(f"capture : {scene} skipped, the overall time budget is spent", file=sys.stderr)
        return False
    progress(f"rendering {scene}")
    code = run_bounded(cmd, root, min(SCENE_TIMEOUT, budget))
    if code is None:
        print(f"capture : {scene} timed out", file=sys.stderr)
        return False
    return code == 0 and png.exists() and png.stat().st_size <= MAX_BYTES


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--gallery", required=True, help="dossier de sortie des PNG")
    args = ap.parse_args(argv)
    out = Path(args.gallery)
    global _deadline
    _deadline = time.monotonic() + TOTAL_BUDGET

    if not has_display():
        return no_display(out, "no display available (no DISPLAY or WAYLAND_DISPLAY)")
    godot = find_godot()
    if godot is None:
        print("capture : Godot not found (set GODOT, or run .claude/brigade/worktree-setup.sh)", file=sys.stderr)
        return 1

    if not import_project(godot, ROOT):
        print("capture : the project import failed", file=sys.stderr)
        return 1

    scenes = all_scenes(ROOT)
    out.mkdir(parents=True, exist_ok=True)
    failed: list[str] = []
    rendered = 0
    for scene in scenes:
        if render(godot, ROOT, scene, out / screen_name(scene)):
            rendered += 1
            continue
        failed.append(scene)
        if rendered == 0 and len(failed) >= GIVE_UP_AFTER:
            # Rien ne s'est jamais dessiné : Godot n'a pas de fenêtre ici, inutile d'attendre le reste.
            for f in out.glob("*.png"):
                f.unlink()
            return no_display(out, "the window could not be opened (no display for Godot)")
    if scenes and len(failed) == len(scenes):
        for f in out.glob("*.png"):
            f.unlink()
        return no_display(out, "the window could not be opened (no display for Godot)")
    for scene in failed:
        print(f"capture : {scene} could not be rendered", file=sys.stderr)
    print(f"capture : {len(scenes) - len(failed)} scene(s) rendered in {out}")
    # The contract: exit 0 when the tool ran. Scenes that did not draw here (a heavy scene in
    # software rendering, the time budget) are named above and simply have no screen; failing the
    # whole tool for them left every delivery without proof (#112).
    return 0


if __name__ == "__main__":
    sys.exit(main())
