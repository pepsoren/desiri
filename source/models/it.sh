#!/usr/bin/env bash
# ./it.sh <key> <metres> <middle>: build a prop's parts (named in PARTS) at once, then photograph it
cd "$(dirname "$0")"; B=/nix/store/537ypgh95iqbybx14nbqy7c0g76kjia3-blender-5.1.1/bin/blender; k=$1
for p in $PARTS; do OMP_NUM_THREADS=1 nice -n 19 timeout 90 $B -b -t 1 --factory-startup -P build/$k.py -- ${p//,/ } 2>&1 | grep -hE "^PART|Error|line " & done; wait
for i in $(seq 12); do bash tools/window.sh 25 "$PWD/out/view.log" --script res://item.gd -- "$@"; r=$?; { [ $r -eq 3 ] || [ $r -eq 6 ]; } || break; sleep 2; done; grep -m4 -E "ERROR" out/view.log; true
