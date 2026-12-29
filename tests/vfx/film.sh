#!/usr/bin/env bash
# Clips out of the pictures a `film` run of tests/vfx/*_shots.tscn has kept, one picture each second tick:
#   tests/vfx/film.sh <name> [speed, 0.5 is half]  -> screens/vfx/film_<name>....mp4
cd "$(dirname "$0")/../../screens/vfx" || exit 1
ff=$(command -v ffmpeg || ls /nix/store/*ffmpeg*-bin/bin/ffmpeg 2>/dev/null | head -1)
rate=$(awk "BEGIN{print 30*${2:-0.5}}")
for n in $(ls | grep -v '^\(strip\|film\)_' | grep -E "^$1.*_[0-9]{3}\.png$" | sed -E 's/_[0-9]{3}\.png$//' | sort -u); do
	cat "$n"_[0-9][0-9][0-9].png | nice -n 19 "$ff" -y -loglevel error -f image2pipe -c:v png -framerate "$rate" -i - -vf scale=1280:-2 -r 30 -c:v libx264 -preset veryfast -crf 20 -pix_fmt yuv420p -threads 2 "film_$n.mp4"
done
