#!/usr/bin/env bash
# Moda's rules, headless, one process. Name parts to run only those; --map=hill for the cart on a slope.
export XDG_DATA_HOME="${TEST_HOME:-/tmp/desiri-tests}" # a test never touches the settings and card sets of whoever plays here
cd "$(dirname "$0")/../.." || exit 2
out=$(mktemp); trap 'rm -f "$out"' EXIT
nice -n 19 timeout 110 godot --headless --fixed-fps 60 --path . res://tests/abilities/moda_test.tscn -- "$@" > "$out" 2>&1
code=$?
grep -E '^ +(ok|FAIL)|^==|passed|SCRIPT ERROR|Parse Error|^ +at: .*\.gd' "$out"
grep -qE "SCRIPT ERROR|Parse Error" "$out" && code=1
exit "$code"
