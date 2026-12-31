#!/usr/bin/env python3
"""The solid cart over the network: a server that hauls, stops and steals it and six scripted clients that ride it,
lean on it, stand in its way and shoot past it, on the real map.

  python3 tests/cart/net.py 0       also 100, 150, 200 and bad (100 ms, 3% loss, jitter)
  python3 tests/cart/net.py ramp    six people wedged in front of it on the ramps
  python3 tests/cart/net.py blind   proves the checks can fail: the cart's moves told without notice
  python3 tests/cart/net.py --map=hill 200     any of them on the other map
Without arguments: all of it. Each part takes under a minute.
"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "net"))
args = [a for a in sys.argv[1:] if not a.startswith("--")]
MAP = [a for a in sys.argv[1:] if a.startswith("--map=")]
import run
from run import check, moving

SCENE = "res://tests/cart/net_test.tscn"
SIX = ["rider", "gunner", "leaner", "front", "gunner2", "rider2"]  # crews 0 1 0 1 0 1
LAG = {"0": (0, 0, 0), "100": (100, 0, 0), "150": (150, 0, 0), "200": (200, 0, 0), "bad": (100, 3, 15)}


def agree(s, cs):
    n, same, kinds, odd = 0, 0, {}, []
    for c in cs:
        there = {int(k.split(":")[1]): v for k, v in s["stops"].items() if int(k.split(":")[0]) == c["id"]}
        for tick, what in c["stops"].items():
            if not there or not min(there) <= int(tick) <= max(there):
                continue
            n += 1
            same += there.get(int(tick)) == what
            kind = "nothing" if what == "0" else what if what == "cart" else "someone"
            k = kinds.setdefault(kind, [0, 0])
            k[0] += 1
            k[1] += there.get(int(tick)) == what
            if there.get(int(tick)) != what:
                odd.append((c["role"], tick, what, there.get(int(tick))))
    return n, same, kinds, odd


def lag(which, extra=(), strict=True):
    rtt, loss, jitter = LAG[which]
    s, cs = run.play(f"cart{which}{len(extra)}", SIX, rtt, loss, jitter, seconds=24, extra=[*extra, *MAP], SCENE=SCENE)
    m = moving(cs)
    n, e, x = sum(v[0] for v in m.values()), sum(v[1] for v in m.values()), max(v[2] for v in m.values())
    t = s["tick_ms"]
    print(f"\n== a rolling cart, {which}{' without notice' if extra else ''}   clients measured {cs[0]['rtt']:.0f} ms   server {t['mean']:.2f} ms per tick, p99 {t['p99']:.2f}   per client {s['kbit']['down']} kbit/s down")
    print("  corrections " + ", ".join(f"{p} {b}/{a} max {c * 100:.1f} cm" for p, (a, b, c) in m.items()))
    looks, wrong = 0, []
    for c in cs:
        for tick, at in c["places"].items():
            if tick in s["places"]:
                looks += 1
                if max(abs(a - b) for a, b in zip(at, s["places"][tick])) > 0.002:
                    wrong.append((c["role"], tick, at, s["places"][tick]))
    shots = agree(s, cs)
    print(f"  shots {shots[0]} {shots[2]}   stolen {s['turns'][0]} times, stopped {s['turns'][1]}   let through {[c.get('inside', 0) for c in cs]} ticks")
    if not strict:
        return e, x, looks, wrong, shots
    check(not s["errors"], f"no script errors {s['errors'][:3]}")
    check(m.get("ride", [0])[0] > 1500 and m.get("touch", [0])[0] > 800, f"people ride it ({m.get('ride', [0])[0]} ticks) and are up against it ({m.get('touch', [0])[0]})")
    check(looks > 5000 and len(wrong) <= (0 if not loss else looks * 0.01), f"the cart is in the same place on every machine at the same command: {len(wrong)} of {looks} differ {wrong[:1]}")
    check((e <= n * 0.001 and x < 0.02) if not loss else e < n * 0.01 and x < 0.5, f"nobody is pulled back: {e} in {n} ticks, biggest {x * 100:.1f} cm")
    k = shots[2]
    check(k.get("cart", [0])[0] > 100 and k.get("someone", [0])[0] > 100, "shots end on the cart and on people round it")
    check(shots[1] >= shots[0] * 0.97, f"each met on the server what it met on the shooter's screen: {100 * shots[1] / shots[0]:.1f}% of {shots[0]} {shots[3][:4]}")
    check(k["cart"][1] >= k["cart"][0] * 0.98, f"and those the cart stopped: {100 * k['cart'][1] / k['cart'][0]:.1f}% of {k['cart'][0]}")


def ramp():
    """Six people between the front of the cart and the ramps, where it, the ramp and the floor all push at once."""
    s, cs = run.play("cartramp", ["wedge"] * 6, 100, seconds=24, extra=["--ramp", *MAP], SCENE=SCENE)
    m = moving(cs)
    n, e, x = sum(v[0] for v in m.values()), sum(v[1] for v in m.values()), max(v[2] for v in m.values())
    print("\n== six people in front of it on the ramps, 100 ms")
    print("  corrections " + ", ".join(f"{p} {b}/{a} max {c * 100:.1f} cm" for p, (a, b, c) in m.items()) + f"   let through {[c.get('inside', 0) for c in cs]} ticks")
    check(not s["errors"], f"no script errors {s['errors'][:3]}")
    check(m.get("touch", [0])[0] > 2000, f"up against it for {m.get('touch', [0])[0]} ticks")
    # squeezed from all sides a few ticks differ by some cm: up to 6 and 6.9 cm in twelve runs, before and after the cart's ring and overtime
    check(e <= n * 0.001 and x < 0.1, f"nobody is pulled back so that it shows: {e} in {n} ticks, biggest {x * 100:.1f} cm")


def blind():
    e, x, looks, wrong, shots = lag("100", ["--late"], False)
    check(e > 0 and x > 0.02 and len(wrong) > 20, f"told too late, the cart is elsewhere for a moment ({len(wrong)} of {looks}) and people are pulled back: {e} times, biggest {x * 100:.0f} cm")


for w in args or [*LAG, "ramp", "blind"]:
    {"blind": blind, "ramp": ramp}.get(w, lambda: lag(w))()
print(f"\n{len(run.failures)} failed" if run.failures else "\nall passed")
sys.exit(bool(run.failures))
