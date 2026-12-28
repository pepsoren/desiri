#!/usr/bin/env bash
# ./new.sh <hero> <height> "part part" "part" ... : build these parts side by side, then photograph; PIC=0 only builds
cd "$(dirname "$0")"; K=$1 H=$2; shift 2; B=/nix/store/537ypgh95iqbybx14nbqy7c0g76kjia3-blender-5.1.1/bin/blender
for p in "$@"; do OMP_NUM_THREADS=1 nice -n 19 timeout 100 $B -b -t 1 --factory-startup -P build/$K.py -- $p 2>&1 | grep -E "Error|line |PART|GRIP" & done; wait; [ "$PIC" = 0 ] && exit
for i in $(seq 900); do bash tools/window.sh 40 "$PWD/out/view-$K.log" --script res://view.gd -- $K $H ${VIEW:-round}; r=$?; { [ $r -eq 3 ] || [ $r -eq 6 ]; } || break; sleep .3; done; [ $r -eq 3 ] || [ $r -eq 6 ] && echo "NO WINDOW: old pictures"; grep -m3 ERROR out/view-$K.log
