#!/usr/bin/env python3
"""Lejen over the network: a server and four scripted clients (two of them Lejen, one a crew) on the real map.

  python3 tests/net/lejen.py 0      one connection: 0, 100, 200 (both with 3% loss and 15 ms jitter) or far (200 ms, clean)
Without arguments: all four, about 3 minutes. Its ports are its own (PORT_SHIFT, 3400 unless set).
"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
os.environ.setdefault("PORT_SHIFT", "3400")
import run
from run import check, moving

SCENE = "res://tests/net/lejen_net_test.tscn"
FOUR = ["gunman", "rival", "friend", "walker"]  # crews 0 1 0 1
LAG = {"0": (0, 0, 0), "100": (100, 3, 15), "200": (200, 3, 15), "far": (200, 0, 0)}
WALKS, HANDS, CLICKS, ALL = 1, 2, 6, 2
NEWS = 45  # ticks a kill or a refused start may need to reach his own screen


def lag(which, extra=()):
    rtt, loss, jitter = LAG[which]
    s, cs = run.play(f"lejen{which}", FOUR, rtt, loss, jitter, seconds=35, extra=["--fast", "--mortal", *extra], SCENE=SCENE)
    guns = [c for c in cs if c["hero"] == "lejen"]
    m = moving(guns)  # the others fall and stand up elsewhere, which is no pull-back
    n, e, x = sum(v[0] for v in m.values()), sum(v[1] for v in m.values()), max(v[2] for v in m.values())
    print(f"\n== Lejen, {which}   clients measured {cs[0]['rtt']:.0f} ms")
    print(f"  server {s['tick_ms']['mean']:.2f} ms per tick   per client {s['kbit']['up']} kbit/s up, {s['kbit']['down']} down   abilities set right {[c['fixes'] for c in cs]}")
    check(not s["errors"], f"no script errors {s['errors'][:3]}")
    check(len(guns) == 2 and guns[0]["crew"] != guns[1]["crew"], "a mirror: one Lejen a crew")
    six(s, guns)
    same(s, guns, loss)
    shown(cs, guns)
    if loss:
        check(e <= n * 0.012 and x < 1.0, f"no visible pull-back: {e} in {n} ticks, biggest {x * 100:.1f} cm {[c['fixes_log'][:2] for c in guns]}")
    else:
        check(x < 0.02 and e <= 4, f"no correction to be seen: {e} in {n} ticks, biggest {x * 100:.1f} cm {[c['fixes_log'][:2] for c in guns]}")


def six(s, guns):
    """All hands: six clicks and never one more, the walk or not. Judged by the server's own shots."""
    whole = together = 0
    wrong = []
    for c in guns:
        mine = sorted((a["tick"], a["ability"]) for a in s["acts"] if a["player"] == c["id"] and a["ability"] in ("hands", "hands_end", "walk"))
        fired = [(t, left) for who, t, way, left in s["volleys"] if who == c["id"] and way == ALL]
        began = None
        for t, what in mine:
            if what == "hands":
                began = t
            elif what == "hands_end" and began:
                shots = [left for at, left in fired if began <= at <= t]
                walked = any(w == "walk" and began - 200 <= at <= t for at, w in mine)
                whole += 1
                together += walked
                if shots != list(range(CLICKS - 1, -1, -1)):
                    wrong.append((c["role"], began, t, shots))
                began = None
    used = {k: sum(a["ability"] == k for a in s["acts"]) for k in ("empty", "walk", "hands")}
    print(f"  used {used}, {len(s['volleys'])} shots")
    check(used["empty"] >= 6 and used["walk"] >= 6 and whole >= 4 and together >= 2, f"everything was used: {whole} whole All hands, {together} of them in a walk")
    check(not wrong, f"All hands was six clicks, one after the other, every time {wrong[:3]}")


def same(s, guns, loss):
    """What he has left on his own screen is what the server has, command by command."""
    for c in guns:
        theirs = s["states"].get(str(c["id"]), {})
        ticks = sorted(int(t) for t in c["states"] if t in theirs)
        off = {k: [] for k in ("clicks", "burst", "in the gun", "walk")}
        for t in ticks:
            for i, k in enumerate(off):
                if c["states"][str(t)][i] != theirs[str(t)][i]:
                    off[k].append(t)
        n = len(ticks)
        some = {k: len(v) for k, v in off.items()}
        check(n > 1000 and all(some[k] <= n * (0.04 if loss else 0.005) for k in ("clicks", "burst", "walk")), f"{c['role']}: clicks, burst and walk as the server has them, {some} of {n} commands apart")
        # a kill fills the gun and only the server knows of it: his screen may be behind for as long as the news takes
        long = run_length(off["in the gun"])
        check(long <= NEWS, f"{c['role']}: the gun is never wrong for longer than news takes: {long} commands at most")


def run_length(ticks):
    most = now = 0
    for a, b in zip([None, *ticks], ticks):
        now = now + 1 if a is not None and b - a == 1 else 1
        most = max(most, now)
    return most


def shown(cs, guns):
    """Everybody else is told that he walks, that he has all three guns out, and how many clicks are left."""
    for c in cs:
        for g in guns:
            if g is c:
                continue
            bits = {int(k.split(":")[1]) for k in c["seen"] if int(k.split(":")[0]) == g["slot"]}
            left = {b >> 2 & 7 for b in bits if b & HANDS}
            check(any(b & WALKS for b in bits) and {1, 2, 3, 4, 5, 6} <= left and any(b & WALKS and b & HANDS for b in bits),
                  f"{c['role']} saw {g['role']} walk, with three guns, both at once, and count down {sorted(left, reverse=True)}")


def main():
    what = sys.argv[1] if len(sys.argv) > 1 else "all"
    for w in LAG if what == "all" else [what]:
        lag(w, sys.argv[2:])
    print(f"\n{len(run.failures)} failed" if run.failures else "\nall passed")
    sys.exit(bool(run.failures))


main()
