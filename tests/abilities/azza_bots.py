#!/usr/bin/env python3
"""Ten bots play whole rounds with an Azza on each crew. No network, no window, one process.

  python3 tests/abilities/azza_bots.py SEED [city|hill] [ROUNDS]    about a minute a round
"""
import json, os, subprocess, sys

GAME = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def main():
    seed = int(sys.argv[1]) if len(sys.argv) > 1 else 1
    where = sys.argv[2] if len(sys.argv) > 2 else "city"
    rounds = int(sys.argv[3]) if len(sys.argv) > 3 else 1
    text = subprocess.run(["nice", "-n", "19", "timeout", "200", "godot", "--headless", "--fixed-fps", "60", "--path", GAME, "res://tests/abilities/azza_bots_test.tscn", "--",
                           f"--seed={seed}", f"--map={where}", f"--rounds={rounds}", "--budget=170"],
                          stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True).stdout
    errors = [l for l in text.splitlines() if "SCRIPT ERROR" in l]
    line = next((l for l in text.splitlines() if l.startswith("RESULT ")), None)
    if not line or errors:
        at = text.find("SCRIPT ERROR")
        print("FAIL", text[at:at + 600] if at >= 0 else text[-1500:])
        sys.exit(1)
    r = json.loads(line[7:])
    m = r.get("azza")
    print(f"seed {seed} on {where}: {r['rounds']} rounds, {r['ticks'] / 3600:.0f} minutes, {r['tick_usec'] / 1000:.2f} ms per tick, wins {r['wins']}, "
          f"stood still {r['still']:.1f} s ({(m or {}).get('still_hero') or 'not her'} {r['still_where']})")
    if not m:
        print("FAIL no round finished")
        sys.exit(1)
    u = m["uses"]
    minutes = max(1e-9, m["seconds"] / 60)
    print(f"  the two Azzas: {minutes:.1f} minutes alive, {m['kills']} kills, {m['deaths']} deaths, {m['damage'] / minutes:.0f} damage and {m['healed'] / minutes:.0f} healed a minute")
    print(f"  fireball {m['balls']}: {100 * m['direct'] / max(1, m['balls']):.0f}% straight on somebody, {100 * m['splashed'] / max(1, m['balls']):.0f}% more splashed somebody")
    print(f"  frost {u.get('frost', 0)} (enemy feet in it {m['frost_feet']:.0f} s), drain {u.get('drain', 0)} (took from {u.get('drained', 0)}), "
          f"blackfire {u.get('blackfire', 0)} (burst early {m['cut']}, hit {m['orb_hit']}), flames bit {u.get('black_flames', 0)}")
    ok = r["rounds"] >= 1 and m["balls"] > 50 and min(u.get(k, 0) for k in ["frost", "drain", "blackfire"]) > 0 and m["frost_feet"] > 0 and m["orb_hit"] > 0 and r.get("errors", 0) == 0
    print("  ok    a full round or more; she throws, lays frost, drains and calls Blackfire" if ok else "  FAIL  no full round, or she does not use all of it")
    sys.exit(not ok)


main()
