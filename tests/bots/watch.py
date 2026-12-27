#!/usr/bin/env python3
"""Bot matches measured for how they play. No network, no window. Wrap in tools/gate.sh.

  python3 tests/bots/watch.py run NAME LEVEL SEED [MATCHES] [PEOPLE] [TRACK]   one process, kept under NAME
  python3 tests/bots/watch.py pace NAME [NAME ...]                             how the time goes by
  python3 tests/bots/watch.py sum NAME [NAME ...]                              the tables side by side
LEVEL: easy, normal, hard, or blue:red. A match takes about three minutes;
BUDGET=55 stops after that many seconds, wherever the match is. MAP=hill for the other map.
"""
import glob, json, os, subprocess, sys

GAME = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.environ.get("BOTS_OUT", os.path.join(GAME, ".godot", "bots-watch"))


def run(name, level, seed, matches=2, people=0, track=""):
    os.makedirs(f"{OUT}/{name}", exist_ok=True)
    cmd = ["timeout", "400", "godot", "--headless", "--path", GAME, "res://tests/bots/watch.tscn", "--fixed-fps", "60", "--",
           f"--seed={seed}", f"--matches={matches}", f"--budget={os.environ.get('BUDGET', '380')}", f"--level={level}", f"--people={people}"]
    if os.environ.get("CART"): # every round begins with the cart just taken, by the crews in turn
        cmd.append("--cart=1")
    if os.environ.get("MAP"):
        cmd.append("--map=" + os.environ["MAP"])
    if track:
        cmd.append(f"--track={os.path.abspath(track)}")
    text = subprocess.run(cmd, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True).stdout
    errors = sorted({l for l in text.splitlines() if "SCRIPT ERROR" in l})
    line = next((l for l in text.splitlines() if l.startswith("RESULT ")), None)
    open(f"{OUT}/{name}/{seed}.log", "w").write(text)
    if errors or not line:
        print("FAIL", *errors[:5], "" if line else text[-1500:], sep="\n")
    if not line:
        sys.exit(1)
    json.dump(json.loads(line[7:]), open(f"{OUT}/{name}/{seed}.json", "w"))
    r = json.loads(line[7:])
    print(name, seed, r["matches"], "matches", r["rounds"], "rounds", round(r["seconds"]), "s")


def add(rs, key):
    out = {}
    for r in rs:
        for k, v in r["watch"][key].items():
            out[k] = out.get(k, 0) + v
    return out


def pace(name):
    """How the time goes by: what the gameplay audit reads."""
    rs = [json.load(open(f)) for f in sorted(glob.glob(f"{OUT}/{name}/*.json"))]
    ps = [r["watch"]["pace"] for r in rs if "pace" in r.get("watch", {})]
    many = lambda k: sorted(sum((p[k] for p in ps), []))
    def spread(xs):
        return f"{xs[len(xs) // 10]:.1f} / {xs[len(xs) // 2]:.1f} / {xs[len(xs) * 9 // 10]:.1f}  ({len(xs)})" if xs else "-"
    out = {}
    for k, what in (("ttk", "first hurt to death, s"), ("contact", "out of base to first blow, s"), ("fights", "length of a fight, s"),
                    ("fight_deaths", "deaths in a fight"), ("lulls", "quiet between fights, s")):
        out[what + " (10% / half / 90%)"] = spread(many(k))
    ttk = many("ttk")
    out["deaths within 1 s of the first hurt"] = f"{sum(t < 1 for t in ttk) / max(1, len(ttk)):.0%}"
    spent = {k: sum(p["spent"][k] for p in ps) for k in ("fight", "quiet", "dead")}
    all_s = max(1, sum(spent.values()))
    out["time fighting / quiet / dead"] = " / ".join(f"{spent[k] / all_s:.0%}" for k in spent)
    out["time at the point or cart"] = f"{sum(p['objective'] for p in ps) / all_s:.0%}"
    for k in ("slow", "silence", "held"):
        out[f"{k}, s a minute alive"] = f"{sum(p['held'].get(k, 0) for p in ps) / max(1, all_s - spent['dead']) * 60:.1f}"
    fb = [sum(p["first_blood"][i] for p in ps) for i in (0, 1)]
    out["first kill of the round also captures"] = f"{fb[0] / max(1, fb[1]):.0%} of {fb[1]}"
    again, n, lens, reasons, matches, back, behind = 0, 0, [], {}, 0, 0, 0
    for p in ps:
        last, by = None, {}
        for r in p["rounds"]:
            m, win = r[0], r[1]
            lens.append(r[4]); reasons[r[7]] = reasons.get(r[7], 0) + 1
            if last and last[0] == m and last[1] >= 0 and win >= 0:
                n += 1; again += last[1] == win
            last = (m, win)
            by.setdefault(m, []).append(r)
        for m, l in by.items():
            end = l[-1]
            if max(end[2], end[3]) < 5: continue
            matches += 1
            won = int(end[3] > end[2])
            if any(r[2 + won] < r[3 - won] for r in l[:-1]): back += 1
            out.setdefault("whole matches: score, rounds, minutes of play", []).append(f"{end[2]}:{end[3]} {len(l)}r {sum(r[4] for r in l) / 60:.0f}m")
    out["the round's winner also takes the next"] = f"{again / max(1, n):.0%} of {n}"
    out["matches won after being behind"] = f"{back} of {matches}"
    out["length of a round, s"] = spread(sorted(lens))
    out["rounds end by"] = str(reasons)
    ults, kills = {}, {}
    for p in ps:
        for k, v in p["ult"].items(): ults[k] = ults.get(k, 0) + v
        for k, v in p["ult_kills"].items(): kills[k] = kills.get(k, 0) + v
    out["ultimates: used, kills in the 8 s after"] = "  ".join(f"{k} {ults[k]}/{kills.get(k, 0)}" for k in sorted(ults))
    for k, v in out.items():
        print(f"{k:58}{v}")


def table(name):
    rs = [json.load(open(f)) for f in sorted(glob.glob(f"{OUT}/{name}/*.json"))]
    rs = [r for r in rs if "watch" in r]
    s = lambda k: sum(r[k] for r in rs)
    q = lambda k: sum(r["watch"][k] for r in rs)
    two = lambda k: [sum(r["watch"][k][i] for r in rs) for i in (0, 1)]
    rounds, secs = max(1, s("rounds")), sum(r["watch"]["ticks"] for r in rs) / 60
    play = sum(r["watch"].get("play", sum(r["play_seconds"])) for r in rs)
    uses, met, alive = add(rs, "uses"), add(rs, "met"), add(rs, "alive")
    kills, deaths, damage, healed = add(rs, "kills"), add(rs, "deaths"), add(rs, "damage"), add(rs, "healed")
    out = {}
    out["rounds"] = s("rounds")
    out["ended by captors' delivery"] = f"{s('kept') / rounds:.0%}"
    out["ended by thieves' delivery"] = f"{s('thieves') / rounds:.0%}"
    out["ended by time"] = f"{s('timed_out') / rounds:.0%}"
    out["rounds with a steal"] = f"{s('stolen') / rounds:.0%}"
    out["nothing captured"] = s("nothing")
    out["seconds a round"] = f"{play / rounds:.0f}"
    caps = sum((r["watch"]["capture_at"] for r in rs), [])
    out["captured after"] = f"{sum(caps) / max(1, len(caps)):.0f} s"
    pts = [sum(r["points"][i] for r in rs) for i in (0, 1)]
    wins = two("round_wins")
    out["round wins blue : red"] = f"{wins[0]} : {wins[1]}"
    out["points to blue"] = f"{pts[0] / max(1, sum(pts)):.0%}"
    f = max(1, q("fights"))
    out["own side at the start of a fight"] = f"{q('fight_own') / f:.2f}"
    out["enemies there"] = f"{q('fight_foes') / f:.2f}"
    out["fights begun two or more short"] = f"{q('fight_under') / f:.0%}"
    out["deaths a minute of play"] = f"{q('all_deaths') / play * 60:.1f}"
    out["deaths alone against 3+"] = f"{q('alone') / max(1, q('all_deaths')):.0%}"
    c, o = q("cover_damage"), q("open_damage")
    out["damage taken a step from cover"] = f"{c / max(1, c + o):.0%}"
    foc = [sum(r["watch"]["focus"][i] for r in rs) for i in range(6)]
    n = max(1, sum(foc))
    out["shooters on one victim 1/2/3/4+"] = " ".join(f"{x / n:.0%}" for x in (foc[1], foc[2], foc[3], foc[4] + foc[5]))
    out["longest idle"] = f"{max(r['watch']['idle'] for r in rs):.1f} s"
    out["idle spells over 2 s a match"] = f"{q('idle_times') / max(1, s('matches')):.0f}"
    out["longest wait in a tunnel room / healing"] = f"{max(r['watch']['room_wait'] for r in rs):.0f} s / {max(r['watch']['idle_hurt'] for r in rs):.0f} s"
    jobs = add(rs, "idle_jobs")
    out["idle by job"] = " ".join(f"{k}:{v}" for k, v in sorted(jobs.items(), key=lambda j: -j[1])[:3])
    still, times = add(rs, "still") if all("still" in r["watch"] for r in rs) else {}, {}
    if still:
        times = add(rs, "still_times")
        out["within a metre over 2.5 s: share of all lives"] = f"{sum(still.values()) / max(1, sum(alive.values())):.1%}"
        for k in sorted(still, key=lambda k: -still[k])[:12]:
            out[f"  {k}"] = f"{times[k] / (play / 60):.2f}/min, {still[k] / times[k]:.1f} s"
    out["rifle hits"] = f"{q('shot_hits') / max(1, q('shots')):.0%}"
    for k in sorted(alive):
        m = alive[k] / 3600
        out[f"{k}: kills, deaths, damage, healing a min"] = f"{kills.get(k, 0) / m:.2f} {deaths.get(k, 0) / m:.2f} {damage.get(k, 0) / m:.0f} {healed.get(k, 0) / m:.0f}"
    for k in sorted(uses):
        if k not in ("beam", "pulse", "bolt"):
            out[f"use {k} a round" + (" (met)" if k in met else "")] = f"{uses[k] / rounds:.2f}" + (f" ({met[k] / rounds:.2f})" if k in met else "")
    out["beam on somebody"] = f"{met.get('beam', 0) / max(1, uses.get('beam', 1)):.0%}"
    out["ring stopped, a use"] = f"{q('ring_stops') / max(1, uses.get('ring', 1)):.1f}"
    out["toll reached, a use"] = f"{q('tolled') / max(1, uses.get('toll', 0)):.1f}"
    out["bells: caught an enemy, s over friends"] = f"{q('caught') / max(1, q('bells')):.0%} {q('saved') / max(1, q('bells')):.1f}"
    if q("person_deaths"):
        out["average person kills/deaths"] = f"{q('person_kills')}/{q('person_deaths')} = {q('person_kills') / q('person_deaths'):.2f}"
        won, lost = {}, {}
        for r in rs:
            for d, k in ((won, "person_won"), (lost, "person_lost")):
                for h, n in r["watch"].get(k, {}).items():
                    d[h] = d.get(h, 0) + n
        for h in sorted(set(won) | set(lost)):
            out[f"  as {h}"] = f"{won.get(h, 0)}/{lost.get(h, 0)}"
        k = two("crew_kills")
        out["blue kills/deaths"] = f"{k[0] / max(1, k[1]):.2f}"
    t = sum(r["watch"]["ticks"] for r in rs)
    out["bots, ms a tick"] = f"{sum(r['watch']['bot_usec'] * r['watch']['ticks'] for r in rs) / t / 1000:.2f}"
    out["worst thought, ms"] = f"{max(r['watch']['bot_worst'] for r in rs) / 1000:.1f}"
    out["thoughts over 5 ms, a minute"] = f"{sum(r['watch'].get('slow_thoughts', 0) for r in rs) / max(1, play) * 60:.1f}"
    out["whole game, ms a tick"] = f"{sum(r['tick_usec'] * r['ticks'] for r in rs) / s('ticks') / 1000:.2f}"
    worst = max(rs, key=lambda r: r["watch"]["idle"])
    out["_"] = worst["watch"]["idle_where"]
    return out


if __name__ == "__main__":
    a = sys.argv[1:]
    if a and a[0] == "run":
        run(a[1], a[2], int(a[3]), int(a[4]) if len(a) > 4 else 2, int(a[5]) if len(a) > 5 else 0, a[6] if len(a) > 6 else "")
    elif a and a[0] == "pace":
        for n in a[1:]:
            print(f"--- {n}")
            pace(n)
    elif a and a[0] == "sum":
        ts = [table(n) for n in a[1:]]
        keys = list(dict.fromkeys(k for t in ts for k in t if k != "_"))
        print(f"{'':44}" + "".join(f"{n:>22}" for n in a[1:]))
        for k in keys:
            print(f"{k:44}" + "".join(f"{str(t.get(k, '-')):>22}" for t in ts))
        for n, t in zip(a[1:], ts):
            print(f"longest idle, {n}: {t['_']}")
    else:
        print(__doc__)
