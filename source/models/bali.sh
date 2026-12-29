#!/usr/bin/env bash
# ./bali.sh "part part" ... : build these parts, photograph them exactly as the designer's pictures are framed, and lay the two together (out/bali-cmp-*.png)
cd "$(dirname "$0")"; R=../../concepts/round-11; VIEW="${V:-bali}" ./new.sh bali 1.80 "$@" 2>&1 | cut -c1-220
[ -n "$V" ] && exit
magick \( $R/bali-face.png -crop 520x700+76+56 +repage \) \( out/bali-jf.png -crop 520x700+76+56 +repage \) \( $R/bali-face.png -crop 520x700+748+56 +repage \) \( out/bali-js.png -crop 520x700+748+56 +repage \) +append out/bali-cmp-face.png
i=0; for x in 20 458 910; do i=$((i+1)); magick \( $R/bali-turnaround.png -crop 420x680+$x+60 +repage -filter Lanczos -resize 300% \) out/bali-j$i.png +append out/bali-cmp-$i.png; done
