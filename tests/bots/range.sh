#!/usr/bin/env bash
# How much the bots hit, headless: see range.gd.
cd "$(dirname "$0")/../.." || exit 2
out=$(mktemp); trap 'rm -f "$out"' EXIT
nice -n 19 timeout 170 godot --headless --fixed-fps 60 --path . res://tests/bots/range.tscn -- "$@" > "$out" 2>&1
code=$?
grep -E '^ +(ok|FAIL)|^==|passed|SCRIPT ERROR|Parse Error|^ +at: .*\.gd' "$out"
grep -qE "SCRIPT ERROR|Parse Error" "$out" && code=1
exit "$code"
