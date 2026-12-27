#!/usr/bin/env python3
"""Morra over the network: a server and four scripted clients (a Morra on each crew, a friend, a gunner) on the
real map with a bad connection between them.

  python3 tests/net/morra.py 0      no delay
  python3 tests/net/morra.py 100    100 ms
  python3 tests/net/morra.py bad    100 ms, 3% loss, 15 ms jitter
Without arguments: all three, about two minutes. Ports are picked free, so it can run beside other tests.
"""
import math, os, random, socket, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import run
from run import check

SCENE = "res://tests/net/morra_test.tscn"
ROLES = ["morra", "rival", "friend", "shooter"]  # crews 0 1 0 1
LAG = {"0": (0, 0, 0), "100": (100, 0, 0), "bad": (100, 3, 15)}


def free_ports():
    """A pair of UDP ports nobody has: the server's and the proxy's."""
    r = random.SystemRandom()
    for _ in range(200):
        port = r.randrange(21000, 29000, 2)
        try:
            for p in (port, port + 1):
                with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
                    s.bind(("0.0.0.0", p))
            return port
        except OSError:
            pass
    raise SystemExit("no free ports")


def flat(a, b):
    return math.dist(a[:3], b[:3])


def lag(which, extra=()):
    rtt, loss, jitter = LAG[which]
    run.SERVER = free_ports()
    run.PROXY = run.SERVER + 1
    s, cs = run.play(f"morra{which}", ROLES, rtt, loss, jitter, seconds=30, extra=["--fast", "--charged", "--mortal", *extra], SCENE=SCENE)
    print(f"\n== Morra on both crews, {which}   clients measured {cs[0]['rtt']:.0f} ms, others drawn {cs[0]['view_age_ms']:.0f} ms behind")
    t = s["tick_ms"]
    print(f"  server {t['mean']:.2f} ms per tick, p99 {t['p99']:.2f}   per client {s['kbit']['up']} kbit/s up, {s['kbit']['down']} down   {s['counts']}")
    print(f"  used: {s['uses']}")
    check(not s["errors"], f"no script errors {s['errors'][:3]}")
    morras = [c for c in cs if c["role"] in ("morra", "rival")]
    rides = sum(c["rides"] for c in morras)
    ridden = sum(c["ridden"] for c in morras)
    print(f"  rides {[c['rides'] for c in morras]} ({ridden / 60:.0f} s on the line, up to {max(c['highest'] for c in morras):.1f} m)   stakes {[c['stakes'] for c in morras]}   cloth {[c['cloths'] for c in morras]}")
    check(rides >= 5 and ridden > 300 and max(c["highest"] for c in morras) > 2.8 and s["uses"].get("staked", 0) >= 4
          and s["uses"].get("reel", 0) >= 3 and s["uses"].get("cloth", 0) >= 1, "Ride, Stake, reeling and Full cloth were all used")
    n = sum(sum(c["ticks"].values()) for c in morras)
    sizes = [m for c in morras for v in c["corrections"].values() for m in v]
    e, x = len(sizes), max(sizes or [0])
    fixes = [c["fixes"] for c in morras]
    print(f"  corrections of the two Morras {e} in {n} ticks, biggest {x * 100:.1f} cm   abilities set right {fixes}")
    if loss:
        check(e <= n * 0.01 and x < 0.6, f"Ride all but agrees with the server on a bad link: {e} corrections in {n}, biggest {x * 100:.1f} cm {[f for c in morras for f in c['fixes_log']][:4]}")
    else:
        check(e == 0, f"Ride agrees with the server, nobody is pulled back: {e} corrections, biggest {x * 100:.1f} cm {[f for c in morras for f in c['fixes_log']][:4]}")

    # where the kite is seen, against where the server had it
    same, late, modes, looks = [], [], 0, 0
    for c in cs:
        for at, clock, px, py, pz, mode, slot in c["kite_seen"]:
            truth = s["kite_truth"].get(str(slot), {})
            a, b = truth.get(str(int(at))), truth.get(str(int(at) + 1))
            now = truth.get(str(int(clock)))
            if not a or not b or not now or flat(a, b) > 1.0:  # a new one was made there
                continue
            f = at - int(at)
            then = [a[i] + (b[i] - a[i]) * f for i in range(3)]
            looks += 1
            same.append(flat(then, (px, py, pz)))
            late.append(flat(now, (px, py, pz)))
            modes += mode in (a[3], b[3])
    same.sort()
    late.sort()
    pick = lambda l, q: l[int((len(l) - 1) * q)] * 100 if l else 0
    print(f"  the kite on screen, {looks} looks: against the server at the moment drawn, median {pick(same, .5):.1f} cm, 99% {pick(same, .99):.1f}, worst {pick(same, 1):.1f}")
    print(f"      against the server right then (drawn in the past like everyone): median {pick(late, .5):.0f} cm, 99% {pick(late, .99):.0f}, worst {pick(late, 1):.0f}")
    check(looks > 300 and pick(same, .99) < (3 if not loss else 15), "the kite is drawn where the server had it at that moment")
    check(pick(late, .99) < (150 if loss else 110), "and never far from where it is now") # hurrying at 6 m/s, 200 ms is 1.2 m
    check(modes >= looks * 0.99, f"in the same state: {modes} of {looks}")

    # what was hit and healed is the server's word
    for c in cs:
        landed = s["landed"].get(str(c["id"]), 0)
        if c["role"] in ("morra", "rival"):
            fired = s["fired"].get(str(c["id"]), 0)
            print(f"  {c['role']}: {fired} bolts on the server, {landed} met somebody or something, {c['hits']} hit markers")
            check(fired > 30 and abs(c["hits"] - landed) <= 2, f"{c['role']}'s hit markers are the server's hits, {c['hits']} for {landed}")
        truth = s["health_truth"].get(str(c["id"]), {})
        wrong = [(tick, h) for tick, h in c["health_seen"] if not any(truth.get(str(k)) == h for k in range(tick - 90, tick + 3))]
        rises = sum(1 for a, b in zip(c["health_seen"], c["health_seen"][1:]) if 0 < b[1] - a[1] < 10)
        check(len(wrong) <= (0 if not loss else 2), f"{c['role']}'s health is only ever what the server had ({len(c['health_seen'])} changes, {rises} small rises) {wrong[:3]}")
        if c["role"] in ("morra", "friend"):
            total_up = sum(b[1] - a[1] for a, b in zip(c["health_seen"], c["health_seen"][1:]) if 0 < b[1] - a[1] < 40)
            print(f"  {c['role']}: {total_up} health given back in small steps")
            check(total_up > 30, f"{c['role']} was healed by the kite ({total_up} health in {rises} steps)")
    for c in cs:
        mine = {key for key in s["bolts"] if s["slots"].get(str(c["id"])) == int(key.split(":")[0])}
        others = set(s["bolts"]) - mine
        heard = len(others & set(c["bolts_heard"]))
        check(others and heard >= len(others) * (0.97 if not loss else 0.9) - 2, f"{c['role']} was told of {heard} of the {len(others)} bolts of others")


def main():
    for w in [sys.argv[1]] if len(sys.argv) > 1 else LAG:
        lag(w, sys.argv[2:])
    print(f"\n{len(run.failures)} failed" if run.failures else "\nall passed")
    sys.exit(bool(run.failures))


main()
