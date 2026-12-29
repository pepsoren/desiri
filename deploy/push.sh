#!/usr/bin/env bash
# Puts the committed server on the home server and starts it.
#   deploy/push.sh           asks first if people are playing
#   deploy/push.sh --wait    waits until nobody is
#   deploy/push.sh --now     does not
#   deploy/push.sh --built   any of these: send build/server as it is, do not export again
set -euo pipefail
cd "$(dirname "$0")/.."
how=ask; built=
for a in "$@"; do case $a in --wait|--now) how=${a#--} ;; --built) built=1 ;; *) echo "--wait, --now or --built"; exit 2 ;; esac; done
to() { ssh -o HostKeyAlias=home-server "${DESIRI_HOST:-tether-server}" "$@"; }
status() { to 'docker exec desiri /game/front -ask 127.0.0.1:8810 2>/dev/null' || true; }
people() { status | tr ',' '\n' | awk -F: '/"(people|in_rooms)"/ {n += $2} END {print n + 0}'; } # private rooms count as well

[ -n "$built" ] || deploy/build.sh server
was=$(to 'docker inspect desiri --format "{{.Image}}" 2>/dev/null' || true)
mkdir -p build/image
cp build/front build/server/desiri build/server/desiri.pck deploy/Dockerfile build/image/
to 'mkdir -p ~/desiri/app.new && cat > ~/desiri/compose.yml' < deploy/compose.yml
tar -C build/image -cz . | to 'tar -xz -C ~/desiri/app.new && rm -rf ~/desiri/app && mv ~/desiri/app.new ~/desiri/app && cd ~/desiri && docker compose build -q'

on=$(people); on=${on:-0}
if [ "$on" -gt 0 ] && [ "$how" = ask ]; then
  if [ -t 0 ]; then
    read -rp "$on playing. Restart now and throw them out? [y/N, w to wait] " yes
    case $yes in y|Y) ;; w|W) how=wait ;; *) echo "built, not started: deploy/push.sh --built when they are done"; exit 0 ;; esac
  else
    echo "$on playing: built, not started. --wait or --now"; exit 3
  fi
fi
while [ "$how" = wait ] && [ "${on:-0}" -gt 0 ]; do echo "$on playing, waiting"; sleep 20; on=$(people); done

to 'cd ~/desiri && docker compose up -d 2>&1 | tail -2'
for _ in $(seq 30); do
  s=$(status)
  case $s in *'"up":true'*)
    echo "$s"
    [ -z "$was" ] || to "[ \$(docker inspect desiri --format '{{.Image}}') = $was ] || docker rmi $was" > /dev/null 2>&1 || true # our own last one
    exit 0 ;;
  esac
  sleep 1
done
echo "it does not answer"; to 'docker logs --tail 40 desiri'; exit 1
