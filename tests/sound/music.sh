#!/usr/bin/env bash
# The music: the order of the blocks and the ways between them, the clock and the curves (recorded off the bus), and what
# it plays for in the real game. Headless, dummy sound card, two at once, about two and a half minutes.
# More made-up evenings: tests/sound/music_news.sh. On a sound card with real steps: tests/sound/music_card.sh.
export XDG_DATA_HOME="${TEST_HOME:-/tmp/desiri-tests}" # a test never touches the settings and card sets of whoever plays here
cd "$(dirname "$0")/../.." || exit 2
dir=$(mktemp -d); trap 'rm -rf "$dir"' EXIT
run() { # name, then what godot is given
  local out="$dir/$1"; shift
  nice -n 19 timeout 170 godot --headless --audio-driver Dummy --path . "$@" > "$out" 2>&1 || echo "FAIL: exit $?" >> "$out"
}
first() {
  run states2 res://tests/sound/music_test.tscn -- --part=2
  run states res://tests/sound/music_test.tscn -- --part=1
}
second() {
  run deck res://tests/sound/music_deck_test.tscn
  run deck2 res://tests/sound/music_deck_test.tscn -- --track=knocks
  run order -s res://tests/sound/music_order_test.gd
  run flow -s res://tests/sound/music_flow_test.gd
  run news -s res://tests/sound/music_news_test.gd -- --lists=60
}
first & second & wait
grep -hE "^ +(ok|FAIL|--)|^music|^FAIL|SCRIPT ERROR|Parse Error|^ +at: .*\.gd|within|decoded|largest" "$dir"/*
! grep -qE "FAIL|SCRIPT ERROR|Parse Error" "$dir"/*
