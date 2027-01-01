#!/usr/bin/env bash
# ui/champ/<map>.webp for every map: tests/look/champ_places.tscn photographs it, magick blurs and dims it.
# usage: tests/look/champ_places.sh [map...]     (needs a window, see tests/motion/window.sh, and magick)
cd "$(dirname "$0")/../.." || exit 2
mkdir -p ui/champ
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
[ $# -gt 0 ] || set -- hill ring valla city
for map in "$@"; do
  tests/motion/window.sh 60 "$tmp/$map.log" --audio-driver Dummy --resolution 1920x1080 res://tests/look/champ_places.tscn -- --map="$map" --out="$tmp/$map.png"
  [ -s "$tmp/$map.png" ] || { echo "no picture of $map"; cat "$tmp/$map.log"; exit 1; }
  # as the drawing has it: blur 5 px at 1920, saturation .85, brightness .8
  magick "$tmp/$map.png" -resize 960x540! -blur 0x2.5 -modulate 100,85 -evaluate multiply 0.8 -quality 82 "ui/champ/$map.webp"
  ls -l "ui/champ/$map.webp" | awk '{print $5, $9}'
done
