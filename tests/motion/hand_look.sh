#!/usr/bin/env bash
# Draws one hand with the fingers given: tests/motion/hand_look.sh <picture.jpg> <hero> left|right "12 numbers;12 numbers"
export XDG_DATA_HOME="${TEST_HOME:-/tmp/desiri-tests}" # a test never touches the settings and card sets of whoever plays here
cd "$(dirname "$0")/../.."; [ -n "$GATED" ] || GATED=1 exec ../../../tools/gate.sh tests/motion/hand_look.sh "$@"
d=$(mktemp); o=$(mktemp -d)
timeout 60 godot --headless --path . --script res://tests/motion/hand_look.gd -- $d "$2" "$3" "$4" 2>&1 | grep -A2 -E "SCRIPT ERROR|Parse Error" | head
n=$(tr ';' '\n' <<< "$4" | grep -c .)
p=/nix/store/vqq4ms2n4fk4w0ib9cdqhccjj8jfabrv-python3.13-numpy-2.4.4/lib/python3.13/site-packages:/nix/store/dd2ivkjrbp0rsp89ia6djab1jrn34x0d-python3.13-pillow-12.3.0/lib/python3.13/site-packages
PYTHONPATH=$p OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 timeout 60 python3 tests/motion/see.py $d "$o" h "$n" 330x230 && cp "$o/h-hand.jpg" "$1"; rm -rf "$d" "$o"
