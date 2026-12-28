#!/usr/bin/env python3
"""Ten bots play whole rounds with a Merjensy on each crew. No network, no window, one process.

  python3 tests/abilities/merjensy_bots.py SEED [MATCHES]    about a minute and a half at most
"""
import json, os, subprocess, sys

GAME = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
BUDGET = int(os.environ.get("BUDGET", 80))  # seconds; more when the machine is busy


def main():
    seed = int(sys.argv[1]) if len(sys.argv) > 1 else 1
    matches = int(sys.argv[2]) if len(sys.argv) > 2 else 1
    text = subprocess.run(["nice", "-n", "19", "timeout", str(BUDGET + 35), "godot", "--headless", "--fixed-fps", "60", "--path", GAME, "res://tests/abilities/merjensy_bots.tscn", "--",
                           f"--seed={seed}", f"--matches={matches}", f"--budget={BUDGET}", "--mirror", "--five=anka,ines,reva,koshen,merjensy", *([f"--map={os.environ['MAP']}"] if os.environ.get("MAP") else []), *([f"--bot={os.environ['BOT']}"] if os.environ.get("BOT") else []), *(["--verbose"] if os.environ.get("VERBOSE") else [])],
                          stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True).stdout
    errors = [l for l in text.splitlines() if "SCRIPT ERROR" in l]
    line = next((l for l in text.splitlines() if l.startswith("RESULT ")), None)
    if not line or errors:
        at = text.find("SCRIPT ERROR")
        print("FAIL", text[at:at + 600] if at >= 0 else text[-1500:])
        sys.exit(1)
    r = json.loads(line[7:])
    m = r.get("merjensy")
    print(f"seed {seed}: {r['matches']} matches, {r['rounds']} rounds, {r['ticks'] / 3600:.0f} minutes, {r['tick_usec'] / 1000:.2f} ms per tick, wins {r['wins']}, stood still {r['still']:.1f} s ({(m or {}).get('still_hero', '?')}, {r['still_where']})")
    if os.environ.get("VERBOSE"):
        print("\n".join(l for l in text.splitlines() if l.startswith("ULT")))
    if not m:
        print("FAIL no round finished")
        sys.exit(1)
    minutes = max(1e-9, m["seconds"] / 60)
    lives = m["lives"] or [0]
    print(f"  Merjensy, {m['seconds'] / 60:.1f} minutes alive, a life {sum(lives) / len(lives):.1f} s")
    print("  used " + ", ".join(f"{k} {v}" for k, v in sorted(m["uses"].items())))
    print(f"  healed {m['healed'] / minutes:.0f} a minute, lamps lit {m['lit'] / max(1e-9, m['seconds']):.1f} on average (most {m['most']}), fed {m['fed']:.0f} s, enemies outlined {m['outlined']:.0f} s")
    print(f"  friends hurt near her {m['need']:.0f} s: in her light {m['helped'] / max(1, m['need']):.0%}, in a fed one {m['need_fed'] / max(1, m['need']):.0%}; else " + ", ".join(f"{k} {v / max(1, m['need']):.0%}" for k, v in m["why"].items()))
    print(f"  burst hits {m['burst_hits']}, bursts defused {m['defused']}, her lamps broken {m['broken']}, beam damage {m['damage']}, enemy lamps/things hit {m['enemy_lamps_shot']} times")
    print(f"  lamps thrown: {m['spots']}; ultimate ready {m['ready']} times, used {m['uses'].get('light', 0)}")


main()
