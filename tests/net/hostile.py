#!/usr/bin/env python3
"""The shared server against people who mean harm: deploy/front and a game server on this machine, one honest
player on it all the time, and attackers. Needs build/front (deploy/build.sh front).

  python3 tests/net/hostile.py calls     from inside the game: forbidden calls, wrong types, floods, bad names
  python3 tests/net/hostile.py wire      from outside: junk, forged tickets, thousands of connections, WebSockets
  python3 tests/net/hostile.py narrow    a line that swallows packets over 1200 bytes and loses one in five of the rest
  python3 tests/net/hostile.py doors     every rpc a client may call asks Session.allow() first
"""
import base64, json, os, re, socket, struct, subprocess, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from netrig import Guard, Proxy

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
           "small", "raw", "lengths", "nested", "paths", "spawn", "mute", "shop"]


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
        line = Proxy(base + 9, base, rtt_ms=100, loss_pct=20, biggest=1200)
        line.start()
        g.godot(GAME, f"{LOGS}/narrow.log", SCENE, "--", "--role=honest", f"--at=127.0.0.1:{base + 9}", "--life=25").wait(60)
        line.close()
    r = result(f"{LOGS}/narrow.log")
    longest = max(line.sizes["down"] + line.sizes["up"])
    check(r["here"] and not r["left"] and r.get("snapshots", 0) > 500, f"still in after 25 s: {r.get('snapshots')} snapshots")
    check(longest <= 1200, f"the longest packet {longest}, swallowed {line.too_big}")


## Which calls a client may make. A new one has to be thought about, and then written here.
CALLS = {"net/session.gd": {"commands"}, "main/game.gd": {"_hello", "_vote", "_ready_to_play"}, "main/picks.gd": {"_ask"}, "main/flow.gd": {"_again"}, "main/lobby.gd": {"_hello", "_switch"}, "main/shop.gd": {"_buy", "_sell", "_undo", "_sets"}}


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
    {"calls": calls, "wire": wire, "narrow": narrow, "doors": doors}[sys.argv[1]]()
    print(f"\n{len(failures)} failed" if failures else "\nall passed")
    sys.exit(bool(failures))
