#!/usr/bin/env bash
# build a model and photograph it: ./run.sh sunday 2.05 [views]; BUILD=1 only builds, SKIP=1 only photographs
cd "$(dirname "$0")"; B=/nix/store/537ypgh95iqbybx14nbqy7c0g76kjia3-blender-5.1.1/bin/blender
K=$1; one(){ OMP_NUM_THREADS=1 nice -n 19 timeout 100 $B -b -t 1 --factory-startup -P build/$K.py -- "$@" > out/build-$K-$1.log 2>&1; grep -hE "^PART|Error|line " out/build-$K-$1.log; }
if [ -z "$SKIP" ]; then case $K in sunday) one head vest legs & one arm bell collar clapper & one coat straps hooks & ;;
 merjensy) one cabinet head & one arms rack & one legs lamp & ;; ines) one head hair & one coat hands & one collar sleeves legs & ;; morra) one head hair & one scarf hands & one body legs tails & ;; koshen) one body wear & one harness arms & one legs sign & ;; esac; wait; fi
[ -n "$BUILD" ] && exit
for i in $(seq 15); do bash tools/window.sh 40 "$PWD/out/view.log" --script res://view.gd -- $1 $2 $3; r=$?; { [ $r -eq 3 ] || [ $r -eq 6 ]; } || break; sleep 3; done; grep -E "ERROR|error" out/view.log | head -5
cd out; S=../../../concepts/round-3/sheet-$1.png; c(){ echo "( $S -crop 520x650+$1+65 -background #183132 -extent 520x650 +repage )"; }
magick $(c 0) $(c 448) $(c 896) +append r.png; magick $1-front.png $1-side.png $1-back.png +append -resize 1560x m.png; magick r.png m.png -append $1-compare.png
magick $1-a.png $1-b.png $1-c.png $1-d.png +append -resize 1900x $1-round.png; magick $1-face.png $1-face34.png +append $1-faces.png
