#!/usr/bin/env bash
# ./lejen_see.sh: poses and close views of the rigged gunman into $S
cd "$(dirname "$0")"; S=${S:-out}; bash tools/window.sh 40 "$PWD/out/view.log" --script res://poses.gd -- lejen_rigged.glb ${P1:-idle:0:165 fold:0:160 tip:0:155 ready:0:140 run:0.1:120}
magick out/pose-lejen-[1-5].png +append $S/p1.png; grep -m3 ERROR out/view.log
