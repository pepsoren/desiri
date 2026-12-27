#!/usr/bin/env bash
# ./poses2.sh <file without .glb> pose... : up to five poses in one strip, out/strip-<name>.png
cd "$(dirname "$0")"; k=$1; shift; rm -f out/pose-${k%_rigged}-*.png
for i in $(seq 6); do bash tools/window.sh 40 "$PWD/out/view.log" --script res://poses.gd -- $k.glb "$@" >/dev/null; x=$?; { [ $x -eq 3 ] || [ $x -eq 6 ]; } || break; sleep 2; done; grep -m4 -E "ERROR" out/view.log
ls out/pose-*${k%_rigged}* 2>/dev/null | head -5
