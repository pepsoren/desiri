#!/usr/bin/env bash
# Ten bots play overtime out, headless, one process a map, about a minute each. Name maps to run only those.
export XDG_DATA_HOME="${TEST_HOME:-/tmp/desiri-tests}" # a test never touches the settings and card sets of whoever plays here
cd "$(dirname "$0")/../.." || exit 2
out=$(mktemp); trap 'rm -f "$out"' EXIT
code=0
for map in ${@:-ring valla hill}; do
	nice -n 19 timeout 600 godot --headless --fixed-fps 60 --path . res://tests/cart/overtime_test.tscn -- --map="$map" > "$out" 2>&1
	c=$?
	grep -E '^ +(ok|FAIL|case)|passed|SCRIPT ERROR|Parse Error|^ +at: .*\.gd' "$out"
	grep -qE "SCRIPT ERROR|Parse Error" "$out" && c=1
	[ "$c" = 0 ] || code=1
done
exit "$code"
