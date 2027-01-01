#!/usr/bin/env bash
# Spectating after a death: main/watch.gd, in a real match with bots, no window.
export XDG_DATA_HOME="${TEST_HOME:-/tmp/desiri-tests}" # a test never touches the settings and card sets of whoever plays here
cd "$(dirname "$0")/../.."
exec nice -n 19 timeout 90 godot --headless --path . res://tests/main/watch_test.tscn
