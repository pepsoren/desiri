#!/usr/bin/env bash
# ./aim.sh <hero>... : heads while the head is turned (aiming, running): the check that only the neck bends
cd "$(dirname "$0")"; r=()
for k in "$@"; do case $k in ines) y=1.70;; morra) y=1.50;; sunday) y=1.86;; koshen) y=1.25;; esac; f=8; [ $k = koshen ] && f=12
for i in $(seq 9); do bash tools/window.sh 40 "$PWD/out/view.log" --script res://poses.gd -- ${k}_rigged.glb ready:0:180:$y:$f ready:0:140:$y:$f ready:0:215:$y:$f ready:0:250:$y:$f run:0.2:170:$y:$f >/dev/null; x=$?; { [ $x -eq 3 ] || [ $x -eq 6 ]; } || break; sleep 2; done; magick out/pose-$k-[1-5].png -gravity center -crop 620x560+0+0 +repage +append out/aim-$k.png; r+=(out/aim-$k.png); done; magick "${r[@]}" -append -resize 1900x out/aim.png
