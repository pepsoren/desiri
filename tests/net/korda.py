#!/usr/bin/env python3
"""Korda over the network: a server and four scripted clients (two of them Korda, one a crew) on the real map.

  python3 tests/net/korda.py 0      one connection: 0, 100, 200 (both with 3% loss and 15 ms jitter) or far (200 ms, clean)
Without arguments: all four, about 3 minutes. Its ports are its own (PORT_SHIFT, 2300 unless set).
"""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
os.environ.setdefault("PORT_SHIFT", "2300")
import run
from run import check, moving

SCENE = "res://tests/net/korda_net_test.tscn"
FOUR = ["keeper", "rival", "friend", "walker"]  # crews 0 1 0 1
LAG = {"0": (0, 0, 0), "100": (100, 3, 15), "200": (200, 3, 15), "far": (200, 0, 0)}
EDGE = 90  # ticks at either end of the measuring where one machine may have heard what another had not yet

PROXIES = []
_Proxy = run.Proxy


class Kept(_Proxy):
    def __init__(self, *a, **k):
        super().__init__(*a, **k)
        PROXIES.append(self)


run.Proxy = Kept


def of(s, ability, player=None, **also):
    return [a for a in s["acts"] if a["ability"] == ability and (player is None or a["player"] == player)
            and all(a.get(k) == v for k, v in also.items())]


def inside(s):
    """The stretch of server ticks every machine was measuring for."""
    ticks = [a["tick"] for a in s["acts"]]
    return (min(ticks) + EDGE, max(ticks) - EDGE) if ticks else (0, 0)


def lag(which, extra=()):
    rtt, loss, jitter = LAG[which]
    PROXIES.clear()
    s, cs = run.play(f"korda{which}", FOUR, rtt, loss, jitter, seconds=40, extra=["--fast", *extra], SCENE=SCENE)
    m = moving(cs)
    n, e = sum(v[0] for v in m.values()), sum(v[1] for v in m.values())
    print(f"\n== Korda, {which}   clients measured {cs[0]['rtt']:.0f} ms, drawn {cs[0]['view_age_ms']:.0f} ms behind")
    t = s["tick_ms"]
    print(f"  server {t['mean']:.2f} ms per tick, p99 {t['p99']:.2f}   per client {s['kbit']['up']} kbit/s up, {s['kbit']['down']} down")
    check(not s["errors"], f"no script errors {s['errors'][:3]}")
    kordas = [c for c in cs if c["hero"] == "korda"]
    check(len(kordas) == 2 and kordas[0]["crew"] != kordas[1]["crew"], "a mirror: one Korda a crew")
    biggest = max(max(p.sizes[w], default=0) for p in PROXIES for w in p.sizes)
    check(biggest <= 1200, f"no packet over 1200 bytes: the biggest {biggest}")
    used(s)
    turned(s, kordas, loss)
    fired(s, kordas, loss)
    drawn(s, cs)
    heard(s, cs, loss)
    pulled(s, cs, kordas, loss, n, e)


def used(s):
    n = {k: len(of(s, k)) for k in ["needle", "lash", "flip", "tie", "loop", "catch", "playback", "mark", "echo", "reel", "grey"]}
    print(f"  used {n}")
    check(n["needle"] >= 60 and n["lash"] >= 15 and n["flip"] >= 6 and n["loop"] >= 2 and n["playback"] >= 4 and n["reel"] >= 2
          and min(n[k] for k in ["tie", "catch", "mark", "echo", "grey"]) >= 1, "both sides and all they have were used")


def turned(s, kordas, loss):
    """The side changes on a Korda's own machine on the very command it does on the server."""
    first, last = inside(s)
    for c in kordas:
        flips = {a["tick"] + 0: a["far"] for a in of(s, "flip", c["id"])}
        reels = [a["tick"] + 90 for a in of(s, "reel", c["id"])] # it turns them over as the wind-up ends
        mine = {t: bool(side) for t, side in c["sides"]}
        # a flip lands on the command its wind-up ends; either machine names that command
        said = [(t, far) for t, far in flips.items() if first < t < last]
        right = sum(any(abs(t - q) <= 1 and mine[q] == far for q in mine) for t, far in said)
        check(len(said) >= 3 and right >= len(said) - (1 if loss else 0), f"{c['role']}: {right} of {len(said)} flips turned over on their own machine on the same command")
        # nothing else turns them over but the last reel, and death
        odd = [t for t in mine if first < t < last and mine[t] and not any(abs(t - q) <= 2 for q in [*flips, *reels])]
        check(not odd, f"{c['role']}: never on the far side without a flip or the reel {odd[:4]}")


def fired(s, kordas, loss):
    """What leaves their hand on their own screen is what the server fires: the same command, the same side."""
    first, last = inside(s)
    for c in kordas:
        mine = {int(t): v for t, v in c["shots"].items()}
        theirs = {a["tick"]: (70.0 if a["ability"] == "needle" else 45.0) for a in s["acts"]
                  if a["player"] == c["id"] and a["ability"] in ("needle", "lash", "playback")}
        for a in of(s, "playback", c["id"]):
            theirs[a["tick"]] = 40.0
        want = [t for t in theirs if mine and max(first, min(mine) + 30) < t < min(last, max(mine))] # its own stretch
        got = sum(mine.get(t) == theirs[t] for t in want)
        wrong = [(t, mine[t], theirs[t]) for t in want if t in mine and mine[t] != theirs[t]]
        missed = sorted(t for t in want if t not in mine)
        if missed:
            near = [(a["ability"], a["tick"]) for a in s["acts"] if a["player"] == c["id"] and a["ability"] in ("flip", "reel", "loop", "mark")
                    or a.get("victim") == c["id"] and a["ability"] in ("tie", "catch") or c["id"] in a.get("pushed", [])]
            print(f"    {c['role']} drew nothing at {missed[:12]}; {[x for x in near if any(abs(x[1] - t) < 60 for t in missed)][:12]}")
        check(len(want) >= 40 and got >= len(want) * (0.95 if loss else 0.99) and not wrong,
              f"{c['role']}: {got} of {len(want)} shots the same on their own screen, never the other side's weapon {wrong[:3]}")


def drawn(s, cs):
    """The machine, the echo and the dome stand in the same place on every screen."""
    for kind, what in [("loop", "Loop"), ("echo", "echo"), ("dome", "dome")]:
        n = right = 0
        for c in cs:
            for key, (lands, x, y, z, extra) in c["things"].items():
                theirs = s["things"].get(key)
                if theirs is None or not key.endswith(kind):
                    continue
                n += 1
                ok = lands == theirs[0] and math.dist((x, y, z), theirs[1:4]) < 0.05 and extra == theirs[4]
                right += ok
                if not ok:
                    print(f"    {key}: {c['role']} has {lands} {[round(v, 2) for v in (x, y, z)]} {extra}, the server {theirs}")
        check(n >= 3 and right == n, f"every {what} the same on every screen: {right} of {n}")


def heard(s, cs, loss):
    """The grey reaches whom it should and nobody else; a tie shows a person only to the other crew."""
    greys = 0
    for c in cs:
        meant = len(of(s, "grey", c["id"]))
        got = c["told"].get("korda_grey", 0)
        greys += got
        check(abs(got - meant) <= (1 if loss else 0), f"{c['role']}: told to see grey {got} times of the server's {meant}")
        check(not set(c["shown"]) & set(c["mates"]), f"{c['role']}: shown nobody of their own crew {c['shown']} {c['mates']}")
    tied = [c for c in cs if of(s, "tie", c["id"])]
    check(tied and all(c["shown"] for c in tied), "who ties somebody sees their outline")
    check(greys >= 1, "somebody saw grey")


def pulled(s, cs, kordas, loss, n, e):
    """Nothing Korda does of their own pulls them back: what corrections there are come from what the server
    alone decides (a shove, a catch, a tie's slow) and from nothing else."""
    biggest = worst = 0
    loose = []
    for c in cs:
        done_to = [a["tick"] for a in s["acts"] if a["ability"] in ("tie", "catch") and a.get("victim") == c["id"] or c["id"] in a.get("pushed", [])
                   or a["ability"] == "catch" and a.get("player") == c["id"] and False]
        done_to += [a["tick"] + a["lasts"] for a in of(s, "tie") if a["victim"] == c["id"]]
        for tick, m in c["fixes_log"]:
            worst = max(worst, m)
            if not any(-12 <= tick - t <= 75 for t in done_to):
                loose.append((c["role"], tick, m))
                biggest = max(biggest, m)
    print(f"  corrections {e} in {n} ticks, biggest {worst * 100:.1f} cm; {len(loose)} of them not from anything done to them, biggest {biggest * 100:.1f} cm   abilities set right {[c['fixes'] for c in cs]}")
    check(e <= n * 0.015, f"few corrections: {e} in {n} ticks")
    if loss:
        check(biggest < 1.2, f"no visible pull-back of their own making: biggest {biggest * 100:.1f} cm {loose[:4]}")
    else:
        check(biggest < 0.12, f"on a clean line nothing of their own corrects them: {loose[:5]}")


def main():
    what = sys.argv[1] if len(sys.argv) > 1 else "all"
    extra = sys.argv[2:]
    for w in LAG if what == "all" else [what]:
        lag(w, extra)
    print(f"\n{len(run.failures)} failed" if run.failures else "\nall passed")
    sys.exit(bool(run.failures))


main()
