#!/usr/bin/env bash
# The loading screen: up, away, failing, and the first clock waiting for it. Headless.
cd "$(dirname "$0")/../.." || exit 2
out=$(mktemp); trap 'rm -f "$out"' EXIT
nice -n 19 timeout 110 godot --headless --path . res://tests/main/loading_test.tscn > "$out" 2>&1
code=$?
grep -E '^ +(ok|FAIL)|^loading:|SCRIPT ERROR|Parse Error|^ +at: .*\.gd' "$out"
grep -qE "SCRIPT ERROR|Parse Error" "$out" && code=1
exit "$code"
