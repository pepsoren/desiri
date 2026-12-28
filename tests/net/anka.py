#!/usr/bin/env python3
"""Anka over the network: a server and four scripted clients (two of them Anka, one a crew) on the real map.

  python3 tests/net/anka.py 0       one connection: 0, 100, 200 (both with 3% loss and 15 ms jitter) or far (200 ms, clean)
  python3 tests/net/anka.py poor    a machine that says she can restart without the charge for it
  python3 tests/net/anka.py late    the same, long after the four seconds are over
  python3 tests/net/anka.py joiner  somebody who leaves and joins again while others lie there
Without arguments: all of them, about 5 minutes. PORT_SHIFT (2400 unless set) lets two run at the same time.
"""
import sys, os, statistics
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
os.environ.setdefault("PORT_SHIFT", "2400")
import run
from run import check, moving

SCENE = "res://tests/net/anka_net_test.tscn"
FOUR = ["keeper", "rival", "friend", "walker"]  # crews 0 1 0 1
LAG = {"0": (0, 0, 0), "100": (100, 3, 15), "200": (200, 3, 15), "far": (200, 0, 0)}
EDGE = 90  # ticks at either end of the measuring where one machine may have heard what another had not yet
GAP = 1.15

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


def basics(s, cs):
    t = s["tick_ms"]
    print(f"  server {t['mean']:.2f} ms per tick, p99 {t['p99']:.2f}   per client {s['kbit']['up']} kbit/s up, {s['kbit']['down']} down")
    check(not s["errors"], f"no script errors {s['errors'][:3]}")
    biggest = max(max(p.sizes[w], default=0) for p in PROXIES for w in p.sizes)
    check(biggest <= 1200, f"no packet over 1200 bytes: the biggest {biggest}")


def lag(which):
    rtt, loss, jitter = LAG[which]
    PROXIES.clear()
    s, cs = run.play(f"anka{which}", FOUR, rtt, loss, jitter, seconds=60, extra=["--fast"], SCENE=SCENE)
    print(f"\n== Anka, {which}   clients measured {cs[0]['rtt']:.0f} ms, drawn {cs[0]['view_age_ms']:.0f} ms behind")
    basics(s, cs)
    ankas = [c for c in cs if c["hero"] == "anka"]
    check(len(ankas) == 2 and ankas[0]["crew"] != ankas[1]["crew"], "a mirror: one Anka a crew")
    n = {k: len(of(s, k)) for k in ["caught", "scrap", "charge", "grab", "slam", "aside", "restart", "rise"]}
    print(f"  used {n}")
    check(n["caught"] >= 10 and n["scrap"] >= 4 and n["charge"] >= 5 and n["grab"] >= 3 and n["rise"] >= 2, "all she has was used")
    rose(s, ankas)
    lying(s, cs)
    caught(s, [c for c in cs if c["hero"] != "anka"], loss)
    together(s, cs, loss)
    pulled(s, cs, loss)


def rose(s, ankas):
    """She gets up on her own machine on the very command she does on the server, with the same life."""
    first, last = inside(s)
    n = right = 0
    for c in ankas:
        mine = {u[0]: u[1] for u in c["ups"]}
        for a in of(s, "rise", c["id"]):
            if first < a["tick"] < last:
                n += 1
                right += mine.get(a["tick"]) == a["life"]
                if mine.get(a["tick"]) != a["life"]:
                    print(f"    {c['role']}: up at {a['tick']} life {a['life']}, on their own machine {[u for u in c['ups'] if abs(u[0] - a['tick']) < 60]}")
        early = [u for u in c["ups"] if first < u[0] < last and not any(abs(u[0] - a["tick"]) <= 1 for a in of(s, "rise", c["id"]))
                 and any(-130 < u[0] - a["tick"] < 110 for a in of(s, "restart", c["id"]))]
        check(not early, f"{c['role']}: never up before she was {early[:3]}")
    check(n >= 2 and right == n, f"up on their own machine on the same command, in the same life: {right} of {n}")
    check(all(a["health"] == 240 for a in of(s, "rise")), f"with 240 health {[a['health'] for a in of(s, 'rise')]}")


def lying(s, cs, least=100):
    """Everybody sees at each server tick whether she lies there, can get up, is about to, or stands."""
    n = right = 0
    odd = []
    kinds = set()
    for c in cs:
        for key, down in c["seen_downs"].items():
            tick, slot = key.split(":")
            near = [s["downs"].get(f"{int(tick) + d}:{slot}") for d in (0, 1, -1)] # one lost packet is bridged
            if near[0] is None:
                continue
            n += 1
            kinds.add(down)
            if down in near:
                right += 1
            else:
                odd.append((c["role"], key, down, near))
    check(n >= least and right >= n * 0.985 and kinds == {0, 1, 2, 3} or n >= least and right >= n * 0.985 and kinds >= {0, 1, 2},
          f"others see her lie there, get up and stand as the server has it: {right} of {n} {odd[:3]}")


def caught(s, guns, loss):
    """What goes into the hammer on the shooter's own screen is what the server lets it take."""
    n = right = 0
    first, last = inside(s)
    swapped = {}
    for c in guns:
        theirs = {int(t): v for t, v in s["stops"].get(str(c["id"]), {}).items()}
        for t, mine in c["own_stops"].items():
            t = int(t)
            if t not in theirs or not first < t < last or "magnet" not in (mine, theirs[t]):
                continue
            n += 1
            right += mine == theirs[t]
            if mine != theirs[t]:
                swapped[(mine, theirs[t])] = swapped.get((mine, theirs[t]), 0) + 1
    check(n >= 10 and right >= n * 0.9, f"shots into the magnet, the same on the shooter's screen: {right} of {n}   else (screen, server): {swapped}")


def together(s, cs, loss):
    """The two of a charge are drawn one before the other on both their screens."""
    for hers, name in [(1, "her own"), (0, "the carried one's")]:
        off = [p for c in cs for p in c["pairs"] if p[3] == hers]
        if not off:
            check(False, f"on {name} screen: nothing was drawn together")
            continue
        along = sorted(p[1] for p in off)
        beside = sorted(p[2] for p in off)
        good = sum(abs(p[1] - GAP) < 0.35 and p[2] < 0.35 for p in off) / len(off)
        print(f"  on {name} screen {len(off)} frames: {statistics.median(along):.2f} m before her ({along[0]:.2f} to {along[-1]:.2f}), beside at most {beside[-1]:.2f}")
        check(good >= 0.9, f"on {name} screen they are together: {good * 100:.0f}% of the frames")
    grabs = of(s, "grab")
    starts = [h for c in cs if c["hero"] == "anka" for h in c["held_starts"]]
    first, last = inside(s)
    held = [g for g in grabs if first < g["tick"] < last]
    print(f"  fastest drawn: the other one {[round(c['steps'][0], 1) for c in cs]} m/s; {len(starts)} times taken along on a screen, {len(grabs)} by the server")


def pulled(s, cs, loss):
    """Only what others do to them corrects anybody, and she herself runs as she foresaw it."""
    n, e = (sum(v[i] for v in moving(cs).values()) for i in (0, 1))
    loose, done, hard = [], [], []
    s = dict(s, acts=s["before"] + s["acts"])
    for c in cs:
        me = c["id"]
        to = [a["tick"] for a in s["acts"] if a["ability"] in ("grab", "aside", "slam", "charge_end") and (a.get("victim") == me or a.get("carried") == me)
              or a["ability"] in ("scrap", "rise") and me in (a.get("hit") or [])]
        # the one she carries met a wall she would have passed: only the server can know
        to += [a["tick"] for a in of(s, "slam", me) if a["victim"]]
        own = [a["tick"] for a in s["acts"] if a["ability"] in ("grab", "slam", "charge_end") and a["player"] == me]
        for tick, m in c["fixes_log"]:
            if any(-15 <= tick - t <= 75 for t in to):
                done.append(m)
            elif any(-50 <= tick - t <= 30 for t in own):
                hard.append((c["role"], tick, m))
            else:
                loose.append((c["role"], tick, m))
    top = lambda l: max([x[2] if isinstance(x, tuple) else x for x in l], default=0) * 100
    print(f"  corrections {e} in {n} ticks: {len(done)} by what was done to them, biggest {top(done):.0f} cm; {len(hard)} in her own charge, {top(hard):.0f} cm; "
          f"{len(loose)} others, {top(loose):.0f} cm   abilities set right {[c['fixes'] for c in cs]}")
    check(e <= n * 0.02, f"few corrections: {e} in {n} ticks")
    check(top(hard) < (120 if loss else 12), f"her own charge is not pulled about: {hard[:5]}")
    check(top(loose) < (120 if loss else 12), f"nothing else corrects anybody: {loose[:5]}")


def cheat(which):
    PROXIES.clear()
    s, cs = run.play(f"anka-{which}", ["keeper", "walker"], 100, 0, 0, seconds=45, extra=["--fast", f"--cheat={which}"], SCENE=SCENE)
    print(f"\n== a machine that says she can: {which}")
    basics(s, cs)
    her = next(c for c in cs if c["hero"] == "anka")
    deaths = [d for d in s["deaths"] if d[0] == her["id"]]
    print(f"  she died {len(deaths)} times, tried on {her.get('tried', 0)} commands; the server says {[(a['ability'], a['tick']) for a in s['acts'] if a['ability'] in ('restart', 'rise')]}")
    check(len(deaths) >= 2 and her.get("tried", 0) >= 20, "she died and pressed")
    check(not of(s, "restart") and not of(s, "rise"), "and never got up by it")
    downs = [(int(k.split(":")[0]), v) for k, v in s["downs"].items()]
    lay = [t for t, v in downs if v == 3 or v == 1]
    check(not any(v == 2 for _, v in downs), "nobody was shown her getting up")
    runs, start = [], None
    for t, v in sorted(downs):
        if v and start is None:
            start = t
        elif not v and start is not None:
            runs.append(t - start)
            start = None
    check(runs and all(350 <= r <= 370 for r in runs[1:] or runs), f"she lay there the usual six seconds {runs}")


def joiner():
    PROXIES.clear()
    run.swapped = lambda *_: [] # they come back under other names
    s, cs = run.play("anka-joiner", ["keeper", "rival", "friend", "walker", "late"], 100, 0, 0, seconds=40, extra=["--fast"], SCENE=SCENE)
    late = next(c for c in cs if c["role"] == "late")
    print(f"\n== somebody who came {late.get('came', 0)} times")
    basics(s, cs)
    check(late.get("came", 0) >= 6, "they left and joined again")
    lying(s, [late])


def main():
    what = sys.argv[1] if len(sys.argv) > 1 else "all"
    for w in [*LAG, "poor", "late", "joiner"] if what == "all" else [what]:
        lag(w) if w in LAG else joiner() if w == "joiner" else cheat(w)
    print(f"\n{len(run.failures)} failed" if run.failures else "\nall passed")
    sys.exit(bool(run.failures))


main()
