#!/usr/bin/env bash
# Exporte le prototype pour Windows et macOS dans build/ (ignoré par git).
# Usage : bash tools/export.sh [windows|mac|all]   (défaut : all)
# Prérequis : Godot (version de .godot-version) et ses modèles d'export installés
# (Éditeur > Gérer les modèles d'export). GODOT=<chemin> pour choisir le binaire.
set -euo pipefail
cd "$(dirname "$0")/.."
target="${1:-all}"
godot_bin="${GODOT:-godot}"
export_one() {
  mkdir -p "$(dirname "$2")"
  "$godot_bin" --headless --export-release "$1" "$2"
  test -s "$2" || { echo "export $1 : $2 est absent ou vide" >&2; exit 1; }
}
case "$target" in
  windows) export_one Windows build/windows/Lectore.exe ;;
  mac) export_one macOS build/mac/Lectore.zip ;;
  all)
    export_one Windows build/windows/Lectore.exe
    export_one macOS build/mac/Lectore.zip
    ;;
  *) echo "usage : $0 [windows|mac|all]" >&2; exit 2 ;;
esac
