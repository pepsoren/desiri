#!/usr/bin/env bash
# S=<folder> BG=<picture> ./lejen_pose.sh: poses his own arms again and photographs the three views
cd "$(dirname "$0")"; B=/nix/store/537ypgh95iqbybx14nbqy7c0g76kjia3-blender-5.1.1/bin/blender; OMP_NUM_THREADS=1 nice -n 19 timeout 110 $B -b -t 1 --factory-startup -P build/lejen_grip.py -- pose 2>&1 | grep -E "Error|line "; ./lejen_eyes.sh; magick $S/fp-one.png $S/fp-load.png $S/fp-all.png -crop 1920x700+0+380 +repage -append -resize 1300x $S/e2.png
