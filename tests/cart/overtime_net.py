#!/usr/bin/env python3
"""Overtime over the network: a host and a guest on the other crew, 100 ms apart with some loss, on a line that
swallows long packets. Both must be told the same.   python3 tests/cart/overtime_net.py"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(GAME, "tests", "net"))
from netrig import Guard, Proxy
from run import check, failures, result

LOGS = os.path.join(GAME, ".godot", "main-test-logs")
SCENE = "res://tests/cart/overtime_net_test.tscn"
PORT = 8857

os.makedirs(LOGS, exist_ok=True)
logs = [f"{LOGS}/overtime-{who}.log" for who in ("host", "guest")]
with Guard() as guard:
    guard.room_for(2)
    line = Proxy(PORT + 40, PORT, rtt_ms=100, loss_pct=3, biggest=1200)
    line.start()
    ps = [guard.godot(GAME, logs[0], SCENE, "--", "--role=Hal", f"--port={PORT}"),
          guard.godot(GAME, logs[1], SCENE, "--", "--role=Ana", f"--port={PORT + 40}")]
    for p in ps:
        p.wait(70)
    line.close()
host, guest = (result(log) for log in logs)
for who, (r, errors) in (("host", host), ("guest", guest)):
    errors = [e for e in errors if "SCRIPT ERROR" in e] # the engine grumbles about leftovers as it leaves
    check(not errors, f"{who}: no script errors {errors[:2]}")
    grace = [s[0] for s in r["samples"]]
    low = grace.index(min(grace)) if grace else 0
    check(r["events"] == 1, f"{who}: told of overtime once ({r['events']})")
    check(len(grace) > 10 and grace[0] == 1.0 and min(grace) < 0.7 and 1.0 in grace[1:],
          f"{who}: the bar is full, runs down and fills again ({len(grace)} steps, least {min(grace, default=None)})")
    check(r.get("time_left") == 0 and r["steal"] == 0 and len(r["holders"]) == 1, f"{who}: the clock at nothing, nothing stolen")
    check(r["end"].get("reason") == "time", f"{who}: it ends by time {r['end']}")
ours, theirs = host[0], guest[0]
check(ours["crew"] != theirs["crew"], "one on each crew")
check(ours["holders"] == theirs["holders"] == [ours["crew"]], "both know whose cart it is")
check("GET IT HOME" in ours["notes"] and "KEEP THEM OFF THE CART" in theirs["notes"],
      f"each crew its own line: {ours['notes']} / {theirs['notes']}")
check("STEAL" not in theirs["goals"] and theirs["goals"] == ["STOP THEM"], f"nobody is told to steal {theirs['goals']}")
check(ours["goals"] == ["HAUL"], f"the holders haul {ours['goals']}")
sys.exit(1 if failures else 0)
