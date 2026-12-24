#!/usr/bin/env bash
# Makes a worktree runnable. On stdout, only `export` lines: the caller evaluates them.
# Usage: worktree-setup.sh <n> <worktree>
#
# Installs the Godot version of `.godot-version` (the single source, shared with CI) into a cache
# outside the worktree, once per machine, and puts it on PATH.
#   GODOT_CACHE_DIR      where Godot is kept (default: ~/.cache/lectore-godot)
#   GODOT_DOWNLOAD_BASE  release base URL (default: the official godotengine/godot-builds releases)
# Only the official Godot archive is downloaded; nothing downloaded is run except the Godot binary.
set -euo pipefail
N="$1"; WT="$2"
: "$N" "$WT"

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
VERSION="$(tr -d '[:space:]' < "$REPO/.godot-version")"
[ -n "$VERSION" ] || { echo "worktree-setup: .godot-version is empty" >&2; exit 1; }

BASE_URL="${GODOT_DOWNLOAD_BASE:-https://github.com/godotengine/godot-builds/releases/download}"
CACHE="${GODOT_CACHE_DIR:-$HOME/.cache/lectore-godot}"
DIR="$CACHE/$VERSION"
BIN="$DIR/bin"

case "$(uname -s)" in
  Darwin)
    # Since 4.8, godot-builds ships one macOS archive per architecture (no more `universal`).
    case "$(uname -m)" in
      arm64) ARCH="arm64" ;;
      x86_64) ARCH="x86_64" ;;
      *) echo "worktree-setup: no Godot build for macOS $(uname -m)" >&2; exit 1 ;;
    esac
    ARCHIVE="Godot_v${VERSION}_macos.${ARCH}.zip"
    MEMBER="Godot.app/Contents/MacOS/Godot" ;;
  Linux)
    case "$(uname -m)" in
      x86_64) ARCH="x86_64" ;;
      aarch64|arm64) ARCH="arm64" ;;
      *) echo "worktree-setup: no Godot build for Linux $(uname -m)" >&2; exit 1 ;;
    esac
    ARCHIVE="Godot_v${VERSION}_linux.${ARCH}.zip"
    MEMBER="Godot_v${VERSION}_linux.${ARCH}" ;;
  *) echo "worktree-setup: unsupported system $(uname -s)" >&2; exit 1 ;;
esac

if [ ! -x "$BIN/godot" ]; then
  echo "Downloading Godot $VERSION ($ARCHIVE)" >&2
  mkdir -p "$CACHE"
  TMP="$(mktemp -d "$CACHE/.install-XXXXXX")"
  trap 'rm -rf "$TMP"' EXIT
  # The ~100 MB download can break midway (curl exit 18, partial file) or stall on a slow link:
  # resume where it stopped (-C -), give up on a stalled transfer, and retry a few times.
  ok=0
  for attempt in 1 2 3 4 5 6 7 8; do
    curl -fsSL --connect-timeout 30 --speed-limit 10000 --speed-time 60 \
      --retry 3 --retry-delay 2 -C - -o "$TMP/godot.zip" "$BASE_URL/$VERSION/$ARCHIVE" >&2 || true
    if [ -s "$TMP/godot.zip" ] && unzip -tq "$TMP/godot.zip" >/dev/null 2>&1; then ok=1; break; fi
    echo "worktree-setup: download incomplete (attempt $attempt), resuming" >&2
    sleep 2
  done
  [ "$ok" = 1 ] || { echo "worktree-setup: could not download $ARCHIVE" >&2; exit 1; }
  unzip -q "$TMP/godot.zip" -d "$TMP/files" >&2
  [ -f "$TMP/files/$MEMBER" ] || { echo "worktree-setup: $MEMBER not found in $ARCHIVE" >&2; exit 1; }
  chmod +x "$TMP/files/$MEMBER"
  mkdir -p "$TMP/files/bin"
  ln -s "../$MEMBER" "$TMP/files/bin/godot"
  # Another worktree may have finished the same install meanwhile: keep the first one.
  if [ ! -x "$BIN/godot" ]; then
    rm -rf "$DIR"
    mv "$TMP/files" "$DIR"
  fi
fi

# Import the project once, as CI does: without it, `class_name` scripts are unknown and the
# headless run reports parse errors while still exiting 0.
if [ -f "$WT/project.godot" ]; then
  "$BIN/godot" --headless --path "$WT" --import >&2 || true
fi

echo "export PATH=\"$BIN:\$PATH\""
