#!/usr/bin/env bash
# Heroes' things on the slopes, bridges and edges of the hill, headless. Name parts to run only those.
cd "$(dirname "$0")/../.." || exit 2
out=$(mktemp); trap 'rm -f "$out"' EXIT
nice -n 19 timeout 110 godot --headless --fixed-fps 60 --path . res://tests/hill/kits_test.tscn -- "$@" > "$out" 2>&1
code=$?
grep -E '^ +(ok|FAIL)|^==|passed|SCRIPT ERROR|Parse Error|^ +at: .*\.gd' "$out"
grep -qE "SCRIPT ERROR|Parse Error" "$out" && code=1
exit "$code"
