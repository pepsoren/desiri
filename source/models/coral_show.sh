cd "$(dirname "$0")"; S=/tmp/desiri; PIC=0 ./new.sh sella 1.45 "$@"
timeout 40 bash tools/window.sh 40 "$PWD/out/v2.log" --script res://view.gd -- sella 1.45 turn >/dev/null 2>&1
magick out/sella-t1.png out/sella-t2.png out/sella-t3.png +append -resize 1800x $S/t1.png; magick ../../concepts/round-7/sella-sheet.png -crop 1344x680+0+20 +repage -resize 1800x $S/t2.png; magick $S/t2.png $S/t1.png -append $S/t.png
