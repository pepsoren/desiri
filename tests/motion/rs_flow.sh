#!/usr/bin/env bash
# Whether a hero's own hands flow through every move and chain, headless. tests/motion/rs_flow.sh <reva|sella> [chain;chain] [table]
# Three parts side by side, each with its own turn at the gate.
export XDG_DATA_HOME="${TEST_HOME:-/tmp/desiri-tests}" # a test never touches the settings and card sets of whoever plays here
cd "$(dirname "$0")/../.." || exit 2
dir=$(mktemp -d); trap 'rm -rf "$dir"' EXIT
for i in 0 1 2; do
	../../../tools/gate.sh timeout 100 godot --headless --path . --script res://tests/motion/rs_flow.gd -- "$@" part=$i/3 > "$dir/$i" 2>&1; echo $? > "$dir/$i.code" &
	job[$i]=$!
done
wait "${job[@]}"
code=0
for i in 0 1 2; do
	grep -E '^ +(ok|FAIL|jumps)|^RESULT|^WORST|SCRIPT ERROR|Parse Error|^ +at: .*\.gd' "$dir/$i"
	grep -qE "SCRIPT ERROR|Parse Error" "$dir/$i" && code=1
	[ "$(cat "$dir/$i.code")" = 0 ] || code=1
done
[ $code = 0 ] && echo "ALL passed" || echo "SOME fail"
exit $code
