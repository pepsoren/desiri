#!/usr/bin/env bash
# Real key and mouse events through menu, vote, Esc, moving, shooting and leaving, then every hero's keys. Headless.
cd "$(dirname "$0")/../.." || exit 2
out=$(mktemp); trap 'rm -f "$out"' EXIT
code=0
for test in input_test keys_test; do
  nice -n 19 timeout 110 godot --headless --path . "res://tests/main/$test.tscn" > "$out" 2>&1 || code=1
  grep -E '^ +(ok|FAIL)|^keys:|SCRIPT ERROR|Parse Error' "$out"
  grep -qE "SCRIPT ERROR|Parse Error" "$out" && code=1
done
exit "$code"
