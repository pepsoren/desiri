S=/tmp/desiri; cd "$(dirname "$0")"; ./sella_face.sh "$@"
magick out/sella-face.png -crop 290x229+255+405 +repage -resize 1000x $S/z2.png; magick $S/z1.png -resize 1000x $S/z3.png; magick $S/z3.png $S/z2.png \( out/sella-face34.png -resize 789x789 \) +append -resize 2400x $S/z.png
