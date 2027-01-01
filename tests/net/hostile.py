#!/usr/bin/env python3
"""The shared server against people who mean harm: deploy/front and a game server on this machine, one honest
player on it all the time, and attackers. Needs build/front (deploy/build.sh front).

  python3 tests/net/hostile.py calls     from inside the game: forbidden calls, wrong types, floods, bad names
  python3 tests/net/hostile.py wire      from outside: junk, forged tickets, thousands of connections, WebSockets
  python3 tests/net/hostile.py narrow    a line that swallows packets over 1200 bytes and loses one in five of the rest
  python3 tests/net/hostile.py rooms     private rooms from outside: opening many, guessing, proofs of others
  python3 tests/net/hostile.py guests    and from inside: somebody who does not lead does everything they must not
  python3 tests/net/hostile.py doors     every rpc a client may call asks Session.allow() first
"""
import base64, json, os, re, socket, struct, subprocess, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from netrig import Guard, Proxy
from roomrig import FULL, LATER, NO, YES, Door, Key, Stranger

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.dirname(os.path.dirname(HERE))
LOGS = os.path.join(GAME, ".godot", "net-test-logs")
SCENE = "res://tests/net/hostile_test.tscn"
failures = []


def check(ok, text):
    print(("  ok    " if ok else "  FAIL  ") + text, flush=True)
    if not ok:
        failures.append(text)


def shared_server(guard, base, name, **env):
    """The front with the game behind it, as in the container, on ports base, base+1 (web), base+2, base+3."""
    log = open(f"{LOGS}/{name}-server.log", "w")
    p = subprocess.Popen(["nice", "-n", "19", f"{GAME}/build/front", "-listen", f":{base}", "-ws", f"127.0.0.1:{base + 1}",
                          "-game", f"127.0.0.1:{base + 2}", "-tell", f"127.0.0.1:{base + 3}", "--",
                          "godot", "--headless", "--path", GAME, "--", "--server", f"--port={base + 2}", f"--front={base + 3}"],
                         stdout=log, stderr=subprocess.STDOUT, start_new_session=True,
                         env={**os.environ, "DESIRI_BLOCK_SECONDS": "1", "DESIRI_NEW_PER_MINUTE": "600", **env})
    guard.procs.append(p)
    for _ in range(60):
        if ask(base)["up"]:
            return p
        time.sleep(0.5)
    raise SystemExit("the server did not start:\n" + open(log.name).read()[-2000:])


def ask(port):
    out = subprocess.run([f"{GAME}/build/front", "-ask", f"127.0.0.1:{port}"], capture_output=True, text=True).stdout
    return json.loads(out)


def result(log):
    text = open(log, errors="replace").read()
    line = next((l for l in text.splitlines() if l.startswith("RESULT ")), None)
    if not line:
        raise SystemExit(f"no result in {log}:\n{text[-2000:]}")
    return json.loads(line[7:])


def honest(log, where):
    r = result(log)
    # this PC is shared: a short hitch is not the attackers'
    long = [g for g in r["gaps"] if g > 0.5]
    check(r["here"] and not r["left"] and r.get("snapshots", 0) > 500 and not long and r["clock"] < 1.0,
          f"the honest player {where}: {r.get('snapshots')} snapshots, still in, longest silence {max(r['gaps'] or [0])} s, clock never off by more than {r['clock']:.2f} s {r['left']}")
    return r


ATTACKS = ["polite", "clock", "netfox", "tickrate", "server_calls", "types", "objects", "names", "huge", "asks", "commands", "flood",
           "small", "raw", "lengths", "nested", "paths", "spawn", "mute", "shop", "pings"]


def calls():
    base = 8900
    halves = [ATTACKS[0::2], ATTACKS[1::2]]
    with Guard() as g:
        g.room_for(4)
        shared_server(g, base, "hostile")
        good = g.godot(GAME, f"{LOGS}/hostile-honest.log", SCENE, "--", "--role=honest", f"--at=127.0.0.1:{base}", "--life=58")
        time.sleep(3)
        bad = [g.godot(GAME, f"{LOGS}/hostile-{i}.log", SCENE, "--", "--role=hostile", f"--at=127.0.0.1:{base}", "--attacks=" + ",".join(h)) for i, h in enumerate(halves)]
        for p in [*bad, good]:
            p.wait(110)
        after = ask(base)
    server = open(f"{LOGS}/hostile-server.log", errors="replace").read()
    r = honest(f"{LOGS}/hostile-honest.log", "through all of it")
    check(after["up"] and "the game stopped" not in server and "hangs" not in server, f"the server never stopped {after}")
    seen = {}
    for i in range(2):
        for l in open(f"{LOGS}/hostile-{i}.log", errors="replace"):
            if l.startswith("ATTACK "):
                a = json.loads(l[7:])
                seen[a["name"]] = a
        names = result(f"{LOGS}/hostile-{i}.log").get("names")
        if names:
            check(all(len(n) <= 16 and n.isprintable() and n.strip() for n in names) and "Player" in names, f"names are made harmless: {names}")
    check(set(seen) == set(ATTACKS) and all(a["inside"] for a in seen.values()), f"every attack was made from inside the game {[n for n in ATTACKS if not seen.get(n, {}).get('inside')]}")
    for n in ("polite", "names"):
        check(seen.get(n, {}).get("still"), f"{n}: still welcome")
    for n in ATTACKS:
        if n not in ("polite", "names", "huge", "commands"):
            check(n in seen and not seen[n]["still"], f"{n}: put out")
    errors = [l for l in server.splitlines() if "SCRIPT ERROR" in l]
    check(not errors, f"no script error on the server {errors[:3]}")
    check(server.count("\n") < 4000, f"the log stays small: {server.count(chr(10))} lines")


def question(nonce=b"12345678"):
    return (b"DESIRI?\x01" + nonce).ljust(256, b"\0")


def wire():
    base = 8910
    with Guard() as g:
        g.room_for(2)
        front = shared_server(g, base, "wire", DESIRI_ASKS_PER_SECOND="200")
        good = g.godot(GAME, f"{LOGS}/wire-honest.log", SCENE, "--", "--role=honest", f"--at=127.0.0.1:{base}", "--life=35")
        time.sleep(5)
        to = ("127.0.0.1", base)
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        s.settimeout(1)

        def reply(data, sock=s):
            sock.sendto(data, to)
            try:
                return sock.recv(4096)
            except socket.timeout:
                return b""

        a = reply(question())
        check(a[:8] == b"DESIRI!\x01" and a[8:16] == b"12345678" and len(a) <= 256, f"a question of 256 bytes gets {len(a)}: no use for flooding others")
        s.settimeout(0.3)
        check(not any(reply(x) for x in [question()[:255], question()[:16], question() + b"x", b"DESIRI?\x02" + b"\0" * 248, b"", b"\xff" * 1400]),
              "anything else gets silence")
        connect = bytes.fromhex("8fff0001") + bytes.fromhex("82ff0001") + b"\0" * 44
        check(not reply(connect), "ENet's own hello without a ticket gets silence: nobody can be made to flood another")
        check(not reply(b"DESIRI+\x01" + b"\0" * 16) and not reply(connect), "a forged ticket opens nothing")
        # one who is let in says hello as if they were thirty: each would hold a place
        one = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        one.settimeout(0.5)
        one.sendto(b"DESIRI+\x01" + reply(question())[16:32], to)
        for i in range(30):
            one.sendto(bytes.fromhex("8fff0001") + struct.pack(">BBHHBBIIIIIIIIII", 0x82, 0xff, 1, 0, 0xff, 0xff, 1200, 65536, 3, 0, 0, 5000, 2, 2, 7000 + i, 0), to)
        welcomed, end = set(), time.time() + 2
        while time.time() < end:
            try:
                b = one.recv(4096)
            except socket.timeout:
                break
            o = 4 if b[0] & 0x80 else 2
            while o + 8 <= len(b) and b[o] & 15 == 1:
                o += 8
            if o + 44 <= len(b) and b[o] & 15 == 3: # ENet takes them in: which of them that was
                welcomed.add(b[o + 40:o + 44])
        check(len(welcomed) == 1, f"thirty hellos through one connection: {len(welcomed)} of the places")
        one.close()
        # floods, 4 s each, from many ports
        socks = [socket.socket(socket.AF_INET, socket.SOCK_DGRAM) for _ in range(200)]
        for what, make in [("junk", lambda i: os.urandom(64 + i % 1200)), ("questions", lambda i: question(struct.pack("Q", i))),
                           ("hellos", lambda i: connect), ("forged tickets", lambda i: b"DESIRI+\x01" + os.urandom(16))]:
            n, end = 0, time.time() + 4
            ready = [make(i) for i in range(200)]
            while time.time() < end:
                for k in range(200):
                    try:
                        socks[k].sendto(ready[k], to)
                    except OSError:
                        pass
                n += 200
            print(f"        {n / 4:.0f} {what} a second")
        # good tickets, thousands of connections
        s.settimeout(1)
        for x in socks:
            x.close()
        time.sleep(1.5)
        a = reply(question())
        ticket = b"DESIRI+\x01" + a[16:32]
        got, many = 0, []
        for i in range(3000):
            x = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
            x.sendto(ticket, to)
            x.sendto(connect, to)
            many.append(x)
            if len(many) > 500:
                many.pop(0).close()
        time.sleep(0.5)
        for x in many:
            x.setblocking(False)
            try:
                got += bool(x.recv(100))
            except OSError:
                pass
            x.close()
        inside = int(open(f"/proc/{front.pid}/status").read().split("VmRSS:")[1].split()[0]) // 1024
        check(got <= 6, f"3000 connections from one address: {got} of the last 500 answered; the front holds {inside} MB")

        def web(head, *frames):
            c = socket.create_connection(("127.0.0.1", base + 1), 2)
            c.settimeout(1)
            c.sendall(head)
            out = b""
            try:
                out = c.recv(4096)
                for f in frames:
                    c.sendall(f)
                if frames:
                    out = c.recv(4096)
            except OSError:
                out = b"" if frames else out
            c.close()
            return out

        hello = b"GET /desiri HTTP/1.1\r\nHost: x\r\nConnection: Upgrade\r\nUpgrade: websocket\r\nSec-WebSocket-Version: 13\r\nSec-WebSocket-Key: " + base64.b64encode(b"0" * 16) + b"\r\n\r\n"
        masked = lambda op, d: bytes([0x80 | op, 0x80 | 126]) + struct.pack(">H", len(d)) + b"\0\0\0\0" + d
        check(b"DESIRI!" in web(hello, masked(2, question())), "the same question through a WebSocket")
        bad = [web(hello, f) for f in (b"\x82\xff" + b"\xff" * 8 + b"\0\0\0\0", b"\x82\x05hello", masked(1, b"text"), masked(2, b"x" * 3000), b"\x02\x81\0\0\0\0x", masked(2, connect))]
        check(not any(b"DESIRI" in b for b in bad), "bad frames end the connection")
        check(b"404" in web(b"GET / HTTP/1.1\r\nHost: x\r\n\r\n"), "a browser finds nothing there")
        good.wait(60)
        after = ask(base)
    honest(f"{LOGS}/wire-honest.log", "through the floods")
    text = open(f"{LOGS}/wire-server.log").read()
    check(after["up"] and "the game stopped" not in text, "the server never stopped")
    check(not re.search(r"\b127\.0\.0\.1\b", text), "no whole address in the log")


def narrow():
    base = 8920
    with Guard() as g:
        g.room_for(2)
        shared_server(g, base, "narrow")
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        s.settimeout(1)
        s.connect(("127.0.0.1", base))
        s.send(question())
        s.send(b"DESIRI+\x01" + s.recv(4096)[16:32])
        s.send(struct.pack(">HHBBHHBBIIIIIIIIII", 0x8fff, 1, 0x82, 0xff, 1, 0, 0xff, 0xff, 1392, 65536, 3, 0, 0, 5000, 2, 2, 7, 0))
        hello, size = b"", 0
        for _ in range(5):
            hello = s.recv(4096)
            o = 4 if hello[0] & 0x80 else 2
            while o < len(hello) and hello[o] & 15 == 1:
                o += 8
            if o < len(hello) and hello[o] & 15 == 3:
                size = struct.unpack(">I", hello[o + 8:o + 12])[0]
                break
        check(size == 1200, f"both ends agree on packets of {size} bytes")
        for go in range(2): # with one in five lost each way, one stay in eight ends by chance: twice running it is no chance
            line = Proxy(base + 9 + go, base, rtt_ms=100, loss_pct=20, biggest=1200)
            line.start()
            g.godot(GAME, f"{LOGS}/narrow.log", SCENE, "--", "--role=honest", f"--at=127.0.0.1:{base + 9 + go}", "--life=25").wait(60)
            line.close()
            r = result(f"{LOGS}/narrow.log")
            if r["here"] and not r["left"]:
                break
            print(f"  --    thrown out, once: {r['left']}")
    longest = max(line.sizes["down"] + line.sizes["up"])
    check(r["here"] and not r["left"] and r.get("snapshots", 0) > 500, f"still in after 25 s: {r.get('snapshots')} snapshots")
    check(longest <= 1200, f"the longest packet {longest}, swallowed {line.too_big}")


def rooms():
    base, key = 8990, Key()
    with Guard() as g:
        g.room_for(6)
        door = Door(g, base, f"{LOGS}/rooms-hostile.log", DESIRI_ROOMS="4", DESIRI_FLOWS_PER_ROOM="4", DESIRI_ROOMS_PER_HOUR="3", DESIRI_WRONG_PER_MINUTE="8",
                    DESIRI_ASKS_PER_SECOND="200", DESIRI_ROOM_UNUSED_SECONDS="30", DESIRI_BLOCK_SECONDS="120")
        a, b, c, d = (Stranger(base, i) for i in (1, 2, 3, 4))
        ticket = a.ticket()
        # who has not proved their address gets no word, and nothing starts
        check(not a.say(a.opening(key, b"\0" * 16)) and not b.say(b.opening(key, ticket)) and door.ask()["rooms"] == 0, "no room for a forged ticket, or for somebody else's")
        good = a.opening(key, ticket)
        bad = [good[:-1], good + b"x", good[:256], b"DESIRI*\x02" + good[8:], good[:32] + b"\0" * 480, good[:32] + b"-----BEGIN PUBLIC KEY-----\nAAAA\n-----END PUBLIC KEY-----\n".ljust(480, b"\0"),
               good[:32] + os.urandom(480), a.opening(Key(1024), ticket)]
        check(not any(a.say(x, 0.2) for x in bad) and door.ask()["rooms"] == 0, "nor for words that are not right")
        how, code = a.open(key)
        answer = a.say(a.opening(key))
        check(how == YES and len(code.split("-", 1)[1]) == 22 and len(answer) in (17, 17 + 256), "a real one is opened, and the answers are shorter than what was asked")
        name, secret = code.split("-", 1)
        # opening many. That was the second already
        how, _ = a.open(key)
        check(how == LATER and door.ask()["rooms"] == 2, "a third from one address: not now")
        [a.say(a.opening(key), 0.05) for _ in range(40)]
        check(door.ask()["rooms"] == 2, "nor with forty tries")
        many = [x.open(key)[0] for x in (b, b, c, d)]
        check(many == [YES, YES, FULL, FULL] and door.ask()["rooms"] == 4 and len(door.rooms()) == 4, "four in all, then it is full, for everybody")
        # guessing. The same answer whether the room is there or not
        said = [c.about(name + "-" + "A" * 22), c.about("00000000-" + secret), c.about(name + "-"), c.about("x" * 100 + "-" + secret)]
        check(said == [NO] * 4, "a wrong secret, and the right one for a room that is not there: the same answer")
        ticket = a.ticket()
        proof = a.key(code, ticket)[24:56]
        check(a.about(code, ticket, proof) == YES and c.about(code, c.ticket(), proof) == NO and c.about(code, ticket, proof) == -1, "a proof that was overheard is worth nothing with another ticket, nor its ticket at another address")
        guesses = [c.about(name + "-" + "B" * 22) for _ in range(12)]
        check(guesses == [NO] * 3 + [LATER] * 9 and c.about(code) == LATER, "after eight wrong ones nothing from there is looked at for a while, right or wrong")
        check(a.about(code) == YES and b.about(code) == YES, "for others it is all the same")
        times = {NO: [], "none": []}
        for i in range(60): # each from an address of its own
            x = Stranger(base, 20 + i)
            t = x.ticket()
            for what, where in ((NO, name), ("none", "00000000")):
                words = (x.key(where + "-" + "C" * 22, t) + b"noncenon").ljust(256, b"\0")
                began = time.perf_counter()
                x.say(words)
                times[what].append(time.perf_counter() - began)
        middle = [sorted(v)[len(v) // 2] * 1e6 for v in times.values()]
        check(abs(middle[0] - middle[1]) < 0.5 * max(middle), f"and as quick for both: {middle[0]:.0f} and {middle[1]:.0f} us")
        # the way in
        hello = bytes.fromhex("8fff0001") + struct.pack(">BBHHBBIIIIIIIIII", 0x82, 0xff, 1, 0, 0xff, 0xff, 1392, 65536, 3, 0, 0, 5000, 2, 2, 7, 0)
        enter = lambda x, words: (x.s.sendto(words, x.to), x.say(hello, 0.5))[1]
        check(not enter(Stranger(base, 5), Stranger(base, 5).key(name + "-" + "D" * 22)) and not enter(Stranger(base, 5), a.key(code)), "a wrong key, or one of another address, opens nothing: ENet's hello gets silence")
        inside = [Stranger(base, 6 + i) for i in range(4)]
        check(all(enter(x, x.key(code)) for x in inside), "four with the right key are let through")
        check(a.about(code) == FULL and not enter(a, a.key(code)), "the fifth is one too many for that room")
        check(d.about(name + "-" + "E" * 22) == NO, "which only those are told who have the secret")
        check(bool(enter(Stranger(base, 5), b"DESIRI+\x01" + Stranger(base, 5).ticket())), "the match everybody shares has its own places")
        for i in range(200):
            inside[0].s.sendto(b"DESIRI+\x01" + os.urandom(16), inside[0].to)
        check(a.about(code) == FULL, "a forged ticket does not take anybody out of their room")
        for x in inside:
            x.s.sendto(bytes.fromhex("8fff0001") + struct.pack(">BBHI", 0x04, 0xff, 9, 0), x.to)
        time.sleep(4)
        check(a.about(code) == YES, "who says goodbye makes room at once")
        # one address, all rooms
        mine = [Stranger(base, 7) for _ in range(9)]
        other = Stranger(base, 7)
        t = other.ticket()
        got = [bool(enter(x, x.key(code, t) if i < 3 else b"DESIRI+\x01" + t)) for i, x in enumerate(mine)]
        check(got == [True] * 6 + [False] * 3, f"six connections from one address, wherever they lead {got}")
        for x in mine[:1]:
            for _ in range(700):
                x.s.sendto(os.urandom(300), x.to)
        time.sleep(0.5)
        check(other.about(code) == -1 and other.ticket() == b"" and a.about(code) == YES, "who floods a room is out everywhere, and nobody else is")
        check(door.until(lambda: door.ask()["rooms"] == 0, 45), "a room nobody comes into does not stay")
        how, _ = a.open(key)
        check(how == YES and a.open(key)[0] == LATER, "three an hour from one address, also when the others are gone")
        time.sleep(1)
        after, text = door.ask(), door.text()
    check(after["up"] and "the game stopped" not in text and "SCRIPT ERROR" not in text, f"the shared match never stopped {after}")
    check(not re.search(r"\b127\.0\.0\.\d+\b", text) and name not in text and secret not in text, "no address, room name or secret in the log")


GUESTS = ["polite", "lead", "lobby_types", "netfox", "server_calls", "huge", "asks_lobby", "flood", "raw", "nested"]


def guests():
    base = 8990
    with Guard() as g:
        g.room_for(4)
        door = Door(g, base, f"{LOGS}/guests-server.log", DESIRI_WARM_ROOM="0", DESIRI_WRONG_PER_MINUTE="600")
        how, code = Stranger(base).open(Key())
        code = "desiri1:home-" + code
        good = g.godot(GAME, f"{LOGS}/guests-leader.log", SCENE, "--", "--role=leader", f"--at=127.0.0.1:{base}", f"--code={code}", "--life=48")
        time.sleep(6)
        g.godot(GAME, f"{LOGS}/guests-bad.log", SCENE, "--", "--role=hostile", f"--at=127.0.0.1:{base}", f"--code={code}", "--attacks=" + ",".join(GUESTS)).wait(80)
        good.wait(70)
        gone = door.until(lambda: door.ask()["in_rooms"] == 0, 35)
        after, server = door.ask(), door.text()
    r = result(f"{LOGS}/guests-leader.log")
    check(r["leads"] and r["lobby"] and not r["left"] and r["map"] == ["city"] and r["bots"] == ["normal"] and r["crew"] == [0],
          f"the one who leads still does, and nothing was changed {r['map']} {r['bots']} {r['crew']} {r['left']}")
    seen = {}
    for l in open(f"{LOGS}/guests-bad.log", errors="replace"):
        if l.startswith("ATTACK "):
            a = json.loads(l[7:])
            seen[a["name"]] = a
    check(set(seen) == set(GUESTS) and all(a["inside"] for a in seen.values()), f"every attack was made from inside the lobby {[n for n in GUESTS if not seen.get(n, {}).get('inside')]}")
    check(seen.get("polite", {}).get("still"), "polite: still welcome")
    for n in GUESTS:
        if n not in ("polite", "huge", "lead"):
            check(n in seen and not seen[n]["still"], f"{n}: put out")
    # the door cuts off "huge", and the game does not hear of that: ENet gives them up after 30 s at most
    check(r["names"] <= 16 and r["most"] <= 3 and gone, f"nobody is in it twice for long, and in the end nobody at all {r['most']}")
    errors = [l for l in server.splitlines() if "SCRIPT ERROR" in l]
    check(not errors and after["up"] and "its game stopped" not in server and "hangs" not in server, f"no script error, and the room never stopped {errors[:3]}")
    check(server.count("\n") < 3000, f"the log stays small: {server.count(chr(10))} lines")


## Which calls a client may make. A new one has to be thought about, and then written here.
CALLS = {"net/session.gd": {"commands"}, "main/game.gd": {"_hello", "_vote", "_ready_to_play", "_here", "_far_now"}, "main/picks.gd": {"_ask", "_dress"}, "main/pings.gd": {"_ask"}, "main/flow.gd": {"_again"}, "main/lobby.gd": {"_hello", "_switch", "_choose", "_move", "_remove", "_start"}, "main/shop.gd": {"_buy", "_sell", "_undo", "_sets"}}


def doors():
    found = {}
    for top, dirs, files in os.walk(GAME):
        dirs[:] = [d for d in dirs if d not in (".godot", "addons", "tests", "build")]
        for f in files:
            if f.endswith(".gd"):
                text = open(os.path.join(top, f)).read()
                for m in re.finditer(r'@rpc\([^)]*"any_peer"[^)]*\)\s*func (\w+)\([^\n]*\n((?:\t[^\n]*\n|\n)+)', text):
                    found.setdefault(os.path.relpath(os.path.join(top, f), GAME), {})[m[1]] = m[2]
                    if m[1] != "commands":
                        check("Session.allow()" in m[2], f"{f} {m[1]} asks Session.allow()")
    check({k: set(v) for k, v in found.items()} == CALLS, f"clients can call only what is listed here: { {k: sorted(v) for k, v in found.items()} }")


if __name__ == "__main__":
    os.makedirs(LOGS, exist_ok=True)
    {"calls": calls, "wire": wire, "narrow": narrow, "rooms": rooms, "guests": guests, "doors": doors}[sys.argv[1]]()
    print(f"\n{len(failures)} failed" if failures else "\nall passed")
    sys.exit(bool(failures))
