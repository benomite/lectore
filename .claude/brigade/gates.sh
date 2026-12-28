#!/usr/bin/env bash
# The project's gates. The exit code IS the verdict: 0 = green.
# Usage: gates.sh [<worktree>]   (default: the root of the current repository)
set -euo pipefail
WT="${1:-$(git rev-parse --show-toplevel)}"
cd "$WT"
# 1. Data: every JSON under data/ must match its schema.
python3 tools/validate_data.py
python3 -m unittest discover -s tools/tests
# 2. Godot: unit tests (GUT) once installed, else a bare headless start.
GODOT="$(dirname "${BASH_SOURCE[0]}")/godot.sh"
if [ -d addons/gut ]; then "$GODOT" --headless -s addons/gut/gut_cmdln.gd -gexit; elif [ -f project.godot ]; then "$GODOT" --headless --quit; else echo "no Godot project yet"; fi
