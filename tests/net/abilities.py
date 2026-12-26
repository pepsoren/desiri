#!/usr/bin/env python3
"""Sunday over the network: a server and scripted clients with a bad connection between them.

  python3 tests/net/abilities.py lag 100    one connection: 0, 100, 150 or bad (100 ms, 3% loss, jitter)
  python3 tests/net/abilities.py news       ultimate charge the owner could not foresee
  python3 tests/net/abilities.py cheat      skipped waits, far targets, use while dead or staggered
  python3 tests/net/abilities.py join       somebody joins in the middle of a ring and a bell
  python3 tests/net/abilities.py rooms      tunnel rooms that open and shut while people walk in and out, on the real map
  python3 tests/net/abilities.py ten        ten Sundays using everything: time per tick and bandwidth
  python3 tests/net/abilities.py blind      proves the checks can fail: no rewind, and changes told too late
Without arguments: all of it, about 4 minutes. Each part takes under a minute.
"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import run
from run import check, moving

SCENE = "res://tests/net/ability_test.tscn"
FOUR = ["sunday", "rival", "runner2", "runner"]  # crews 0 1 0 1
LAG = {"0": (0, 0, 0), "100": (100, 0, 0), "150": (150, 0, 0), "bad": (100, 3, 15)}


def play(*a, **k):
    return run.play(*a, SCENE=SCENE, **k)


def agree(s, cs, key):
    """Shots or blows of all clients: [n, the same on the server, {what: n}]"""
    n, same, kinds, odd = 0, 0, {}, []
    for c in cs:
        there = {int(k.split(":")[1]): v for k, v in s[key].items() if int(k.split(":")[0]) == c["id"]}
        if not there:
            continue
        for tick, what in c[key].items():
            if not min(there) <= int(tick) <= max(there):
                continue
            n += 1
            got = there.get(int(tick))
            same += got == what
            what = "nothing" if what in ("0", False) else what if what in ("bell", "ring") else "someone"
            kinds[what] = kinds.get(what, 0) + 1
            if got != there.get(int(tick)) or got != c[key][tick]:
                odd.append((c["role"], tick, c[key][tick], got))
    return n, same, kinds, odd


def compare_bells(s, cs):
    """Differences between what each client knew and the server's truth."""
    wrong, late, seen = [], [], 0
    for c in cs:
        for key, b in c["bells"].items():
            truth = s["bells"].get(key)
            if not truth:
                wrong.append((c["role"], key, "unknown to the server"))
                continue
            seen += 1
            if b["at"] != truth["at"] or b["gone"] != truth["gone"] and truth["gone"] < s["last"] - 30:
                wrong.append((c["role"], key, b, truth))
            if b["first"] > b["lands"] and b["lands"] > c["joined"] + 12 or b["late"] > 0:
                late.append((c["role"], key, b))
    return wrong, late, seen


def lag(which, extra=(), name="abilities", strict=True):
    rtt, loss, jitter = LAG[which]
    s, cs = play(f"{name}{which}", FOUR, rtt, loss, jitter, seconds=24, extra=["--fast", *extra])
    s["last"] = max(b["gone"] for b in s["bells"].values())
    m = moving(cs)
    n, e, x = sum(v[0] for v in m.values()), sum(v[1] for v in m.values()), max(v[2] for v in m.values())
    print(f"\n== Sundays, {which}   clients measured {cs[0]['rtt']:.0f} ms, drawn {cs[0]['view_age_ms']:.0f} ms behind")
    t = s["tick_ms"]
    print(f"  server {t['mean']:.2f} ms per tick, p99 {t['p99']:.2f}   per client {s['kbit']['up']} kbit/s up, {s['kbit']['down']} down   {s['counts']}")
    shots, blows = agree(s, cs, "stops"), agree(s, cs, "swings")
    bells = compare_bells(s, cs)
    fixes = [c["fixes"] for c in cs]
    print(f"  corrections {e} in {n} ticks, biggest {x * 100:.1f} cm   abilities set right {fixes}   ticks under a bell {[c['under'] for c in cs]}")
    print(f"  shots {shots[0]} {shots[2]}   blows {blows[0]} {blows[2]}   bells {len(s['bells'])}")
    if not strict:
        return e, x, shots, blows, bells, fixes
    check(not s["errors"], f"no script errors {s['errors'][:3]}")
    check((x < 0.02 and e == 0) if not loss else e < n * 0.01 and x < 0.5, f"no visible correction: {e} in {n} ticks, biggest {x * 100:.1f} cm")
    check(sum(fixes) == 0 if not loss else sum(fixes) < n * 0.01, f"every ability, wait and stagger was predicted right: {fixes} differences")
    check(len(s["bells"]) >= 6 and sum(c["under"] for c in cs) > 200, f"{len(s['bells'])} bells came down and people were caught")
    check(not bells[0] and bells[2] >= 20, f"all agree on every bell, where, from when and until when ({bells[2]} looks) {bells[0][:2]}")
    check(len(bells[1]) <= (0 if not loss else 1), f"and heard of it before it counted {bells[1][:2]}")
    ring_check(s, cs)
    stag, wrong = 0, []
    for c in cs:
        mine = [t for t in c["staggers"]]
        truth = s["stagger_truth"].get(str(c["id"]), [])
        stag += len(mine) // 2
        # the run may end between two events: one more on either side is fine, a missed stagger would be two
        if abs(len(mine) - len(truth)) > 1 or any(a[1] != b[1] or abs(a[0] - b[0]) > 2 for a, b in zip(mine, truth)):
            wrong.append((c["role"], mine, truth))
    check(stag >= 4 and not wrong, f"{stag} staggers, each at the same moment as on the server {wrong[:2]}")
    check(shots[2].get("ring", 0) >= 8 and shots[2].get("bell", 0) >= 8 and shots[1] >= shots[0] * 0.97,
          f"what each shot met on the shooter's screen is what it met: {100 * shots[1] / shots[0]:.1f}% of {shots[0]} {shots[3][:3]}")
    check(blows[0] > 25 and blows[1] >= blows[0] * 0.95, f"blows that looked like hits are hits: {100 * blows[1] / max(1, blows[0]):.1f}% of {blows[0]} {blows[3][:3]}")


def ring_check(s, cs, least=10, missed=True):
    looks, off = 0, []
    for c in cs:
        for slot, changes in c["rings"].items():
            truth = s["rings"].get(slot, [])
            was = lambda at: next((u for t, u in reversed(truth) if t <= at), False)
            for tick, up in changes:
                looks += 1
                if up not in (was(tick - 3), was(tick + 3)):
                    off.append((c["role"], slot, tick, up))
            for t, u in truth:  # and none was missed
                if changes[0][0] + 3 < t < changes[-1][0] - 3 and missed and not any(u == up and abs(t - tick) <= 3 for tick, up in changes):
                    off.append((c["role"], slot, t, u, "missed"))
    check(looks >= least and len(off) <= looks * 0.03, f"others see a ring go up and down when it did ({looks} looks) {off[:3]}")


def blind():
    """The checks must be able to fail."""
    e, x, shots, blows, bells, fixes = lag("150", ["--norewind"], "norewind", False)
    check(blows[1] < blows[0] * 0.9 or shots[1] < shots[0] * 0.9, f"without rewind the screens and the server disagree: shots {100 * shots[1] / shots[0]:.0f}%, blows {100 * blows[1] / max(1, blows[0]):.0f}%")
    e, x, shots, blows, bells, fixes = lag("150", ["--nonotice"], "nonotice", False)
    check(sum(fixes) > 0 and e > 0 and x > 0.02, f"told too late, people are pulled back: {e} corrections, biggest {x * 100:.0f} cm, abilities set right {fixes}")


def news():
    """Charge for damage reaches the owner late and makes them run their last commands again. Nobody may feel that."""
    s, cs = play("abnews", FOUR, 100, seconds=20, extra=["--fast", "--news"])
    print("\n== charge earned by damage, 100 ms")
    check(not s["errors"], f"no script errors {s['errors'][:3]}")
    e, x = sum(len(v) for c in cs for v in c["corrections"].values()), max([m for c in cs for v in c["corrections"].values() for m in v] or [0])
    check(sum(c["fixes"] for c in cs) > 10, f"it was put right {[c['fixes'] for c in cs]} times")
    check(e == 0, f"and nobody was moved by it: {e}, biggest {x * 100:.1f} cm")


def cheat():
    roles = ["sunday", "skipper", "reacher", "shaker", "runner2", "undead"]
    s, cs = play("abcheat", roles, 100, seconds=30, extra=["--kill", "--charged"])
    print("\n== cheaters, 100 ms")
    by = {}
    for a in s["acts"]:
        by.setdefault(a["role"], {}).setdefault(a["ability"], []).append(a)
    print("  " + ", ".join(f"{r}: " + " ".join(f"{k} {len(v)}" for k, v in a.items()) for r, a in by.items()))
    check(not s["errors"], f"no script errors {s['errors'][:3]}")
    k = by.get("skipper", {})
    gaps = [b["tick"] - a["tick"] for a, b in zip(k.get("ring", []), k.get("ring", [])[1:])]
    check(1 <= len(k.get("ring", [])) <= 3 and all(g >= 14.4 * 60 for g in gaps), f"says nothing has to wait: {len(k.get('ring', []))} rings in 30 s, {[round(g / 60, 1) for g in gaps]} s apart")
    check(1 <= len(k.get("drop", [])) <= 2, f"{len(k.get('drop', []))} bells")
    check(len(k.get("toll", [])) == 0, "and no Toll without the charge")
    check(len(k.get("swing", [])) <= 34, f"{len(k.get('swing', []))} blows, 33 is honest")
    far = [a["off"] for a in by.get("reacher", {}).get("drop", [])]
    check(len(far) >= 1 and max(far) < 13.2, f"a bell thrown at 25 m lands at {max(far or [0]):.1f} m")
    check(s["dead_uses"] == 0 and len(by.get("undead", {})) > 0, "nothing is used by the dead, though it plays on when alive")
    shaker = str(next(i for i, r in s["role_ids"].items() if r == "shaker"))
    tolls = [a for a in by.get("sunday", {}).get("toll", [])]
    check(len(tolls) >= 1 and 1.0 < s["fast_enough"].get(shaker, 0) < 2.9, f"staggered against its will: at most {s['fast_enough'].get(shaker, 0):.2f} m/s, honest is 2.80")
    check(not any(a["silenced"] and a["ability"] != "swing" for a in s["acts"]), "and nothing is started while silenced")


def join():
    s, cs = play("abjoin", ["walker"] * 4, 100, seconds=16, extra=["--fast", "--ringer", "--rejoin=8"])
    print("\n== joining in the middle of it, 100 ms")
    s["last"] = max(b["gone"] for b in s["bells"].values())
    check(not s["errors"], f"no script errors {s['errors'][:3]}")
    wrong, late, seen = compare_bells(s, cs)
    middle = [b for c in cs for b in c["bells"].values() if b["first"] > b["lands"] - 38]
    print("  joined at", [c["joined"] for c in cs], "bells", [[b["first"], b["lands"], b["gone"]] for b in cs[0]["bells"].values()], "of", [[b["lands"], b["gone"]] for b in s["bells"].values()])
    print(f"  {len(s['bells'])} bells, {seen} looks, {len(middle)} first seen when already announced or standing")
    check(len(middle) >= 4, "everybody came in while a bell was on its way or standing")
    check(not wrong, f"and knew the same as the server about it {wrong[:2]}")
    ring_check(s, cs, 4, False)
    print("  ", [c["fixes_log"] for c in cs])
    m = moving(cs)
    e, x = sum(v[1] for v in m.values()), max(v[2] for v in m.values())
    check(e == 0, f"walking into it needed no correction: {e}, biggest {x * 100:.1f} cm")
    check(all(c["players"] == 5 for c in cs), f"everybody is there {[c['players'] for c in cs]}")


def rooms():
    s, cs = play("abrooms", ["visitor"] * 4, 100, seconds=24, extra=["--fast", "--rooms"])
    print("\n== tunnel rooms opening and shutting, a Toll every few seconds, 100 ms")
    for c in cs:
        print(f"  went in {c.get('entered', 0)} times, held at a shut door for {c.get('held', 0)} ticks, protected outside for {c.get('walked_out', 0)}, {len(c['staggers']) // 2} staggers, {len(c['deaths'])} deaths, corrections {c['corrections']}, set right {c['fixes']}")
    m = moving(cs)
    n, e, x = sum(v[0] for v in m.values()), sum(v[1] for v in m.values()), max(v[2] for v in m.values())
    check(not s["errors"], f"no script errors {s['errors'][:3]}")
    check(sum(c.get("entered", 0) for c in cs) >= 8 and sum(c.get("held", 0) for c in cs) >= 60, "people went in, and were held at shut doors")
    check(sum(c.get("wrong", 0) for c in cs) == 0, "nobody went in while it was shut")
    check(sum(c.get("walked_out", 0) for c in cs) > 200 and sum(len(c["staggers"]) for c in cs) >= 4, "some were protected on the way out, and some were staggered")
    check(e == 0, f"no correction: {e} in {n} ticks, biggest {x * 100:.1f} cm")
    check(sum(c["fixes"] for c in cs) == 0, f"doors, protection and staggers were all predicted right {[c['fixes'] for c in cs]}")


def ten():
    s, cs = play("abten", ["brawl"] * 10, 100, seconds=25, extra=["--fast"])
    t, uses = s["tick_ms"], {}
    for a in s["acts"]:
        uses[a["ability"]] = uses.get(a["ability"], 0) + 1
    print(f"\n== ten Sundays with short waits, 100 ms: {uses}")
    print(f"  server {t['mean']:.2f} ms per tick, median {t['p50']:.2f}, p99 {t['p99']:.2f}, worst {t['max']:.2f}, cpu {s['cpu_percent']}%")
    print(f"  bandwidth per client {s['kbit']['up']} kbit/s up, {s['kbit']['down']} down")
    check(not s["errors"], f"no script errors {s['errors'][:3]}")
    check(all(uses.get(k, 0) >= 10 for k in ("swing", "ring", "drop", "toll")), "everything was used")
    check(t["mean"] < 2.5, f"under 2.5 ms per tick: {t['mean']:.2f}")
    m = moving(cs)
    n, e, x = sum(v[0] for v in m.values()), sum(v[1] for v in m.values()), max(v[2] for v in m.values())
    check(e <= n * 0.001 and x < 0.05, f"no visible correction: {e} in {n} ticks, biggest {x * 100:.1f} cm")


def main():
    what = sys.argv[1] if len(sys.argv) > 1 else "all"
    if what in ("lag", "all"):
        for w in LAG if len(sys.argv) < 3 else [sys.argv[2]]:
            lag(w)
    for name, part in {"news": news, "cheat": cheat, "join": join, "rooms": rooms, "ten": ten, "blind": blind}.items():
        if what in (name, "all"):
            part()
    print(f"\n{len(run.failures)} failed" if run.failures else "\nall passed")
    sys.exit(bool(run.failures))


main()
