#!/usr/bin/env python3
"""Real sockets, real time: a dedicated server and real clients on this machine.

  python3 tests/main/live.py net    two clients see the same game and never the other crew's route early
  python3 tests/main/live.py join   a person takes a bot's place, and the bot comes back when they leave
  python3 tests/main/live.py picks  the hero pick: two after one hero, leaving, time out, joining late, cheats, secrecy
  python3 tests/main/live.py perf   server time per tick with a full game
  python3 tests/main/live.py friends  people who join a hosted game are on the host's crew until it is full
  python3 tests/main/live.py help   the --test command line options work
  python3 tests/main/live.py flow   the whole loop at 100 ms: screens, veil, countdowns, the server going
  python3 tests/main/live.py hosted the host leaving a game others are in
"""
import json, os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(GAME, "tests", "net"))
from netrig import Guard, Proxy

LOGS = os.path.join(GAME, ".godot", "main-test-logs")
SCENE = "res://tests/main/live_test.tscn"
NARROW = 1200 # bytes of ours in a packet: every line carries that
failures = []


def check(ok, text):
    print(("  ok    " if ok else "  FAIL  ") + text)
    if not ok:
        failures.append(text)


def result(log):
    text = open(log, errors="replace").read()
    errors = [l for l in text.splitlines() if "SCRIPT ERROR" in l or l.startswith("ERROR: Condition") or "Parse Error" in l]
    line = next((l for l in text.splitlines() if l.startswith("RESULT ")), None)
    if line is None:
        raise SystemExit(f"no result in {log}:\n{text[-2000:]}")
    return json.loads(line[7:]), errors


def help_():
    """The --test options, given to the real game on its command line."""
    os.makedirs(LOGS, exist_ok=True)
    logs = [f"{LOGS}/help-0.log", f"{LOGS}/help-1.log"]
    with Guard() as guard:
        guard.room_for(2)
        server = guard.godot(GAME, logs[0], "--", "--server", "--map=city", "--port=8833", "--test", "--skip-vote", "--bots=4",
                             "--cart=1:0.5", "--tp=3,0,4")
        time.sleep(3.0)
        client = guard.godot(GAME, logs[1], SCENE, "--", "--role=Ana", "--port=8833", "--life=8", "--wait=0.5")
        client.wait(30)
    r, errors = result(logs[1])
    check(not errors and "SCRIPT ERROR" not in open(logs[0], errors="replace").read(), "no script errors")
    states = [m for kind, m in r["record"] if kind == "state"]
    rosters = [m for kind, m in r["record"] if kind == "roster"]
    check(bool(states) and states[0]["phase"] == 1, "--skip-vote: play had started without a vote")
    check(bool(rosters) and sum(x["bot"] for x in rosters[-1].values()) == 4 and len(rosters[-1]) == 5,
          "--bots=4: four bots and the person")
    check(any(s["holder"] == 1 and 0.4 < s["progress"] < 0.75 for s in states), "--cart=1:0.5: crew 1 holds it half way")
    check(r["at"] and abs(r["at"][0] - 3) < 2 and abs(r["at"][2] - 4) < 2, f"--tp=3,0,4: the person appeared at {r['at']}")


def friends():
    """The real game, hosted from the menu's Play, and people joining it: two at once, then three more."""
    os.makedirs(LOGS, exist_ok=True)
    names = ["Ana", "Bo", "Cy", "Di", "Ed"]
    logs = [f"{LOGS}/friends-{i}.log" for i in range(len(names) + 1)]
    with Guard() as guard:
        guard.room_for(len(logs))
        guard.godot(GAME, logs[0], "--", "--host", "--map=city", "--scripted", "--name=Hal", "--port=8834")
        time.sleep(3.0)
        ps = []
        for i, name in enumerate(names):
            ps.append(guard.godot(GAME, logs[i + 1], SCENE, "--", f"--role={name}", "--port=8834", f"--life={18 - i}", "--wait=0.5"))
            time.sleep(0.0 if i == 0 else 1.0)
        for p in ps:
            p.wait(40)
    check("SCRIPT ERROR" not in open(logs[0], errors="replace").read(), "no script errors on the host")
    r, errors = result(logs[1])
    check(not errors, f"no script errors {errors[:3]}")
    seen = {}
    for kind, m in r["record"]:
        if kind == "roster":
            people = {id: x["crew"] for id, x in m.items() if not x["bot"]}
            seen[len(people)] = (people, [sum(x["crew"] == c for x in m.values()) for c in (0, 1)])
            if len(people) == 6: # after this they start to leave
                break
    for n in (3, 5):
        people, sizes = seen.get(n, ({}, []))
        check(len(people) == n and set(people.values()) == {people.get("1")} and max(sizes) <= 5, f"{n} people: all with the host {people} {sizes}")
    people, sizes = seen.get(6, ({}, []))
    check(sorted(people.values()).count(people.get("1")) == 5 and sizes == [5, 5], f"the sixth plays against them {people} {sizes}")


def hero():
    """The real game started with a hero already chosen: ./play.sh -- --host --hero=sunday
    Looked at after the doors have opened: before, the other crew's heroes are not told."""
    os.makedirs(LOGS, exist_ok=True)
    logs = [f"{LOGS}/hero-0.log", f"{LOGS}/hero-1.log"]
    with Guard() as guard:
        guard.room_for(2)
        guard.godot(GAME, logs[0], "--", "--host", "--map=city", "--hero=sunday", "--scripted", "--name=Hal", "--port=8835", "--test", "--skip-vote")
        time.sleep(3.0)
        guard.godot(GAME, logs[1], SCENE, "--", "--role=Ana", "--port=8835", "--life=7", "--wait=0.5").wait(30)
    check("SCRIPT ERROR" not in open(logs[0], errors="replace").read(), "no script errors on the host")
    r, errors = result(logs[1])
    check(not errors, f"no script errors {errors[:3]}")
    people = r["heroes"]
    host = next(p for p in people if p["id"] == 1)
    check(host["hero"] == "sunday" and host["health"] == 400, f"the host is Sunday with 400 health {host}")
    crews = [[p["hero"] for p in people if p["crew"] == c] for c in (0, 1)]
    check(len(people) == 10 and crews[host["crew"]].count("sunday") == 1 and all(len(set(c)) == 5 for c in crews), f"and the bots were dealt the rest, nobody twice in a crew {crews}")


def play(name, port, plan, life, clients):
    """clients: (name, extra args)"""
    os.makedirs(LOGS, exist_ok=True)
    logs = [f"{LOGS}/{name}-{i}.log" for i in range(len(clients) + 1)]
    with Guard() as guard:
        guard.room_for(len(clients) + 1)
        ps = [guard.godot(GAME, logs[0], SCENE, "--", "--role=server", f"--port={port}", f"--plan={plan}", f"--life={life + 3}")]
        time.sleep(1.0)
        for i, (role, extra) in enumerate(clients):
            ps.append(guard.godot(GAME, logs[i + 1], SCENE, "--", f"--role={role}", f"--port={port}", f"--plan={plan}", f"--life={life}", *extra))
            time.sleep(0.5)
        for p in ps:
            p.wait(life + 30)
    out, errors = [], []
    for log in logs:
        r, e = result(log)
        out.append(r)
        errors += e
    check(not errors, f"no script errors {errors[:3]}")
    return out[0], out[1:]


def net():
    server, clients = play("net", 8830, "net", 36, [("Ana", []), ("Bo", ["--wait=2.5"])])
    by_tick = {s[0]: s for s in server["samples"]}
    check(sorted(c["crew"] for c in clients) == [0, 1], "the two people are on opposite crews")
    check(server["routes"] == [0, 2], f"the server took their votes: routes {server['routes']}")
    for c in clients:
        me, other = c["crew"], 1 - c["crew"]
        secret = server["routes"][other]
        states = [m for kind, m in c["record"] if kind == "state"]
        print(f"  crew {me}: {len(c['record'])} messages, {len(states)} states")
        # phase, score, holder and cart against what the server had at that tick
        wrong, far = 0, 0.0
        for s in states:
            t = by_tick.get(s["tick"])
            if not t:
                continue
            wrong += [s["phase"], s["scores"], s["holder"]] != [t[1], t[2], t[3]]
            far = max(far, sum((a - b) ** 2 for a, b in zip(s["cart_xform"], t[4:7])) ** 0.5)
        check(len(states) > 200 and wrong == 0 and far < 0.05, f"same phase, score and holder as the server in every state ({wrong} wrong), cart within {far * 100:.1f} cm")
        drawn = []
        for tick, *at in c["drawn"]:
            a, b = by_tick.get(int(tick)), by_tick.get(int(tick) + 1)
            if a and b:
                f = tick - int(tick)
                there = [a[7 + i] + (b[7 + i] - a[7 + i]) * f for i in range(3)]
                jump = sum((x - y) ** 2 for x, y in zip(a[7:], b[7:])) ** 0.5
                if jump < 1:
                    drawn.append(sum((x - y) ** 2 for x, y in zip(at, there)) ** 0.5)
        drawn.sort()
        check(len(drawn) > 40 and drawn[len(drawn) * 95 // 100] < 0.02, f"cart on screen, where it is solid at that moment: 95% within {100 * drawn[len(drawn) * 95 // 100]:.0f} cm, worst {100 * drawn[-1]:.0f} cm, {len(drawn)} looks")
        # secrecy: walk every message in the order it arrived
        held, round_number, leaks, keys, early = False, None, [], set(), 0
        for kind, m in c["record"]:
            keys |= {k for k in m if "route" in k.lower() or "votes" in k.lower()}
            if kind == "state":
                if m["round"] != round_number:
                    round_number, held = m["round"], False
                held = held or m["holder"] == other
                if not held:
                    early += 1
                    if m["enemy_route"] != -1 or (m["holder"] != me and m["holder_route"] != -1) or (m["holder"] == me and m["holder_route"] != m["my_route"]):
                        leaks.append(m)
                    foreign = [v for v in m["my_votes"] if int(v) == clients[1 - clients.index(c)]["id"]]
                    if foreign:
                        leaks.append(m)
            elif any("route" in k.lower() or "votes" in k.lower() for k in m):
                leaks.append(m)
        check(keys <= {"my_route", "enemy_route", "holder_route", "my_votes"}, f"only these carry routes: {sorted(keys)}")
        check(early > 50 and not leaks, f"{early} messages before the enemy held the cart, {len(leaks)} of them showed their route {leaks[:1]}")
        shown = [m["enemy_route"] for kind, m in c["record"] if kind == "state" and m["enemy_route"] != -1]
        check(bool(shown) and set(shown) == {secret}, "and it does arrive once they hold it")
        check(c["moved"] > 15, f"this client walked {c['moved']:.0f} m")
    check(server["samples"][-1][2] == [0, 2], f"final score on the server {server['samples'][-1][2]}")
    scores = [[m for k, m in c["record"] if k == "state"][-1]["scores"] for c in clients]
    check(scores == [[0, 2], [0, 2]], f"and on both clients {scores}")


def flow():
    """The whole loop at 100 ms round trip: choosing, the veil over the other crew, every countdown on
    the same moment for both, the second round's vote, and the server going away."""
    os.makedirs(LOGS, exist_ok=True)
    logs = [f"{LOGS}/flow-{i}.log" for i in range(4)]
    proxy = Proxy(8721, 8720, rtt_ms=100)
    proxy.start()
    try:
        with Guard() as guard:
            guard.room_for(len(logs))
            ps = [guard.godot(GAME, logs[0], SCENE, "--", "--role=server", "--port=8720", "--plan=flow", "--life=66")]
            time.sleep(1.0)
            for i, name in enumerate(["Ana", "Bo", "Cy"]):
                ps.append(guard.godot(GAME, logs[i + 1], SCENE, "--", f"--role={name}", "--port=8721", "--plan=flow", "--life=72", f"--wait={0.5 + i * 0.3}"))
                time.sleep(0.3)
            for p in ps:
                p.wait(110)
    finally:
        proxy.close()
    out, errors = [], []
    for log in logs:
        r, e = result(log)
        out.append(r)
        errors += e
    server, ana, bo, cy = out
    check(not errors, f"no script errors {errors[:3]}")
    check(proxy.mean_delay_ms()["up"] > 45 and proxy.mean_delay_ms()["down"] > 45, f"the connection really was slow {proxy.mean_delay_ms()}")
    check(ana["crew"] == cy["crew"] != bo["crew"], f"crews {[ana['crew'], bo['crew'], cy['crew']]}")
    # the choosing: hero, then route, then the base, then the game; the second round asks only for the route
    for name, c in zip(["Ana", "Bo", "Cy"], out[1:]):
        check("hero" in [s[2] for s in c["steps"] if s[1] == 4], f"{name}: first everybody chooses a hero")
        first = [s[2] for s in c["steps"] if s[0] == 1 and s[1] == 0]
        first = [s for i, s in enumerate(first) if i == 0 or first[i - 1] != s]
        check(first in (["route", "corner"], ["corner", "route", "corner"]), f"{name}: in the base it goes route, then nothing but the corner {first}")
        second = [s[2] for s in c["steps"] if s[0] == 2 and s[1] == 0]
        second = [s for i, s in enumerate(second) if i == 0 or second[i - 1] != s]
        check(second[:2] == ["route", "corner"], f"{name}: round 2 asks only for the route {second}")
    check(26 < server["play_at"] < 42, f"everyone had chosen, so the doors opened early ({server['play_at']:.1f} s)")
    # the veil
    ana_hero, bo_hero = ana["mine"], bo["mine"]
    a, b = str(ana["id"]), str(bo["id"])
    check(ana_hero in cy["bodies"][a]["keys"], f"a crew mate sees Ana as {ana_hero} behind the doors {cy['bodies'][a]['keys']}")
    for name, c in zip(["Ana", "Bo", "Cy"], out[1:]):
        other = [v for v in c["bodies"].values() if v["crew"] != c["crew"]]
        # (a change is only allowed in the last moment, when the news of the doors opening is arriving)
        early = [(v["keys"], v["when"]) for v in other if any(left > 0.5 for _, left in v["when"][1:])]
        check(len(other) >= 5 and not early, f"{name}: the other crew's heroes never changed behind the doors {early}")
        check(all(v["far"] < 0.05 for v in other), f"{name}: nor did they move ({max(v['far'] for v in other):.2f} m)")
        mates = [v for v in c["bodies"].values() if v["crew"] == c["crew"]]
        check(sum(v["now"] != "gun" for v in mates) >= 5 and not any(v.get("back") for v in mates),
              f"{name}: while their own crew is seen in its heroes, and stays in them {[v['keys'] for v in mates]}")
    check(bo["revealed"][a] == ana_hero and ana["revealed"][b] == bo_hero and cy["revealed"][b] == bo_hero,
          f"and with the doors open everyone is who they are {bo['revealed'][a]} {ana['revealed'][b]}")
    # the countdowns
    real = {(k, n, r): t for k, n, r, t in server["seconds"]}
    wanted = [("doors", n, 1) for n in range(10, -1, -1)] + [("back", n, 1) for n in (3, 2, 1)] + [("next", n, 1) for n in (3, 2, 1)]
    ticks = [{(k, n, r): t for k, n, r, t in c["ticks"]} for c in out[1:]]
    for name, mine in zip(["Ana", "Bo", "Cy"], ticks):
        missing = [w for w in wanted if w not in mine]
        check(not missing, f"{name}: every second is counted {missing}")
    apart = [max(m[w] for m in ticks) - min(m[w] for m in ticks) for w in wanted if all(w in m for m in ticks)]
    check(apart and max(apart) < 0.1, f"the three hear the same second within {1000 * max(apart or [9]):.0f} ms")
    off = [m[w] - real[w] for m in ticks for w in wanted if w in m and w in real and w[0] != "back" and w[1] > 0]
    check(len(off) > 30 and max(abs(x) for x in off) < 0.2, f"and on the server's second: {1000 * min(off or [9]):.0f} to {1000 * max(off or [9]):.0f} ms")
    for name, c in zip(["Ana", "Bo", "Cy"], out[1:]):
        check(c.get("gone") == "Lost the server" and c["left"] == "Lost the server", f"{name}: the server gone, back on the menu with a word ({c.get('gone')!r})")


def hosted():
    """A game someone hosts from the menu, and the host leaving while others are in it."""
    os.makedirs(LOGS, exist_ok=True)
    logs = [f"{LOGS}/hosted-{i}.log" for i in range(3)]
    with Guard() as guard:
        guard.room_for(len(logs))
        ps = [guard.godot(GAME, logs[0], SCENE, "--", "--role=Hal", "--host=1", "--port=8722", "--plan=flow", "--leave=9", "--life=14", "--wait=0.2")]
        time.sleep(2.0)
        for i, name in enumerate(["Ana", "Bo"]):
            ps.append(guard.godot(GAME, logs[i + 1], SCENE, "--", f"--role={name}", "--port=8722", "--plan=flow", "--life=14", "--wait=0.3"))
            time.sleep(0.3)
        for p in ps:
            p.wait(60)
    out, errors = [], []
    for log in logs:
        r, e = result(log)
        out.append(r)
        errors += e
    check(not errors, f"no script errors {errors[:3]}")
    check(out[0].get("gone") == "" and out[0]["left"] == "", f"the host is back on the menu without a word ({out[0].get('gone')!r})")
    for name, c in zip(["Ana", "Bo"], out[1:]):
        check(c.get("gone") == "Host left" and c["left"] == "Host left", f"{name}: told the host left, and on the menu ({c.get('gone')!r})")


def lobby():
    """HOST on the menu: people wait in the lobby, take sides, and PLAY puts them in the match. And a host who leaves."""
    os.makedirs(LOGS, exist_ok=True)
    scene = "res://tests/main/lobby_test.tscn"
    who = [("Hal", 8850, 49, 0), ("Ana", 8850, 47, 1.0), ("Bo", 8850, 47, 0), ("Cy", 8850, 40, 0), ("Di", 8850, 7, 34), ("Gone", 8851, 40, 0), ("Eva", 8851, 14, 1.0)]
    logs = {w[0]: f"{LOGS}/lobby-{w[0]}.log" for w in who}
    with Guard() as guard:
        def run(some):
            guard.room_for(5)
            ps = []
            for name, port, life, wait in some:
                time.sleep(wait)
                ps.append(guard.godot(GAME, logs[name], scene, "--", f"--role={name}", f"--port={port}", f"--life={life}"))
            for p in ps:
                p.wait(90)
        run(who[5:])
        run(who[:5])
    r, errors = {}, []
    for name, log in logs.items():
        r[name], e = result(log)
        errors += e
    hal, ana, bo, cy, di, gone, eva = r.values()
    check(not errors, f"no script errors {errors[:3]}")
    check(gone["menu"] and gone["left"] == [""], "a host who leaves the lobby is back on the menu's Games page")
    check(eva["page"] and eva["left"] == ["Host left"] and not eva["lobby_up"], f"and the guest is told {eva['left']}")
    check(hal["hosted"], "HOST on the Games page opens a lobby led from here")
    crews = {p["name"]: p["crew"] for p in hal["four"].values()}
    check(set(crews) == {"Hal", "Ana", "Bo", "Cy"} and hal["alone_in_world"], f"four in the lobby, nobody in a match {crews}")
    check(ana["page"] and bo["page"], "guests see the lobby")
    check(cy["left"] == ["Removed"] and cy["crew"] == -1, f"Cy was taken out {cy['left']}")
    after = {p["name"]: p["crew"] for p in hal["before"].values()}
    check(after == {"Hal": 0, "Ana": 1, "Bo": 0}, f"after 27 s the rest are still there, Ana on the other side {after}")
    check(bo["seen"] == ["city", "hard"] == ana["seen"], f"guests see what the host chose {bo['seen']}")
    for name, x, crew in (("Hal", hal, 0), ("Ana", ana, 1), ("Bo", bo, 0)):
        check(x["crew"] == crew and x["map"] == "city" and not x["lobby_up"], f"{name} plays in crew {x['crew']} on {x['map']}")
        check(x["over"] and not [w for w in x["left"] if w], f"{name} was never thrown out {x['left']}")
    check(di["crew"] == 0 and di["map"] == "city", f"Di comes when it runs, to the host's crew {di['crew']}")
    people = {n: c for n, c, bot in di["roster"] if not bot}
    sizes = [sum(x[1] == c for x in di["roster"]) for c in (0, 1)]
    check(people == {"Hal": 0, "Ana": 1, "Bo": 0, "Di": 0} and sizes == [5, 5], f"everyone by name, bots in the rest {people} {sizes}")


def end():
    """4 to 4: a capture wins, and the host and a guest, on one side or on two, both get the last page.
    Between them a line that swallows longer packets, as a VPN such as Hamachi may, and the second time also
    one in ten of the others. (At one in five, each way, one message in 150 is lost five times running, and what
    follows it waits 5 to 10 s: about every third run something came too late for this test.)"""
    os.makedirs(LOGS, exist_ok=True)
    scene = "res://tests/main/end_test.tscn"
    for port, extra, loss in ((8855, [], 0), (8856, ["--apart"], 10)):
        logs = [f"{LOGS}/end-{port}-{n}.log" for n in ("host", "guest")]
        with Guard() as guard:
            guard.room_for(2)
            line = Proxy(port + 40, port, rtt_ms=10 * loss, loss_pct=loss, biggest=NARROW)
            line.start()
            ps = [guard.godot(GAME, logs[0], scene, "--", "--role=Hal", f"--port={port}", *extra), guard.godot(GAME, logs[1], scene, "--", "--role=Ana", f"--port={port + 40}")]
            for p in ps:
                p.wait(70)
            line.close()
        longest = max(line.sizes["down"] + line.sizes["up"])
        check(longest <= NARROW and not sum(line.too_big.values()), f"no packet over {NARROW} bytes: the longest {longest}, swallowed {line.too_big}")
        tables = [result(log)[0].get("table", []) for log in logs]
        check(len(tables[0]) == 10 and tables[0] == tables[1], f"both have the same numbers of everyone ({len(tables[0])} and {len(tables[1])} rows)")
        for who, log in zip(("host", "guest"), logs):
            r, errors = result(log)
            how = f"{who}, {'against each other' if extra else 'together'}"
            check(not errors, f"{how}: no script errors {errors[:2]}")
            check(r["phases"] == [4, 1, 2, 3] and sorted(r["scores"]) == [4, 5], f"{how}: the capture ended the match {r.get('scores')}")
            check(r["won"] == (who == "host" or not extra), f"{how}: won {r['won']}")
            check(r["page"] and r["page_for"] > 7 and r["stand"] == 5 and r["all"], f"{how}: the last page with the crew on it")
            check(r["turned"], f"{how}: and it turned to the numbers")


def join():
    # A full game of bots. One person comes during the vote and leaves, another comes mid-round.
    server, clients = play("join", 8831, "none", 40, [("Ana", ["--wait=2", "--life=13"]), ("Bo", ["--wait=16", "--life=27"])])
    rows = server["counts"]
    check(all(r[1] <= 10 for r in rows), "never more than 10 players")

    # What happens, in order, not at which second: a busy computer loads slower.
    full = [r for r in rows if r[1] == 10 and r[2] == 10 - r[3] and r[4] == 5 and r[5] == 5]
    odd = sorted({tuple(r[1:]) for r in rows if r not in full})
    check(len(full) >= 0.95 * len(rows), f"always ten, five a side, bar the moment of a swap ({len(rows) - len(full)} of {len(rows)} counts: {odd})")
    people = []
    for r in full:
        if not people or people[-1][0] != r[3]:
            people.append([r[3], 0])
        people[-1][1] += 1
    check([n for n, _ in people] == [0, 1, 0, 1, 0], f"bots only, a person comes, leaves and a bot is back, another comes mid-round and leaves {people} (people, counts)")
    for c in clients:
        check("id" in c and c["moved"] > 5, f"that person was really in the game and walked {c['moved']:.0f} m")


def picks():
    # join order sets the crews: Ana and Cy on one, Bo and Di on the other
    server, clients = play("picks", 8835, "picks", 76, [("Ana", ["--wait=0.5"]), ("Bo", ["--wait=0.7"]), ("Cy", ["--wait=0.9", "--life=10"]),
                                                       ("Di", ["--wait=1.1"]), ("Ed", ["--wait=60", "--life=76"])])
    ana, bo, cy, di, ed = clients
    check(server["art"] == [], f"the headless server loaded no interface art {server['art'][:5]}")
    check(ana["crew"] == cy["crew"] != bo["crew"] == di["crew"], f"crews {[c['crew'] for c in clients]}")
    got = lambda c, step: c.get("picks", {}).get(step, [None, None])
    check(got(cy, "first") == [2, True], f"the first to ask gets the hero {got(cy, 'first')}")
    check(got(ana, "taken")[0] != 2, f"a crew mate asking for the same is refused {got(ana, 'taken')}")
    check(got(ana, "high")[0] not in (99, -3) and got(ana, "low")[0] not in (99, -3) and not got(ana, "low")[1], f"heroes that don't exist are refused {got(ana, 'low')}")
    check(got(ana, "freed") == [2, True], f"and it is free again once they leave {got(ana, 'freed')}")
    check(got(ana, "locked") == [2, True], f"a locked hero cannot be traded, even behind the doors {got(ana, 'locked')}")
    check(got(ana, "playing") == [2, True], f"nor during play {got(ana, 'playing')}")
    check(got(di, "other_crew") == [2, True], f"the other crew may have the same hero {got(di, 'other_crew')}")
    check(got(bo, "look") == [3, False], f"only looked at {got(bo, 'look')}")

    def last(c):
        return [m for k, m in c["record"] if k == "picks"][-1]

    check(last(bo).get(str(bo["id"]), [None, None])[:2] == [3, True], f"time runs out: you get what you looked at {last(bo).get(str(bo['id']))}")
    check(ed.get("dealt") and ed["dealt"][0] >= 0 and not ed["dealt"][1] and 0 < ed["left_to_pick"] <= 20.1, f"joining late: a free hero and a while to choose, counted from being in {ed.get('dealt')} {ed.get('left_to_pick')}")
    check(got(ed, "taken")[0] != 2 and got(ed, "keep") == [ed["dealt"][0], True] and got(ed, "again") == [ed["dealt"][0], True],
          f"late: taken refused, lock once {got(ed, 'taken')} {got(ed, 'keep')} {got(ed, 'again')}")
    for name, c in zip(["Ana", "Bo", "Di"], [ana, bo, di]):
        # the one message that may name the enemy is the whole table, locked, sent as the choosing ends;
        # it can overtake the first state that says so, by a tick or two
        record = c["record"]
        play_at = next(i for i, (k, m) in enumerate(record) if k == "state" and m["phase"] == 5)
        roster, leaked, seen, reveals = {}, [], 0, 0
        for i, (kind, m) in enumerate(record[:play_at]):
            if kind == "roster":
                roster.update(m)
            elif kind == "picks":
                seen += 1
                enemy = [id for id in m if roster.get(id, {}).get("crew") != c["crew"]]
                states_after = sum(k == "state" for k, _ in record[i:play_at])
                if enemy and len(m) == 10 and all(v[1] for v in m.values()) and states_after <= 2:
                    reveals += 1
                elif enemy:
                    leaked += enemy
        check(seen > 2 and not leaked and reveals <= 1,
              f"{name}: {seen} pick messages while choosing, {len(leaked)} told of the enemy {leaked[:4]}")
        check(len(last(c)) == 10, f"{name}: all ten known once it is over ({len(last(c))})")
    roster = {}
    for kind, m in ana["record"]:
        if kind == "roster":
            roster.update(m)
    for crew in (0, 1):
        heroes = [v[0] for id, v in last(ana).items() if roster.get(id, {}).get("crew") == crew]
        check(len(heroes) == len(set(heroes)), f"crew {crew}: each hero once {sorted(heroes)}")


def perf():
    server, clients = play("perf", 8832, "perf", 40, [("Ana", []), ("Bo", [])])
    t = server["tick"]
    full = [r for r in server["counts"] if r[1] == 10 and r[3] == 2]
    check(len(full) > 60, "10 players: 8 bots and 2 clients")
    # of 16.7 ms a tick. With eight heroes on this PC about 5: 1.7 for eight bots, 1.4 to move everybody, 0.5 abilities, 0.4 sending
    check(t["n"] > 1500 and t["mean"] < 6 and t["p99"] < 12, f"server tick over {t['n']} ticks: mean {t['mean']:.2f} ms, median {t['p50']:.2f}, p99 {t['p99']:.2f}, worst {t['max']:.2f}")


{"flow": flow, "lobby": lobby, "end": end, "hosted": hosted, "net": net, "join": join, "perf": perf, "picks": picks, "help": help_, "friends": friends, "hero": hero}[sys.argv[1]]()
print(f"{len(failures)} failed" if failures else "all passed")
sys.exit(bool(failures))
