#!/usr/bin/env bash
# ./go.sh [look|valley|both|none] views... : build, put into the test copy, take pictures
cd "$(dirname "$0")"; export OMP_NUM_THREADS=1; w=$1; shift
[[ $w == look || $w == both ]] && (RAYS=${RAYS:-24} nice .venv/bin/python build/build.py 2>&1 | tail -3) &
[[ $w == valley || $w == both ]] && (nice .venv/bin/python build/valley.py 2>&1 | tail -3) &
wait; cp out/{solid.bin,fence.bin,plan.json} test/map/hill/; cp out/{look,valley}.glb test/map/hill/look/
cd test; [ $# -gt 0 ] || exit 0; timeout 100 nice -n 19 godot --headless --path . --import 2>&1 | grep -E "SCRIPT|SHADER|Parse" | head -5; ../shoot.sh "$@"
