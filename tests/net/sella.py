#!/usr/bin/env python3
"""Sella over the network: a server and four scripted clients (two of them Sella, one a crew) on the real map.

  python3 tests/net/sella.py 0      one connection: 0, 100, 200 (both with 3% loss and 15 ms jitter) or far (200 ms, clean)
Without arguments: all four, about 3 minutes. Its ports are its own (PORT_SHIFT, 1700 unless set).
"""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
os.environ.setdefault("PORT_SHIFT", "1700")
import run
from run import check, moving

SCENE = "res://tests/net/sella_net_test.tscn"
FOUR = ["gardener", "rival", "friend", "walker"]  # crews 0 1 0 1
LAG = {"0": (0, 0, 0), "100": (100, 3, 15), "200": (200, 3, 15), "far": (200, 0, 0)}
SPEED, GRAVITY, RADIUS, BODY, TALL = 22.0, 14.0, 0.12, 0.4, 1.8


def lag(which, extra=()):
    rtt, loss, jitter = LAG[which]
    s, cs = run.play(f"sella{which}", FOUR, rtt, loss, jitter, seconds=35, extra=["--fast", *extra], SCENE=SCENE)
    m = moving(cs)
    n, e, x = sum(v[0] for v in m.values()), sum(v[1] for v in m.values()), max(v[2] for v in m.values())
    print(f"\n== Sella, {which}   clients measured {cs[0]['rtt']:.0f} ms, drawn {cs[0]['view_age_ms']:.0f} ms behind")
    t = s["tick_ms"]
    print(f"  server {t['mean']:.2f} ms per tick, p99 {t['p99']:.2f}   per client {s['kbit']['up']} kbit/s up, {s['kbit']['down']} down")
    print(f"  corrections {e} in {n} ticks, biggest {x * 100:.1f} cm   abilities set right {[c['fixes'] for c in cs]}")
    check(not s["errors"], f"no script errors {s['errors'][:3]}")
    sellas = [c for c in cs if c["hero"] == "sella"]
    check(len(sellas) == 2 and sellas[0]["crew"] != sellas[1]["crew"], "a mirror: one Sella a crew")

    happened(s, cs)
    met(s, sellas, loss)
    hopped(s, sellas, loss)
    grown(s, cs, loss)
    bounced(s, cs, loss)

    if loss:
        check(e <= n * 0.015 and x < 1.5, f"no visible pull-back: {e} in {n} ticks, biggest {x * 100:.1f} cm {[c['fixes_log'][:2] for c in cs]}")
    else:
        # that her seed head is torn is the server's word alone: each tear may move her once. A hand's width while
        # she floats, up to a step if it happens while she is still going up
        torn = len(of(s, "seed_torn"))
        check(x < (0.9 if torn else 0.05) and e <= torn + 1, f"no correction but for {torn} tears: {e} in {n} ticks, biggest {x * 100:.1f} cm {[c['fixes_log'][:3] for c in cs]}")


def of(s, ability, player=None):
    return [a for a in s["acts"] if a["ability"] == ability and (player is None or a["player"] == player)]


def happened(s, cs):
    """Every ability was used on the server, and every screen had what it needs to draw it."""
    n = {k: len(of(s, k)) for k in ["sella_pod", "sella_pod_end", "sella_pop", "harvest", "mushroom", "bounce", "seed", "seed_torn", "sella_rain_pop"]}
    print(f"  used {n}")
    check(n["sella_pod"] >= 40 and n["harvest"] >= 5 and n["mushroom"] >= 6 and n["seed"] >= 2 and n["sella_rain_pop"] >= 12, "all four abilities were used")
    check(n["sella_pod_end"] >= n["sella_pod"] * 0.9, f"every pod came down somewhere: {n['sella_pod_end']} of {n['sella_pod']}")
    throwers = [c for c in cs if c["hero"] == "sella"]
    for c in cs:
        # each screen watches its own stretch of the match: of what was thrown inside it, nothing is missing
        heard = missing = 0
        for q in throwers:
            borns = {born for slot, born in c["thrown"] if slot == q["slot"] and born >= 0}
            if not borns:
                continue
            made = [a["tick"] for a in of(s, "sella_pod", q["id"]) if min(borns) <= a["tick"] <= max(borns)]
            heard += sum(t in borns for t in made)
            missing += sum(t not in borns for t in made)
        rained = sum(1 for slot, born in c["thrown"] if born < 0)
        check(heard >= 20 and missing == 0 and rained >= 8, f"{c['role']}: saw {heard} throws leave a hand, missed {missing}, and {rained} of the rain")


def path(start, way, speed, k):
    t = k / 60.0
    return [start[0] + way[0] * speed * t, start[1] + way[1] * speed * t - 0.5 * GRAVITY * t * t, start[2] + way[2] * speed * t]


def through(a, b, feet, radius):
    """Whether the line from a to b passes within `radius` of the upright middle of a body standing at `feet`."""
    for i in range(9):
        p = [a[j] + (b[j] - a[j]) * i / 8 for j in range(3)]
        y = min(max(p[1], feet[1] + 0.35), feet[1] + 0.8)
        if math.dist(p, (feet[0], y, feet[2])) <= radius:
            return True
    return False


def met(s, sellas, loss):
    """Whom a pod went through on the thrower's screen, the server says it hit."""
    seen = counted = 0
    ends = {(a["player"], a["tick"]): a for a in of(s, "sella_hit")}
    for c in sellas:
        drawn = c["drawn"]
        for throw in of(s, "sella_pod", c["id"]):
            born, start, way = throw["tick"], throw["from"], throw["way"]
            victim = None
            hop = min([h["age"] for h in of(s, "sella_hop", c["id"]) if h["tick"] == born], default=100)
            for k in range(1, hop):
                others = drawn.get(str(born + k))
                if others is None:
                    break
                a, b = path(start, way, SPEED, k - 1), path(start, way, SPEED, k)
                if b[1] < -0.2:
                    break
                for who, at in others.items():
                    if through(a, b, at, BODY - 0.1):
                        victim = int(who)
                        break
                if victim:
                    break
            if not victim:
                continue
            seen += 1
            a = ends.get((c["id"], born))
            if a is None or a["direct"] != victim:
                end = [e for e in of(s, "sella_pod_end", c["id"]) if e["tick"] == born]
                print(f"    miss: saw {victim}, server {[(e['met'], e['age'], [round(v, 1) for v in e['at']]) for e in end]} hit {a and a['direct']}, from {[round(v, 1) for v in start]}")
            counted += a is not None and a["direct"] == victim
    check(seen >= 8 and counted >= seen * (0.85 if not loss else 0.75), f"whom a pod met on the thrower's screen, the server says it hit: {counted} of {seen}")


def hopped(s, sellas, loss):
    """A pod that springs off her mushroom does so on her screen where and when it does on the server."""
    n = right = 0
    for c in sellas:
        mine = {born: at for born, at in c["hopped"]}
        for h in of(s, "sella_hop", c["id"]):
            if h["hops"] != 1:
                continue
            n += 1
            at = mine.get(h["tick"])
            right += at is not None and math.dist(at, h["at"]) < 0.4
            if at is None or math.dist(at, h["at"]) >= 0.4:
                print(f"    hop {h['tick']}: server {[round(v, 1) for v in h['at']]}, {c['role']} {at and [round(v, 1) for v in at]}")
    check(n >= 2 and right >= n * (0.85 if not loss else 0.75), f"pods that sprang off her mushroom, the same on her own screen: {right} of {n}")


def grown(s, cs, loss):
    """A pod is the same age and in the same place on every machine."""
    n = right = 0
    for c in cs:
        for key, (lands, x, y, z) in c["pods"].items():
            theirs = s["pods"].get(key)
            if theirs is None:
                continue
            n += 1
            ok = lands == theirs[0] and math.dist((x, y, z), theirs[1:]) < 0.03
            right += ok
            if not ok:
                print(f"    pod {key}: {c['role']} has {lands} {[round(v, 2) for v in (x, y, z)]}, the server {theirs[0]} {[round(v, 2) for v in theirs[1:]]}")
    check(n >= 20 and right == n, f"every pod ripens on the same tick and sits in the same place on every screen: {right} of {n}")


def bounced(s, cs, loss):
    """Whoever is thrown up knows it at once, on the command it happens."""
    server = predicted = 0
    for c in cs:
        server += len(of(s, "bounce", c["id"]))
        predicted += len(c["bounced"])
    check(server >= 8 and abs(predicted - server) <= max(1, server * (0.05 if not loss else 0.12)), f"bounces predicted by whoever bounced: {predicted} of the server's {server}")


def main():
    what = sys.argv[1] if len(sys.argv) > 1 else "all"
    extra = sys.argv[2:]
    for w in LAG if what == "all" else [what]:
        lag(w, extra)
    print(f"\n{len(run.failures)} failed" if run.failures else "\nall passed")
    sys.exit(bool(run.failures))


main()
