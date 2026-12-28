#!/usr/bin/env bash
# Runs the project's pinned Godot (`.godot-version`), installed by worktree-setup.sh, with the given arguments.
# Usage: .claude/brigade/godot.sh <godot arguments>
set -euo pipefail
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
VERSION="$(tr -d '[:space:]' < "$REPO/.godot-version")"
PINNED="${GODOT_CACHE_DIR:-$HOME/.cache/lectore-godot}/$VERSION/bin/godot"
if [ -x "$PINNED" ]; then exec "$PINNED" "$@"; fi
if command -v godot >/dev/null 2>&1; then exec godot "$@"; fi
echo "godot.sh: Godot $VERSION is not installed: run .claude/brigade/worktree-setup.sh first" >&2
exit 1
