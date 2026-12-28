#!/usr/bin/env bash
# Whether what a hero carries goes through their body, headless. tests/motion/touch.sh [hero] [move,move ...]
# Groups of moves side by side. Needs python with numpy ($PY).
cd "$(dirname "$0")/../.." || exit 2
hero=${1:-anka}; shift
PY=${PY:-python3}
[ $# = 0 ] && set -- idle,run,up,down blow,blows magnet,charge won,lost
dir=$(mktemp -d); trap 'rm -rf "$dir"' EXIT
n=0
for moves in "$@"; do
	( ../../../tools/gate.sh timeout 90 godot --headless --path . --script res://tests/motion/touch.gd -- "$hero" "$dir/$n.json" "$moves" 2>&1 | grep -A2 -E "SCRIPT ERROR|Parse Error"
	OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 nice -n 19 "$PY" tests/motion/touch.py "$dir/$n.json"; echo $? > "$dir/$n.code" ) > "$dir/$n.txt" 2>&1 &
	n=$((n + 1))
done
wait
code=0
for i in $(seq 0 $((n - 1))); do
	grep -v "ALL passed" "$dir/$i.txt"
	[ "$(cat "$dir/$i.code")" = 0 ] || code=1
done
[ $code = 0 ] && echo "ALL passed" || echo "SOME fail"
exit $code
