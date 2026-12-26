#!/usr/bin/env python3
"""Bot matches with Sundays in them, several processes one after the other. No network, no window.

  python3 tests/abilities/bots.py 2 SEED [MATCHES]    one Sunday per crew
  python3 tests/abilities/bots.py 1 SEED [MATCHES]    one crew has a Sunday, changing over every round
  python3 tests/abilities/bots.py 0 SEED [MATCHES]    nobody
  python3 tests/abilities/bots.py sum                 adds up what the runs so far found
One match takes about half a minute.
"""
import glob, json, os, statistics, subprocess, sys

GAME = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(GAME, ".godot", "ability-bots" + os.environ.get("TAG", ""))  # TAG=name keeps an experiment apart


def run(sundays, seed, matches):
    os.makedirs(OUT, exist_ok=True)
    text = subprocess.run(["nice", "-n", "19", "timeout", "115", "godot", "--headless", "--path", GAME, "res://tests/abilities/bots_test.tscn", "--",
                           f"--sundays={sundays}", f"--seed={seed}", f"--matches={matches}", "--budget=100"],
                          stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True).stdout
    errors = [l for l in text.splitlines() if "SCRIPT ERROR" in l]
    line = next((l for l in text.splitlines() if l.startswith("RESULT ")), None)
    if not line or errors:
        print("FAIL", errors[:3], text[-1500:] if not line else "")
        sys.exit(1)
    json.dump(json.loads(line[7:]), open(f"{OUT}/{sundays}-{seed}.json", "w"))


def total(rs, *path):
    for p in path:
        rs = [r[p] for r in rs]
    return sum(rs, []) if isinstance(rs[0], list) else sum(rs)


def report():
    for sundays in "210":
        rs = [json.load(open(f)) for f in sorted(glob.glob(f"{OUT}/{sundays}-*.json"))]
        rs = [r for r in rs if "sunday" in r]
        if not rs:
            continue
        rounds, t = total(rs, "rounds"), total(rs, "play_seconds")
        print(f"\n== {sundays} Sundays: {total(rs, 'matches')} matches, {rounds} rounds, {total(rs, 'ticks') / 3600:.0f} minutes, {sum(r['tick_usec'] * r['ticks'] for r in rs) / total(rs, 'ticks') / 1000:.2f} ms per tick")
        print(f"  a round lasts {statistics.mean(t):.0f} s (median {statistics.median(t):.0f}), {100 * total(rs, 'timed_out') / rounds:.0f}% run out of time, {100 * total(rs, 'stolen') / rounds:.0f}% have a steal, {total(rs, 'nothing')} with nothing captured")
        print(f"  longest somebody stood still by accident {max(r['still'] for r in rs):.1f} s")
        s = lambda k: total(rs, "sunday", k)
        o = s("other_lives")
        print(f"  others: a life {statistics.mean(o):.1f} s (median {statistics.median(o):.1f}), {60 * s('other_kills') / s('other_seconds'):.2f} kills and {60 * s('other_deaths') / s('other_seconds'):.2f} deaths a minute alive")
        if sundays == "0":
            continue
        l = s("lives")
        print(f"  Sunday: a life {statistics.mean(l):.1f} s (median {statistics.median(l):.1f}), {60 * s('kills') / s('seconds'):.2f} kills and {60 * s('deaths') / s('seconds'):.2f} deaths a minute alive")
        uses = {}
        for r in rs:
            for k, v in r["sunday"]["uses"].items():
                uses[k] = uses.get(k, 0) + v
        m = s("seconds") / 60
        print("  a minute alive: " + ", ".join(f"{k} {v / m:.2f}" for k, v in uses.items()) + f"   {100 * s('hits') / max(1, s('blows')):.0f}% of blows hit")
        print(f"  bells {s('bells')}: {s('catches')} caught an enemy, {s('broken')} broken, {s('under_seconds'):.0f} s of enemies shut in, {s('own_under_seconds'):.0f} s of friends inside")
        print(f"  tolls {uses.get('toll', 0)}, {s('tolled')} people staggered; the ultimate was ready in {s('ready_rounds')} of {rounds} rounds, after {statistics.mean(s('ready') or [0]):.0f} s")
        if sundays == "1":
            n = s("with") + s("without")
            print(f"  the crew with Sunday won {s('with')} of {n} decided rounds: {100 * s('with') / max(1, n):.0f}% (+-{100 * (0.25 / max(1, n)) ** 0.5:.0f})")


if sys.argv[1:] in ([], ["sum"]):
    report()
else:
    run(sys.argv[1], int(sys.argv[2]), int(sys.argv[3]) if len(sys.argv) > 3 else 2)
    report()
