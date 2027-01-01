#!/usr/bin/env bash
# The new healer's rules, headless, one process. Name parts to run only those; `ground --map=hill` is the hill.
# `tests/abilities/mender.sh bots <seed> <city|hill> [seconds]` lets ten bots play with one of them on each crew.
export XDG_DATA_HOME="${TEST_HOME:-/tmp/desiri-tests}" # a test never touches the settings and card sets of whoever plays here
cd "$(dirname "$0")/../.." || exit 2
scene=mender_test
limit=200
[ "$1" = bots ] && { scene=mender_bots_test; limit=$((${4:-60} + 60)); shift; set -- "--seed=${1:-1}" "--map=${2:-city}" "--budget=${3:-60}" "${@:4}"; }
out=$(mktemp); trap 'rm -f "$out"' EXIT
nice -n 19 timeout "$limit" godot --headless --fixed-fps 60 --path . "res://tests/abilities/$scene.tscn" -- "$@" > "$out" 2>&1
code=$?
grep -E '^ +(ok|FAIL)|^ {3}[^ ]|^==|^RESULT|passed|^ROW|SCRIPT ERROR|Parse Error|^ +at: .*\.gd' "$out"
grep -qE "SCRIPT ERROR|Parse Error" "$out" && code=1
exit "$code"
