#!/usr/bin/env python3
"""Ten bots play whole rounds with a Moda on each crew. No network, no window, one process.

  python3 tests/abilities/moda_bots.py SEED [city|hill] [MATCHES]    about a minute and a half at most
"""
import json, os, subprocess, sys

GAME = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def main():
    seed = int(sys.argv[1]) if len(sys.argv) > 1 else 1
    where = sys.argv[2] if len(sys.argv) > 2 else "city"
    matches = int(sys.argv[3]) if len(sys.argv) > 3 else 1
    text = subprocess.run(["nice", "-n", "19", "timeout", "115", "godot", "--headless", "--fixed-fps", "60", "--path", GAME, "res://tests/abilities/moda_bots.tscn", "--",
                           f"--seed={seed}", f"--map={where}", f"--matches={matches}", "--budget=80"],
                          stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True).stdout
    errors = [l for l in text.splitlines() if "SCRIPT ERROR" in l]
    line = next((l for l in text.splitlines() if l.startswith("RESULT ")), None)
    if not line or errors:
        at = text.find("SCRIPT ERROR")
        print("FAIL", text[at:at + 600] if at >= 0 else text[-1500:])
        sys.exit(1)
    r = json.loads(line[7:])
    m = r.get("moda")
    print(f"seed {seed} on {where}: {r['matches']} matches, {r['rounds']} rounds, {r['ticks'] / 3600:.0f} minutes, {r['tick_usec'] / 1000:.2f} ms per tick, wins {r['wins']}, "
          f"stood still {r['still']:.1f} s ({(m or {}).get('still_hero', '?')} {r['still_where']})")
    if not m:
        print("FAIL no round finished")
        sys.exit(1)
    minutes = max(1e-9, m["seconds"] / 60)
    print(f"  the two Modas: {m['seconds'] / 60:.1f} minutes alive, {m['kills']} kills, {m['deaths']} deaths")
    print(f"  minigun {m['shots']} shots, {100 * m['hits'] / max(1, m['shots']):.0f}% on somebody, spinning {100 * m['spinning'] / max(1, m['seconds']):.0f}% of the time, overheated {m['overheats']} times")
    used = m["uses"]
    print(f"  shotgun {used.get('shotgun', 0)} ({m['blasts']} hit, {m['pellets']} pellets), shields {m['walls']} ({m['rode']} on the cart) took {m['stopped']:.0f}, rallies {used.get('rally', 0)} reaching {m['reached']}")
    ok = m["shots"] > 100 and used.get("shotgun", 0) > 0 and m["walls"] > 0 and m["stopped"] > 0
    print("  ok    he shoots, blasts and puts his shield in the way" if ok else "  FAIL  he does not use all of it")
    sys.exit(not ok)


main()
