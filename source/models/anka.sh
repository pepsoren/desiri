#!/usr/bin/env bash
# ./anka.sh "part part" ... : build these parts, then the turnaround and the face next to the designer's sheet
cd "$(dirname "$0")"; S=/tmp/desiri
VIEW="${V:-turn,face}" ./new.sh anka 1.98 "$@" 2>&1 | cut -c1-200
case ${V:-turn} in *turn*) magick out/anka-t[123].png -gravity center -crop 700x1060+0+0 +repage +append $S/at.png; magick out/anka-face.png out/anka-face34.png out/anka-side.png out/anka-face34b.png +append -resize 2200x $S/af.png;; esac
case ${V:-} in *round*) magick out/anka-[abcd].png +append -resize 2200x $S/ar.png;; esac
