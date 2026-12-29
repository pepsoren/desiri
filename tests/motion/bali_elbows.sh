#!/usr/bin/env bash
# Works out where Bali's elbows are in every move, see bali_elbows.gd. tests/motion/bali_elbows.sh [write]
cd "$(dirname "$0")/../.." || exit 2
../../../tools/gate.sh timeout 45 godot --headless --path . --script res://tests/motion/bali_elbows.gd -- "$@" 2>&1 | grep -E "SCRIPT ERROR|Parse Error|^ +at: .*\.gd|COST"
[ -s heroes/bali_elbows.gd ] && grep -c '^	"' heroes/bali_elbows.gd
