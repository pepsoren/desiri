#!/usr/bin/env bash
# Every ability of every hero, by you, an enemy and a mate: which sound, from whom, how far, when. Headless,
# dummy sound card, about nine minutes for everyone. Name heroes to run only those, and
# you, enemy or mate for one side of it: `sounds.sh sella enemy`.
export XDG_DATA_HOME="${TEST_HOME:-/tmp/desiri-tests}" # a test never touches the settings and card sets of whoever plays here
cd "$(dirname "$0")/../.." || exit 2
grep -rn "AudioServer\.add_bus()" --include=*.gd . | grep -v "ui/buses.gd" && { echo "FAIL: use ui/buses.gd, add_bus() can crash the game"; exit 1; }
grep -rn "AudioServer\.set_bus_send(" --include=*.gd . | grep -vE "ui/buses.gd|tests/sound/sends.gd" && { echo "FAIL: use Buses.send(), set_bus_send() can crash the game"; exit 1; }
out=$(mktemp); trap 'rm -f "$out"' EXIT
nice -n 19 timeout 900 godot --headless --audio-driver Dummy --path . res://tests/sound/sound_test.tscn -- "$@" > "$out" 2>&1
code=$?
grep -vE "^(Godot|OpenGL|$)|netfox|\[INF\]" "$out"
grep -qE "SCRIPT ERROR|Parse Error" "$out" && code=1
exit "$code"
