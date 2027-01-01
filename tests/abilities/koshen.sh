#!/usr/bin/env bash
# Koshen's rules, headless, one process. Name parts to run only those.
# `tests/abilities/koshen.sh map <from x> <to x>` runs a slice of the whole-map check of the holes.
# `tests/abilities/koshen.sh bots <seed> [matches]` lets ten bots play whole matches with one of him each.
export XDG_DATA_HOME="${TEST_HOME:-/tmp/desiri-tests}" # a test never touches the settings and card sets of whoever plays here
cd "$(dirname "$0")/../.." || exit 2
scene=koshen_test
[ "$1" = map ] && { scene=koshen_map_test; shift; }
[ "$1" = bots ] && { scene=koshen_bots_test; shift; set -- "--seed=${1:-1}" "--matches=${2:-1}"; }
out=$(mktemp); trap 'rm -f "$out"' EXIT
nice -n 19 timeout 110 godot --headless --fixed-fps 60 --path . "res://tests/abilities/$scene.tscn" -- "$@" > "$out" 2>&1
code=$?
grep -E '^ +(ok|FAIL)|^==|^RESULT|passed|SCRIPT ERROR|Parse Error|^ +at: .*\.gd' "$out"
grep -qE "SCRIPT ERROR|Parse Error" "$out" && code=1
exit "$code"
