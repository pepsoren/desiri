#!/usr/bin/env bash
# ./shot.sh <place> : build its set, take its picture -> out/<place>.png
cd "$(dirname "$0")"; export OMP_NUM_THREADS=1; w=$PWD; f=${1//-/_}
if [ -z "$NOBUILD" ]; then nice -n 19 ../hill/.venv/bin/python $f.py > out/$1.build 2>&1 || { tail -4 out/$1.build; exit 1; }; tail -1 out/$1.build; fi
[ -s out/$1.glb ] || { echo "no set"; exit 1; }
cd ../join/anka; nice -n 10 timeout 60 tests/motion/window.sh 25 $w/out/$1.log --audio-driver Dummy res://tests/look/place.tscn -- --set=$w/out/$1 --out=$w/out/$1.png --wide=${WIDE:-2240}
grep -iE "error|written" $w/out/$1.log | head
