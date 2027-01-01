#!/usr/bin/env bash
# Lejen's rules, headless, one process. Name parts to run only those; `ground --map=hill` is the hill.
# `lejen.sh bots <seed> <city|hill> [seconds] [--foe=ines]` lets ten bots play; `lejen.sh duels lejen [seconds] [--foes=…]` one against one.
export XDG_DATA_HOME="${TEST_HOME:-/tmp/desiri-tests}" # a test never touches the settings and card sets of whoever plays here
cd "$(dirname "$0")/../.." || exit 2
scene=lejen_test
limit=80
[ "$1" = bots ] && { scene=lejen_bots_test; limit=$((${4:-60} + 60)); shift; set -- "--seed=${1:-1}" "--map=${2:-city}" "--budget=${3:-60}" "${@:4}"; }
[ "$1" = duels ] && { scene=duels_test; limit=$((${3:-50} + 60)); shift; set -- "--who=${1:-lejen}" "--budget=${2:-50}" "${@:3}"; }
out=$(mktemp); trap 'rm -f "$out"' EXIT
nice -n 19 timeout "$limit" godot --headless --audio-driver Dummy --fixed-fps 60 --path . "res://tests/abilities/$scene.tscn" -- "$@" > "$out" 2>&1
code=$?
grep -E '^ +(ok|FAIL)|^ {3}[^ ]|^==|^RESULT|passed|^ROW|SCRIPT ERROR|Parse Error|^ +at: .*\.gd' "$out"
grep -qE "SCRIPT ERROR|Parse Error" "$out" && code=1
exit "$code"
