#!/usr/bin/env python3
"""Whole bot matches that measure the shop. Two processes at a time, each through tools/gate.sh.

  python3 tests/shop/balance.py game 4       4 runs of the game as it is: who earns and affords what
  python3 tests/shop/balance.py full 8       one crew with four things at level 3 against one with nothing
  python3 tests/shop/balance.py paid 8       one crew with the eight levels a match pays against nothing
  python3 tests/shop/balance.py none|one|cards|only:salt 8
Half of the runs give the gear to the other crew, on the same seed. "none" is the control for "game":
how often the crew that won a round wins the next one too, without any items. Each run plays for `--minutes` of real time at most.
"""
import json, os, subprocess, sys, collections
from concurrent.futures import ThreadPoolExecutor
HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.dirname(os.path.dirname(HERE))
GATE = os.environ.get("GATE", os.path.expanduser("~/projects/hero-shooter/tools/gate.sh"))
LOGS = os.path.join(GAME, ".godot", "shop-logs")


def run(job):
    mode, i, seed, budget = job
    crew = i % 2
    log = f"{LOGS}/{mode.replace(':', '-')}-{i}.log"
    gear = ["--gear=" + {"game": "both"}.get(mode, mode)] if ":" not in mode else ["--only=" + mode.split(":")[1]]
    with open(log, "w") as f:
        subprocess.run([GATE, "timeout", str(budget + 60), "godot", "--headless", "--fixed-fps", "60", "--path", GAME,
                        "res://tests/shop/balance_test.tscn", "--", "--matches=9", f"--seed={seed + (i if mode in ('game', 'none') else i // 2) * 37}", f"--budget={budget}",
                        f"--crew={crew}", *gear], stdout=f, stderr=subprocess.STDOUT)
    text = open(log, errors="replace").read()
    line = next((l for l in text.splitlines() if l.startswith("RESULT ")), None)
    errors = text.count("SCRIPT ERROR")
    return crew, json.loads(line[7:]) if line else None, errors, log


def main():
    mode, runs = sys.argv[1], int(sys.argv[2])
    budget = int(sys.argv[3]) if len(sys.argv) > 3 else 150
    seed = int(sys.argv[4]) if len(sys.argv) > 4 else 71
    os.makedirs(LOGS, exist_ok=True)
    with ThreadPoolExecutor(int(os.environ.get("WORKERS", "2"))) as pool:
        out = list(pool.map(run, [(mode, i, seed, budget) for i in range(runs)]))
    won, lost, none, deaths, damage = 0, 0, 0, [0, 0], [0.0, 0.0]
    owned, per_round, share, ends = collections.Counter(), [], [], []
    for crew, r, errors, log in out:
        if r is None or errors:
            print("  !! ", errors, "errors, see", log)
        if r is None:
            continue
        g = r.get("gear")
        if not g:
            continue
        for x in g["rounds"]:
            won += x["winner"] == crew
            lost += x["winner"] == 1 - crew
            none += x["winner"] < 0
            pay = [p[2] for p in x["players"]]
            per_round.append(sum(pay) / len(pay))
            total = [p[4] for p in x["players"]]
            share.append(min(total) / (sum(total) / len(total)))
        deaths[0] += g["deaths"][crew]; deaths[1] += g["deaths"][1 - crew]
        damage[0] += g["damage"][crew]; damage[1] += g["damage"][1 - crew]
        owned.update(g["owned"])
        ends += [m["levels"] for m in g["matches"]]
    n = max(1, won + lost)
    who = "crew A" if mode in ("game", "none") else "geared crew"
    print(f"{mode}: {won + lost + none} rounds, {who} won {won}, lost {lost} ({won / n:.0%}); "
          f"kills for/against {deaths[1]}/{deaths[0]} = {deaths[1] / max(1, deaths[0]):.2f}; damage {damage[0] / max(1, damage[1]):.2f}")
    if per_round:
        print(f"  scrap per player and round {sum(per_round) / len(per_round):.0f}; poorest against the average {sum(share) / len(share):.0%}, worst {min(share):.0%}")
    gaps = [(x["began"][0] - x["began"][1], x["winner"]) for _, r, _, _ in out if r and r.get("gear") for x in r["gear"]["rounds"] if x.get("began")]
    ahead = [(w == 0) == (g > 0) for g, w in gaps if abs(g) >= 2 and w >= 0]
    if mode == "game" and ahead:
        print(f"  rounds that one crew began with 2 or more levels more: {len(ahead)}, that crew won {sum(ahead)} ({sum(ahead) / len(ahead):.0%}); mean gap {sum(abs(g) for g, _ in gaps) / len(gaps):.1f} levels of 60")
    again = []
    for _, r, _, _ in out:
        before = None
        for x in (r or {}).get("gear", {}).get("rounds", []):
            first = x.get("first", False)
            if before is not None and not first and before >= 0 and x["winner"] >= 0:
                again.append(before == x["winner"])
            before = x["winner"]
    if again:
        print(f"  the winner of a round also won the next one {sum(again)} of {len(again)} times ({sum(again) / len(again):.0%})")
    if ends:
        print(f"  levels owned per player at the end of a match {sum(sum(e) for e in ends) / len(ends) / 10:.1f}; bought {dict(owned.most_common())}")
    heroes = collections.defaultdict(lambda: [0.0, 0, 0, 0, 0])  # seconds, kills, deaths, rounds, rounds won
    for _, r, _, _ in out:
        if r is None:
            continue
        for key, (seconds, kills, died, _) in r["heroes"].items():
            h = heroes[key]
            h[0] += seconds; h[1] += kills; h[2] += died
        for x in r.get("gear", {}).get("rounds", []):
            for p in x["players"]:
                if x["winner"] >= 0:
                    heroes[p[0]][3] += 1
                    heroes[p[0]][4] += p[1] == x["winner"]
    for key, (seconds, kills, died, rounds, wins) in sorted(heroes.items()):
        print(f"  {key:9} kills/death {kills / max(1, died):.2f}  kills/min {60 * kills / max(1.0, seconds):.2f}  rounds won {wins}/{rounds} ({wins / max(1, rounds):.0%})  [{kills} k, {died} d]")


main()
