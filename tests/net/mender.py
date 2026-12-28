#!/usr/bin/env python3
"""Jubal over the network: a server and four scripted clients (two of them Jubal, one a crew) on the real map.

  python3 tests/net/mender.py 0       one connection: 0 or 200 (with 3% loss and 15 ms jitter)
  python3 tests/net/mender.py late    somebody who leaves and joins again while quills are in people
  python3 tests/net/mender.py poor    a machine that says it can send Pinto without the charge for it
Without arguments: all of them, about 4 minutes. PORT_SHIFT (2600 unless set) lets two run at the same time.
"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
os.environ.setdefault("PORT_SHIFT", "2600")
import run
from run import check, moving

SCENE = "res://tests/net/mender_net_test.tscn"
FOUR = ["keeper", "rival", "friend", "walker"]  # crews 0 1 0 1
LAG = {"0": (0, 0, 0), "200": (200, 3, 15)}
EDGE = 90  # ticks at either end of the measuring where one machine may have heard what another had not yet
QUILL, ULT = "1", "5"
MARK = 0x8000


def of(s, ability, **also):
    return [a for a in s["acts"] if a["ability"] == ability and all(a.get(k) == v for k, v in also.items())]


def inside(s):
    """The stretch of server ticks every machine was measuring for."""
    ticks = [a["tick"] for a in s["acts"]]
    return (min(ticks) + EDGE, max(ticks) - EDGE) if ticks else (0, 0)


def basics(s, cs):
    check(not s["errors"], f"no errors {s['errors'][:3]}")
    print(f"  server tick {s['tick_ms']['mean']:.2f} ms, {s['kbit']['down']} kbit/s down, clients measured {cs[0]['rtt']:.0f} ms round trip")


def leapt(s, cs, loss):
    """His own movement is foreseen: nothing in here moves him but himself."""
    n, e = (sum(v[i] for v in moving(cs).values()) for i in (0, 1))
    first, last = inside(s)
    mine = [c for c in cs if c["hero"] == "mender"]
    leaps = [a for a in of(s, "leap") if first < a["tick"] < last]
    bounds = [a for a in of(s, "bound") if first < a["tick"] < last]
    near = []
    for c in mine:
        own = [a["tick"] for a in of(s, "leap", player=c["id"])]
        near += [(c["role"], t, m) for t, m in c["fixes_log"] if any(-10 <= t - at <= 120 for at in own)]
    worst = max((x[2] for x in near), default=0) * 100
    print(f"  {len(leaps)} leaps, {len(bounds)} thrown on; corrections {e} in {n} ticks, {len(near)} of them in a leap, biggest {worst:.0f} cm")
    check(len(leaps) >= 2 and len(bounds) >= 2, "they leapt and were thrown on")
    check(worst < (60 if loss else 5), f"the leap is not corrected on their own screen {near[:5]}")
    check(e <= n * 0.02, f"few corrections: {e} in {n} ticks")


def landed(s, cs):
    """Every machine knows the tick each run lands at, the server's."""
    first, last = inside(s)
    slots = {c["id"]: c["slot"] for c in cs}
    sent = [f"{slots[a['player']]}:{a['lands']}" for a in of(s, "fetch") if first < a["tick"] < last]
    check(len(sent) >= 2, f"Pinto was sent {len(sent)} times")
    for c in cs:
        if c["role"] == "late":
            continue
        missing = [k for k in sent if k not in c["runs"]]
        check(not missing, f"{c['role']}: every run lands at the server's tick, missing {missing[:3]} of {len(sent)}")
    bursts = of(s, "burst")
    check(all(any(b["tick"] == a["lands"] for a in of(s, "fetch", player=b["player"])) for b in bursts) and bursts,
          f"and bursts on that tick ({len(bursts)})")


def waited(s, cs, loss):
    """A quill that met nobody is back sooner, and on their own machine at the same command as on the server."""
    first, last = inside(s)
    for c in [c for c in cs if c["hero"] == "mender"]:
        theirs = s["readies"].get(str(c["id"]), [])
        mine = c["readies"].get(str(c["id"]), [])
        kinds = {"player": [], "other": []}
        n = right = 0
        odd = []
        for a in of(s, "mender_quill", player=c["id"]):
            if not first < a["tick"] < last - 240:
                continue
            back = next((t for t in theirs if t > a["tick"]), None)
            if back is None:
                continue
            kinds["player" if a["met"] == "player" else "other"].append(back - a["tick"])
            n += 1
            if any(abs(t - back) <= 2 for t in mine):
                right += 1
            else:
                odd.append((a["met"], back, [t for t in mine if abs(t - back) < 90]))
        hit, miss = kinds["player"], kinds["other"]
        print(f"  {c['role']}: ready again after {sorted(set(hit))[:4]} ticks when it stuck, {sorted(set(miss))[:4]} when it did not")
        check(hit and miss and max(miss) < min(hit) - 40, "a missed one is back much sooner")
        check(n >= 2 and right >= n - (1 if loss else 0), f"ready on their own screen on the same command: {right} of {n} {odd[:3]}")


def marked(s, cs):
    """Who has quills in them: what stands on a screen stood on the server a moment before."""
    for c in cs:
        n = right = 0
        friends = enemies = 0
        odd = []
        first, last = inside(s)
        for tick, line in c["seen"].items():
            t = int(tick)
            near = [s["stood"].get(str(t + d)) for d in range(-40, 13)]
            near = [x for x in near if x is not None]
            if not near or not first < t < last:
                continue
            n += 1
            if line in near:
                right += 1
            else:
                odd.append((t, line, s["stood"].get(tick)))
            parts = [p.split(":") for p in line.split()]
            friends += any(p[1] == QUILL for p in parts)
            enemies += any(p[1] == ULT and int(p[2]) & MARK for p in parts)
        check(n >= 20 and right >= n * 0.96, f"{c['role']}: the quills stand as the server has them, {right} of {n} {odd[:3]}")
        check(friends > 0 and enemies > 0, f"{c['role']}: saw them in friends ({friends}) and enemies ({enemies})")


def lag(which):
    rtt, loss, jitter = LAG[which]
    s, cs = run.play(f"mender-{which}", FOUR, rtt, loss, jitter, seconds=45, extra=["--fast"], SCENE=SCENE)
    print(f"\n== {which} ms")
    basics(s, cs)
    leapt(s, cs, loss)
    landed(s, cs)
    waited(s, cs, loss)
    marked(s, cs)


def late():
    run.swapped = lambda *_: []  # they come back under other names
    s, cs = run.play("mender-late", [*FOUR, "late"], 100, 0, 0, seconds=45, extra=["--fast"], SCENE=SCENE)
    who = next(c for c in cs if c["role"] == "late")
    print(f"\n== somebody who came {who.get('came', 0)} times")
    basics(s, cs)
    check(who.get("came", 0) >= 6, "they left and joined again")
    marked(s, [who])


def poor():
    s, cs = run.play("mender-poor", ["keeper", "walker"], 100, 0, 0, seconds=20, extra=["--fast", "--cheat=poor"], SCENE=SCENE)
    print("\n== a machine that says it can send Pinto")
    basics(s, cs)
    him = next(c for c in cs if c["hero"] == "mender")
    check(him.get("tried", 0) >= 100, "it pressed")
    check(not of(s, "fetch") and not of(s, "burst"), "and Pinto never went")


def main():
    what = sys.argv[1] if len(sys.argv) > 1 else "all"
    for w in [*LAG, "late", "poor"] if what == "all" else [what]:
        lag(w) if w in LAG else late() if w == "late" else poor()
    print(f"\n{len(run.failures)} failed" if run.failures else "\nall passed")
    sys.exit(bool(run.failures))


main()
