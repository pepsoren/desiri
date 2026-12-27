#!/usr/bin/env python3
"""Ines over the network: a server and scripted clients with a bad connection between them. Both crews have
one, a gunner runs beside each, and a Sunday on the server rings, drops bells and tolls among them.

  python3 tests/net/ines.py lag 100    one connection: 0, 100, 150 or bad (100 ms, 3% loss, jitter)
  python3 tests/net/ines.py death      she is killed again and again: her shots go on every screen
  python3 tests/net/ines.py blind      proves the checks can fail: no rewind
Without arguments: all of it, about 3 minutes. Each part takes under a minute. Run it through tools/gate.sh.
"""
import os, random, socket, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import run
from run import check, moving

SCENE = "res://tests/net/ines_test.tscn"
FOUR = ["ines", "rival", "runner2", "runner"]  # crews 0 1 0 1
LAG = {"0": (0, 0, 0), "100": (100, 0, 0), "150": (150, 0, 0), "bad": (100, 3, 15)}


def free_ports():
    """Two free UDP ports, so that other copies of these tests running now cannot collide."""
    rng = random.Random(os.getpid())
    while True:
        port = rng.randrange(21000, 29000, 2)
        try:
            for p in (port, port + 1):
                with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
                    s.bind(("127.0.0.1", p))
            return port, port + 1
        except OSError:
            pass


def play(name, rtt=0, loss=0, jitter=0, seconds=30, extra=()):
    run.SERVER, run.PROXY = free_ports()
    s, cs = run.play(name, FOUR, rtt, loss, jitter, seconds=seconds, extra=["--fast", *extra], SCENE=SCENE)
    return s, cs


def inesses(s, cs):
    return [c for c in cs if c["role"] in ("ines", "rival")]


def shot_agreement(s, cs):
    """Of every shot: did the shooter's own machine hang it exactly when the server did, and at the same spot?"""
    n = same = missed = 0
    off, odd = 0.0, []
    for c in inesses(s, cs):
        judged = {int(t) for t in s["judged"].get(str(c["id"]), {})}
        marks = s["server_marks"].get(str(c["id"]), {})
        for tick in c["fired"]:
            if int(tick) not in judged:
                continue
            n += 1
            mine, theirs = c["hung"].get(tick), marks.get(tick)
            same += (mine is None) == (theirs is None)
            if mine and theirs:
                missed += 1
                off = max(off, max(abs(a - b) for a, b in zip(mine, theirs)))
            elif mine or theirs:
                odd.append((c["role"], tick, "mine" if mine else "server's only"))
    return n, same, missed, off, odd


def use_agreement(s, cs, ability):
    """Uses of an ability: predicted by the owner and done by the server, with the same number of shots."""
    n = same = shots = 0
    odd = []
    for c in inesses(s, cs):
        mine = {int(t): v for t, v in c["did"][ability].items()}
        theirs = {a["tick"]: a.get("shots", 1) for a in s["acts"] if a["player"] == c["id"] and a["ability"] == ability}
        if not mine or not theirs:
            continue
        lo, hi = max(min(mine), min(theirs)) - 1, min(max(mine), max(theirs)) + 1
        for tick in set(mine) | set(theirs):
            if not lo <= tick <= hi:
                continue
            n += 1
            ok = mine.get(tick) == theirs.get(tick)
            same += ok
            shots += theirs.get(tick, 0)
            if not ok:
                odd.append((c["role"], tick, mine.get(tick), theirs.get(tick)))
    return n, same, shots, odd


def others_view(s, cs):
    """What a client knows of another's shots is what the server has."""
    seen = wrong = hanging = 0
    ids = {v: k for k, v in s["slots"].items()}
    for c in cs:
        for slot, marks in c["others"].items():
            truth = s["server_marks"].get(str(ids[int(slot)]), {})
            born = [int(t) for t in truth]
            for tick, (at, hung) in marks.items():
                if born and min(born) <= int(tick) <= max(born):
                    seen += 1
                    hanging += hung
                    there = truth.get(tick)
                    wrong += not there or max(abs(a - b) for a, b in zip(at, there)) > 0.02
    return seen, wrong, hanging


def hit_marks(s, cs):
    """Hit markers and damage numbers come only from the server, and each of its hits arrives."""
    total = {20: 0}
    wrong = []
    for c in inesses(s, cs):
        mine = [v for v, d in c["hits"] if d in (150, 40, 70) and v != 0]  # 0 is a bell
        crew = s["crews"][str(c["id"])]
        theirs = [v for v, d, _ in s["hurts"] if d in (150, 40, 70) and s["crews"].get(str(v)) != crew]
        total[c["role"]] = (len(mine), len(theirs))
        if abs(len(mine) - len(theirs)) > max(3, 0.12 * len(theirs)):  # the two measure from slightly different moments
            wrong.append((c["role"], len(mine), len(theirs)))
    return total, wrong


def lag(which, extra=(), name="ines", strict=True):
    rtt, loss, jitter = LAG[which]
    s, cs = play(f"{name}{which}", rtt, loss, jitter, extra=["--toll", *extra])
    two = inesses(s, cs)
    m = moving(two)
    n, e, x = sum(v[0] for v in m.values()), sum(v[1] for v in m.values()), max(v[2] for v in m.values())
    t = s["tick_ms"]
    print(f"\n== Ines, {which}   clients measured {cs[0]['rtt']:.0f} ms, drawn {cs[0]['view_age_ms']:.0f} ms behind")
    print(f"  server {t['mean']:.2f} ms per tick, p99 {t['p99']:.2f}   per client {s['kbit']['up']} kbit/s up, {s['kbit']['down']} down   {s['counts']}")
    shots = shot_agreement(s, cs)
    uses = {a: use_agreement(s, cs, a) for a in ("recall", "reel", "bore")}
    view = others_view(s, cs)
    hits, lost = hit_marks(s, cs)
    by_amount = {d: sum(h[1] == d for h in s["hurts"]) for d in (150, 40, 70)}
    fixes = [c["fixes"] for c in two]
    print(f"  corrections {e} in {n} ticks, biggest {x * 100:.1f} cm   abilities set right {fixes}")
    print(f"  shots {shots[0]}, hung {shots[2]}, agreed {shots[1]}, biggest difference in place {shots[3] * 100:.1f} cm {shots[4][:4]}")
    print("  " + "   ".join(f"{a}: {v[1]}/{v[0]} agreed, {v[2]} shots" for a, v in uses.items()))
    print(f"  others' shots seen {view[0]} ({view[2]} hanging), wrong {view[1]}   server damage by 70/40/150: {by_amount}   hit marks {hits}   most hanging {s['most_hanging']}, remembered {s['most_marks']}")
    if not strict:
        return e, x, shots, uses, fixes
    check(not s["errors"], f"no script errors {s['errors'][:3]}")
    check(all(c.get("dressed", 0) >= 2 for c in cs), f"what she draws ran on every client {[c.get('dressed', 0) for c in cs]}")
    check((x < 0.02 and e == 0) if not loss else e < n * 0.01 and x < 0.5, f"no visible pull-back, Reels included: {e} corrections in {n} ticks, biggest {x * 100:.1f} cm")
    check(sum(fixes) == 0 if not loss else sum(fixes) < n * 0.01, f"abilities and waits predicted right: {fixes} differences")
    check(shots[0] >= 25 and shots[2] >= 12, f"plenty was fired and hung ({shots[0]}, {shots[2]})")
    check(shots[1] >= shots[0] * (0.99 if not loss else 0.96), f"own screen hangs a shot when the server does: {100 * shots[1] / max(1, shots[0]):.1f}%")
    check(shots[3] <= 0.03, f"and in the same spot ({shots[3] * 100:.1f} cm)")
    for a, least in (("recall", 4), ("reel", 3), ("bore", 6)):
        v = uses[a]
        check(v[0] >= least and v[1] >= v[0] - (0 if not loss else 1), f"{a}: the server did what the owner saw, {v[1]} of {v[0]} {v[3][:3]}")
    check(view[0] >= 15 and view[2] >= 10 and view[1] == 0, f"others are shown each shot where the server has it ({view[0]}, wrong {view[1]})")
    check(by_amount[70] >= 8, f"fired shots hit people, on the server's say; Recall hits are luck here and checked in rules ({by_amount})")
    check(not lost, f"every hit the server decided was marked for the shooter, and no other {lost}")
    check(s["most_hanging"] <= 6 and s["most_marks"] <= 12, f"never more than 6 hanging ({s['most_hanging']}) or 12 remembered ({s['most_marks']})")


def death():
    s, cs = play("inesdeath", 100, seconds=24, extra=["--mortal"])
    print("\n== she keeps dying, 100 ms")
    deaths = sum(len(c["deaths"]) for c in cs[:1])
    two = inesses(s, cs)
    m = moving(two)
    shots = shot_agreement(s, cs)
    view = others_view(s, cs)
    e = sum(len(v) for c in two for k, v in c["corrections"].items() if k != "death")
    print(f"  {deaths} deaths, shots {shots[0]} agreed {shots[1]}, others' looks {view[0]} wrong {view[1]}, corrections alive {e}, marks of the dead {s['after_death']}")
    check(not s["errors"], f"no script errors {s['errors'][:3]}")
    check(deaths >= 4, f"she died ({deaths})")
    check(s["after_death"] == 0, "nothing of hers is left once she is dead")
    check(shots[1] >= shots[0] * 0.98 and view[1] == 0, f"and every screen still agrees ({shots[1]}/{shots[0]}, {view[1]} wrong)")


def blind():
    """The checks must be able to fail."""
    e, x, shots, uses, fixes = lag("150", ["--norewind"], "inesnorewind", False)
    check(shots[1] < shots[0] * 0.95, f"without rewind the screens and the server disagree on what missed: {100 * shots[1] / max(1, shots[0]):.0f}%")


def main():
    what = sys.argv[1] if len(sys.argv) > 1 else "all"
    if what not in ("lag", "death", "blind", "all"):
        sys.exit(__doc__)
    if what in ("lag", "all"):
        for w in ["0", "100", "bad"] if len(sys.argv) < 3 else [sys.argv[2]]:
            lag(w)
    for name, part in {"death": death, "blind": blind}.items():
        if what in (name, "all"):
            part()
    print(f"\n{len(run.failures)} failed" if run.failures else "\nall passed")
    sys.exit(bool(run.failures))


main()
