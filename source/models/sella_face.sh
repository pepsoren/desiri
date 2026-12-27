#!/usr/bin/env bash
# build the named parts, then only the face beside the designer's picture
cd "$(dirname "$0")"; S=/tmp/desiri
[ $# -gt 0 ] && PIC=0 ./new.sh sella 1.45 "$@" 2>&1 | cut -c1-300
for i in 1 2 3; do timeout 40 bash tools/window.sh 40 "$PWD/out/v.log" --script res://view.gd -- sella 1.2 face >/dev/null 2>&1; r=$?; [ $r = 3 -o $r = 6 ] || break; sleep 2; done
magick $S/r1.png -gravity center -background '#13292c' -extent 900x800 $S/r3.png; magick $S/r3.png out/sella-face.png out/sella-face34.png +append $S/cmpf.png
