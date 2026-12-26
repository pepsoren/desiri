#!/usr/bin/env bash
# ./moda.sh a b c : build and photograph the rough ideas; out/moda_X-round.png. SKIP=1 only photographs
cd "$(dirname "$0")"; B=/nix/store/537ypgh95iqbybx14nbqy7c0g76kjia3-blender-5.1.1/bin/blender
[ -z "$SKIP" ] && { for k in "$@"; do OMP_NUM_THREADS=1 nice -n 19 timeout 170 $B -b -t 1 --factory-startup -P build/$([ $k = r ] && echo reva || echo moda)_rough.py -- $k > out/build-moda-$k.log 2>&1 & done; wait; for k in "$@"; do grep -hE "^done|Error|line " out/build-moda-$k.log; done; }
for k in "$@"; do N=moda_$k; H=2.3; [ $k = r ] && N=reva_a H=1.9; for i in $(seq 10); do bash tools/window.sh 40 "$PWD/out/view.log" --script res://view.gd -- $N $H ${VIEW:-round}; r=$?; { [ $r -eq 3 ] || [ $r -eq 6 ]; } || break; sleep 3; done; grep -E "ERROR|error" out/view.log | head -3
 magick out/$N-{a,b,c,d}.png +append -resize 1900x out/$N-round.png; done
