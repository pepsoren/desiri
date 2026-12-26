#!/usr/bin/env python3
"""Koshen over the network: a server and four scripted clients (two of them Koshen, one a crew) on the real map.

  python3 tests/net/koshen.py 0      one connection: 0, 100 or bad (100 ms, 3% loss, jitter)
Without arguments: all three, about 2 minutes. Its ports are its own (PORT_SHIFT, 300 unless set).
"""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
os.environ.setdefault("PORT_SHIFT", "300")
import run
from run import check, moving

SCENE = "res://tests/net/koshen_net_test.tscn"
FOUR = ["digger", "mole", "friend", "walker"]  # crews 0 1 0 1
LAG = {"0": (0, 0, 0), "100": (100, 0, 0), "bad": (100, 3, 15)}


def gap(a, b):
    return math.dist(a, b)


def drawn_apart(s, c):
    """How far each body drawn on `c` was from where the server had it at that moment: [metres]."""
    places = {int(k): v for k, v in s["places"].items()}
    out = []
    for tick, ident, x, y, z in c["drawn"]:
        lo = math.floor(tick)
        near = [places[t].get(str(ident)) for t in range(lo - 1, lo + 3) if t in places]
        near = [n for n in near if n]
        if len(near) < 2:
            continue
        # the nearest point of the way the server had them go over these ticks
        best = min(gap((x, y, z), n[:3]) for n in near)
        for a, b in zip(near, near[1:]):
            ab = [b[i] - a[i] for i in range(3)]
            length = sum(v * v for v in ab)
            if length and gap(a[:3], b[:3]) < 1.0:
                f = max(0.0, min(1.0, sum((p - a[i]) * ab[i] for i, p in enumerate((x, y, z))) / length))
                best = min(best, gap((x, y, z), [a[i] + ab[i] * f for i in range(3)]))
        out.append(best)
    return out


def lag(which, extra=()):
    rtt, loss, jitter = LAG[which]
    s, cs = run.play(f"koshen{which}", FOUR, rtt, loss, jitter, seconds=30, extra=["--fast", *extra], SCENE=SCENE)
    uses = {}
    for a in s["acts"]:
        uses[a["ability"]] = uses.get(a["ability"], 0) + 1
    m = moving(cs)
    n, e, x = sum(v[0] for v in m.values()), sum(v[1] for v in m.values()), max(v[2] for v in m.values())
    fixes = [c["fixes"] for c in cs]
    print(f"\n== Koshens, {which}   clients measured {cs[0]['rtt']:.0f} ms, drawn {cs[0]['view_age_ms']:.0f} ms behind")
    t = s["tick_ms"]
    print(f"  server {t['mean']:.2f} ms per tick, p99 {t['p99']:.2f}   per client {s['kbit']['up']} kbit/s up, {s['kbit']['down']} down")
    print(f"  used {uses}")
    print(f"  corrections {e} in {n} ticks, biggest {x * 100:.1f} cm   abilities set right {fixes}")
    check(not s["errors"], f"no script errors {s['errors'][:3]}")
    travel = [a["role"] for a in s["acts"] if a["ability"] == "travel"]
    check(len(travel) >= 8 and {"digger", "mole"} & set(travel) and {"friend", "walker"} & set(travel),
          f"his and other people's travel happened: {dict((r, travel.count(r)) for r in set(travel))}")
    check(uses.get("pulse", 0) >= 10 and uses.get("cavein", 0) >= 2 and uses.get("rubble_throw", 0) >= 3 and uses.get("swing", 0) >= 1,
          "listening, cave-ins, rubble and claws all happened")
    check(not [a for a in s["acts"] if not a["alive"]], "nothing done by the dead")
    if loss:
        check(e <= n * 0.01 and x < 0.6, f"no visible pull-back: {e} in {n} ticks, biggest {x * 100:.1f} cm {[c['fixes_log'][:2] for c in cs]}")
        check(sum(fixes) <= n * 0.005, f"abilities predicted right: {fixes}")
    else:
        check(x < 0.02 and e == 0, f"no correction at all: {e} in {n} ticks, biggest {x * 100:.1f} cm {[c['fixes_log'][:2] for c in cs]}")
        check(sum(fixes) == 0, f"digging, going through, listening and being held were all predicted: {fixes}")

    # below ground and held: the same commands as on the server
    for name, truth_key, key in (("under", "under_truth", "unders"), ("held", "held_truth", "helds")):
        total, wrong = 0, []
        for c in cs:
            truth = s[truth_key].get(str(c["id"]), [])
            mine = c[key]
            total += len(mine) // 2
            if abs(len(mine) - len(truth)) > 1 or any(a[1] != b[1] or abs(a[0] - b[0]) > (0 if not loss else 2) for a, b in zip(mine, truth)):
                wrong.append((c["role"], mine[:6], truth[:6]))
        least = 8 if name == "under" else 1
        check(total >= least and (not wrong or loss and len(wrong) <= 1), f"{name}: {total} times, each from and to the same command as the server {wrong[:2]}")

    # other people as drawn are where the server had them: nobody slides across the map on coming up
    apart = [d for c in cs for d in drawn_apart(s, c)]
    far = [d for d in apart if d > 0.3]
    check(len(apart) > 2000 and len(far) <= len(apart) * (0.001 if not loss else 0.02) and max(apart) < (0.8 if not loss else 3.0),
          f"others are drawn where the server had them: {len(apart)} looks, {len(far)} more than 30 cm off, worst {max(apart) * 100:.0f} cm")

    # every hole and circle
    wrong, late, seen = [], [], 0
    for c in cs:
        for key, h in c["holes"].items():
            truth = s["holes"].get(key)
            if not truth:
                wrong.append((c["role"], key, "unknown to the server"))
                continue
            seen += 1
            if h["at"] != truth["at"] or h["extra"] != truth["extra"] or h["gone"] != truth["gone"] and truth["gone"] < max(int(t) for t in s["places"]) - 30:
                wrong.append((c["role"], key, h, truth))
            if h["lands"] > c["joined"] + 30 and h["first"] > h["lands"] or h["late"] > 0:
                late.append((c["role"], key, h))
    check(not wrong and seen >= 40, f"all agree on every hole and cave-in: where, which end, when ({seen} looks) {wrong[:2]}")
    check(len(late) <= (0 if not loss else 2), f"and heard of each before it counted {late[:3]}")

    secrets(s, cs, loss)


def secrets(s, cs, loss):
    """Listen sends a spot only to the listener's crew, never a name, and the warning only to whoever is in reach."""
    crews = {c["id"]: c["crew"] for c in cs}
    spots = {0: [], 1: []}
    for p in s["pulses"]:
        spots[p["crew"]] += p["heard"]
    bad, named, got = [], [], {0: 0, 1: 0}
    for c in cs:
        for kind, what, x, y, z, slot in c["news"]:
            if kind != "reveal":
                continue
            got[c["crew"]] += 1
            if slot != -1 or what != 1:
                named.append((c["role"], what, slot))
            if not any(gap((x, y, z), p) < 0.02 for p in spots[c["crew"]]):
                bad.append((c["role"], c["crew"], x, y, z, "a spot of the other crew's" if any(gap((x, y, z), p) < 0.02 for p in spots[1 - c["crew"]]) else "nobody's"))
    sent = {k: len(v) for k, v in spots.items()}
    check(sent[0] >= 3 and sent[1] >= 3, f"both crews heard somebody: {sent}")
    check(not bad, f"nobody was sent a spot their own listener did not hear: {len(bad)} {bad[:3]}")
    check(not named, f"a spot names nobody {named[:3]}")
    last = max(int(t) for t in s["places"])
    missing, due = [], 0
    for p in s["pulses"]:
        if not p["measured"] or p["tick"] > last - 90:  # everybody is in, and it had time to arrive
            continue
        for spot in p["heard"]:
            for c in cs:
                if c["crew"] == p["crew"]:
                    due += 1
                    if not any(n[0] == "reveal" and gap(n[2:5], spot) < 0.02 for n in c["news"]):
                        missing.append((c["role"], p["tick"], spot))
    check(due >= 20 and len(missing) <= (0.06 * due if loss else 0), f"and each of the crew got every one: {len(missing)} of {due} missing {missing[:3]}")
    heard, stray = 0, []
    for c in cs:
        n = sum(1 for kind, what, *_ , size in c["news"] if kind == "seen" and what == 3 and size == 2)
        ticks = sorted({p["tick"] for p in s["pulses"] if c["id"] in p["told"]})
        told = sum(1 for i, t in enumerate(ticks) if i == 0 or t - ticks[i - 1] > 24)  # it is news once, then goes on
        heard += n
        if abs(n - told) > (3 if loss else 1):
            stray.append((c["role"], n, told))
        if any(kind == "seen" and size != 2 for kind, what, *_, size in c["news"]):
            stray.append((c["role"], "a warning carried more than its kind and time"))
    check(heard >= 6 and not stray, f"the warning goes to exactly those in reach, with no place in it: {heard} {stray[:3]}")


def main():
    what = sys.argv[1] if len(sys.argv) > 1 else "all"
    extra = sys.argv[2:]
    for w in LAG if what == "all" else [what]:
        lag(w, extra)
    print(f"\n{len(run.failures)} failed" if run.failures else "\nall passed")
    sys.exit(bool(run.failures))


main()
