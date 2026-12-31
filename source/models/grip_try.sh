#!/usr/bin/env bash
# S=<folder> ./grip_try.sh again|new: both hands closed again, then photographed -> $S/grip.png
cd "$(dirname "$0")"; B=/nix/store/537ypgh95iqbybx14nbqy7c0g76kjia3-blender-5.1.1/bin/blender; for w in third own; do (OMP_NUM_THREADS=1 nice -n 19 timeout 110 $B -b -t 1 --factory-startup -P build/lejen_grip.py -- solve $w $1 > out/grip-$w.log 2>&1; grep -hE "^GRIP [a-rtu]|^GRIP sk|Error|line " out/grip-$w.log) & done; wait; ./grip_see.sh third own 2>/dev/null; true
