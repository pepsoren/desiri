#!/usr/bin/env bash
# build given versions, photograph body and face, lay them side by side
cd "$(dirname "$0")"; S=/tmp/desiri
TALL=1.36 timeout 80 ./sella.sh "$@" 2>&1 | grep -iE "error|line "; TALL=1.10 VIEW=face SKIP=1 timeout 60 ./sella.sh "$@" >/dev/null 2>&1
for k in a b c; do L=$(echo $k | tr a-c A-C); magick out/sella_$k-a.png \( out/sella_$k-face34.png -resize 760x760 \) -append -gravity NorthWest -font DejaVu-Sans-Bold -pointsize 64 -fill '#fff1c9' -annotate +28+20 $L $S/s$k.png; done
magick $S/s[abc].png +append ../../concepts/round-7/sella-pick.png; magick ../../concepts/round-7/sella-pick.png -resize 1600x $S/sel.png
