#!/usr/bin/env bash
# The card presets: rules, repair, saving, carrying over, and the heroes page. Headless.
export XDG_DATA_HOME="${TEST_HOME:-/tmp/desiri-tests}" # a test never touches the settings and card sets of whoever plays here
cd "$(dirname "$0")/../.." || exit 2
out=$(mktemp); trap 'rm -f "$out"' EXIT
nice -n 19 timeout 110 godot --headless --path . res://tests/main/presets_test.tscn > "$out" 2>&1
code=$?
grep -E '^ +(ok|FAIL)|^presets:|SCRIPT ERROR|Parse Error|^ +at: .*\.gd' "$out"
grep -qE "SCRIPT ERROR|Parse Error" "$out" && code=1
exit "$code"
