#!/usr/bin/env bash
# ./lejen_eyes.sh: what he sees himself, over a picture of the map given as $BG; S=<folder> for the result e1.png
cd "$(dirname "$0")"; bash tools/window.sh 40 "$PWD/out/eyes.log" --script res://eyes.gd -- static lejen_fp_one lejen_fp_load lejen_fp_all; grep -m4 -E "ERROR|rror:" out/eyes.log
for k in one load all; do if [ -n "$BG" ]; then magick "$BG" -resize 1920x1080! out/eyes-fp_$k.png -composite -fill none -stroke '#f2efe6' -strokewidth 3 -draw "line 948,540 954,540 line 966,540 972,540 line 960,528 960,534 line 960,546 960,552" $S/fp-$k.png; else cp out/eyes-fp_$k.png $S/fp-$k.png; fi; done; magick $S/fp-one.png $S/fp-load.png $S/fp-all.png -resize 960x +append $S/e1.png
