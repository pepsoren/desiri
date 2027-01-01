#!/usr/bin/env bash
# Whether what a hero carries goes through their body, headless. tests/motion/touch.sh [hero] [move,move ...]
# Groups of moves side by side. Needs python with numpy ($PY).
export XDG_DATA_HOME="${TEST_HOME:-/tmp/desiri-tests}" # a test never touches the settings and card sets of whoever plays here
cd "$(dirname "$0")/../.." || exit 2
hero=${1:-anka}; shift
PY=${PY:-python3}
play=touch; [ -f tests/motion/${hero}_touch.gd ] && play=${hero}_touch # he has moves of his own
[ $# = 0 ] && [ $hero = bali ] && set -- guard,ease,menu,run,walk,back,left,right,up,down,won,lost thrust,runthrust,leap,leaphit,leapup,jump vault,vaulthit,vaultwall,vaultsteep,vaultfar cord,grip
[ $# = 0 ] && set -- idle,run,up,down blow,blows magnet,charge won,lost
dir=$(mktemp -d); trap 'rm -rf "$dir"' EXIT
n=0
for moves in "$@"; do
	( ../../../tools/gate.sh timeout 90 godot --headless --path . --script res://tests/motion/$play.gd -- "$hero" "$dir/$n.json" "$moves" 2>&1 | grep -A2 -E "SCRIPT ERROR|Parse Error"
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
