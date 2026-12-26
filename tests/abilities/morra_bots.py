#!/usr/bin/env python3
"""Bot matches with Morras in them: every ability used, whole rounds, no errors. No network, no window.

  python3 tests/abilities/morra_bots.py all SEED      each crew a Morra and a Sunday
  python3 tests/abilities/morra_bots.py morra SEED    each crew a Morra, nobody else special
Plays whole rounds for eighty seconds of real time.
"""
import json, os, statistics, subprocess, sys

GAME = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
BUDGET = int(os.environ.get("BUDGET", 80))  # seconds; more when the machine is busy


def main():
    heroes, seed = sys.argv[1], int(sys.argv[2])
    matches = int(sys.argv[3]) if len(sys.argv) > 3 else 9
    text = subprocess.run(["nice", "-n", "19", "timeout", str(BUDGET + 35), "godot", "--headless", "--path", GAME, "res://tests/abilities/morra_bots_test.tscn", "--",
                           f"--heroes={heroes}", f"--seed={seed}", f"--matches={matches}", f"--budget={BUDGET}"],
                          stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True).stdout
    errors = [l for l in text.splitlines() if "SCRIPT ERROR" in l or l.startswith("ERROR") and "at exit" not in l]
    line = next((l for l in text.splitlines() if l.startswith("RESULT ")), None)
    if not line:
        print("FAIL no result", text[-1500:])
        sys.exit(1)
    r = json.loads(line[7:])
    m = r.get("morra")
    if not m or r["rounds"] < 1:
        print(f"FAIL no round finished: {r['rounds']} rounds in {r['seconds']:.0f} s {errors[:3]}")
        sys.exit(1)
    mins = m["seconds"] / 60
    print(f"== heroes={heroes} seed={seed}: {r['matches']} matches, {r['rounds']} rounds, {r['ticks'] / 3600:.0f} min played, {r['tick_usec'] / 1000:.2f} ms per tick, {len(errors)} errors {errors[:2]}")
    print(f"  wins {r['wins']}, round {statistics.mean(r['play_seconds']):.0f} s, longest stood still by accident {r['still']:.1f} s")
    print(f"  Morra: {m['morras']} of them, a life {statistics.mean(m['lives'] or [0]):.1f} s (others {statistics.mean(m['other_lives'] or [0]):.1f}), {m['kills'] / mins:.2f} kills and {m['deaths'] / mins:.2f} deaths a minute alive")
    print(f"  bolts {m['bolts']}, {100 * m['bolt_hits'] / max(1, m['bolts']):.0f}% met someone; healed {m['healed'] / mins:.0f} a minute alive")
    print(f"  kite: full {m['modes'][0]:.0f} s, small {m['modes'][1]:.0f}, folded {m['modes'][2]:.0f}, unfurling {m['modes'][3]:.0f}, down {m['modes'][4]:.0f}; shot down {m['kite_shot_down']} times")
    print(f"  Stake {m['uses'].get('staked', 0)} ({m['cart_stakes']} in the cart), reeled {m['uses'].get('reel', 0)}; on the line {m['rode']:.0f} s; Full cloth {m['uses'].get('cloth', 0)}, ready after {statistics.mean(m['charged'] or [0]):.0f} s")
    used = m["bolts"] > 50 and m["uses"].get("staked", 0) >= 1 and m["healed"] > 0
    print("  ok" if used and not errors else "  FAIL")
    sys.exit(0 if used and not errors else 1)


main()
