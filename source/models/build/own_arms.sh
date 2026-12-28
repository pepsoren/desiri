#!/usr/bin/env bash
# builds a hero's own arms with joints for every finger straight into a checkout's art/: build/own_arms.sh reva|sella <checkout>
[ -d "$2/art" ] || { echo "which checkout?"; exit 2; }
to=$(realpath "$2/art"); cd "$(dirname "$0")/.."; B=/nix/store/537ypgh95iqbybx14nbqy7c0g76kjia3-blender-5.1.1/bin/blender
OMP_NUM_THREADS=1 nice -n 19 timeout 170 $B -b -t 1 --factory-startup -P build/$1_arms.py -- "$to" > out/build-$1_arms.log 2>&1
grep -hE "^ARMS|^saved|Error|line |faces" out/build-$1_arms.log
