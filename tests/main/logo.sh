#!/usr/bin/env bash
# grapple's logo at the start (ui/logo.gd, main/start.gd): by itself, then with the real game loading under it: seen
# whole, skipped, and on the way to a friend. Headless, all at the same time.
cd "$(dirname "$0")/../.." || exit 2
dir=$(mktemp -d); trap 'rm -rf "$dir"' EXIT
run() { # name, arguments
  XDG_DATA_HOME="$dir/$1" nice -n 19 timeout 55 godot --headless --path . res://tests/main/logo_test.tscn -- "${@:2}" > "$dir/$1.log" 2>&1 || touch "$dir/$1.bad"
}
mkdir -p "$dir"/{itself,whole,skip,code}
run itself &
run whole --scripted --logo --start &
run skip --scripted --logo --start --skip &
run code --scripted --logo --start --code &
wait
code=0
for one in itself whole skip code; do
  echo "$one"
  grep -E '^ +(ok|FAIL)|^logo:|SCRIPT ERROR|Parse Error|^ +at: .*\.gd' "$dir/$one.log"
  if [ -e "$dir/$one.bad" ] || grep -qE "SCRIPT ERROR|Parse Error" "$dir/$one.log"; then code=1; fi
done
exit "$code"
