#!/usr/bin/env python3
"""Three real games, the real meeting point and a stand-in for grapple, all on this machine, and nothing but the buttons:
one hosts and the others come by the list, by typing the code, and by an invitation; then they play.
Needs build/front (deploy/build.sh front). Best in a net of its own.   python3 tests/main/together.py [list | code | friends]
"""
import json, os, subprocess, sys, time
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "net"))
from grapple_fake import GAME, HOME, Line, check, die_with_parent, failures, procs, welcome

FRONT, WEB = "127.0.0.1:8874", "127.0.0.1:8875"


everyone = []


def sure(ok, text):
    check(ok, text)
    if not ok:
        for p in everyone:
            p.read()
            print(f"        {p.name} {p.now_}")


class Player:
    def __init__(self, name, hero, social=False):
        self.name, self.at, self.n, self.now_, self.did = name, 0, 0, {}, {}
        self.stood = False
        everyone.append(self)
        self.log, self.orders = os.path.join(HOME, name + ".log"), os.path.join(HOME, name + ".orders")
        open(self.orders, "w").close()
        env = {k: v for k, v in os.environ.items() if not k.startswith("GRAPPLE_")}
        env["XDG_DATA_HOME"] = os.path.join(HOME, name)
        self.line = Line() if social else None
        if social:
            env["GRAPPLE_LINK"], env["GRAPPLE_LINK_KEY"] = self.line.where, self.line.key
        self.p = subprocess.Popen(["nice", "-n", "19", "godot", "--headless", "--path", GAME, "res://tests/main/together.tscn", "--", "--scripted", "--link", f"--name={name}", f"--hero={hero}",
                                   f"--orders={self.orders}", f"--meet=ws://{WEB}/desiri"], stdout=open(self.log, "w"), stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL, start_new_session=True, env=env, preexec_fn=die_with_parent)
        procs.append(self.p)
        if social:
            self.line.accept()
            self.line.hear()
            self.line.say(**{**welcome(can=["presence", "invites"]), "me": {"id": "u-" + name, "name": name, "avatar": None}})

    def read(self):
        whole = open(self.log, errors="replace").read()
        end = whole.rfind("\n") + 1
        for line in whole[self.at:end].splitlines():
            if line.startswith("SAW "):
                one = json.loads(line[4:])
                if one["what"] == "now":
                    self.now_ = one
                elif one["what"] == "did":
                    self.did[one["n"]] = one["went"]
                else:
                    self.stood = True
        self.at = end

    def until(self, fits, patience=12.0):
        end = time.time() + patience
        while time.time() < end and self.p.poll() is None:
            self.read()
            if fits():
                return True
            time.sleep(0.03)
        return False

    def sees(self, patience=12.0, **like):
        return self.until(lambda: self.now_ and all(self.now_[k] == v for k, v in like.items()), patience)

    def do(self, what, patience=6.0, **order):
        """Presses it as soon as it can be."""
        end = time.time() + patience
        while time.time() < end:
            self.n += 1
            with open(self.orders, "a") as f:
                f.write(json.dumps({"do": what, "n": self.n, **order}) + "\n")
            if not self.until(lambda: self.n in self.did, 5):
                return False
            if self.did[self.n]:
                return True
            time.sleep(0.2)
        return False


def begin(*who):
    p = subprocess.Popen(["nice", "-n", "19", f"{GAME}/build/front", "-listen", FRONT, "-ws", WEB], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True, preexec_fn=die_with_parent)
    procs.append(p)
    for one in who:
        if not one.until(lambda: one.stood, 60):
            raise SystemExit(f"{one.name} does not stand:\n" + open(one.log).read()[-2000:])


def host(ana):
    sure(ana.do("press", on="_menu.games_button") and ana.sees(games=True) and ana.do("press", on="_games.host_button"), "Ana: Games, HOST")
    sure(ana.sees(lobby=True, title="Your game", start=True) and ana.until(lambda: ana.now_["code"]), f"Ana is in her lobby, code {ana.now_['code']}")
    return ana.now_["code"]


def play(host_, *guests):
    names = sorted(p.name for p in (host_, *guests))
    sure(all(p.until(lambda: sorted(p.now_["people"]) == names) for p in (host_, *guests)), f"all see each other: {host_.now_['people']}")
    sure(host_.do("press", on="_lobby.play_button"), "START")
    sure(all(p.sees(40, playing=True, lobby=False, games=False, home=False) for p in (host_, *guests)), f"everybody plays, {host_.now_['there']} on the field")


def clean(*who):
    bad = [f"{p.name}: {l}" for p in who for l in open(p.log, errors="replace").read().splitlines() if "SCRIPT ERROR" in l or "Parse Error" in l]
    sure(not bad, f"no script errors {bad[:3]}")


def list_():
    ana, bo = who = Player("Ana", "ines"), Player("Bo", "bali")
    begin(*who)
    code = host(ana)
    sure(bo.do("press", on="_menu.games_button") and bo.until(lambda: bo.now_["rows"] == [[code, "Ana", 1]]), f"Bo opens Games and sees it: {bo.now_['rows']}")
    sure(bo.do("row", host="Ana") and bo.sees(lobby=True, title="Lobby", start=False), "he clicks it, and is in the lobby, without a START")
    sure(ana.until(lambda: ana.now_["people"].get("Bo", [0, ""])[1] == "bali"), "Ana sees who came, as Bali")
    sure(bo.do("press", on="_lobby.leave_button") and bo.sees(games=True, lobby=False) and ana.until(lambda: list(ana.now_["people"]) == ["Ana"]), "he leaves: Games again, and he is out of the lobby")
    sure(bo.do("row", host="Ana", patience=10) and bo.sees(lobby=True), "and comes again")
    play(ana, bo)
    clean(*who)


def code_():
    ana, bo = who = Player("Ana", "ines"), Player("Bo", "bali")
    begin(*who)
    code = host(ana)
    sure(bo.do("press", on="_menu.games_button") and bo.sees(games=True) and bo.do("type", code="BBBB") and bo.do("press", on="_games.join_button") and bo.until(lambda: bo.now_["says"] not in ("", "Connecting")) and not bo.now_["lobby"], f"Bo types a wrong one: {bo.now_['says']}")
    time.sleep(1.5)
    sure(bo.do("type", code=code.lower()) and bo.do("press", on="_games.join_button") and bo.sees(lobby=True, title="Lobby", code=code), "then the right one, in small letters, and is in")
    sure(bo.sees(says=""), "nothing is said any more")
    play(ana, bo)
    clean(*who)


def friends():
    ana, bo, cy = who = Player("Ana", "ines", True), Player("Bo", "bali", True), Player("Cy", "")
    begin(*who)
    def friend(p, **more):
        return {"id": "u-" + p.name, "name": p.name, "avatar": None, "playing": True, "online": True, "doing": "Desiri", **more}
    ana.line.say(t="friends", list=[friend(bo)])
    bo.line.say(t="friends", list=[friend(ana)])
    sure(ana.sees(social=True) and ana.do("press", on="friends.tab") and ana.sees(bar=True) and ana.do("says", word="INVITE"), "Ana opens Social and presses INVITE beside Bo")
    said = ana.line.hear(8, "invite")
    sure(bool(said) and said["to"] == "u-Bo" and said["code"].startswith("meet-"), "a crew begins, and its code goes to grapple")
    ana.line.say(t="invited", to="u-Bo", ok=True)
    bo.line.say(t="invites", list=[{"id": "n-1", "kind": "game", "from": {"id": "u-Ana", "name": "Ana", "avatar": None}, "expires": int(time.time() + 900)}])
    sure(bo.sees(bell=1), "Bo's bell shows 1")
    sure(bo.do("press", on="friends.bell") and bo.sees(bar=True) and bo.do("says", word="JOIN"), "he presses the bell, and JOIN")
    sure(bo.line.hear(5, "answer") == {"t": "answer", "id": "n-1", "yes": True}, "grapple hears the yes")
    bo.line.say(t="answered", id="n-1", ok=True)
    bo.line.say(t="invites", list=[])
    bo.line.say(t="join", code=said["code"])
    sure(bo.until(lambda: sorted(bo.now_["people"]) == ["Ana", "Bo"] and bo.now_["quiet"]) and bo.sees(bell=0, home=True, says=""), "they are a crew, still in the menu, and the bell is quiet")
    ana.do("press", on="friends.shut")
    sure(ana.do("press", on="_menu.games_button") and ana.do("press", on="_games.host_button") and ana.sees(lobby=True) and bo.sees(lobby=True, title="Lobby"), "Ana hosts, and the crew comes along")
    sure(ana.sees(listed=False) and ana.do("listed", yes=True), "only by its code, until she puts it on the list")
    sure(cy.do("press", on="_menu.games_button") and cy.do("row", host="Ana", patience=10) and cy.sees(lobby=True), "Cy finds the game in the list")
    play(ana, bo, cy)
    clean(*who)


ALL = {"list": list_, "code": code_, "friends": friends}
if __name__ == "__main__":
    if not sys.argv[1:]: # each with a meeting point and players of its own
        sys.exit(any([subprocess.run([sys.executable, __file__, name]).returncode for name in ALL]))
    ALL[sys.argv[1]]()
    print("all passed" if not failures else f"{len(failures)} FAILED: {failures[:3]}")
    sys.exit(bool(failures))
