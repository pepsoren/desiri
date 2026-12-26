#!/usr/bin/env python3
"""Bot matches with Ines in them. No network, no window.

  python3 tests/abilities/ines_bots.py SEED [MATCHES]    one match takes about half a minute
  python3 tests/abilities/ines_bots.py sum               adds up what the runs so far found
"""
import glob, json, os, subprocess, sys

GAME = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
BUDGET = int(os.environ.get("BUDGET", 100))  # seconds; more when the machine is busy
OUT = os.path.join(GAME, ".godot", "ines-bots")


def run(seed, matches):
    os.makedirs(OUT, exist_ok=True)
    text = subprocess.run(["nice", "-n", "19", "timeout", str(BUDGET + 35), "godot", "--headless", "--path", GAME, "res://tests/abilities/ines_bots_test.tscn", "--",
                           f"--seed={seed}", f"--matches={matches}", f"--budget={BUDGET}"],
                          stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True).stdout
    errors = [l for l in text.splitlines() if "SCRIPT ERROR" in l]
    line = next((l for l in text.splitlines() if l.startswith("RESULT ")), None)
    if not line or errors:
        print("FAIL", errors[:3], text[-1500:] if not line else "")
        sys.exit(1)
    json.dump(json.loads(line[7:]), open(f"{OUT}/{seed}.json", "w"))


def report():
    rs = [json.load(open(f)) for f in sorted(glob.glob(f"{OUT}/*.json"))]
    rs = [r for r in rs if "ines" in r]
    s = lambda k: sum(r["ines"][k] for r in rs)
    uses = {}
    for r in rs:
        for k, v in r["ines"]["uses"].items():
            uses[k] = uses.get(k, 0) + v
    m = s("seconds") / 60
    ticks = sum(r["ticks"] for r in rs)
    print(f"{len(rs)} runs, {sum(r['rounds'] for r in rs)} rounds, {ticks / 3600:.0f} minutes, {sum(r['tick_usec'] * r['ticks'] for r in rs) / ticks / 1000:.2f} ms per tick")
    print(f"  longest somebody stood still by accident {max(r['still'] for r in rs):.1f} s")
    print("  uses: " + ", ".join(f"{k} {v} ({v / m:.2f} a minute alive)" for k, v in uses.items()))
    print(f"  rifle {s('hits')} of {s('shots')} hit ({100 * s('hits') / max(1, s('shots')):.0f}%), {s('sent')} shots sent back, {s('recall_hits')} recalled hits, {s('final_hits')} called hits")
    print(f"  Ines: {s('kills') / m:.2f} kills and {s('deaths') / m:.2f} deaths a minute alive; most hanging {max(r['ines']['most_hanging'] for r in rs)}, embers {max(r['ines']['most_embers'] for r in rs)}")


if sys.argv[1] == "sum":
    report()
else:
    run(int(sys.argv[1]), int(sys.argv[2]) if len(sys.argv) > 2 else 1)
    report()
