#!/usr/bin/env bash
# Strips of a hero's moves without a window: tests/motion/sheet.sh <folder> <hero> [own|seen] [move,move] [every=5] [from=side,front] [cols=8] [size=230x290]
# Several heroes: join them with a comma. It takes one turn at the gate for all of them.
export XDG_DATA_HOME="${TEST_HOME:-/tmp/desiri-tests}" # a test never touches the settings and card sets of whoever plays here
cd "$(dirname "$0")/../.."; [ -n "$GATED" ] || GATED=1 exec ../../../tools/gate.sh tests/motion/sheet.sh "$@"
case $2 in *,*) f=$1; hs=$2; shift 2; for h in ${hs//,/ }; do tests/motion/sheet.sh "$f" $h "$@"; done; exit;; esac
mkdir -p "$1"; d=$(mktemp); c=8; s=230x290; for a in "$@"; do case $a in cols=*) c=${a#*=};; size=*) s=${a#*=};; own) o=1;; esac; done
[ -n "$o" ] && [ $s = 230x290 ] && s=400x225
timeout 100 godot --headless --path . --script res://tests/motion/film.gd -- "$@" dump=$d 2>&1 | grep -E "^FEET|^HANDS|SCRIPT ERROR|Parse Error|^ +at: .*res://|^COST" | head -${LINES_:-60}
p=/nix/store/vqq4ms2n4fk4w0ib9cdqhccjj8jfabrv-python3.13-numpy-2.4.4/lib/python3.13/site-packages:/nix/store/dd2ivkjrbp0rsp89ia6djab1jrn34x0d-python3.13-pillow-12.3.0/lib/python3.13/site-packages
PYTHONPATH=$p OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 timeout 100 python3 tests/motion/see.py $d "$1" $2 $c $s; rm -f $d
