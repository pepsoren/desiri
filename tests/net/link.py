#!/usr/bin/env python3
"""The bare line between two machines (net/link.gd) over a small internet of our own, tests/net/houses.py, without the
meeting point and without the game: what kinds of routers it gets through, and what time it adds.

  python3 tests/net/link.py            all kinds, half a minute
"""
import ipaddress, json, os, shutil, subprocess, sys, time
from concurrent.futures import ThreadPoolExecutor
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import houses
from netrig import Guard

GAME = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
LOGS = os.path.join(GAME, ".godot", "net-test-logs")
SCENE = "res://tests/net/link_test.tscn"
STARS = ",".join(f"{a}:3478" for a in houses.STARS)
failures = []


def check(ok, text):
    print(("  ok    " if ok else "  FAIL  ") + text, flush=True)
    if not ok:
        failures.append(text)


def godot(guard, at, name, *args):
    log = open(f"{LOGS}/{name}.log", "w")
    p = subprocess.Popen([*at, "timeout", "60", "godot", "--headless", "--path", GAME, SCENE, "--", *args], stdout=log, stderr=log, stdin=subprocess.DEVNULL,
                         start_new_session=True, preexec_fn=houses._die_with_parent)
    guard.procs.append(p)
    return p


def short(at):
    """As the meeting point writes it: "[2001:db8::1]:5000"."""
    ip, port = at.rsplit(":", 1)
    return f"[{ipaddress.ip_address(ip[1:-1])}]:{port}" if ip[0] == "[" else at


def pair(guard, name, a, b, same=False, stars=STARS):
    """a hosts, b comes. Gives what the guest measured."""
    where = f"{LOGS}/link-{name}"
    shutil.rmtree(where, ignore_errors=True)
    os.makedirs(where)

    def read(what, patience=20):
        end = time.time() + patience
        while time.time() < end:
            if os.path.exists(f"{where}/{what}"):
                return json.load(open(f"{where}/{what}"))
            time.sleep(0.02)
        raise SystemExit(f"{name}: no {what}")

    def say(what, **data):
        json.dump(data, open(f"{where}/{what}~", "w"))
        os.rename(f"{where}/{what}~", f"{where}/{what}")
    ps = [godot(guard, at, f"link-{name}-{role}", f"--role={role}", f"--dir={where}", f"--stars={stars}") for role, at in (("host", a), ("guest", b))]
    found = {r: read(f"{r}.found") for r in ("host", "guest")}
    words = dict(id=os.urandom(8).hex(), token=os.urandom(16).hex(), unsure=[])
    for r, other in (("host", "guest"), ("guest", "host")):
        say(f"{r}.meet", sure=[short(x) for x in found[other]["at"] if same or not x.startswith("192.168.")], **words)
    got = read("guest.result", 40)
    for p in ps:
        p.wait(30)
    got["at"] = found["guest"]["at"]
    print(f"        {name}: {got}  host {found['host']}  guest {found['guest']}")
    return got


if __name__ == "__main__":
    houses.inside()
    os.makedirs(LOGS, exist_ok=True)
    with Guard() as g:
        g.room_for(2)
        net = houses.Net(g)
        home, friend, moody, wide = net.house(computers=2), net.house(), net.house("moody"), net.house("open")
        far = net.house(rtt=60, loss=1)
        carrier = net.house(inside="100.64.0")
        new, new2 = net.house("moody", v6=True), net.house("moody", v6=True)
        h = home.computers[0]
        # first the time it takes, with nothing beside it
        plain = godot(g, h, "link-plain-host", "--role=plain-host", f"--dir={LOGS}")
        time.sleep(1.5)
        godot(g, home.computers[1], "link-plain-guest", "--role=plain-guest", "--at=192.168.1.10", f"--dir={LOGS}").wait(30)
        plain.wait(30)
        bare = json.load(open(f"{LOGS}/plain-guest.result"))
        got = pair(g, "house", h, home.computers[1], True)
        check(got["way"] == "house", "the same house: straight through it")
        check(got["middle"] - bare["middle"] < 4, f"there and back takes {got['middle'] - bare['middle']:.2f} ms more than without it ({bare['middle']} ms, 95 of 100 under {got['slow']} against {bare['slow']})")
        with ThreadPoolExecutor(2) as pool:
            usual, slow, let_in, moods, inner, both_new = (pool.submit(pair, g, *x) for x in (("friendly", h, friend.computers[0]), ("far", h, far.computers[0]),
                                          ("moody-open", wide.computers[0], moody.computers[0]), ("moody", h, moody.computers[0]), ("carrier", h, carrier.computers[0]),
                                          ("v6", new.computers[0], new2.computers[0], False, f"[{houses.STAR6}]:3478,{STARS}")))
        check(usual.result()["way"] == "direct" and usual.result()["after"] < 500, "two usual routers: direct")
        check(slow.result()["way"] == "direct", "60 ms and 1% loss: direct")
        check(inner.result()["way"] == "direct" and not [x for x in inner.result()["at"] if x.startswith("100.")], "one who only has a carrier's address, which is not said: direct")
        check(let_in.result()["way"] == "direct", "a moody router to one that lets everybody in: direct")
        check(both_new.result()["way"] == "direct", "two moody ones, but with IPv6 on both sides: direct")
        check(moods.result()["way"] == "none", "a moody one to a usual one: not this way")
    print(f"\n{len(failures)} failed" if failures else "\nall passed")
    sys.exit(bool(failures))
