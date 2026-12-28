#!/usr/bin/env python3
"""Ten bots play whole matches, headless and faster than real time, four runs side by side.

  python3 tests/main/bots.py            8 matches (2 per run)
  python3 tests/main/bots.py 3 50       3 matches per run, seeds from 50
  python3 tests/main/bots.py hill 3 50  the same on that map
  FIVE=anka,ines,reva,morra,azza python3 tests/main/bots.py 1    these five on both sides
  RUNS=2 python3 tests/main/bots.py hill 1 50 560   two runs, each with 560 seconds for it instead of 480
"""
import json, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(GAME, "tests", "net"))
from netrig import Guard

LOGS = os.environ.get("LOGS", os.path.join(GAME, ".godot", "main-test-logs"))
RUNS = int(os.environ.get("RUNS", 4))


def main():
    args = sys.argv[1:]
    on = args.pop(0) if args and not args[0].isdigit() else "city"
    matches = int(args[0]) if args else 2
    seed = int(args[1]) if len(args) > 1 else 11
    budget = int(args[2]) if len(args) > 2 else 480
    os.makedirs(LOGS, exist_ok=True)
    logs = [f"{LOGS}/bots-{i}.log" for i in range(RUNS)]
    with Guard() as guard:
        guard.room_for(RUNS)
        ps = [guard.godot(GAME, logs[i], "res://tests/main/bots_test.tscn", "--fixed-fps", "60", "--",
                          f"--map={on}", f"--matches={matches}", f"--seed={seed + i * 101}", f"--budget={budget}", "--mirror", *([f"--five={os.environ['FIVE']}"] if os.environ.get("FIVE") else [])) for i in range(RUNS)]
        for p in ps:
            p.wait(budget + 60)
    total, plays, lives, failed, heroes = {}, [], [], [], {}
    for log in logs:
        text = open(log, errors="replace").read()
        line = next((l for l in text.splitlines() if l.startswith("RESULT ")), None)
        if line is None:
            raise SystemExit(f"no result in {log}:\n{text[-2000:]}")
        failed += [l for l in text.splitlines() if "SCRIPT ERROR" in l]
        r = json.loads(line[7:])
        print(f"  run: {r['matches']} matches, {r['rounds']} rounds, wins {r['wins']}, {r['ticks']} ticks in {r['seconds']:.0f} s, "
              f"{r['tick_usec'] / 1000:.2f} ms per tick, stood still {r['still']:.1f} s ({r['still_where']})")
        plays += r.pop("play_seconds")
        lives += r.pop("lives")
        for key, (seconds, kills, deaths, still) in r.pop("heroes").items():
            h = heroes.setdefault(key, [0.0, 0, 0, 0.0])
            heroes[key] = [h[0] + seconds, h[1] + kills, h[2] + deaths, max(h[3], still)]
        for k, v in r.items():
            if isinstance(v, list):
                total[k] = [a + b for a, b in zip(total.get(k, [0] * len(v)), v)]
            elif k in ("still", "still_any", "seconds"):
                total[k] = max(total.get(k, 0), v)
            elif k != "still_where":
                total[k] = total.get(k, 0) + v
    n = total["rounds"]
    print(f"""
matches            {total['matches']}
rounds             {n}
captured           {total['captured']}
delivered, captors {total['kept']}
stolen (rounds)    {total['stolen']}   steals {total['steals']}
delivered, thieves {total['thieves']}
timed out          {total['timed_out']}   never captured {total['nothing']}
round length       {sum(plays) / len(plays):.0f} s of play on average, {min(plays):.0f} to {max(plays):.0f}
match wins         blue {total['wins'][0]}  red {total['wins'][1]}
routes, delivered  {total['taken']}, {total['home']}
points             {total['points'][0]} / {total['points'][1]}
longest still      {total['still']:.1f} s by accident, {total['still_any']:.1f} s for any reason
point-fight kills  {total['point_kills']}, {total['balcony_kills'] / max(1, total['point_kills']):.0%} from a balcony""")

    # A life that ended without a death (round over) only counts for times it was watched for.
    def killed_within(seconds):
        seen = [(t, died) for t, died in lives if died or t >= seconds]
        return sum(died and t <= seconds for t, died in seen) / max(1, len(seen))

    for key, (seconds, kills, deaths, still) in sorted(heroes.items()):
        print(f"{key:18} {seconds / 60:.0f} minutes alive, {kills} kills, {deaths} deaths, still {still:.1f} s")
    alive = sorted(t for t, died in lives if died)
    print(f"tunnel lives       {len(lives)}: killed within 3 s {killed_within(3):.1%}, within 6 s {killed_within(6):.1%}, "
          f"median time alive {alive[len(alive) // 2] if alive else 0:.1f} s")

    def check(ok, text):
        print(("  ok    " if ok else "  FAIL  ") + text)
        if not ok:
            failed.append(text)

    check(total["matches"] >= 5, f"{total['matches']} full matches")
    check(total["kept"] > 0 and total["steals"] > 0 and total["thieves"] > 0, "the cart gets delivered, stolen and delivered by thieves")
    share = total["points"][0] / max(1, sum(total["points"]))
    check(0.3 <= share <= 0.7, f"neither side of the map clearly scores more, with the same heroes on both: {share:.0%} of points to the first")
    check(total["still"] < 8, f"nobody stuck: {total['still']:.1f} s at most")
    print("all passed" if not failed else f"{len(failed)} failed: {failed[:3]}")
    sys.exit(bool(failed))


main()
