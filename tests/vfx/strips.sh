#!/usr/bin/env bash
# Puts the pictures of tests/vfx/shots.tscn side by side, three to a row:
#   tests/vfx/strips.sh [name] -> screens/vfx/strip_<name>.png
cd "$(dirname "$0")/../../screens/vfx" || exit 1
for n in $(ls | grep -v '^strip_' | grep -E "^${1:-[a-z]}.*_[0-9]{3}\.png$" | sed -E 's/_[0-9]{3}\.png$//' | sort -u); do
  magick montage "$n"_[0-9][0-9][0-9].png -resize "${W:-660}x" -tile 3x -geometry +4+4 -background '#111' "strip_$n.png" &
  [ $(jobs -r | wc -l) -ge 3 ] && wait -n
done
wait
