#!/usr/bin/env bash
# Run the game in a real window on Hyprland workspace 5 without taking focus, for at most N seconds.
# Kills it if it uses over 1500 MB of video memory or the card passes 4200 MB. One at a time.
# GAME=<file> runs a built game instead of the source.
# usage: tools/window_m.sh <seconds> <log file> [godot args...]     e.g. tools/window.sh 15 /tmp/x.log -- --shots=screens
set -u
secs=$1; log=$(realpath -m "$2"); shift 2
dir=$(cd "$(dirname "$0")/.." && pwd); run=$(mktemp -d); pidf=$run/pid
exec 9>/tmp/hero-shooter-models.lock; flock -n 9 || { echo "another window is already running"; exit 3; }
used=$(nvidia-smi --query-gpu=memory.used --format=csv,noheader,nounits)
[ "$used" -gt 3400 ] && { echo "video memory already at ${used} MB, not starting"; exit 4; }
printf '#!/usr/bin/env bash\necho $$ > %q\nexport XDG_DATA_HOME=/tmp/desiri-tests\nexec %s --disable-vsync --windowed --resolution 960x540 %s > %q 2>&1\n' "$pidf" "$([ -n "${GAME:-}" ] && printf '%q' "$(realpath "$GAME")" || printf 'godot --path %q' "$dir")" "$(printf '%q ' "$@")" "$log" > "$run/go"; chmod +x "$run/go"
pid=
stop(){ [ -n "$pid" ] && kill "$pid" 2>/dev/null; sleep 1; [ -n "$pid" ] && kill -9 "$pid" 2>/dev/null; rm -rf "$run"; }
trap stop EXIT; trap 'exit 130' INT TERM
hyprctl dispatch "hl.dsp.exec_cmd(\"$run/go\", { workspace = \"5 silent\" })" >/dev/null
for _ in $(seq 50); do [ -s "$pidf" ] && break; sleep .1; done
pid=$(cat "$pidf" 2>/dev/null) || true; [ -n "$pid" ] || { echo "did not start"; exit 5; }
peak=0
for _ in $(seq "$secs"); do
  sleep 1; kill -0 "$pid" 2>/dev/null || { echo "exited by itself, peak ${peak} MB"; pid=; exit 0; }
  mine=$(nvidia-smi --query-compute-apps=pid,used_memory --format=csv,noheader,nounits | awk -F, -v p="$pid" '$1==p{print $2+0}')
  all=$(nvidia-smi --query-gpu=memory.used --format=csv,noheader,nounits); d=$((all-used)); [ "$d" -gt "$peak" ] && peak=$d
  if [ "${mine:-0}" -gt 1200 ] || [ "$d" -gt 1500 ] || [ "$all" -gt 4200 ]; then echo "over the video memory limit (${all} MB), stopped"; exit 6; fi
done
echo "time up, peak ${peak} MB"
