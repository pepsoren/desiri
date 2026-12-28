#!/usr/bin/env bash
# ./ride.sh "clip:time:turn ..." : the healer and his creature, posed, one strip in out/ride.png
cd "$(dirname "$0")"; rm -f out/pose-mender-*.png; for i in $(seq 9); do PX=${PX:-640} PY=${PY:-840} bash tools/window.sh 40 "$PWD/out/view-ride.log" --script res://poses.gd -- mender_rigged.glb $1; x=$?; { [ $x -eq 3 ] || [ $x -eq 6 ]; } || break; sleep 1; done; grep -m4 -E "ERROR" out/view-ride.log; magick out/pose-mender-?.png +append out/ride.png
