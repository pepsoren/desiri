#!/usr/bin/env bash
# A track for the game, out of its stems: tools/music/export.sh <folder with blocks.json and the WAVs> <track> [noimport]
# The first one: tools/music/export.sh ../../music/blocks desiri
[ -n "$2" ] || { sed -n 2,3p "$0"; exit 2; }
blocks=$(realpath "$1") || exit 2
cd "$(dirname "$0")/../.." || exit 2
python=python3 # needs numpy and soundfile
for d in "$blocks/.." "$blocks/../../music" "$blocks/../../../music"; do [ -x "$d/.venv/bin/python" ] && python="$d/.venv/bin/python"; done
nice -n 19 "$python" tools/music/export.py "$blocks" "$PWD" "$2" || exit 1
[ "$3" = noimport ] || nice -n 19 taskset -c 0-3 timeout 200 godot --headless --path . --import > /dev/null 2>&1
