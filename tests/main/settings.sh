#!/usr/bin/env bash
# The settings: saving, loading, bad files, keys, crosshair codes and every option's effect. Headless.
export XDG_DATA_HOME="${TEST_HOME:-/tmp/desiri-tests}" # a test never touches the settings and card sets of whoever plays here
cd "$(dirname "$0")/../.." || exit 2
out=$(mktemp); trap 'rm -f "$out"' EXIT
nice -n 19 timeout 110 godot --headless --path . res://tests/main/settings_test.tscn > "$out" 2>&1
code=$?
grep -E '^ +(ok|FAIL)|^settings:|SCRIPT ERROR|Parse Error|^ +at: .*\.gd' "$out"
grep -qE "SCRIPT ERROR|Parse Error" "$out" && code=1
exit "$code"
