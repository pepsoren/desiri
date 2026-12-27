#!/usr/bin/env python3
"""Azza over the network: a server and four scripted clients (two of them Azza, one a crew) on the real map.

  python3 tests/net/azza.py 0      one connection: 0, 100, 200 (both with 3% loss and 15 ms jitter) or far (200 ms, clean)
Without arguments: all four, about 3 minutes. Its ports are its own (PORT_SHIFT, 640 unless set).
"""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
os.environ.setdefault("PORT_SHIFT", "640")
import run
from run import check, moving

SCENE = "res://tests/net/azza_net_test.tscn"
FOUR = ["caster", "rival", "friend", "walker"]  # crews 0 1 0 1
LAG = {"0": (0, 0, 0), "100": (100, 3, 15), "200": (200, 3, 15), "far": (200, 0, 0)}
BALL, BALL_REACH, BODY, TALL = 34.0, 40.0, 0.4, 1.8


def lag(which, extra=()):
    rtt, loss, jitter = LAG[which]
    s, cs = run.play(f"azza{which}", FOUR, rtt, loss, jitter, seconds=35, extra=["--fast", *extra], SCENE=SCENE)
    m = moving(cs)
    n, e, x = sum(v[0] for v in m.values()), sum(v[1] for v in m.values()), max(v[2] for v in m.values())
    print(f"\n== Azza, {which}   clients measured {cs[0]['rtt']:.0f} ms, drawn {cs[0]['view_age_ms']:.0f} ms behind")
    t = s["tick_ms"]
    print(f"  server {t['mean']:.2f} ms per tick, p99 {t['p99']:.2f}   per client {s['kbit']['up']} kbit/s up, {s['kbit']['down']} down")
    print(f"  corrections {e} in {n} ticks, biggest {x * 100:.1f} cm   abilities set right {[c['fixes'] for c in cs]}")
    check(not s["errors"], f"no script errors {s['errors'][:3]}")
    azzas = [c for c in cs if c["hero"] == "azza"]
    check(len(azzas) == 2 and azzas[0]["crew"] != azzas[1]["crew"], "a mirror: one Azza a crew")

    happened(s, cs, azzas)
    balls(s, azzas, loss)
    early(s, azzas, loss)
    frosted(s, azzas, loss)

    if loss:
        check(e <= n * 0.012 and x < 1.0, f"no visible pull-back: {e} in {n} ticks, biggest {x * 100:.1f} cm {[c['fixes_log'][:2] for c in cs]}")
    else:
        check(x < 0.02 and e == 0, f"no correction at all: {e} in {n} ticks, biggest {x * 100:.1f} cm {[c['fixes_log'][:2] for c in cs]}")


def of(s, ability, player=None):
    return [a for a in s["acts"] if a["ability"] == ability and (player is None or a["player"] == player)]


def happened(s, cs, azzas):
    """Every ability was used on the server, and every screen had what it needs to draw it."""
    n = {k: len(of(s, k)) for k in ["fireball", "fire_burst", "frost", "drain", "drained", "drain_back", "blackfire", "black_burst", "black_flames"]}
    print(f"  used {n}")
    check(n["fireball"] >= 40 and n["frost"] >= 6 and n["drain"] >= 8 and n["blackfire"] >= 4, "all four abilities were used")
    check(n["fire_burst"] >= n["fireball"] * 0.9, f"every ball ended with a burst: {n['fire_burst']} of {n['fireball']}")
    healed = [a["got"] for a in of(s, "drain_back") if a["how"] == "home" and a["got"] > 0]
    check(len(healed) >= 2 and max(healed) <= 60.1, f"stolen life came home and healed: {len(healed)} times, at most {max(healed, default=0):.0f}")
    check(n["black_burst"] >= n["blackfire"] - 2, f"every orb burst: {n['black_burst']} of {n['blackfire']}")
    for c in cs:
        kinds = {k.split(":")[0] for k in c["things"]}
        theirs = sum(1 for k in c["shots"] if not k.startswith(f"{c['slot']}:"))
        check({"Cold field", "Blackfire"} <= kinds and theirs >= 10, f"{c['role']}: had her frost and flames to draw and saw {theirs} of others' shots ({sorted(kinds)})")


def balls(s, azzas, loss):
    """Whom a ball went through on the thrower's screen, the server says it hit."""
    seen = counted = 0
    ends = {(a["player"], a["tick"]): a for a in of(s, "fire_burst")}
    for c in azzas:
        drawn = c["drawn"]
        for throw in of(s, "fireball", c["id"]):
            born, start, way = throw["tick"], throw["from"], throw["direction"]
            victim = None
            for k in range(1, int(BALL_REACH / BALL * 60) + 1):
                others = drawn.get(str(born + k))
                if others is None:
                    break
                a = [start[i] + way[i] * BALL * (k - 1) / 60 for i in range(3)]
                b = [start[i] + way[i] * BALL * k / 60 for i in range(3)]
                if b[1] < -0.2:
                    break
                for who, at in others.items():
                    if through(a, b, at, BODY - 0.12):
                        victim = int(who)
                        break
                if victim:
                    break
            if not victim or (c["id"], born) not in ends:
                continue
            seen += 1
            counted += ends[(c["id"], born)]["direct"] == victim
    check(seen >= 10 and counted >= seen * (0.9 if not loss else 0.82), f"whom a ball met on the thrower's screen, the server says it hit: {counted} of {seen}")


def through(a, b, feet, radius):
    """Whether the line from a to b passes within `radius` of the upright middle of a body standing at `feet`."""
    for i in range(9):
        p = [a[j] + (b[j] - a[j]) * i / 8 for j in range(3)]
        y = min(max(p[1], feet[1] + 0.45), feet[1] + TALL - 0.45)
        if math.dist(p, (feet[0], y, feet[2])) <= radius:
            return True
    return False


def early(s, azzas, loss):
    """E again: the server ends the orb as far along as its owner saw it."""
    n = right = 0
    ends = {(a["player"], a["tick"] & 0xFFFF): a for a in of(s, "black_burst")}
    for c in azzas:
        for born, age in c["pressed"]:
            a = ends.get((c["id"], born))
            if not a:
                continue
            n += 1
            right += a["met"] == "cut" and abs(a["age"] - age) <= 1 or a["met"] != "cut" and a["age"] <= age
    check(n >= 2 and right >= n * (1.0 if not loss else 0.75), f"burst by a second press where the owner saw the orb: {right} of {n}")


def frosted(s, azzas, loss):
    """The slow of an enemy frost on its victim's own machine against the server, command by command."""
    n = off = slow = 0
    for c in azzas:
        theirs = s["slowed"].get(str(c["id"]), {})
        for t, v in c["slowed"].items():
            if t in theirs:
                n += 1
                off += v != theirs[t]
                slow += theirs[t]
    check(slow > 100 and off <= n * (0.005 if not loss else 0.04), f"slowed on the same commands as the server has it: {off} of {n} apart ({slow} slowed)")


def main():
    what = sys.argv[1] if len(sys.argv) > 1 else "all"
    extra = sys.argv[2:]
    for w in LAG if what == "all" else [what]:
        lag(w, extra)
    print(f"\n{len(run.failures)} failed" if run.failures else "\nall passed")
    sys.exit(bool(run.failures))


main()
