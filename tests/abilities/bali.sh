#!/usr/bin/env bash
# Bali's rules, headless, one process. Name parts to run only those; `ground --map=hill` is the hill.
# `tests/abilities/bali.sh bots <seed> <city|hill> [seconds] [--foe=koshen]` lets ten bots play, he on one crew.
# `tests/abilities/bali.sh duels <hero> [seconds] [--foes=…] [--map=hill] [--seed=2]` sets bots on each other, one against one or two.
export XDG_DATA_HOME="${TEST_HOME:-/tmp/desiri-tests}" # a test never touches the settings and card sets of whoever plays here
cd "$(dirname "$0")/../.." || exit 2
scene=bali_test
limit=200
[ "$1" = bots ] && { scene=bali_bots_test; limit=$((${4:-60} + 60)); shift; set -- "--seed=${1:-1}" "--map=${2:-city}" "--budget=${3:-60}" "${@:4}"; }
[ "$1" = duels ] && { scene=duels_test; limit=$((${3:-50} + 60)); shift; set -- "--who=${1:-bali}" "--budget=${2:-50}" "${@:3}"; }
out=$(mktemp); trap 'rm -f "$out"' EXIT
nice -n 19 timeout "$limit" godot --headless --audio-driver Dummy --fixed-fps 60 --path . "res://tests/abilities/$scene.tscn" -- "$@" > "$out" 2>&1
code=$?
grep -E '^ +(ok|FAIL)|^ {3}[^ ]|^==|^RESULT|passed|^ROW|SCRIPT ERROR|Parse Error|^ +at: .*\.gd' "$out"
grep -qE "SCRIPT ERROR|Parse Error" "$out" && code=1
exit "$code"
