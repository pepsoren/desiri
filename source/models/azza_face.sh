#!/usr/bin/env bash
cd "$(dirname "$0")"; S=/tmp/desiri
TALL=1.96 VIEW=face SKIP=1 timeout 110 ./azza.sh "$@" >/dev/null 2>&1; l=(); m=(); for k in "$@"; do l+=(out/azza_$k-face.png); m+=(out/azza_$k-face34.png); done
magick "${l[@]}" +append $S/f1.png; magick "${m[@]}" +append $S/f2.png; magick $S/f1.png $S/f2.png -append -resize 1800x $S/f.png
