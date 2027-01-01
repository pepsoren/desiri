#!/usr/bin/env bash
# Twenty matches in a row with people joining and leaving at random. Headless, several minutes.
export XDG_DATA_HOME="${TEST_HOME:-/tmp/desiri-tests}" # a test never touches the settings and card sets of whoever plays here
cd "$(dirname "$0")/../.." || exit 2
out=$(mktemp); trap 'rm -f "$out"' EXIT
nice -n 19 timeout 2400 godot --headless --fixed-fps 60 --path . res://tests/main/flow_test.tscn > "$out" 2>&1
code=$?
grep -E '^ +(ok|FAIL|match )|^[0-9]+ rounds|^overtimes|passed|SCRIPT ERROR|Parse Error|^ERROR' "$out" | grep -v "unknown peer ID" | head -80
grep -qE "SCRIPT ERROR|Parse Error" "$out" && code=1
exit "$code"
