#!/usr/bin/env bash
# Every ability of every hero, by you, an enemy and a mate: which sound, from whom, how far, when. Headless,
# dummy sound card, about nine minutes for everyone. Name heroes to run only those, and
# you, enemy or mate for one side of it: `sounds.sh sella enemy`.
cd "$(dirname "$0")/../.." || exit 2
out=$(mktemp); trap 'rm -f "$out"' EXIT
nice -n 19 timeout 900 godot --headless --audio-driver Dummy --path . res://tests/sound/sound_test.tscn -- "$@" > "$out" 2>&1
code=$?
grep -vE "^(Godot|OpenGL|$)|netfox|\[INF\]" "$out"
grep -qE "SCRIPT ERROR|Parse Error" "$out" && code=1
exit "$code"
