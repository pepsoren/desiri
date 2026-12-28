#!/usr/bin/env python3
"""Moda over the network: a server and scripted clients with a bad connection between them.

  python3 tests/net/moda.py 0      no delay
  python3 tests/net/moda.py 100    100 ms, 3% loss, jitter
  python3 tests/net/moda.py 200    200 ms, 3% loss, jitter
Without arguments: all three, about 3 minutes. Each takes under a minute.
"""
import os, socket, sys


def free_ports():
    """Ports nobody else has, so that copies of this can run side by side."""
    for shift in range(3600 + os.getpid() % 40 * 20, 9000, 20):
        try:
            held = []
            for port in (8820 + shift, 8821 + shift):
                s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
                held.append(s)
                s.bind(("0.0.0.0", port))
            return shift
        except OSError:
            pass
        finally:
            for s in held:
                s.close()
    raise SystemExit("no free ports")


os.environ.setdefault("PORT_SHIFT", str(free_ports()))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import run
from run import check

SCENE = "res://tests/net/moda_test.tscn"
FOUR = ["moda", "shooter", "mate", "other"]  # crews 0 1 0 1
LAG = {"0": (0, 0, 0), "100": (100, 3, 15), "200": (200, 3, 25)}


def subsequence(small, big):
    """His health is told in steps of 3, rounded up, so a screen can be 2 over."""
    at = iter(big)
    return all(any(0 <= x - y <= 2 for y in at) for x in small)


def walls(s, cs):
    """[shields looked at, the odd ones]: the same spot it was set, the same end, only healths the server had."""
    n, odd = 0, []
    for c in cs:
        for key, b in c["walls"].items():
            truth = s["walls"].get(key)
            if not truth:
                continue
            n += 1
            made_up = [h for h in b["hp"] if h not in truth["hp"]]
            # what is still standing when the run ends has no end yet
            if b["extra"] != truth["extra"] or made_up or (truth["gone"] < s["end"] - 60 and abs(b["gone"] - truth["gone"]) > 2):
                odd.append((c["role"], key, b, truth))
    return n, odd


def places(s, cs):
    """[ticks compared, within 5 cm, the furthest apart, metres the furthest-ridden one went]"""
    n, near, far, rode = 0, 0, 0.0, 0.0
    for key, at in s["places"].items():
        first = at[min(at, key=int)]
        for spot in at.values():
            rode = max(rode, sum((a - b) ** 2 for a, b in zip(spot, first)) ** 0.5)
    for c in cs:
        for key, at in c["places"].items():
            for tick, spot in at.items():
                truth = s["places"].get(key, {}).get(tick)
                if truth is None:
                    continue
                off = sum((a - b) ** 2 for a, b in zip(spot, truth)) ** 0.5
                n += 1
                near += off < 0.05
                far = max(far, off)
    return n, near, far, rode


def stopped(s, cs):
    """[shots compared, the same verdict, stopped on a shield by the server, of those on the shooter's screen too]"""
    n, same, shut, seen = 0, 0, 0, 0
    for c in cs:
        there = {int(k): v for k, v in s["shot_met"].get(str(c["id"]), {}).items()}
        for tick, (met, _) in c["shot_met"].items():
            truth = there.get(int(tick))
            if truth is None:
                continue
            n += 1
            same += truth[0] == met
            shut += truth[0]
            seen += truth[0] and met
    return n, same, shut, seen


def gun(s, cs):
    """The owner's own spin and heat, command by command: [compared, the same, longest run of different ones]"""
    n, same, longest = 0, 0, 0
    for c in cs:
        there = s["guns"].get(str(c["id"]))
        if not there or not c["guns"]:
            continue
        run_of = 0
        for tick in sorted(c["guns"], key=int):
            if tick in there:
                n += 1
                ok = there[tick] == c["guns"][tick]
                same += ok
                run_of = 0 if ok else run_of + 1
                longest = max(longest, run_of)
    return n, same, longest


def lag(which, extra=()):
    rtt, loss, jitter = LAG[which]
    s, cs = run.play(f"moda{which}", FOUR, rtt, loss, jitter, seconds=30, extra=["--mortal", *extra], SCENE=SCENE)
    t = s["tick_ms"]
    s["end"] = max((int(k) for c in s["places"].values() for k in c), default=0)
    used = {}
    for a in s["acts"]:
        used[a["ability"]] = used.get(a["ability"], 0) + 1
    print(f"\n== two Modas by the cart, {which} ms, {loss}% loss, {jitter} ms jitter   clients measured {cs[0]['rtt']:.0f} ms, drawn {cs[0]['view_age_ms']:.0f} ms behind")
    print(f"  server {t['mean']:.2f} ms per tick, p99 {t['p99']:.2f}   biggest snapshot {s['sizes']['snapshot']} bytes, {s['sizes']['things']} things   used {used}")
    check(not s["errors"], f"no script errors {s['errors'][:3]}")
    wl = walls(s, cs)
    check(wl[0] >= 12 and not wl[1], f"every shield on every screen is the server's: set the same, ends the same, health never made up ({wl[0]} looks) {wl[1][:2]}")
    pl = places(s, cs)
    check(pl[0] > 2000 and pl[1] >= pl[0] * (0.999 if not loss else 0.99) and pl[3] > 2.0,
          f"a shield riding the cart is where the server has it: {pl[1]} of {pl[0]} ticks within 5 cm, furthest off {pl[2] * 100:.1f} cm, one rode {pl[3]:.1f} m")
    st = stopped(s, cs)
    check(st[2] >= 60 and st[3] >= st[2] * (0.95 if not loss else 0.9) and st[1] >= st[0] * (0.97 if not loss else 0.95),
          f"shots stopped agree: {st[3]} of {st[2]} the server stopped on a shield were stopped on the shooter's screen, same verdict for {st[1]} of {st[0]}")
    check(s["through"] >= 30, f"a crew's own shots went through its shield ({s['through']})")
    if os.environ.get("MODA_DEBUG"):
        for c in cs:
            print("  fixes", c["role"], len(c["fixes_log"]), c["fixes_log"][:6])
            there = s["guns"].get(str(c["id"]), {})
            odd = [(int(k), c["guns"][k], there[k]) for k in sorted(c["guns"], key=int) if k in there and there[k] != c["guns"][k]]
            print("  gun", c["role"], len(odd), odd[:5])
    g = gun(s, cs)
    check(g[0] > 2000 and g[1] >= g[0] * (0.99 if not loss else 0.95) and g[2] <= (3 if not loss else 40),
          f"spin, heat and steam are predicted: {g[1]} of {g[0]} commands the same, never different for more than {g[2] / 60:.2f} s")
    check(any(v[2] > 0 for c in s["guns"].values() for v in c.values()), "it overheated on the way")
    ran = run.moving([c for c in cs if c["role"] != "shooter"])  # the gunner is pushed by the shotgun
    n, e, x = sum(v[0] for v in ran.values()), sum(v[1] for v in ran.values()), max(v[2] for v in ran.values())
    check(e <= n * (0.005 if not loss else 0.03) and x < 0.6, f"walking slow with the gun and fast with Rally is predicted: {e} corrections in {n} ticks, biggest {x * 100:.1f} cm")
    # 75 is what everyone begins with; hit in that same tick, the server never writes it down
    bad = [c["role"] for c in cs if not subsequence([x for x in c["extras"].get("own", []) if x != 75], s["extras"].get(str(c["id"]), []))]
    seen = [max(c["extras"].get("own", [0]) or [0]) for c in cs]
    check(not bad and min(seen) >= 40 and max(seen) == 75, f"the extra health on each screen is only what the server said, all four had it {seen} {bad}")
    bad = [c["role"] for c in cs if not subsequence(c["hp"].get("own", []), s["hp"].get(str(c["id"]), []))]
    if bad:
        for c in cs:
            mine, truth = c["hp"].get("own", []), s["hp"].get(str(c["id"]), [])
            print("   ", c["role"], mine[:24], "\n      server", truth[:40])
    check(not bad, f"health too {bad}")
    pushes = sum(1 for a in s["acts"] if a["ability"] == "shotgun" and a.get("pellets") and max(a["pellets"]) >= 5)
    check(used.get("shotgun", 0) >= 3 and pushes >= 1 and used.get("rally", 0) >= 4, f"shotgun and Rally were used, {pushes} blasts pushed")


def main():
    for w in [sys.argv[1]] if len(sys.argv) > 1 else LAG:
        lag(w, sys.argv[2:])
    print(f"\n{len(run.failures)} failed" if run.failures else "\nall passed")
    sys.exit(bool(run.failures))


main()
