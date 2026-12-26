#!/usr/bin/env bash
# ./chins.sh <hero>... : head close-ups straight from the parts, five sides plus the sheet, stacked into out/chins.png
cd "$(dirname "$0")"; r=()
for k in "$@"; do for i in $(seq 9); do bash tools/window.sh 40 "$PWD/out/view.log" --script res://heads.gd -- $k >/dev/null; x=$?; { [ $x -eq 3 ] || [ $x -eq 6 ]; } || break; sleep 2; done; grep -m3 ERROR out/view.log
case $k in ines) a=80x90+228+98; b=80x90+622+98;; morra) a=80x90+230+140; b=80x90+570+140;; sunday) a=80x90+229+148; b=80x90+572+148;; esac; S=../../concepts/round-3/sheet-$k.png
magick \( $S -crop $a +repage -resize 480x540! \) \( $S -crop $b +repage -resize 480x540! \) out/head-$k-[1-5].png +append out/chin-$k.png; r+=(out/chin-$k.png); done
magick "${r[@]}" -append -resize 1900x out/chins.png
