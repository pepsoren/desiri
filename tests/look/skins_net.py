#!/usr/bin/env python3
"""Skins over real sockets: a host and a guest dress in the champ select, and both machines see the same on both."""
import json, os, sys, time
GAME = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(GAME, "tests", "net"))
from netrig import Guard

LOGS = os.path.join(GAME, ".godot", "main-test-logs")
SCENE = "res://tests/look/skins_net_test.tscn"
failures = []


def check(ok, text):
    print(("  ok    " if ok else "  FAIL  ") + text)
    if not ok:
        failures.append(text)


os.makedirs(LOGS, exist_ok=True)
results = {}
with Guard() as guard:
    guard.room_for(2)
    ps = {}
    for role in ("Hal", "Ana"):
        ps[role] = guard.godot(GAME, f"{LOGS}/skins-{role}.log", SCENE, "--", f"--role={role}", "--port=8876")
        time.sleep(2.5)
    for p in ps.values():
        p.wait(50)
for role in ps:
    text = open(f"{LOGS}/skins-{role}.log", errors="replace").read()
    check("SCRIPT ERROR" not in text and "Parse Error" not in text, f"{role}: no script errors")
    line = next((l for l in text.splitlines() if l.startswith("RESULT ")), None)
    if line is None:
        raise SystemExit(f"no result from {role}:\n{text[-2000:]}")
    results[role] = json.loads(line[7:])

WORN = {"Hal": ["merjensy", "white", ""], "Ana": ["merjensy", "", "white"]}
for role, r in results.items():
    other = "Ana" if role == "Hal" else "Hal"
    check(not r["early"], f"{role}: nothing of the other crew's during the choosing {r['early'][:1]}")
    check(r["veiled"].get(role) == WORN[role], f"{role}: dressed behind the doors {r['veiled'].get(role)}")
    if role != "Hal": # the host is the server and knows
        veiled = r["veiled"].get(other, [])
        check(veiled[1:] == ["", ""] and veiled[0] != "merjensy", f"{role}: the other unknown behind theirs {veiled}")
    check(r.get("seen") == WORN, f"{role}: both as they chose once the doors are open {r.get('seen')}")
    check(r.get("bare") is True, f"{role}: and no bot in any")
    check(sorted(r.get("scenes", [])) == sorted(f"res://art/merjensy_white_{p}.glb" for p in ("rigged", "arms", "lamp")), f"{role}: its loading screen knows their files {r.get('scenes')}")
print(f"{len(failures)} failed")
sys.exit(bool(failures))
