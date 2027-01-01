#!/usr/bin/env bash
# Whether an end of Korda's own sleeves ever comes into sight, headless. tests/motion/korda_sleeves.sh [first|far]
export XDG_DATA_HOME="${TEST_HOME:-/tmp/desiri-tests}" # a test never touches the settings and card sets of whoever plays here
cd "$(dirname "$0")/../.." || exit 2
out=$(mktemp); trap 'rm -f "$out"' EXIT
nice -n 19 timeout 110 godot --headless --fixed-fps 60 --path . res://tests/motion/korda_sleeves.tscn -- sleeves "$@" > "$out" 2>&1; code=$?
grep -E '^ +(ok|FAIL)|^RESULT|passed|SCRIPT ERROR|Parse Error|^ +at: .*\.gd' "$out"
grep -qE "SCRIPT ERROR|Parse Error" "$out" && code=1
exit "$code"
