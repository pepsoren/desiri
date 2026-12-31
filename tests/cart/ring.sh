#!/usr/bin/env bash
# The ring round the cart, headless, one process, a few seconds.
cd "$(dirname "$0")/../.." || exit 2
out=$(mktemp); trap 'rm -f "$out"' EXIT
nice -n 19 timeout 110 godot --headless --fixed-fps 60 --path . res://tests/cart/ring_test.tscn > "$out" 2>&1
code=$?
grep -E '^ +(ok|FAIL)|^==|passed|SCRIPT ERROR|Parse Error|^ +at: .*\.gd' "$out"
grep -qE "SCRIPT ERROR|Parse Error" "$out" && code=1
exit "$code"
