#!/usr/bin/env bash
# Run a heavy command when this PC has room: at most six at once across every agent, never when it is already busy.
# usage: tools/gate.sh <command...>      Waits up to 20 minutes for a turn, first come first served. Exit 75: no turn came.
q=/tmp/hero-shooter-gate.queue; mkdir -p "$q"; me="$q/$(date +%s%N).$$"; : > "$me"; trap 'rm -f "$me"' EXIT
trap 'exit 143' TERM; trap 'exit 130' INT
for try in $(seq 400); do
  before=0
  for f in "$q"/*; do # those who came earlier and still wait
    [ "$f" = "$me" ] && break
    if kill -0 "${f##*.}" 2>/dev/null; then before=$((before + 1)); else rm -f "$f"; fi
  done
  if [ "$before" -lt 2 ]; then
    for slot in 1 2 3 4 5 6; do
      exec 8>"/tmp/hero-shooter-gate.$slot"
      if flock -n 8; then
        load=$(cut -d' ' -f1 /proc/loadavg | cut -d. -f1); free=$(awk '/MemAvailable/{print int($2/1024)}' /proc/meminfo)
        if [ "$load" -lt 8 ] && [ "$free" -gt 4500 ]; then rm -f "$me"; nice -n 19 "$@" 8>&-; exit $?; fi
        flock -u 8
      fi
    done
  fi
  sleep 3
done
echo "gate: no room after 20 minutes" >&2; exit 75
