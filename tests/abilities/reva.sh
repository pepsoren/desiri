#!/usr/bin/env bash
# Reva's rules, headless, one process. Name parts to run only those.
# `tests/abilities/reva.sh map <city|hill> <from> <to>` runs a slice of the whole-map check of the dash.
# `tests/abilities/reva.sh bots <seed> <city|hill> [seconds]` lets ten bots play with one of them on each crew.
export XDG_DATA_HOME="${TEST_HOME:-/tmp/desiri-tests}" # a test never touches the settings and card sets of whoever plays here
cd "$(dirname "$0")/../.." || exit 2
scene=reva_test
limit=110
[ "$1" = map ] && { scene=reva_map_test; shift; }
[ "$1" = bots ] && { scene=reva_bots_test; limit=$((${4:-60} + 60)); shift; set -- "--seed=${1:-1}" "--map=${2:-city}" "--budget=${3:-60}"; }
out=$(mktemp); trap 'rm -f "$out"' EXIT
nice -n 19 timeout "$limit" godot --headless --fixed-fps 60 --path . "res://tests/abilities/$scene.tscn" -- "$@" > "$out" 2>&1
code=$?
grep -E '^ +(ok|FAIL)|^==|^RESULT|passed|SCRIPT ERROR|Parse Error|^ +at: .*\.gd' "$out"
grep -qE "SCRIPT ERROR|Parse Error" "$out" && code=1
exit "$code"
