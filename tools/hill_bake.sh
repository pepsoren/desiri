#!/usr/bin/env bash
# Works out map/<key>/baked.bin from that folder's plan.json, solid.bin and fence.bin: door sizes, the floor
# cells, the tunnel rooms, the bots' ways and places. Run it after any of the three changes, commit the result.
# usage: tools/hill_bake.sh [key]
cd "$(dirname "$0")/.." || exit 2
log=$(mktemp)
timeout 200 nice -n 19 godot --headless --path . res://tools/bake/bake.tscn -- --map="${1:-hill}" > "$log" 2>&1 &
job=$!; trap 'kill $job 2>/dev/null; rm -f "$log"' EXIT
while kill -0 $job 2>/dev/null; do
  sleep 0.5
  grep -q "SCRIPT ERROR" "$log" && { sleep 0.5; kill $job; } # it would wait for ever
done
grep -v "^\[DBG\]\|^$\|^Godot Engine" "$log"
! grep -q "SCRIPT ERROR" "$log" && grep -q "^baked " "$log"
