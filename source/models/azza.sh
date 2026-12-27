#!/usr/bin/env bash
# ./azza.sh a b c : build and photograph the rough ideas; out/azza_X-round.png. SKIP=1 only photographs
cd "$(dirname "$0")"; B=/nix/store/537ypgh95iqbybx14nbqy7c0g76kjia3-blender-5.1.1/bin/blender
[ -z "$SKIP" ] && { for k in "$@"; do OMP_NUM_THREADS=1 nice -n 19 timeout 170 $B -b -t 1 --factory-startup -P build/azza_rough.py -- $k > out/build-azza-$k.log 2>&1 & done; wait; for k in "$@"; do grep -hE "^done|Error|line " out/build-azza-$k.log; done; }
for k in "$@"; do N=azza_$k; for i in $(seq 12); do bash tools/window.sh 40 "$PWD/out/view.log" --script res://view.gd -- $N ${TALL:-2.3} ${VIEW:-round}; r=$?; { [ $r -eq 3 ] || [ $r -eq 6 ]; } || break; sleep 3; done; grep -E "ERROR|error" out/view.log | head -3
 magick out/$N-{a,b,c,d}.png +append -resize 1900x out/$N-round.png; done
