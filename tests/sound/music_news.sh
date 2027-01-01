#!/usr/bin/env bash
# 400 made-up evenings of news for the music, in two halves at once, about half a minute: tests/sound/music_news.sh [lists each]
export XDG_DATA_HOME="${TEST_HOME:-/tmp/desiri-tests}" # a test never touches the settings and card sets of whoever plays here
cd "$(dirname "$0")/../.." || exit 2
n=${1:-200}; dir=$(mktemp -d); trap 'rm -rf "$dir"' EXIT
for i in 0 1; do
  nice -n 19 timeout 300 godot --headless --path . -s res://tests/sound/music_news_test.gd -- --from=$((1000 + i * n)) --lists=$n > "$dir/$i" 2>&1 || echo "FAIL: exit $?" >> "$dir/$i" &
done; wait
grep -hE "^ +(ok|FAIL|--)|^music|^FAIL|SCRIPT ERROR|Parse Error|^ +at: .*\.gd" "$dir"/*
! grep -qE "FAIL|SCRIPT ERROR|Parse Error" "$dir"/*
