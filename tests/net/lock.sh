#!/usr/bin/env bash
# One hero and one loadout a match, held against a changed client over the network. Headless, about 20 s.
cd "$(dirname "$0")/../.." || exit 2
dir=$(mktemp -d); trap 'rm -rf "$dir"' EXIT
nice -n 19 timeout 70 godot --headless --path . res://tests/net/lock_test.tscn -- --role=server > "$dir/server" 2>&1 &
server=$!
nice -n 19 timeout 70 godot --headless --path . res://tests/net/lock_test.tscn -- --role=client > "$dir/client" 2>&1 &
client=$!
wait "$server"; code=$?
wait "$client"
grep -E '^ +(ok|FAIL)|^lock:|SCRIPT ERROR|Parse Error|^ +at: .*\.gd' "$dir/server"
grep -E '^asked|SCRIPT ERROR|Parse Error' "$dir/client"
grep -qE "SCRIPT ERROR|Parse Error" "$dir/server" "$dir/client" && code=1
exit "$code"
