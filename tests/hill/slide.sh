#!/usr/bin/env bash
# A body pushed along every wall and over all open ground of the hill: it never stops or hops (PLACEMENT.md, G).
# slide.sh [parts] [--loose] : in so many pieces, one after the other. --loose: see slide_test.gd
export XDG_DATA_HOME="${TEST_HOME:-/tmp/desiri-tests}" # a test never touches the settings and card sets of whoever plays here
cd "$(dirname "$0")/../.." || exit 2
of=${1:-3}; code=0; out=$(mktemp); trap 'rm -f "$out"' EXIT
for i in $(seq 0 $((of - 1))); do
	nice -n 19 timeout 170 godot --headless --fixed-fps 60 --path . res://tests/hill/slide_test.tscn -- --part="$i/$of" ${2:-} > "$out" 2>&1 || code=1
	grep -E '^ +(ok|FAIL|find)|^==|passed|SCRIPT ERROR|Parse Error|^ +at: .*\.gd' "$out"
	grep -qE "SCRIPT ERROR|Parse Error" "$out" && code=1
done
exit "$code"
