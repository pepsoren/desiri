#!/usr/bin/env bash
# A match with picture and sound: tests/sound/film.sh <out folder> <hero> [seconds]. A silent window on workspace 5.
cd "$(dirname "$0")/../.." || exit 2
out=$(realpath -m "$1"); mkdir -p "$out"; rm -f "$out"/f*.jpg
"tests/motion/window.sh" $((${3:-45} + 45)) "$out/log.txt" --audio-driver Dummy res://tests/sound/match_rec.tscn -- --out="$out" --hero="$2" --seconds="${3:-45}" --film=1
clock=$(awk '/^clock/{print $2}' "$out/log.txt"); [ -n "$clock" ] || { tail -5 "$out/log.txt"; exit 1; }
# every picture stays until the next one; the sound card's clock is a little slow, so the picture goes by that
ls "$out"/f*.jpg | awk -v c="$clock" '{n=$0; sub(/.*\/f/,"",n); sub(/\.jpg/,"",n); if(p){printf "file \x27%s\x27\nduration %.4f\n",p,(n-m)*c/15} p=$0; m=n} END{printf "file \x27%s\x27\n",p}' > "$out/list.txt"
ffmpeg -v error -y -f concat -safe 0 -i "$out/list.txt" -i "$out/match.wav" -vsync vfr -c:v libx264 -preset veryfast -crf 25 -pix_fmt yuv420p -c:a aac -b:a 192k -shortest "$out/match.mp4" && rm -f "$out"/f*.jpg
grep -E "SCRIPT|you were" "$out/log.txt" | head -3; ls -la "$out/match.mp4"
