#!/usr/bin/env python3
"""Private rooms on the shared server: the real door, real Godots behind it and real games before it, on this machine.
Needs build/front (deploy/build.sh front). Ports 8950 to 8989.

  python3 tests/net/rooms.py friends   one opens, two follow (one of them by WebSocket), a match, the lobby again, the leader goes, it closes
  python3 tests/net/rooms.py full      ten in a room, and the eleventh; people who only connect
  python3 tests/net/rooms.py ends      nobody comes, a crash, a standstill, the door told to stop, the door killed
"""
import os, shutil, signal, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from netrig import Guard
from roomrig import GAME, FULL, NO, YES, Door, Key, Stranger
from grapple_fake import HOME, Game, check, failures

LOGS = os.path.join(GAME, ".godot", "net-test-logs")
SCENE = "res://tests/net/rooms_test.tscn"


class Friend(Game):
    def __init__(self, door, name, orders, *args):
        super().__init__("room-" + name, SCENE, "--", f"--orders={orders}", f"--name={name}", f"--house=127.0.0.1:{door.base}", *args)
        self.orders = orders

    def tell(self, do, **order):
        self.do(self.orders, do=do, **order)

    def now(self, patience=10.0, **like):
        return self.wait("now", patience, **like)


def clean(door, friends, codes=()):
    bad = [l for l in door.text().splitlines() if "SCRIPT ERROR" in l or "Parse Error" in l]
    for f in friends:
        bad += [l for l in f.text().splitlines() if "SCRIPT ERROR" in l or "Parse Error" in l]
    check(not bad, f"no script errors {bad[:3]}")
    secret = [c.split("-", 2)[2] for c in codes] + [c.split("-", 2)[1] for c in codes]
    check(not any(s in door.text() for s in secret) and "127.0.0.1" not in door.text(), "no code, secret or whole address in the server's log")


def friends():
    with Guard() as guard:
        guard.room_for(5)
        door = Door(guard, 8950, f"{LOGS}/rooms-friends.log", "--test", "--skip-vote", "--bots=4", "--end=3", DESIRI_ROOM_EMPTY_SECONDS="3", DESIRI_WARM_ROOM="0")
        ana = Friend(door, "Ana", 8960)
        bo = Friend(door, "Bo", 8961)
        cy = Friend(door, "Cy", 8962, "--web=ws://127.0.0.1:8951/desiri")
        everyone = [ana, bo, cy]
        for f in everyone:
            f.now(40, door=1)
        check(not door.rooms(), "no room before anybody asks")
        ana.tell("open")
        began = time.time()
        there = ana.now(25, lobby=True, people={"Ana": 0}, map="city", bots="normal")
        check(bool(there) and there["leads"] and there["code"] and there["joinable"] and there["doing"] == "Lobby" and there["page"] == "lobby" and there["play"],
              f"Ana opens a room and leads it, {time.time() - began:.1f} s from asking, with no warm one")
        ana.tell("code")
        code = (ana.wait("code") or {}).get("code", "")
        check(code.startswith("desiri1:home-") and len(code.split("-", 2)[2]) == 22, "the code is one of ours")
        wrong = code[:-4] + ("AAAA" if code[-4:] != "AAAA" else "BBBB")
        bo.tell("join", code=wrong)
        check(bool(bo.now(8, says="That match is over", lobby=False)), "a wrong secret: That match is over")
        bo.tell("join", code=code) # who comes first is next to lead
        bo.now(15, lobby=True)
        cy.tell("join", code=code)
        got = [f.now(15, lobby=True, people={"Ana": 0, "Bo": 0, "Cy": 0}) for f in everyone]
        check(all(got) and [g["leads"] for g in got] == [True, False, False] and all(g["leader"] == "Ana" and g["code"] for g in got), "Bo and Cy follow, all on one side; Cy by WebSocket")
        door.until(lambda: door.ask()["in_rooms"] == 3, 3) # it is told once a second
        there = door.ask()
        check(there["people"] == 0 and there["rooms"] == 1 and there["in_rooms"] == 3, f"the match everybody shares knows nothing of it {there['people']}, {there['in_rooms']}")
        bo.tell("cheat")
        time.sleep(1)
        ana.tell("pick", key="bots", value="easy")
        ana.tell("move", who="Cy")
        got = [f.now(5, people={"Ana": 0, "Bo": 0, "Cy": 1}, bots="easy") for f in everyone]
        check(all(got) and all(g["map"] == "city" for g in got), "Ana chooses and moves Cy over; Bo tried the same before, and nothing came of it")
        ana.tell("start")
        got = [f.now(15, there=True, phase=1) for f in everyone]
        check(all(got) and [g["crew"] for g in got] == [0, 0, 1] and all(g["joinable"] for g in got), f"all three play, with bots: {[g and g['players'] for g in got]}")
        ends = [f.now(25, phase=3) for f in everyone]
        for f in everyone:
            f.tell("again")
        got = [f.now(15, lobby=True, page="lobby", people={"Ana": 0, "Bo": 0, "Cy": 1}) for f in everyone]
        check(all(ends) and all(got) and [g["leads"] for g in got] == [True, False, False] and not any(g["there"] or g["players"] for g in got) and got[0]["bots"] == "easy" and got[0]["map"] == "city",
              "the match ends, and all three stand in the lobby again as they were")
        ana.tell("start")
        got = [f.now(15, there=True, phase=1) for f in everyone]
        check(all(got) and [g["crew"] for g in got] == [0, 0, 1], "and a second match")
        ana.tell("leave")
        check(bool(ana.now(5, page="menu", code=False, joinable=False)), "Ana leaves in the middle of it: no code any more")
        for f in (bo, cy):
            f.now(20, phase=3)
        ana.tell("join", code=code)
        there = ana.now(10, there=True, phase=3)
        check(bool(there) and there["code"] and there["joinable"], "and is back with the code while they are still in it")
        for f in everyone:
            f.tell("again")
        got = [f.now(15, lobby=True, people={"Ana": 0, "Bo": 0, "Cy": 1}, play=f is bo) for f in everyone]
        check(all(got) and [g["leads"] for g in got] == [False, True, False] and got[2]["leader"] == "Bo", "in the lobby Bo leads now, and Ana is one of them")
        bo.tell("remove", who="Ana")
        check(bool(ana.now(5, says="Removed", lobby=False)), "and is taken out by Bo")
        bo.tell("leave")
        check(bool(cy.now(5, lobby=True, people={"Cy": 1}, leads=True)), "Bo leaves the lobby: Cy leads")
        check(len(door.rooms()) == 1, "it is there as long as somebody is")
        cy.tell("leave")
        cy.now(5, page="menu")
        began = time.time()
        check(door.until(lambda: not door.rooms(), 25), f"empty: its process is gone {time.time() - began:.0f} s later")
        ana.tell("join", code=code)
        check(bool(ana.now(8, says="That match is over")), "the code is dead: That match is over")
        ana.tell("online")
        there = ana.now(15, there=True)
        check(bool(there) and not there["code"] and not there["joinable"], "and PLAY still leads to the match everybody shares")
        text = door.text()
        check("the game stopped" not in text and "hangs" not in text, "which never stopped")
        clean(door, everyone, [code])


def full():
    with Guard() as guard:
        guard.room_for(5)
        door = Door(guard, 8970, f"{LOGS}/rooms-full.log", "--test", "--idle=22", DESIRI_FLOWS_PER_HOUSE="40", DESIRI_FLOWS_PER_ROOM="12", DESIRI_ASKS_PER_SECOND="100")
        ana, bo = Friend(door, "Ana", 8980), Friend(door, "Bo", 8981)
        for f in (ana, bo):
            f.now(40, door=1)
        door.until(door.rooms, 20)
        time.sleep(4)
        ana.tell("open")
        began = time.time()
        there = ana.now(20, lobby=True, leads=True, map="city")
        check(bool(there) and there["at"] - began < 3, f"from asking to standing in the lobby: {there['at'] - began:.2f} s, with a warm one")
        ana.tell("code")
        code = ana.wait("code")["code"]
        ana.tell("crowd", many=9, code=code)
        answers = [(ana.wait("guest") or {}).get("answer") for _ in range(9)]
        check(answers == [0] * 9, "nine more connect")
        bo.tell("join", code=code)
        check(bool(bo.now(8, says="Full", lobby=False)), "the eleventh: Full, from the game")
        ana.tell("crowd", many=2, code=code)
        time.sleep(0.5)
        who = Stranger(8970, 9)
        check(who.about(code.split("-", 1)[1]) == FULL, "and the door has no place for a thirteenth connection")
        check(bool(ana.now(15, people={"Ana": 0})), "who connects and says nothing is out after ten seconds")
        for _ in range(5): # the door keeps their places for 15 s
            bo.tell("join", code=code)
            there = bo.now(4, lobby=True, people={"Ana": 0, "Bo": 0})
            if there:
                break
        check(bool(there), "then there is room for Bo")
        got = [f.now(30, says="Away", lobby=False) for f in (ana, bo)]
        check(all(got), "a lobby in which nothing happens for very long is closed")
        clean(door, [ana, bo], [code])


def ends():
    key = Key()
    with Guard() as guard:
        guard.room_for(3)
        door = Door(guard, 8970, f"{LOGS}/rooms-ends.log", DESIRI_ROOM_UNUSED_SECONDS="6")
        check(door.until(lambda: len(door.rooms()) == 1, 15), "one is kept warm")
        time.sleep(4)
        who = Stranger(8970, 2)
        began = time.time()
        how, code = who.open(key)
        check(how == YES and who.about(code) == YES, f"it is given away {time.time() - began:.2f} s after asking")
        first = door.rooms()
        check(door.until(lambda: len(door.rooms()) == 2, 10), "and another one is made warm")
        check(door.until(lambda: not set(first.values()) & set(door.rooms().values()), 12), f"nobody comes: it is gone {time.time() - began:.0f} s after it was opened")
        check(who.about(code) == NO, "and its code is as wrong as any")
        how, code = who.open(key)
        given = [int(l.split("room ")[1].split()[0]) for l in door.text().splitlines() if "opened by" in l][-1]
        mine = door.rooms()[8970 + 3 + given]
        os.kill(mine, signal.SIGKILL)
        check(door.until(lambda: who.about(code) == NO, 5), "its game crashes: the room is gone")
        time.sleep(5)
        check(who.about(code) == NO and mine not in door.rooms().values() and door.ask()["rooms"] == 0 and len(door.rooms()) == 1, "and stays gone; only the warm one is there")
        how, code = Stranger(8970, 3).open(key)
        given = [int(l.split("room ")[1].split()[0]) for l in door.text().splitlines() if "opened by" in l][-1]
        stuck = door.rooms()[8970 + 3 + given]
        os.kill(stuck, signal.SIGSTOP)
        check(door.until(lambda: stuck not in door.rooms().values(), 25), "one that stands still is ended as well")
        check(door.ask()["up"], "the match everybody shares is there all the time")
        Stranger(8970, 4).open(key)
        door.until(lambda: len(door.rooms()) == 2, 10)
        was = door.games()
        door.p.send_signal(signal.SIGTERM)
        door.p.wait(12)
        check(len(was) >= 3 and not door.games(), f"the door is told to stop: all {len(was)} games are gone with it")
        clean(door, [])
        door = Door(guard, 8970, f"{LOGS}/rooms-killed.log")
        door.until(door.rooms, 10)
        was = door.games()
        door.p.kill()
        check(door.until(lambda: not door.games(), 5) and len(was) == 2, "the door is killed: they are gone too")


if __name__ == "__main__":
    os.makedirs(LOGS, exist_ok=True)
    began = time.time()
    try:
        {"friends": friends, "full": full, "ends": ends}[sys.argv[1]]()
    except Exception as e:
        check(False, f"it broke: {e!r}")
    for log in os.listdir(HOME): # that folder goes
        if log.endswith(".log"):
            shutil.copy(os.path.join(HOME, log), LOGS)
    print(f"\n{len(failures)} failed" if failures else "\nall passed", f"in {time.time() - began:.0f} s")
    sys.exit(bool(failures))
