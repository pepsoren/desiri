#!/usr/bin/env bash
# Whether Lejen's pistol stays in his third hand, and does not wobble as he looks about.
export XDG_DATA_HOME="${TEST_HOME:-/tmp/desiri-tests}" # a test never touches the settings and card sets of whoever plays here
cd "$(dirname "$0")/../.."; timeout 90 godot --headless --path . --script res://tests/motion/lejen_grip.gd 2>&1 | grep -v "^Godot\|^$" ; exit "${PIPESTATUS[0]}"
