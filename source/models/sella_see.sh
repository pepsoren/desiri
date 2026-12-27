#!/usr/bin/env bash
# build the named parts, then body and face at the same time
cd "$(dirname "$0")"; S=/tmp/desiri
PIC=0 ./new.sh sella 1.45 "$@" 2>&1 | cut -c1-200; for v in "1.45 round" "1.2 face"; do for i in 1 2 3; do timeout 40 bash tools/window.sh 40 "$PWD/out/v.log" --script res://view.gd -- sella $v >/dev/null 2>&1; r=$?; [ $r = 3 -o $r = 6 ] || break; sleep 2; done; done
magick out/sella-a.png out/sella-d.png +append -resize 1216x800 $S/x1.png; magick out/sella-face.png out/sella-face34.png +append -resize 1216x $S/x2.png; magick $S/x1.png $S/x2.png -append $S/sf.png
