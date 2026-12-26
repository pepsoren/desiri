#!/usr/bin/env bash
# ./shoot.sh 1 2 t1 ... : the hill in the real game -> view/shots/
cd "$(dirname "$0")/test"; IFS=, ; only="$*"; unset IFS; S=$PWD/../view/shots
for i in $(seq 60); do bash tools/window_m.sh 80 "$S/log.txt" res://tests/hill/views.tscn -- --only="$only" --out="$S" --size=${SIZE:-1280} $EXTRA; x=$?; { [ $x -eq 3 ] || [ $x -eq 4 ] || [ $x -eq 6 ]; } || break; sleep 6; done; grep -m30 -E "ERROR|rror:| ms, |at:" $S/log.txt
