#!/usr/bin/env bash
# ./grip_see.sh third|own ...: each hand on the pistol from four sides, side by side in $S/grip.png
cd "$(dirname "$0")"; L=(); for w in "$@"; do bash tools/window.sh 25 "$PWD/out/view.log" --script res://view.gd -- lejen_grip_$w .3 grip >/dev/null; L+=(out/lejen_grip_$w-g{1,2,3,4}.png); done; magick montage "${L[@]}" -tile 4x -geometry 640x560+2+2 $S/grip.png
