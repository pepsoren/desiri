#!/usr/bin/env bash
# Strips of Bali's moves without a window, see bali_own_sheet.gd: tests/motion/bali_own_sheet.sh <folder> <move,move> [every=2] [from=own,zoom,atleft,atright,over] [cols=4] [size=480x270] [at=0.2-0.6]
export XDG_DATA_HOME="${TEST_HOME:-/tmp/desiri-tests}" # a test never touches the settings and card sets of whoever plays here
cd "$(dirname "$0")/../.."; [ -n "$GATED" ] || GATED=1 exec ../../../tools/gate.sh tests/motion/bali_own_sheet.sh "$@"
mkdir -p "$1"; d=$(mktemp); c=4; s=480x270; for a in "$@"; do case $a in cols=*) c=${a#*=};; size=*) s=${a#*=};; esac; done
timeout 60 godot --headless --path . --script res://tests/motion/bali_own_sheet.gd -- "$@" dump=$d 2>&1 | grep -E "^SAY|SCRIPT ERROR|Parse Error|^ +at: .*res://" | head -20
p=/nix/store/vqq4ms2n4fk4w0ib9cdqhccjj8jfabrv-python3.13-numpy-2.4.4/lib/python3.13/site-packages:/nix/store/dd2ivkjrbp0rsp89ia6djab1jrn34x0d-python3.13-pillow-12.3.0/lib/python3.13/site-packages
PYTHONPATH=$p OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 timeout 60 python3 tests/motion/see.py $d "$1" ${name:-own} $c $s; rm -f $d
