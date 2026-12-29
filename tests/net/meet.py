#!/usr/bin/env python3
"""Games on a player's own computer, joined by their code: the real meeting point (deploy/front), real games, and between
them a small internet of our own with routers of several kinds (tests/net/houses.py). Nothing reaches the real one.
Needs build/front (deploy/build.sh front) and no root. Each about a minute, and any of them beside each other:

  python3 tests/net/meet.py ways       a friend with a usual router, a moody one, one without UDP and one in the same house
  python3 tests/net/meet.py turned     the host has the moody router, or none that lets UDP through
  python3 tests/net/meet.py far        60 and 200 ms with 1% loss, direct and through the middle
  python3 tests/net/meet.py drops      the host's cable is out for four seconds, the meeting point starts again, the host dies
  python3 tests/net/meet.py crew       a crew, invitations, wrong codes, another version, no meeting point at all
  python3 tests/net/meet.py out        who is removed stays out, and nobody else; the game is closed on its way to one
  python3 tests/net/meet.py full       ten in a game, and the eleventh
  python3 tests/net/meet.py harm       strangers and a guest who mean harm, at the host's open socket
"""
import json, os, shutil, signal, socket, struct, subprocess, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import houses

if __name__ == "__main__":
    houses.inside()
from netrig import Guard
from grapple_fake import GAME, HOME, Game, check, die_with_parent, failures, procs

LOGS = os.path.join(GAME, ".godot", "net-test-logs")
SCENE = "res://tests/net/meet_test.tscn"
STARS = ",".join(f"{a}:3478" for a in houses.STARS)
WEB = f"ws://{houses.SERVER}:8811/desiri"


class Front:
    """The meeting point, and no game behind it."""

    def __init__(self, guard, name, **env):
        self.guard, self.env, self.log = guard, {**os.environ, **env}, f"{LOGS}/meet-{name}-front.log"
        open(self.log, "w").close()
        self.start()

    def start(self):
        self.p = subprocess.Popen(["nice", "-n", "19", f"{GAME}/build/front", "-listen", f"{houses.SERVER}:8810", "-ws", f"{houses.SERVER}:8811"], stdout=open(self.log, "a"),
                                  stderr=subprocess.STDOUT, start_new_session=True, env=self.env, preexec_fn=die_with_parent)
        self.guard.procs.append(self.p)

    def text(self):
        return open(self.log, errors="replace").read()


class Player(Game):
    def __init__(self, at, name, *args, meet=WEB):
        self.name, self.log, self.at, self.seen, self.last = name, os.path.join(HOME, f"meet-{sys.argv[1]}-{name}.log"), 0, [], None
        self.orders = os.path.join(HOME, name + ".orders")
        open(self.orders, "w").close()
        env = {k: v for k, v in os.environ.items() if not k.startswith("GRAPPLE_")}
        env["XDG_DATA_HOME"] = os.path.join(HOME, name)
        self.p = subprocess.Popen([*at, "nice", "-n", "19", "godot", "--headless", "--path", GAME, SCENE, "--", f"--orders={self.orders}", f"--name={name}", f"--meet={meet}", f"--stars={STARS}", *args],
                                  stdout=open(self.log, "w"), stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL, start_new_session=True, env=env, preexec_fn=die_with_parent)
        procs.append(self.p)

    def tell(self, do, **order):
        with open(self.orders, "a") as f:
            f.write(json.dumps({"do": do, **order}) + "\n")

    def now(self, patience=10.0, **like):
        """So it is, or it becomes so."""
        return self.until(lambda n: all(n.get(k) == v for k, v in like.items()), patience)

    def until(self, fits, patience=10.0):
        end = time.time() + patience
        while True:
            self.read()
            looks = [one for one in self.seen if one["what"] == "now"]
            self.seen = [one for one in self.seen if one["what"] != "now"]
            for i, one in enumerate(([self.last] if self.last else []) + looks):
                if fits(one):
                    self.last = looks[-1] if looks else self.last
                    return one
            self.last = looks[-1] if looks else self.last
            if time.time() > end or self.p.poll() is not None:
                return None
            time.sleep(0.02)

    def host(self, **order):
        self.tell("host", **{"listed": True, **order})
        there = self.until(lambda n: n["code"] != "", 15)
        return there and there["code"]

    def join(self, code, patience=20.0):
        self.tell("join", code=code)
        return self.wait("joined", patience) or {}

    def measure(self, seconds):
        self.tell("measure", seconds=seconds)
        return self.wait("measured", seconds + 5) or {}


def stand(*players):
    for p in players:
        if not p.wait("stood", 60):
            raise SystemExit(f"{p.name} does not stand:\n{p.text()[-2000:]}")


def clean(front, *players, codes=()):
    bad = [f"{p.name}: {l}" for p in players for l in p.text().splitlines() if "SCRIPT ERROR" in l or "Parse Error" in l]
    check(not bad, f"no script errors {bad[:3]}")
    text = front.text()
    check(not any(c in text for c in codes) and "203.0.113." not in text.replace(houses.SERVER + ":8810", ""), "no code and no whole address in the meeting point's log")


def ways():
    with Guard() as guard:
        net = houses.Net(guard)
        home, usual, moody, deaf = net.house(computers=2), net.house(), net.house("moody"), net.house("deaf")
        front = Front(guard, "ways")
        ana, bo, cy, di, ed = everyone = [Player(at, n, "--hero=reva") for n, at in (("Ana", home.computers[0]), ("Bo", usual.computers[0]), ("Cy", moody.computers[0]), ("Di", deaf.computers[0]), ("Ed", home.computers[1]))]
        stand(*everyone)
        bo.tell("look", yes=True)
        bo.now(5, state="THERE")
        code = ana.host()
        check(bool(code) and len(code) == 4, f"Ana hosts, and has a code after {ana.now(0.5, code=code)['after']} s")
        there = bo.until(lambda n: n["games"], 8)
        check(bool(there) and [(g["code"], g["host"], g["people"], g["places"], g["playing"], g["old"]) for g in there["games"]] == [(code, "Ana", 1, 10, False, False)] and there["playing"] == 1, "Bo sees it in the list")
        for p, way in ((bo, "direct"), (cy, "relay"), (di, "relay"), (ed, "house")):
            got = p.join(code)
            inside = p.until(lambda n: n["lobby"] and len(n["people"]) > 1 and p.name in n["people"], 10)
            check(got.get("why") == "" and got.get("way") == way and bool(inside), f"{p.name}: {got.get('way') or got.get('why')} after {got.get('took')} ms, in the lobby after {inside and inside['after']} s")
        got = [p.until(lambda n: len(n["people"]) == 5 and all(x[1] == "reva" for x in n["people"].values()), 8) for p in everyone]
        check(all(got) and all(g["code"] == code and g["invite"] == got[0]["invite"] for g in got), "all five see each other and their heroes, and know the code")
        bo.tell("look", yes=False)
        ana.tell("start")
        got = [p.now(25, there=True, phase=1) for p in everyone]
        check(all(got), f"all five play {[g and g['players'] for g in got]}")
        time.sleep(3)
        for p in everyone[1:]:
            p.tell("measure", seconds=6)
        was = [h.carried() for h in (usual, deaf)]
        time.sleep(5)
        kb = [[(b - a) / 5000 for a, b in zip(w, h.carried())] for w, h in zip(was, (usual, deaf))]
        print(f"        one guest: {kb[0][0]:.0f} kB/s in and {kb[0][1]:.0f} out directly, {kb[1][0]:.0f} and {kb[1][1]:.0f} through the middle")
        for p in everyone[1:]:
            m = p.wait("measured", 12) or {}
            check(m.get("in") and m["rtt"] < 60 and not [g for g in m["gaps"] if g > 700], f"{p.name}, {m.get('way')}: ping {m.get('rtt')} ms, {m.get('snapshots')} snapshots a second, silences {m.get('gaps')}")
        for p in (bo, cy): # in the middle of it
            p.tell("leave")
            p.now(5, on=False, code="")
            got = p.join(code)
            check(bool(p.now(15, there=True, phase=1)), f"{p.name} leaves the match and is back in it, {got.get('way')} after {got.get('took')} ms")
        check(bool(ana.until(lambda n: set(n["names"]) == {"Ana", "Bo", "Cy", "Di", "Ed"}, 8)), "with their names")
        ana.tell("leave")
        got = [p.now(12, on=False, code="") for p in everyone]
        check(all(got), f"Ana leaves: it is over for all {[g and g['left'] for g in got]}")
        check(bo.join(code).get("why") == "No such game", "and the code is no more")
        clean(front, *everyone, codes=[code])


def turned():
    with Guard() as guard:
        net = houses.Net(guard)
        moody, usual, deaf, moody2 = net.house("moody"), net.house(), net.house("deaf"), net.house("moody")
        carrier, ours = net.house(computers=2, inside="100.64.0"), net.house(computers=2, inside="192.168.7").next_to_server()
        front = Front(guard, "turned")
        cy, bo, di, mo, ca, co, jo, ju = everyone = [Player(h.computers[i], n) for n, h, i in (("Cy", moody, 0), ("Bo", usual, 0), ("Di", deaf, 0), ("Mo", moody2, 0), ("Ca", carrier, 0), ("Co", carrier, 1), ("Jo", ours, 0), ("Ju", ours, 1))]
        stand(*everyone)
        code = cy.host()
        got = bo.join(code)
        check(got.get("way") == "relay" and bool(bo.now(8, lobby=True)), f"a usual router to a moody one: {got}")
        got = mo.join(code)
        check(got.get("way") == "relay" and got["took"] < 1500 and bool(mo.now(8, lobby=True)), f"two moody ones do not even try: {got}")
        cy.tell("leave")
        bo.now(8, on=False), mo.now(8, on=False)
        code = di.host()
        time.sleep(3) # it takes a moment to see that nobody tells it its address, and a code is not passed on in less
        got = bo.join(code)
        check(got.get("way") == "relay" and got["took"] < 1800 and bool(bo.now(8, lobby=True)), f"to a host without UDP: {got}")
        codes = [code, ca.host(), jo.host()]
        got = co.join(codes[1])
        check(got.get("way") == "relay" and bool(co.now(8, lobby=True)), f"two behind one carrier, whose router does not let them reach each other: {got}")
        got = ju.join(codes[2])
        check(got.get("way") == "house" and bool(ju.now(8, lobby=True)), f"two in the house the meeting point stands in: {got}")
        bo.tell("leave")
        bo.now(8, on=False)
        got = bo.join(codes[2])
        check(got.get("way") == "direct" and bool(bo.now(8, lobby=True)), f"and one from outside to them: {got}")
        check("192.168.7." not in front.text().replace("192.168.x.x", ""), "nor is that house's in the log")
        clean(front, *everyone, codes=[code])


def far():
    with Guard() as guard:
        net = houses.Net(guard)
        home = net.house()
        friends = [("At60", net.house(rtt=60, loss=1), "direct"), ("At200", net.house(rtt=200, loss=1), "direct"), ("Deaf60", net.house("deaf", rtt=60, loss=1), "relay"), ("Deaf200", net.house("deaf", rtt=200, loss=1), "relay")]
        front = Front(guard, "far")
        ana = Player(home.computers[0], "Ana")
        players = [Player(h.computers[0], n) for n, h, _ in friends]
        stand(ana, *players)
        code = ana.host()
        for p, (_, _, way) in zip(players, friends):
            got = p.join(code)
            inside = p.now(10, lobby=True)
            check(got.get("way") == way and bool(inside), f"{p.name}: {got.get('way') or got.get('why')} after {got.get('took')} ms, in the lobby after {inside and inside['after']} s")
        time.sleep(1)
        ana.tell("start")
        check(all([p.now(25, there=True, phase=1) for p in players]), "all play")
        time.sleep(5)
        for p in players:
            p.tell("measure", seconds=12)
        for p in players:
            m = p.wait("measured", 20) or {}
            check(m.get("in"), f"{p.name}, {m.get('way')}: ping {m.get('rtt')} ms, {m.get('snapshots')} snapshots a second, silences over 200 ms {m.get('gaps')}")
        clean(front, ana, *players, codes=[code])


def drops():
    with Guard() as guard:
        net = houses.Net(guard)
        home, usual, deaf = net.house(), net.house(), net.house("deaf")
        front = Front(guard, "drops", DESIRI_GAME_GRACE_SECONDS="4")
        ana, bo, di = everyone = [Player(h.computers[0], n) for n, h in (("Ana", home), ("Bo", usual), ("Di", deaf))]
        stand(*everyone)
        code = ana.host()
        check([p.join(code).get("way") for p in (bo, di)] == ["direct", "relay"], "Bo is there directly, Di through the middle")
        for p in (bo, di):
            p.now(8, lobby=True)
        ana.tell("start")
        for p in everyone:
            p.now(20, there=True, phase=1)
        home.cable(False)
        time.sleep(4)
        home.cable(True)
        m = [p.measure(5) for p in (bo, di)]
        check(all(x.get("in") for x in m), f"the host's cable was out for four seconds: both still play {[(x.get('snapshots'), x.get('gaps')) for x in m]}")
        bo.tell("leave")
        bo.now(5, on=False)
        got = bo.join(code)
        check(got.get("why") == "" and bool(bo.now(10, there=True)), f"the code is the same, Bo leaves and is back: {got}")
        front.p.kill()
        front.p.wait()
        time.sleep(1)
        front.start()
        there = ana.until(lambda n: n["code"] not in ("", code), 15)
        check(bool(there) and bo.until(lambda n: n["code"] == there["code"], 5) is not None, "the meeting point starts again and knows nothing: the game goes on with another code, and Bo knows it")
        got = di.until(lambda n: not n["there"], 12) # its packets went through there
        check(bool(got), f"only who came through it is out: {got and got['left']}")
        got = di.join(there["code"])
        check(got.get("way") == "relay" and bool(di.now(10, there=True)), f"and comes back with the new one: {got}")
        code = there["code"]
        bo.tell("look", yes=True)
        os.killpg(ana.p.pid, signal.SIGKILL)
        began = time.time()
        check(bo.now(15, on=False) is not None, f"the host's computer dies: Bo is told after {time.time() - began:.1f} s")
        time.sleep(max(0, 7 - time.time() + began))
        check(bo.join(code).get("why") == "No such game", "and its code is gone soon")
        clean(front, bo, di, codes=[code])


class Stranger:
    """Somebody who speaks to the meeting point in bytes."""

    def __init__(self):
        self.s = socket.create_connection((houses.SERVER, 8811), 3)
        self.s.sendall(b"GET /desiri HTTP/1.1\r\nHost: x\r\nConnection: Upgrade\r\nUpgrade: websocket\r\nSec-WebSocket-Version: 13\r\nSec-WebSocket-Key: MDAwMDAwMDAwMDAwMDAwMA==\r\n\r\n")
        self.s.recv(1000)
        self.first = b"DESIRI@\x01"

    def ask(self, **words):
        b = self.first + json.dumps(words).encode()
        self.first = b""
        self.s.sendall(bytes([0x82, 0x80 | 126]) + struct.pack(">H", len(b)) + b"\0\0\0\0" + b)
        h = self.s.recv(2)
        n = h[1] if h[1] < 126 else struct.unpack(">H", self.s.recv(2))[0]
        got = b""
        while len(got) < n:
            got += self.s.recv(n - len(got))
        return json.loads(got)


def crew():
    with Guard() as guard:
        net = houses.Net(guard)
        home, usual = net.house(), net.house(computers=2)
        front = Front(guard, "crew")
        ana, bo, cy = everyone = [Player(at, n, "--hero=" + h) for n, h, at in (("Ana", "sunday", home.computers[0]), ("Bo", "nobody", usual.computers[0]), ("Cy", "reva", usual.computers[1]))]
        stand(*everyone)
        code = ana.host(listed=False, quiet=True)
        there = ana.now(3, quiet=True, lobby=True)
        check(bool(there) and there["invite"].startswith(f"desiri1:meet-{code}-"), "Ana opens a crew, quietly, and has a code to give")
        cy.tell("look", yes=True)
        check(bool(cy.now(5, state="THERE", playing=1, games=[])), "nobody sees it in the list")
        check(bo.join(there["invite"][:-3] + "AAA").get("why") == "That match is over", "an invitation to another game that had this code: That match is over")
        got = bo.join(there["invite"])
        got = got.get("why") == "" and bo.now(8, lobby=True, quiet=True, people={"Ana": [0, "sunday"], "Bo": [0, ""]})
        check(bool(got) and not got["leads"] and got["invite"] == there["invite"], "Bo follows the invitation, and can invite as well; a hero that is none is not passed on")
        bo.tell("switch")
        got = cy.join(got["invite"].removeprefix("desiri1:"))
        everybody = {"Ana": [0, "sunday"], "Bo": [0, ""], "Cy": [0, "reva"]}
        check(all([p.now(8, quiet=True, people=everybody) for p in everyone]), "Cy by Bo's invitation; a crew stays on one side")
        cy.tell("crowd", many=3, code=code)
        answers = sorted(str((cy.wait("guest", 10) or {}).get("answer")) for _ in range(3))
        check(answers.count("0") == 2 and answers[-1] in ("2", "full"), f"five are a crew, the sixth finds it full {answers}")
        cy.tell("crowd_goes")
        ana.tell("gather")
        ana.tell("listed", yes=True)
        check(all([p.now(8, quiet=False, lobby=True, people=everybody) for p in everyone]), "Ana makes it a game: all are in the lobby")
        other = Stranger()
        check(other.ask(do="host", host="\u202eOld", map="moon", bots="x", people=3, places=10, listed=True, key="00" * 8, at=["203.0.113.1:5000"])["is"] == "hosting", "somebody with another version hosts as well")
        time.sleep(1.1) # it is made once a second
        old = other.ask(do="list")["games"]
        check([g["host"] for g in old] == ["Old", "Ana"], "both are in the list, the newest first")
        cy.tell("leave")
        got = cy.until(lambda n: len(n["games"]) == 2, 8)
        check(bool(got) and [(g["host"], g["map"], g["old"]) for g in got["games"]] == [("Old", "", True), ("Ana", "city", False)] and got["playing"] >= 5, "Cy sees which is old")
        def anas(crews, score=None):
            return cy.until(lambda n: any(g["host"] == "Ana" and g.get("crews") == crews and g.get("score") == score for g in n["games"]), 8)
        check(bool(anas([2, 0])), "and that Ana and Bo stand on one side")
        bo.tell("switch")
        check(bool(anas([1, 1])), "Bo goes over to the other")
        ana.tell("switch")
        check(bool(ana.now(5, people={"Ana": [1, "sunday"], "Bo": [1, ""]})) and bool(anas([2, 0])), "Ana follows: the leader's side comes first")
        check(cy.join(got["games"][0]["code"]).get("why") == "Update", "and cannot go there: Update")
        check([cy.join(c).get("why") for c in ("BBBB", "AEIO", "", "KTM", "desiri1:home-abc-" + "x" * 22)] == ["No such game"] * 4 + ["That match is over"], "wrong codes")
        cy.tell("join", code=code)
        cy.tell("stop")
        check((cy.wait("joined", 5) or {}).get("why") == "Stopped" and not cy.now(1, on=True), "Cy changes their mind on the way")
        front.p.send_signal(signal.SIGSTOP) # they have asked, and the answer to a question before that comes first
        cy.tell("join", code=got["games"][0]["code"])
        time.sleep(0.5)
        cy.tell("hear", words={"is": "no", "why": "none", "ask": "1"})
        time.sleep(0.2)
        front.p.send_signal(signal.SIGCONT)
        why = (cy.wait("joined", 5) or {}).get("why")
        check(why == "Update", f"a late answer to an older question is not taken for this one's: {why}")
        front.p.send_signal(signal.SIGSTOP)
        cy.tell("join", code=got["games"][0]["code"])
        time.sleep(0.5)
        cy.tell("hear", words={"is": "meet", "id": "zz", "token": [], "sure": 5, "ask": "now"})
        why = (cy.wait("joined", 5) or {}).get("why")
        front.p.send_signal(signal.SIGCONT)
        check(why == "No way through", f"an introduction that makes no sense: {why}")
        ana.tell("start")
        check(bool(ana.now(25, there=True, phase=1)) and bool(anas([2, 0], [0, 0])), "Ana starts: Cy sees a match without a goal, and no bots among the people")
        ana.tell("score", scores=[1, 3])
        check(bool(anas([2, 0], [3, 1])), "and its score, the leader's side first")
        rows = [{"code": "KTMR", "host": "Eve", "playing": on, "crews": c, "score": s} for on, c, s in ((True, [-1, 1e300], [2.5, 99]), (False, [1, 2], [1, 2]), (True, [1, 2, 3], ["1", None]), (True, {"0": 1}, 7))]
        cy.tell("hear", words={"is": "list", "games": rows, "playing": 0})
        got = cy.until(lambda n: [g["host"] for g in n["games"]] == ["Eve"] * 4, 5)
        check(bool(got) and [(g.get("crews"), g.get("score")) for g in got["games"]] == [([0, 5], [2, 5]), ([1, 2], None), (None, None), (None, None)], "nonsense of both is cut to size or left out")
        guesses = [cy.join("BBBB").get("why") for _ in range(21)]
        check(guesses[0] == "No such game" and guesses[-1] == "Too many tries", f"guessing: Too many tries, after {guesses.count('No such game')} more")
        front.p.kill()
        cy.tell("look", yes=True)
        check(bool(cy.now(12, state="AWAY", games=[])), "the meeting point is gone: AWAY")
        check(cy.join("BBBB").get("why") == "Offline", "joining: Offline")
        cy.tell("host", listed=True)
        check((cy.wait("hosted") or {}).get("err") == 0 and bool(cy.now(5, lobby=True, code="", leads=True)), "hosting works all the same")
        cy.tell("start")
        check(bool(cy.now(20, there=True, phase=1)), "and Cy plays with bots")
        clean(front, *everyone, codes=[code])


def out():
    """Who is removed does not come back, and nobody else is shut out with them. And a game that is closed on its way to one."""
    with Guard() as guard:
        net = houses.Net(guard)
        home, usual, other = net.house(computers=3), net.house(), net.house()
        front = Front(guard, "out")
        ana, ed, al, bo, cy = everyone = [Player(at, n) for n, at in (("Ana", home.computers[0]), ("Ed", home.computers[1]), ("Al", home.computers[2]), ("Bo", usual.computers[0]), ("Cy", other.computers[0]))]
        stand(*everyone)
        code = ana.host()
        check([p.join(code).get("way") for p in (ed, bo, cy)] == ["house", "direct", "direct"] and all([p.until(lambda n: set(n["people"]) == {"Ana", "Ed", "Bo", "Cy"}, 8) for p in everyone if p is not al]), "Ed from Ana's house and two from elsewhere")
        invite = cy.last["invite"]
        for who, what in ((bo, code), (ed, code), (ed, invite)):
            if who.last["on"]:
                ana.tell("remove", name=who.name)
            gone = who.now(5, left="Removed", on=False)
            got = who.join(what)
            check(bool(gone) and got.get("why") == "No such game", f"{who.name} is removed and comes back: {got.get('why')}")
        check(al.join(code).get("way") == "house" and bool(al.now(8, lobby=True)), "somebody else from that house may come")
        check(bool(ana.until(lambda n: set(n["people"]) == {"Ana", "Al", "Cy"}, 5)), "and who was there is there")
        front.p.send_signal(signal.SIGSTOP) # so that Ed is on his way for as long as we like
        ed.tell("join", code=code)
        time.sleep(0.5)
        ed.tell("quit")
        try:
            how = ed.p.wait(8)
        except subprocess.TimeoutExpired:
            how = "it hangs"
        front.p.send_signal(signal.SIGCONT)
        check(how == 0 and "crashed" not in ed.text(), f"a game that is closed while it joins ends as it should: {how}")
        clean(front, *everyone, codes=[code])


def full():
    with Guard() as guard:
        net = houses.Net(guard)
        home, usual, deaf, late = net.house(), net.house(), net.house("deaf"), net.house()
        front = Front(guard, "full")
        ana, bo, di, ed = everyone = [Player(h.computers[0], n) for n, h in (("Ana", home), ("Bo", usual), ("Di", deaf), ("Ed", late))]
        stand(*everyone)
        code = ana.host()
        for p, many in ((bo, 5), (di, 4)): # lines, and ends of a relay, that one house may have
            p.tell("crowd", many=many, code=code)
        answers = [[(p.wait("guest", 12) or {}) for _ in range(many)] for p, many in ((bo, 5), (di, 4))]
        check([[(a.get("answer"), a.get("way")) for a in x] for x in answers] == [[(0, "direct")] * 5, [(0, "relay")] * 4], "nine come, four of them through the middle")
        time.sleep(1)
        got = ed.join(code)
        check(got.get("why") == "Full" or bool(ed.now(5, left="Full")), f"the eleventh: Full {got.get('why')}")
        for p in (bo, di):
            p.tell("crowd_goes")
        for _ in range(6):
            got = ed.join(code)
            if got.get("why") == "" and ed.now(3, lobby=True):
                break
            time.sleep(1)
        check(got.get("why") == "" and not ed.now(0.3, on=False), "they go, and there is a place")
        clean(front, *everyone, codes=[code])


def harm():
    with Guard() as guard:
        net = houses.Net(guard)
        # the host's router lets everybody in, so that all of it arrives
        home, usual, late = net.house("open"), net.house(), net.house()
        front = Front(guard, "harm")
        ana, bo, cy = everyone = [Player(h.computers[0], n) for n, h in (("Ana", home), ("Bo", usual), ("Cy", late))]
        stand(*everyone)
        code = ana.host()
        check(bo.join(code).get("way") == "direct" and bool(bo.now(8, lobby=True)), "Bo is there")
        ana.tell("start")
        bo.now(20, there=True, phase=1)
        import hashlib, hmac
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        s.bind(("203.0.113.1", 0))
        s.settimeout(0.5)
        m = Stranger()
        key = next(g["key"] for g in m.ask(do="list")["games"])
        words = m.ask(do="find", code=code, key=key, at=[f"203.0.113.1:{s.getsockname()[1]}"])
        host = words["sure"][0].split(":")
        to, i, token = (host[0], int(host[1])), bytes.fromhex(words["id"]), bytes.fromhex(words["token"])

        def knock(flags, nonce, echo, i=i, token=token):
            b = b"DESIRI&\x01" + bytes([flags]) + i + nonce + echo
            return b + hmac.new(token, b, hashlib.sha256).digest()[:16]

        def hear(patience=0.5):
            end = time.time() + patience
            while time.time() < end:
                try:
                    b, a = s.recvfrom(2000)
                except socket.timeout:
                    return b""
                if a == to:
                    return b
            return b""

        def drain():
            s.setblocking(False)
            try:
                while s.recv(2000):
                    pass
            except OSError:
                s.settimeout(0.5)
        first = hear(1)
        check(len(first) == 49 and first[:9] == b"DESIRI&\x01\x01", "the host knocks at who was introduced")
        time.sleep(0.5)
        hello = bytes.fromhex("8fff0001") + struct.pack(">BBHHBBIIIIIIIIII", 0x82, 0xff, 1, 0, 0xff, 0xff, 1392, 65536, 3, 0, 0, 5000, 2, 2, 7, 0)
        x = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        x.bind(("203.0.113.1", 0))
        x.settimeout(0.3)

        def silent(b):
            x.sendto(b, to)
            try:
                return not x.recv(2000)
            except socket.timeout:
                return True
        check(all(silent(b) for b in (hello, b"", os.urandom(49), knock(0, b"n" * 8, b"\0" * 8, token=b"x" * 16), knock(0, b"n" * 8, b"\0" * 8, i=b"i" * 8), knock(1, b"n" * 8, b"\0" * 8),
                                      knock(0, b"n" * 8, b"\0" * 8)[:-1], b"\0\1\0\0\x21\x12\xa4\x42" + b"t" * 12, b"\1\1\0\x0c\x21\x12\xa4\x42" + b"t" * 12 + b"\0\1\0\x08\0\1\x10\0\1\1\1\1")),
              "without the token there is no answer to anything: junk, ENet's hello, forged knocks, STUN")
        replay = knock(0, b"n" * 8, b"\0" * 8)
        x.sendto(replay, to)
        check(len(x.recv(2000)) == len(replay) and silent(hello), "a knock that was overheard gets one of the same size, and opens nothing")
        drain()
        s.sendto(knock(0, b"m" * 8, b"\0" * 8), to)
        ours = hear()[17:25]
        # the guest writes somebody else's address on what they send: that one's, and Bo's own
        x.sendto(knock(0, b"m" * 8, ours), to)
        time.sleep(0.2)
        x.sendto(hello, to)
        got, end = [], time.time() + 1.5
        while time.time() < end:
            try:
                got.append(x.recv(2000))
            except socket.timeout:
                pass
        check(len(got) == 1 and len(got[0]) == 49 and got[0][8] & 2 == 0, f"what the host said to one address proves no other: {len(got)} packet to a victim")
        drain()
        s.sendto(knock(0, b"m" * 8, ours), to)
        answer = hear()
        check(answer[8] == 3, "with the token, and what the host said last, an address has proved itself")
        s.sendto(hello, to)
        got = b""
        for _ in range(6):
            got = hear()
            if got and got[:7] != b"DESIRI&":
                break
        o = 4 if got and got[0] & 0x80 else 2
        while o < len(got) and got[o] & 15 == 1:
            o += 8
        check(got[o:o + 1] and got[o] & 15 == 3 and struct.unpack(">I", got[o + 8:o + 12])[0] == 1200, "and ENet answers: packets of 1200 bytes")
        # their router gives them another port in the middle of it
        y = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        y.bind(("203.0.113.1", 0))
        y.settimeout(0.5)

        def hear_there():
            for _ in range(200):
                b = y.recv(2000)
                if b[:7] == b"DESIRI&":
                    return b
        y.sendto(knock(2, b"m" * 8, b"\0" * 8), to)
        b = hear_there()
        y.sendto(knock(2, b"m" * 8, b[17:25]), to)
        check(b[8] & 2 == 0 and hear_there()[8] & 2 == 2, "a guest whose port has changed is known again")
        # each hello of another number would be another guest for ENet
        welcomed = set()
        for n in range(100, 130):
            y.sendto(hello[:44] + struct.pack(">I", n) + hello[48:], to)
        end = time.time() + 1.5
        while time.time() < end:
            try:
                b = y.recv(2000)
            except socket.timeout:
                break
            o = 4 if b[0] & 0x80 else 2
            while o < len(b) and b[o] & 15 == 1:
                o += 8
            if o + 44 <= len(b) and b[:7] != b"DESIRI&" and b[o] & 15 == 3:
                welcomed.add(b[o + 40:o + 44])
        check(welcomed <= {hello[44:48]}, f"thirty hellos from one guest hold no other place: {len(welcomed)}")
        check(cy.join(code).get("why") == "" and bool(cy.now(8, there=True)), "and there is one for the next")
        bo.tell("measure", seconds=14)
        # that guest sends what no game sends, until they are out
        for _ in range(400):
            s.sendto(b"\0\0" + os.urandom(200), to)
        time.sleep(0.5)
        drain()
        s.sendto(knock(0, b"m" * 8, b"\0" * 8), to)
        check(not [b for b in [hear(0.4)] if b[:7] == b"DESIRI&"], "a guest who sends nonsense is out, and has to be introduced again")
        began, n = time.time(), 0
        ready = [os.urandom(60 + k * 13) for k in range(80)] + [knock(0, os.urandom(8), b"\0" * 8, i=os.urandom(8)) for _ in range(20)] + [replay] * 20
        while time.time() < began + 8:
            for b in ready:
                try:
                    x.sendto(b, to)
                except OSError:
                    pass
            n += len(ready)
            time.sleep(0.003)
        got = bo.wait("measured", 20) or {}
        check(got.get("in") and got["snapshots"] > 20, f"{n / 8:.0f} packets of junk a second at the host's socket: Bo has a ping of {got.get('rtt')} ms, {got.get('snapshots')} snapshots a second, silences {got.get('gaps')}")
        ana.tell("leave")
        check(bool(ana.now(5, on=False)), "and the host's game is as quick as ever to leave")
        clean(front, *everyone, codes=[code, words["pass"], words["token"]])


if __name__ == "__main__":
    os.makedirs(LOGS, exist_ok=True)
    began = time.time()
    try:
        {"ways": ways, "turned": turned, "far": far, "drops": drops, "crew": crew, "out": out, "full": full, "harm": harm}[sys.argv[1]]()
    except Exception as e:
        import traceback
        traceback.print_exc()
        check(False, f"it broke: {e!r}")
    for log in os.listdir(HOME): # that folder goes
        if log.endswith(".log"):
            shutil.copy(os.path.join(HOME, log), LOGS)
    print(f"\n{len(failures)} failed" if failures else "\nall passed", f"in {time.time() - began:.0f} s")
    sys.exit(bool(failures))
