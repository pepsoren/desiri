#!/usr/bin/env bash
# The practice yard, headless: in by the menu and the command line, every hero's abilities there, the dummies,
# the switches, the climb, no way out, and a normal match afterwards; then the tutorial (all of it by input,
# doing nothing, and leaving halfway). Name parts to run only those, "tutorial" for the tutorial; with no names
# everything runs, side by side.
export XDG_DATA_HOME="${TEST_HOME:-/tmp/desiri-tests}" # a test never touches the settings and card sets of whoever plays here
cd "$(dirname "$0")/../.." || exit 2
dir=$(mktemp -d); trap 'rm -rf "$dir"' EXIT

run() { # run <name> [parts...]
	local log="$dir/$1" scene=practice_test; shift
	if [ "$1" = tutorial ]; then scene=tutorial_test; shift; fi
	nice -n 19 timeout 110 godot --headless --audio-driver Dummy --fixed-fps 60 --path . res://tests/practice/$scene.tscn -- --scripted "$@" > "$log" 2>&1
	local code=$?
	grep -E '^ +(ok|FAIL)|^==|passed|SCRIPT ERROR|Parse Error|^ +at: .*\.gd' "$log" > "$log.short"
	grep -qE "SCRIPT ERROR|Parse Error" "$log" && code=1
	return "$code"
}

if [ $# -gt 0 ]; then
	run some "$@"; code=$?
	cat "$dir/some.short"
	exit "$code"
fi
run rest enter kits dummies friends switches heart climb leave & rest=$!
run walls out & walls=$!
run lesson tutorial & lesson=$!
wait "$rest"; code=$?
wait "$walls" || code=1
wait "$lesson" || code=1
cat "$dir/rest.short" "$dir/walls.short" "$dir/lesson.short"
exit "$code"
