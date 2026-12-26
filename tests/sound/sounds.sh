#!/usr/bin/env bash
# Every ability of every hero, by you, an enemy and a mate: which sound, from whom, how far, when. Headless,
# dummy sound card, about three minutes. Name heroes to run only those.
cd "$(dirname "$0")/../.." || exit 2
out=$(mktemp); trap 'rm -f "$out"' EXIT
nice -n 19 timeout 400 godot --headless --audio-driver Dummy --path . res://tests/sound/sound_test.tscn -- "$@" > "$out" 2>&1
code=$?
grep -vE "^(Godot|OpenGL|$)|netfox|\[INF\]" "$out"
grep -qE "SCRIPT ERROR|Parse Error" "$out" && code=1
exit "$code"
