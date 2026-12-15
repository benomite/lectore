#!/usr/bin/env bash
# The project's gates. The exit code IS the verdict: 0 = green.
# Usage: gates.sh [<worktree>]   (default: the root of the current repository)
set -euo pipefail
WT="${1:-$(git rev-parse --show-toplevel)}"
cd "$WT"
if [ -d addons/gut ]; then godot --headless -s addons/gut/gut_cmdln.gd -gexit; elif [ -f project.godot ]; then godot --headless --quit; else echo "no Godot project yet"; fi
