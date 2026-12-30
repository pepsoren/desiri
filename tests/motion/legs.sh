#!/usr/bin/env bash
# Where the legs of walking heroes go, headless: see legs.gd.
cd "$(dirname "$0")/../.." || exit 2
nice -n 19 timeout 170 godot --headless --fixed-fps 60 --path . res://tests/motion/legs.tscn -- --budget=40 "$@" 2>&1 | grep -E "^  |SCRIPT ERROR|Parse Error|^ +at: .*\.gd"
