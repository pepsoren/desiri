#!/usr/bin/env bash
# What a ping marks, who gets it, how often and how long. Headless, about 20 s.
cd "$(dirname "$0")/../.." || exit 2
out=$(mktemp); trap 'rm -f "$out"' EXIT
nice -n 19 timeout 240 godot --headless --fixed-fps 60 --path . res://tests/main/pings_test.tscn > "$out" 2>&1
code=$?
grep -E '^ +(ok|FAIL)|^places|^enemies|^cart|^limits|^garbage|^ends|passed|SCRIPT ERROR|Parse Error' "$out"
grep -qE "SCRIPT ERROR|Parse Error" "$out" && code=1
exit "$code"
