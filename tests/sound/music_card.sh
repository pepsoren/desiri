#!/usr/bin/env bash
# Something on a sound card that takes its sound in steps of 10 ms, as real ones do (the dummy's are 92 ms), which nobody
# hears: a pulseaudio of its own with nothing but a sink that leads nowhere. About a minute for the usual test.
#   tests/sound/music_card.sh [what godot is given instead of the deck's test]
export XDG_DATA_HOME="${TEST_HOME:-/tmp/desiri-tests}" # a test never touches the settings and card sets of whoever plays here
cd "$(dirname "$0")/../.." || exit 2
[ $# -gt 0 ] || set -- res://tests/sound/music_deck_test.tscn -- --calm=1
r=$(mktemp -d); mkdir "$r/home"
XDG_RUNTIME_DIR=$r PULSE_RUNTIME_PATH=$r HOME=$r/home DBUS_SESSION_BUS_ADDRESS='' pulseaudio -n --daemonize=no --exit-idle-time=-1 --use-pid-file=no \
  --disable-shm=yes -L "module-null-sink sink_name=quiet rate=48000" -L "module-native-protocol-unix socket=$r/sock auth-anonymous=1" > "$r/log" 2>&1 &
card=$!; trap 'kill $card 2>/dev/null; wait $card 2>/dev/null; rm -rf "$r"' EXIT
for _ in $(seq 20); do [ -S "$r/sock" ] && break; sleep 0.25; done
[ -S "$r/sock" ] || { cat "$r/log"; exit 1; } # never on the real one
PULSE_SERVER=unix:$r/sock ALSA_CONFIG_PATH=/dev/null nice -n 19 timeout "${SECONDS_AT_MOST:-120}" godot --headless --audio-driver PulseAudio --path . "$@" 2>&1 | grep -vE "^Godot|^$|netfox|leaked|resources still|\[INF\]|material|cleanup"
exit "${PIPESTATUS[0]}"
