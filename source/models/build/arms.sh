#!/usr/bin/env bash
# builds Korda's own arms and puts them where the game wants them: build/arms.sh [checkout]
cd "$(dirname "$0")/.."; B=/nix/store/537ypgh95iqbybx14nbqy7c0g76kjia3-blender-5.1.1/bin/blender
OMP_NUM_THREADS=1 nice -n 19 timeout 170 $B -b -t 1 --factory-startup -P build/korda_arms.py > out/build-korda_arms.log 2>&1
grep -hE "^ARMS|^saved|Error|line |faces" out/build-korda_arms.log
[ -n "$1" ] && cp ../join/out/korda_arms.glb "$1/art/korda_arms.glb"
