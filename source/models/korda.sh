#!/usr/bin/env bash
# ./korda.sh "part part" ... : build these parts, then the turnaround and the face
cd "$(dirname "$0")"; S=/tmp/desiri
VIEW="${V:-turn,face}" ./new.sh korda 1.9 "$@" 2>&1 | cut -c1-200
case ${V:-turn} in *turn*) magick out/korda-t[123].png -gravity center -crop 640x960+0+0 +repage +append $S/kt.png; magick out/korda-face.png out/korda-face34.png out/korda-side.png +append -resize 1900x $S/kf.png;; *round*) magick out/korda-[abcd].png +append -resize 1900x $S/kr.png;; esac
