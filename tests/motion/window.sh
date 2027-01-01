#!/usr/bin/env bash
# tools/window_m.sh through the gate, but waits for its turn: the window is shared with others. It asks for a
# turn at the gate only while the window is free. usage: window.sh <seconds> <log> [godot args...]
export XDG_DATA_HOME="${TEST_HOME:-/tmp/desiri-tests}" # a test never touches the settings and card sets of whoever plays here
cd "$(dirname "$0")/../.."
for _ in $(seq 400); do
  if flock -n /tmp/hero-shooter-models.lock true; then
    out=$(../../../tools/gate.sh tools/window_m.sh "$@"); r=$?
    case $r in 3|4|6) ;; *) echo "$out"; exit $r;; esac
  fi
  sleep 2
done
echo "no window came: $out"; exit 3
