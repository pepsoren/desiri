#!/usr/bin/env bash
# Sella's rules, headless, one process. Name parts to run only those; `slopes --map=hill` is the hill.
# `tests/abilities/sella.sh map <city|hill> <from x> <to x>` bounces over a slice of the whole map.
# `tests/abilities/sella.sh bots <seed> <city|hill> [seconds]` lets ten bots play with one of them on each crew.
cd "$(dirname "$0")/../.." || exit 2
scene=sella_test
limit=200
[ "$1" = map ] && { scene=sella_map_test; limit=280; shift; }
[ "$1" = bots ] && { scene=sella_bots_test; limit=$((${4:-60} + 60)); shift; set -- "--seed=${1:-1}" "--map=${2:-city}" "--budget=${3:-60}"; }
out=$(mktemp); trap 'rm -f "$out"' EXIT
nice -n 19 timeout "$limit" godot --headless --fixed-fps 60 --path . "res://tests/abilities/$scene.tscn" -- "$@" > "$out" 2>&1
code=$?
grep -E '^ +(ok|FAIL)|^==|^RESULT|passed|SCRIPT ERROR|Parse Error|^ +at: .*\.gd' "$out"
grep -qE "SCRIPT ERROR|Parse Error" "$out" && code=1
exit "$code"
