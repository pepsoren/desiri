#!/usr/bin/env bash
# Sim and map tests, headless. Exits non-zero on failure.
export XDG_DATA_HOME="${TEST_HOME:-/tmp/desiri-tests}" # a test never touches the settings and card sets of whoever plays here
cd "$(dirname "$0")/../.." || exit 2
# Importing rewrites the project cache: leave it alone while anything else runs godot.
pgrep -x godot >/dev/null || nice -n 19 godot --headless --path . --import >/dev/null 2>&1
out=$(mktemp)
nice -n 19 timeout 600 godot --headless --fixed-fps 60 --path . --script res://tests/sim/run_all.gd 2>&1 | tee "$out"
code=${PIPESTATUS[0]}
# A script error stops a test function early without failing a check.
grep -q "SCRIPT ERROR" "$out" && code=1
rm -f "$out"
exit "$code"
