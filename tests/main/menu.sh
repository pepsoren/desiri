#!/usr/bin/env bash
# The screens outside a match: pill, pages, code field, sidebar, back steps, pad focus, quiet lobby. Headless.
cd "$(dirname "$0")/../.." || exit 2
out=$(mktemp); trap 'rm -f "$out"' EXIT
nice -n 19 timeout 170 godot --headless --path . res://tests/main/menu_test.tscn > "$out" 2>&1
code=$?
grep -E '^ +(ok|FAIL)|^menu:|SCRIPT ERROR|Parse Error|^ +at: .*\.gd' "$out"
grep -qE "SCRIPT ERROR|Parse Error" "$out" && code=1
exit "$code"
