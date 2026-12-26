#!/usr/bin/env python3
"""Reva over the network: a server and four scripted clients (two of them Reva, one a crew) on the real map.

  python3 tests/net/reva.py 0      one connection: 0, 100, 200 (both with 3% loss and 15 ms jitter) or far (200 ms, clean)
Without arguments: all four, about 3 minutes. Its ports are its own (PORT_SHIFT, 560 unless set).
"""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
os.environ.setdefault("PORT_SHIFT", "560")
import run
from run import check, moving

SCENE = "res://tests/net/reva_net_test.tscn"
FOUR = ["blade", "rival", "friend", "walker"]  # crews 0 1 0 1
LAG = {"0": (0, 0, 0), "100": (100, 3, 15), "200": (200, 3, 15), "far": (200, 0, 0)}
STEP = 1.0 / 128.0
GONE = 7 | 1 << 3


def lag(which, extra=()):
    rtt, loss, jitter = LAG[which]
    s, cs = run.play(f"reva{which}", FOUR, rtt, loss, jitter, seconds=35, extra=["--fast", *extra], SCENE=SCENE)
    uses = {}
    for a in s["acts"]:
        uses[a["ability"]] = uses.get(a["ability"], 0) + 1
    m = moving(cs)
    n, e, x = sum(v[0] for v in m.values()), sum(v[1] for v in m.values()), max(v[2] for v in m.values())
    print(f"\n== Reva, {which}   clients measured {cs[0]['rtt']:.0f} ms, drawn {cs[0]['view_age_ms']:.0f} ms behind")
    t = s["tick_ms"]
    print(f"  server {t['mean']:.2f} ms per tick, p99 {t['p99']:.2f}   per client {s['kbit']['up']} kbit/s up, {s['kbit']['down']} down")
    print(f"  corrections {e} in {n} ticks, biggest {x * 100:.1f} cm   abilities set right {[c['fixes'] for c in cs]}")
    check(not s["errors"], f"no script errors {s['errors'][:3]}")
    revas = [c for c in cs if c["hero"] == "reva"]
    check(len(revas) == 2 and revas[0]["crew"] != revas[1]["crew"], "a mirror: one Reva a crew")

    secrets(s, cs, loss)
    agree(s, revas, loss)

    if loss:
        check(e <= n * 0.012 and x < 1.0, f"no visible pull-back: {e} in {n} ticks, biggest {x * 100:.1f} cm {[c['fixes_log'][:2] for c in cs]}")
    else:
        check(x < 0.02 and e == 0, f"no correction at all: {e} in {n} ticks, biggest {x * 100:.1f} cm")


def secrets(s, cs, loss):
    """What each machine was actually sent about a Reva, against what the server knew of that moment."""
    kept = sent = near = own = 0
    told, blanked_seen, wrong = [], [], []
    for c in cs:
        for tick, slot, x, y, z, act, shown in c["heard"]:
            truth = s["seen"].get(f"{c['id']}:{slot}", {}).get(str(tick))
            if truth is None:
                continue
            sent += 1
            hidden, at = truth[0], truth[1:]
            if hidden:
                kept += 1
                if (x, y, z) != (0, 0, 0) or act != GONE or shown:
                    told.append((c["role"], tick, x * STEP, y * STEP, z * STEP, act, shown))
            elif act == GONE:
                blanked_seen.append((c["role"], tick))
            else:
                if math.dist((x * STEP, y * STEP, z * STEP), at) > 0.05:
                    wrong.append((c["role"], tick, (x * STEP, y * STEP, z * STEP), at))
                if shown & 16:  # unseen, and yet told: the shimmer close up, one's own crew, or shown by something
                    near += 1
    check(sent > 2000, f"(looked through {sent} words about where a Reva is)")
    check(kept > 200 and not told, f"nobody was sent an unseen place: {kept} times it was kept back, {len(told)} leaked {told[:3]}")
    check(not blanked_seen and not wrong, f"and otherwise the place is the right one {blanked_seen[:2]} {wrong[:2]}")
    check(near > 50, f"(unseen but to be seen, by own crew or close up: {near} times)")


def agree(s, revas, loss):
    """The blade and the dash on their owner's screen against what the server had on the same command."""
    ids = {int(k): v for k, v in s["role_ids"].items()}
    for c in revas:
        me = c["id"]
        theirs = {a["tick"]: a["at"] for a in s["acts"] if a["ability"] == "blade_at" and a["player"] == me}
        pairs = [(int(t), v[1:], theirs[int(t)]) for t, v in c["blade"].items() if int(t) in theirs]
        off = [(t, round(math.dist(a, b), 2)) for t, a, b in pairs if math.dist(a, b) > 0.1]
        check(len(pairs) > 300 and len(off) <= len(pairs) * (0.0 if not loss else 0.03),
              f"{c['role']}: the blade where the server has it: {len(pairs)} commands, {len(off)} apart {off[:3]}")
        places = s["places"].get(str(me), {})
        dash = [(t, math.dist(c["mine"][str(t)], places[str(t)])) for t in c["dashing"] if str(t) in places and str(t) in c["mine"]]
        far = [(t, round(d, 2)) for t, d in dash if d > 0.05]
        worst = max((d for _, d in dash), default=9.0)
        check(len(dash) > 60 and len(far) <= len(dash) * (0.0 if not loss else 0.02),
              f"{c['role']}: a dash goes where the server has it: {len(dash)} commands, {len(far)} more than 5 cm off, worst {worst * 100:.0f} cm")
    hits = [a for a in s["acts"] if a["ability"] == "blade"]
    seen = counted = 0
    for c in revas:
        for tick, victim, back in c["saw"]:
            seen += 1
            counted += any(h["player"] == c["id"] and h["victim"] == victim and h["back"] == back and abs(h["tick"] - tick) <= 4 for h in hits)
    check(seen >= 8 and counted >= seen * (0.9 if not loss else 0.8), f"whom the blade went through on their screen, it counted: {counted} of {seen} ({len(hits)} hits)")
    backs = sum(1 for h in hits if h["back"])
    caught = sum(1 for a in s["acts"] if a["ability"] == "blade_at" and a["caught"])
    check(backs >= 2 and caught >= 20, f"both legs and catches happened: {backs} hits on the way back, {caught} catches")
    check(all(c["unseen_ticks"] > 100 for c in revas), f"both went unseen {[c['unseen_ticks'] for c in revas]}")


def main():
    what = sys.argv[1] if len(sys.argv) > 1 else "all"
    extra = sys.argv[2:]
    for w in LAG if what == "all" else [what]:
        lag(w, extra)
    print(f"\n{len(run.failures)} failed" if run.failures else "\nall passed")
    sys.exit(bool(run.failures))


main()
