#!/usr/bin/env bash
# ./rigs.sh <hero>...: skeletons (3 at once), then a strip of poses for each
cd "$(dirname "$0")"; B=/nix/store/537ypgh95iqbybx14nbqy7c0g76kjia3-blender-5.1.1/bin/blender; export B
r(){ if [ $1 = sunday ]; then f=build/sunday_rig.py; else f=build/rig.py; fi; OMP_NUM_THREADS=1 nice -n 19 timeout 110 $B -b -t 1 --factory-startup -P $f -- $1 > out/rig-$1.log 2>&1; grep -hE "^RIG|weights|Error|line " out/rig-$1.log | sed "s/^/$1: /"; }; export -f r
printf '%s\n' "$@" | xargs -n1 -P3 bash -c 'r $0'
[ -n "$NOPIC" ] && exit; for k in "$@"; do case $k in *_*) continue;; esac
for i in $(seq 9); do bash tools/window.sh 40 "$PWD/out/view.log" --script res://poses.gd -- ${k}_rigged.glb ${POSES:-idle:0:165 run:0.1:120 run:0.45:-40 ready:0:150 ready:0:215}; x=$?; { [ $x -eq 3 ] || [ $x -eq 6 ]; } || break; sleep 3; done; grep -m4 -E "ERROR" out/view.log; magick out/pose-$k-[1-5].png +append -resize 1900x out/poses-$k.png; done
