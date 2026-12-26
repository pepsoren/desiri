# The shared server

Runs on the home server in `~/desiri` as the container `desiri`: matches one after another, bots in the empty places,
asleep when nobody is there. The game finds it by itself (`net/places.gd`), PLAY joins it.

    deploy/push.sh             export, send, restart, check. Asks first if people are playing
    deploy/push.sh --wait      waits until they are done
    deploy/build.sh            everything: server, Windows .zip and Linux .tar.gz into ../builds (or: server, windows, linux)

**Game and server must come from the same commit**: they compare a key made of the code (`net/version.gd`). An older game
says `New version` and its button becomes UPDATE once `DESIRI_BUILD_URL` in `compose.yml` names a page under tethr.lol.
So after a change that friends should have: commit, `push.sh`, `build.sh`, send the new build.

    ssh tether-server 'docker logs --tail 50 desiri'       who came and went (addresses cut short)
    build/front -ask home-server:8810                      is it up, how many are on
    ssh tether-server 'docker stop desiri'                 off, until the next push or `docker start desiri`

## How it is built

    internet -- UDP 8810 --> front (deploy/front, Go) -- 127.0.0.1 --> Godot server (main/dedicated.gd)
             -- 443, Caddy, WebSocket /desiri --^        (only after open-443.sh, see TOMORROW.md)

- **front** owns the port. It answers a 256 byte question with less than that, so it is no use for flooding others. The
  answer holds a ticket; only an address that shows its ticket gets through to the game, so faked addresses get nowhere.
  It counts connections, packets and bytes per address, throws out what is not ENet as this game speaks it, and starts
  Godot again if it stops or hangs. Limits: top of `deploy/front/main.go`, changed by environment in `compose.yml`.
- **net/gate.gd** sits between ENet and the game on the server: size, kind and rate of every message; who
  keeps misbehaving is out. `net/session.gd` lets clients use only two of netfox's own calls. Every rpc a client may call asks
  `Session.allow()` first.
- **container**: not root, read-only, no capabilities, own network, 2 CPUs, 1 GB, 30 MB of log.

A new `@rpc("any_peer")`: check every argument, call `Session.allow()`, and add it to `CALLS` in `tests/net/hostile.py`.

## Tests

    deploy/build.sh front
    python3 tests/net/hostile.py calls | wire | doors      people who mean harm
    python3 tests/net/far.py play home-server 200 1 20     a real match from far away: +200 ms, 1% loss, 20 ms jitter
    python3 tests/net/far.py web 200 1                     the WebSocket way against UDP
