#!/usr/bin/env bash
# ./lejen.sh ["part part" ...]: build the gunman (all parts, or these), photograph him, join the pictures into $1 of S
cd "$(dirname "$0")"; S=${S:-out}; [ $# -eq 0 ] && set -- "jacket belt hole" "sleeveR sleeveL handR handL arm3" "legs holster hat" poncho "cowl hair" face
PIC=0 ./new.sh lejen 2.05 "$@"; bash tools/window.sh 45 "$PWD/out/view.log" --script res://view.gd -- lejen 2.05 turn,lookup,round; cd out
magick lejen-t1.png lejen-t2.png lejen-t3.png +append $S/l1.png; magick lejen-a.png lejen-b.png lejen-c.png +append -resize 2100x $S/l2.png; magick lejen-u1.png lejen-u2.png lejen-u3.png +append -resize 2000x $S/l3.png
