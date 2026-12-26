#!/usr/bin/env bash
# Puts the finished sounds (audio2/out) into a checkout of the game, takes away those it no longer has, and imports.
#   audio2/into_game.sh <game folder>
set -e; here=$(cd "$(dirname "$0")" && pwd); game=$(realpath "$1"); cd "$game/sounds"
for f in *.ogg; do [ -e "$here/out/$f" ] || rm -f -- "$f" "$f.import"; done
for f in "$here"/out/*.ogg; do cmp -s "$f" "$(basename "$f")" || cp -- "$f" .; done
cd "$game"; nice -n 19 timeout 300 godot --headless --path . --import > /dev/null 2>&1 || true
echo "$(ls sounds/*.ogg | wc -l) sounds, $(du -ch sounds/*.ogg | tail -1 | cut -f1), without an import: $(for f in sounds/*.ogg; do [ -e "$f.import" ] || echo "$f"; done | wc -l)"
