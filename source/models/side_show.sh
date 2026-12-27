cd "$(dirname "$0")"; S=/tmp/desiri; ./sella_face.sh "$@"
c="-crop 400x400+200+330 +repage -resize 700x"; magick \( out/sella-face.png $c \) \( out/sella-face34.png $c \) \( out/sella-side.png $c \) +append $S/sd.png
