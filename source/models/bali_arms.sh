#!/usr/bin/env bash
# ./arms.sh : Bali's first-person arms -> out/bali_arms.glb, and how they hold the shaft
cd "$(dirname "$0")"; B=/nix/store/537ypgh95iqbybx14nbqy7c0g76kjia3-blender-5.1.1/bin/blender
OMP_NUM_THREADS=1 nice -n 19 timeout 100 $B -b -t 1 --factory-startup -P build/bali_arms.py > out/bali-arms.log 2>&1; grep -E "Error|line |ARMS|grid|faces" out/bali-arms.log | grep -v "Sleeve\|Bracer" | tail -20
nice -n 19 ~/projects/tamuni-type/.venv/bin/python build/bali_arms_check.py | sed 's/np.float64//g'
