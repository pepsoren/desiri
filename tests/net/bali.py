#!/usr/bin/env python3
"""Bali over the network: a server and four scripted clients (two of them Bali, one a crew) on the real map.

  python3 tests/net/bali.py 0       one connection: 0 or 200 (with 3% loss and 15 ms jitter)
  python3 tests/net/bali.py clean   200 ms and nothing lost: his own movement is not corrected
  python3 tests/net/bali.py late    somebody who leaves and joins again while a spear is in people
  python3 tests/net/bali.py poor    a machine that says it can vault without the charge for it
Without arguments: all of them, about 5 minutes. PORT_SHIFT (3000 unless set) lets two run at the same time.
"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
os.environ.setdefault("PORT_SHIFT", "3000")
import run
from run import check, moving

SCENE = "res://tests/net/bali_net_test.tscn"
FOUR = ["keeper", "rival", "friend", "walker"]  # crews 0 1 0 1
LAG = {"0": (0, 0, 0), "clean": (200, 0, 0), "200": (200, 3, 15)}
EDGE = 90  # ticks at either end of the measuring where one machine may have heard what another had not yet


def of(s, *abilities, **also):
    return [a for a in s["acts"] if a["ability"] in abilities and all(a.get(k) == v for k, v in also.items())]


def inside(s):
    """The stretch of server ticks every machine was measuring for."""
    ticks = [a["now"] for a in s["acts"]]
    return (min(ticks) + EDGE, max(ticks) - EDGE) if ticks else (0, 0)


def basics(s, cs):
    check(not s["errors"], f"no errors {s['errors'][:3]}")
    print(f"  server tick {s['tick_ms']['mean']:.2f} ms, {s['kbit']['down']} kbit/s down, clients measured {cs[0]['rtt']:.0f} ms round trip")


def moved(s, cs, loss):
    """The leap and the vault are his own movement. Only what somebody else does to him may correct it: a kick, a spear."""
    n, e = (sum(v[i] for v in moving(cs).values()) for i in (0, 1))
    leaps = own = stopped = 0
    worst = []
    for c in [c for c in cs if c["hero"] == "bali"]:
        done = {a["tick"]: (45 if a["ability"] == "leap" else 130) for a in of(s, "leap", "plant", player=c["id"])}
        pushed = [a["now"] for a in s["acts"] if c["id"] in (a.get("hit") or []) and (a["ability"] in ("kick", "stick") or a.get("kick"))]
        leaps += len(done)
        for t, m in c["fixes_log"]:
            if any(-3 <= t - at <= long for at, long in done.items()):
                if any(-5 <= t - at <= 70 for at in pushed):
                    stopped += 1
                else:
                    own += 1
                    worst.append((m, t, c["role"]))
    worst.sort(reverse=True)
    print(f"  {len(of(s, 'leap'))} leaps ({len(of(s, 'leap_hit'))} met somebody), {len(of(s, 'plant'))} vaults ({len([a for a in of(s, 'land') if a['met']])} of {len(of(s, 'land'))} dives did); "
          f"corrections {e} in {n} ticks, in a leap or a vault {own} of his own and {stopped} by a kick or a spear, biggest {worst[:3]}")
    ends = of(s, "vault_end")
    print(f"  of {len(of(s, 'rise'))} that rose {len(of(s, 'dive'))} dived, {len([a for a in ends if a['cut']])} fell")
    check(len(of(s, "leap")) >= 6 and len(of(s, "dive")) >= 4 and len(of(s, "leap_hit")) >= 2, "they leapt, vaulted and met somebody")
    big = [w for w in worst if w[0] > (0.6 if loss else 0.05)]
    check(len(big) <= (2 if loss else 0), f"leap and vault are not corrected on his own screen {big[:4]}")
    check(e - stopped <= n * 0.02, f"few corrections: {e} in {n} ticks")


def blows(s, cs, loss):
    """What he saw his thrust meet is what the server finds."""
    for c in [c for c in cs if c["hero"] == "bali"]:
        verdict = {a["tick"]: a["met"] for a in of(s, "thrust", "right", "left", "kick", player=c["id"])}
        n = right = hit = 0
        odd = []
        for t, met in c["guesses"]:
            if t in verdict:
                n += 1
                hit += verdict[t] == "player"
                if (met == "player") == (verdict[t] == "player"):
                    right += 1
                else:
                    odd.append((t, met, verdict[t]))
        check(n >= 20 and hit >= 5 and right >= n * (0.9 if loss else 0.95), f"{c['role']}: {right} of {n} blows met on his screen what the server found, {hit} of them somebody {odd[:3]}")


WORDS = {"throw": "thrown", "stick": "sticks", "cord": "torn", "grip": "gripped", "home": "home", "leap": "leaped", "thrust": "struck"}


def read(s, cs, loss):
    """What a look, an effect and an ear read from abilities/bali_state.gd, on his own screen and on everybody else's."""
    first, last = inside(s)
    slots = {c["id"]: c["slot"] for c in cs}
    for c in cs:
        if c["role"] == "late":
            continue
        start = max(first, c["began"] + 30)  # the last of them to come begins to look a little after the first
        for mine in (True, False):
            n = right = 0
            odd = []
            off = {}
            for a in s["acts"]:
                word = WORDS.get(a["ability"])
                if not word or not start < a["now"] < last or (a["player"] == c["id"]) != mine:
                    continue
                n += 1
                # on his own screen at his own command, else as that tick is drawn
                at = a["tick"] if a["ability"] in ("throw", "leap", "thrust") else a["now"]
                near = [t - at for sl, w, t, _ in c["shown"] if sl == slots.get(a["player"]) and w == word and abs(t - at) <= 30]
                if near:
                    right += 1
                    off.setdefault(word, []).append(min(near, key=abs))
                else:
                    odd.append((a["ability"], a["now"]))
            if n:
                print(f"  {c['role']} looks from {c['began']}, the first act counted is after {first}") if odd else None
                far = {w: round(sum(v) / len(v), 1) for w, v in off.items()}
                check(right >= n * (0.93 if loss else 0.97), f"{c['role']} sees {'himself' if mine else 'the others'}: {right} of {n} moments, ticks beside the server's {far} {odd[:4]}")


def stands(s, cs):
    """Where the spears are: what is on a screen was so on the server a moment before."""
    for c in cs:
        n = right = there = 0
        odd = []
        first, last = inside(s)
        for tick, line in c["seen"].items():
            t = int(tick)
            near = [s["stood"].get(str(t + d)) for d in range(-40, 13)]
            near = [x for x in near if x is not None]
            if not near or not first < t < last:
                continue
            n += 1
            right += line in near
            if line not in near:
                odd.append((t, line, s["stood"].get(tick)))
            there += any(p.split(":")[1] == "1" for p in line.split())
        check(n >= 20 and right >= n * 0.96, f"{c['role']}: the spears are where the server has them, {right} of {n} {odd[:3]}")
        check(there > 0, f"{c['role']}: saw one in somebody ({there})")


def lag(which):
    rtt, loss, jitter = LAG[which]
    s, cs = run.play(f"bali-{which}", FOUR, rtt, loss, jitter, seconds=45, extra=["--fast"], SCENE=SCENE)
    print(f"\n== {which}: {rtt} ms, {loss}% lost")
    basics(s, cs)
    moved(s, cs, loss)
    blows(s, cs, loss)
    read(s, cs, loss)
    stands(s, cs)


def late():
    run.swapped = lambda *_: []  # they come back under other names
    s, cs = run.play("bali-late", [*FOUR, "late"], 100, 0, 0, seconds=45, extra=["--fast"], SCENE=SCENE)
    who = next(c for c in cs if c["role"] == "late")
    print(f"\n== somebody who came {who.get('came', 0)} times")
    basics(s, cs)
    check(who.get("came", 0) >= 6, "they left and joined again")
    stands(s, [who])


def poor():
    s, cs = run.play("bali-poor", ["keeper", "walker"], 100, 0, 0, seconds=20, extra=["--fast", "--cheat=poor"], SCENE=SCENE)
    print("\n== a machine that says it can vault")
    basics(s, cs)
    him = next(c for c in cs if c["hero"] == "bali")
    check(him.get("tried", 0) >= 100, "it pressed")
    check(not of(s, "plant", "dive", "land"), "and he never left the ground with it")


def main():
    what = sys.argv[1] if len(sys.argv) > 1 else "all"
    for w in [*LAG, "late", "poor"] if what == "all" else [what]:
        lag(w) if w in LAG else late() if w == "late" else poor()
    print(f"\n{len(run.failures)} failed" if run.failures else "\nall passed")
    sys.exit(bool(run.failures))


main()
