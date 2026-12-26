#!/usr/bin/env bash
# ./heads.sh <hero>... : build the heads (at once), then the close-ups
cd "$(dirname "$0")"; B=/nix/store/537ypgh95iqbybx14nbqy7c0g76kjia3-blender-5.1.1/bin/blender; b(){ OMP_NUM_THREADS=1 nice -n 19 timeout 100 $B -b -t 1 --factory-startup -P build/$1.py -- head > out/build-$1-head.log 2>&1; grep -hE "Error|line " out/build-$1-head.log; }
for k in "$@"; do b $k & done; wait; rm -f out/chins.png; ./chins.sh "$@"
