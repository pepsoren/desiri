#!/usr/bin/env python3
"""Ten bots play whole rounds with a Sella on each crew. No network, no window, one process.

  python3 tests/abilities/sella_bots.py SEED [city|hill] [ROUNDS]    about a minute a round
"""
import json, os, subprocess, sys

GAME = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def main():
    seed = int(sys.argv[1]) if len(sys.argv) > 1 else 1
    where = sys.argv[2] if len(sys.argv) > 2 else "city"
    rounds = int(sys.argv[3]) if len(sys.argv) > 3 else 1
    text = subprocess.run(["nice", "-n", "19", "timeout", "200", "godot", "--headless", "--fixed-fps", "60", "--path", GAME, "res://tests/abilities/sella_bots_test.tscn", "--",
                           f"--seed={seed}", f"--map={where}", f"--rounds={rounds}", "--budget=170"],
                          stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True).stdout
    errors = [l for l in text.splitlines() if "SCRIPT ERROR" in l or l.startswith("ERROR") and "at exit" not in l]
    line = next((l for l in text.splitlines() if l.startswith("RESULT ")), None)
    if not line or any("SCRIPT ERROR" in l for l in errors):
        at = text.find("SCRIPT ERROR")
        print("FAIL", text[at:at + 600] if at >= 0 else text[-1500:])
        sys.exit(1)
    r = json.loads(line[7:])
    m = r.get("sella")
    print(f"seed {seed} on {where}: {r['rounds']} rounds, {r['ticks'] / 3600:.0f} minutes, {r['tick_usec'] / 1000:.2f} ms per tick, wins {r['wins']}, "
          f"stood still {r['still']:.1f} s ({(m or {}).get('still_hero') or 'not her'} {r['still_where']})")
    if errors:
        print("  errors:", errors[:3])
    if not m:
        print("FAIL no round finished")
        sys.exit(1)
    u = m["uses"]
    minutes = max(1e-9, m["seconds"] / 60)
    print(f"  the two Sellas: {minutes:.1f} minutes alive, {m['kills']} kills, {m['deaths']} deaths, {m['damage'] / minutes:.0f} damage a minute")
    print(f"  pods thrown {u.get('sella_pod', 0)} ({m['direct']} straight on somebody), {m['standing'] / max(1.0, m['seconds']):.1f} standing per Sella, "
          f"{m['triggered']} went off by themselves, {m['popped']} people caught by a popping")
    print(f"  harvest {u.get('harvest', 0)}, mushroom {u.get('mushroom', 0)} (threw its crew {m['bounced_friend']} times, the others {m['bounced_foe']}), "
          f"seed head {u.get('seed', 0)} (rain struck {m['rain_hit']}, torn {m['torn']})")
    ok = r["rounds"] >= 1 and u.get("sella_pod", 0) > 50 and min(u.get(k, 0) for k in ["harvest", "mushroom", "seed", "sella_trigger"]) > 0 and m["popped"] > 0 and r.get("errors", 0) == 0 and not errors
    print("  ok    a full round or more; she plants, throws, harvests, grows mushrooms and opens the seed head" if ok else "  FAIL  no full round, or she does not use all of it")
    sys.exit(not ok)


main()
