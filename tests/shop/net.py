#!/usr/bin/env python3
"""The shop over real sockets with a bad connection: a server, Ana who buys while she runs, Bo who cheats
and Cy who comes in the middle of a round.

  python3 tests/shop/net.py 100     0, 100, 150, 200 or bad (100 ms, 3% loss, jitter); each about 45 seconds
Run it through tools/gate.sh.
"""
import json, os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(GAME, "tests", "net"))
from netrig import Guard, Proxy
import run
from run import check, result, joined

LOGS = os.path.join(GAME, ".godot", "shop-logs")
SCENE = "res://tests/shop/net_test.tscn"
LAG = {"0": (0, 0, 0), "100": (100, 0, 0), "150": (150, 0, 0), "200": (200, 0, 0), "bad": (100, 3, 15)}
PORT = {"0": 8740, "100": 8742, "150": 8744, "200": 8748, "bad": 8746}
MINE = [4, 0, 4, 0, 4, 0, 0, 0]


KEYS = ["whetstone", "oil", "hose", "salt", "crowbar", "fuse", "cup", "watch", "battery", "chalk",
        "stew", "plate", "coat", "tourniquet", "hobnails", "bandage", "ladle", "thermos", "matches", "pack"]


def code(key, level):
    return KEYS.index(key) * 3 + level


def play(kind):
    os.makedirs(LOGS, exist_ok=True)
    port = PORT[kind]
    logs = {r: f"{LOGS}/net-{kind}-{r}.log" for r in ("server", "Ana", "Bo", "Cy")}
    with Guard() as guard:
        guard.room_for(4)
        proxy = Proxy(port + 1, port, *LAG[kind])
        proxy.start()
        try:
            ps = [guard.godot(GAME, logs["server"], SCENE, "--", "--role=server", f"--port={port}", "--life=39")]
            time.sleep(2.0)
            for role, wait, life in (("Ana", 0.5, 35), ("Bo", 0.5, 34.8), ("Cy", 18, 34.6)):
                ps.append(guard.godot(GAME, logs[role], SCENE, "--", f"--role={role}", f"--port={port + 1}", f"--wait={wait}", f"--life={life}"))
                time.sleep(0.2)
            for p in ps:
                p.wait(70)
        finally:
            proxy.close()
    out, errors = {}, []
    for role, log in logs.items():
        out[role], e = result(log)
        errors += [l for l in e if "SCRIPT ERROR" in l]
    check(not errors, f"no script errors {errors[:3]}")
    return out


def main():
    kind = sys.argv[1] if len(sys.argv) > 1 else "100"
    print(f"== the shop at {kind}")
    out = play(kind)
    s, ana, bo, cy = out["server"], out["Ana"], out["Bo"], out["Cy"]
    vote, bought, end = s["vote"], s["bought"], s["end"]

    a = bought["Ana"]
    # pack at level 3, Oil can 2 and Stew 1: the Salt was taken back and the Chalk sold again
    check(a["items"] == [code("pack", 3), code("oil", 2), code("stew", 1), 0, 0, 0], f"Ana owns what she bought and kept: {a['items']}")
    check(a["on"][0] == a["items"], "and her kit on the server wears it")
    check(ana["items"] == end["Ana"]["items"] and ana["cards"] == end["Ana"]["cards"], f"her own machine agrees {ana['items']} {ana['cards']}")
    check(end["Ana"]["cards"] == MINE, "with the cards she brought")
    buys = 11
    # one is the round beginning, which only the server knows: everyone has it, with or without a shop
    limit = buys + 3 if kind in ("150", "bad") else 1
    far = max([m[1] for m in ana["moved"]], default=0.0)
    print(f"  Ana: {len(ana['fixes'])} times the kit was put right, {len(ana['moved'])} times her place, at most {100 * far:.1f} cm")
    check(len(ana["fixes"]) <= limit, f"buying and running: guessed right all along, at most {limit} times put right")
    check(far < 0.25, "and never moved by more than 25 cm")

    b = vote["Bo"]
    one = [code("whetstone", 1), 0, 0, 0, 0, 0]
    check(b["items"] == one and 100 < b["scrap"] < 200, f"Bo got one thing for his scrap and no more: {b['items']}, {b['scrap']:.0f} left")
    check(b["cards"] != MINE and sum(b["cards"]) <= 12 and max(b["cards"]) <= 4 and sum(x > 0 for x in b["cards"]) <= 5, f"no illegal cards: {b['cards']}")
    b = bought["Bo"]
    check(b["items"] == one and b["scrap"] > 9000, f"far from home he can buy nothing and take nothing back: {b['items']}")
    check(bo.get("open_far") is False, "and his own shop is shut there")
    check(end["Bo"]["cards"] == b["cards"] != MINE, "cards sent during the round wait for the next")
    check(6.5 < s.get("bo_speed", 0) < 7.01, f"a faster run he gave himself does not count: {s.get('bo_speed', 0):.2f} m/s")

    c = end["Cy"]
    check(c["cards"] == MINE and cy["cards"] == MINE and c["on"][1] == MINE, f"Cy, in the middle of the round, plays their own cards: {cy['cards']} as {c['hero']}")
    right = [i for i, (items, cards) in cy["others"].items() if any(str(e["id"]) == i and e["items"] == items and e["cards"] == cards for e in end.values())]
    check(len(right) == len(cy["others"]) >= 4, f"and knows what all {len(cy['others'])} own")

    crews = {n: e["crew"] for n, e in end.items()}  # Cy may land on either, bots count too
    for name, c in (("Ana", ana), ("Bo", bo), ("Cy", cy)):
        ids = {str(e["id"]): n for n, e in end.items()}
        # the news of a round and of its items travel apart: the very last message before "play" may be from after it
        voting, spent, early, n, last = name != "Cy", 0, 0, 0, 0  # Cy comes when play is on
        for what, m in c["views"]:
            if what == "phase":
                if voting and m != 0:
                    early -= last
                voting = m == 0
                continue
            n += 1
            last = 0
            for i, (scrap, items, cards) in m.items():
                foe = ids.get(i) in crews and crews[ids[i]] != crews[name] and s["vote"].get(ids[i]) is not None
                if foe and scrap != -1:
                    spent += 1
                if foe and voting and any(items):
                    early, last = early + 1, last + 1
        check(n > 5 and spent == 0 and early == 0, f"{name}: {n} messages, none with the enemy's scrap, none with their buys before play")
    print(f"{len(run.failures)} failed")
    sys.exit(1 if run.failures else 0)


main()
