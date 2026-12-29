# The shared server

Runs on the home server in `~/desiri` as the container `desiri`: matches one after another, bots in the empty places,
asleep when nobody is there. The game finds it by itself (`net/places.gd`), PLAY joins it. The same program introduces
players to games on each other's computers, see below.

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
             -- 443, Caddy, WebSocket /desiri --^        (deploy/open-443.sh)

- **front** owns the port. It answers a 256 byte question with less than that, so it is no use for flooding others. The
  answer holds a ticket; only an address that shows its ticket gets through to the game, so faked addresses get nowhere.
  It counts connections, packets and bytes per address, throws out what is not ENet as this game speaks it, and starts
  Godot again if it stops or hangs. Limits: top of `deploy/front/main.go`, changed by environment in `compose.yml`.
- **front/rooms.go** opens and closes private rooms. **front/meet.go** is the meeting point for games elsewhere.
- **net/gate.gd** sits between ENet and the game on the server: size, kind and rate of every message; who
  keeps misbehaving is out. `net/session.gd` lets clients use only two of netfox's own calls. Every rpc a client may call asks
  `Session.allow()` first.
- **container**: not root, read-only, no capabilities, own network, 2 CPUs, 1 GB, 100 threads, 30 MB of log.

## Private rooms

**Off on the home server**: hosted games run on the players' own computers (next chapter), and the menu opens no room. To
have them: add `"-rooms", "8830"` to the `Dockerfile`, and raise the limits in `compose.yml` to 4 CPUs, 2 GB and 200 threads.

`-rooms 8830` for the front: the first of their ports, on loopback only. 0 or left out: no rooms. The game asks with
`ui.open_room()`, friends follow with `ui.join_room(code)`; the code is `ui.door.code`, and grapple's invites carry it.

- **Opening**: `DESIRI*` with a ticket and an RSA key made for the occasion. Back comes the room's name and secret under
  that key, so whoever listens has nothing. The game asks again until the room is up.
- **Coming in**: `DESIRI=` with a ticket, the room's name and HMAC-SHA256(secret, ticket). Another address or minute needs
  another ticket, so a proof cannot be used by others. A wrong secret and a room that is not there get the same answer.
- **Closing**: nobody came for a minute, empty for two, its Godot stopped or hangs, or the container stops. It never comes back.
- One Godot more is kept warm, asleep: opening then takes 0.3 s instead of 2.2 s.

| in `compose.yml`, `environment` | usual | |
|---|---|---|
| `DESIRI_ROOMS` | 6 | open at once, the memory limit is made for it |
| `DESIRI_ROOMS_PER_HOUSE`, `DESIRI_ROOMS_PER_HOUR` | 2, 6 | by one address |
| `DESIRI_WRONG_PER_MINUTE` | 10 | wrong secrets from one address, then it is not heard for a while |
| `DESIRI_FLOWS_PER_ROOM` | 16 | connections |
| `DESIRI_ROOM_UNUSED_SECONDS`, `DESIRI_ROOM_EMPTY_SECONDS` | 60, 120 | |
| `DESIRI_WARM_ROOM` | 1 | 0: none kept warm |

What one game costs (the exported server, on the designer's PC; CPU in parts of one core):

| | CPU | memory | threads |
|---|---|---|---|
| asleep, also the warm one | 0 % | 145 MB | 16 |
| three in the lobby | 1 % | 140 MB | 16 |
| ten in play, bots among them | 24 to 28 % | 140 to 160 MB | 16 |

Tried within the container's limits: the shared match and six rooms, three of them playing: 0.8 cores, 0.9 GB, 125 threads.
With all seven playing it would be about 2 cores and 1.2 GB; the rest is for slower cores and growth. More rooms: raise `DESIRI_ROOMS` and the limits together.

## Games on a player's own computer

HOST runs the match on the host's PC. The front is only where the two meet (`front/meet.go`, `net/meet.gd`): it gives the
game a code of four letters, shows it in the list and introduces a guest to the host. It needs nothing but the WebSocket at
`/desiri` through Caddy, and keeps everything in memory: after a restart every game that goes on gets a new code by itself.

    guest -- WebSocket --> front <-- WebSocket -- host        code, list, introduction: a few hundred bytes
    guest <------------- UDP, net/link.gd -------------> host  the game, once both have knocked at each other's router
    guest <----- WebSocket ---- front ---- WebSocket ----> host  only where routers do not allow that: the relay

- **Direct**: `net/link.gd` has one socket that faces the world. It asks two STUN servers (`Places.STARS`) what it is called
  outside; both sides knock at the same time with a token of the introduction. ENet itself listens on 127.0.0.1 only, and
  gets nothing but what comes from an address that proved itself, reads as ENet of this game and keeps to a rate.
  The host's nonce for a guest is made for one address, so nobody can write somebody else's on their packets, and one
  introduction gets one ENet in: a hello with another number is refused (also by the front, for the shared match).
- **Relay**: after 2 s of knocking (0.6 s if one router gives everybody another port, at once if there is no hope) both
  dial the front. The first way that works is taken. A line that breaks off may come back within 12 s. Only packets that
  read as ENet's go through, and it ends 5 s after its game.
- **Same house**: addresses inside a house are told only to somebody who comes from the same outside address, or if both
  come from an inside one: that is the house this server stands in.
- **Removed** from a lobby: that house gets "No such game" for that game. In the host's own house only the machine that
  was removed, by the address it says it has in there. Who changes their address, or the game to lie about it, gets in again.
- **Limits by address**: for IPv6 they hold for a /64, and with twice the room for the /48 around it, as one customer may
  have all of that.
- **Codes**: consonants only, 105 000 of them. Ten wrong ones a minute from one address (a /48 of the new kind) or
  120 from everybody, and for a while only listed games and invitations are looked at.
- An invitation (`desiri1:meet-KTMR-<secret>`) fits that very game. `Meet.invite_code()` makes it.
- Whoever joins a game learns the host's address, and the host theirs: that is what direct means. The list, the logs and
  other guests do not have it.

| in `compose.yml`, `environment` | usual | |
|---|---|---|
| `DESIRI_GAMES`, `DESIRI_GAMES_PER_HOUSE`, `DESIRI_GAMES_PER_HOUR` | 150, 4, 30 | open at once; by one address, and opened by it |
| `DESIRI_MEET_LINES`, `DESIRI_MEET_LINES_PER_HOUSE` | 400, 8 | people with the list open, hosts, those on their way |
| `DESIRI_FINDS_PER_MINUTE`, `DESIRI_LISTS_PER_MINUTE` | 30, 90 | by one address |
| `DESIRI_WRONG_PER_MINUTE`, `DESIRI_ALL_WRONG_PER_MINUTE` | 10, 120 | wrong codes, see above |
| `DESIRI_RELAYS`, `DESIRI_RELAYS_PER_GAME` | 20, 9 | guests who come through the front. 0: none |
| `DESIRI_RELAY_ENDS_PER_STREET` | 12 | ends of those from one address (a /48): a host with nine such guests has nine |
| `DESIRI_RELAY_BYTES_PER_SECOND`, `DESIRI_RELAY_UP_BYTES_PER_SECOND` | 80000, 48000 | from a host to one guest, and from a guest. In play about 35000 and 13000 |
| `DESIRI_ALL_RELAY_BYTES_PER_SECOND` | 1200000 | all together, out as much as in: 10 Mbit/s of this house's upload. Less if the line has less |
| `DESIRI_GAME_GRACE_SECONDS` | 20 | a host's line may be gone that long |

A new `@rpc("any_peer")`: check every argument, call `Session.allow()`, and add it to `CALLS` in `tests/net/hostile.py`.

## Tests

    deploy/build.sh front
    python3 tests/net/hostile.py calls | wire | doors      people who mean harm
    python3 tests/net/hostile.py rooms | guests            the same for private rooms, from outside and from inside
    python3 tests/net/rooms.py friends | full | ends       friends in a room; ten and one more; rooms that crash or are left
    python3 tests/net/meet.py ways | turned | far | drops | crew | full | harm     games on a player's own computer, over a small
                                                           internet of its own with several kinds of routers. No root needed
    python3 tests/net/link.py                              the bare line between two machines, and the time it adds
    (cd deploy/front && nix shell nixpkgs#go -c go test .) the meeting point alone (CGO_ENABLED=0)
    python3 tests/net/far.py play home-server 200 1 20     a real match from far away: +200 ms, 1% loss, 20 ms jitter
    python3 tests/net/far.py web 200 1                     the WebSocket way against UDP
