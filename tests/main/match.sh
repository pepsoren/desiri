#!/usr/bin/env bash
# Match end leads cleanly into a new match, twice. Headless, a minute or two.
export XDG_DATA_HOME="${TEST_HOME:-/tmp/desiri-tests}" # a test never touches the settings and card sets of whoever plays here
cd "$(dirname "$0")/../.." || exit 2
out=$(mktemp); trap 'rm -f "$out"' EXIT
nice -n 19 timeout 240 godot --headless --fixed-fps 60 --path . res://tests/main/match_test.tscn > "$out" 2>&1
code=$?
grep -E '^ +(ok|FAIL)|^match |passed|SCRIPT ERROR|Parse Error' "$out"
grep -qE "SCRIPT ERROR|Parse Error" "$out" && code=1
exit "$code"
