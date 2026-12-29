#!/usr/bin/env python3
"""To try hosting, codes, the list and invitations alone: two games in windows, a meeting point on this machine, and a
stand-in for grapple that makes the two players friends and carries their invitations. Nothing goes out to the net.
The first window plays with this machine's own settings, the second one is "Mika". Needs build/front (deploy/build.sh front).

  python3 tests/main/two_windows.py            closes all of it once both windows are shut
"""
import json, os, secrets, subprocess, sys, time
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "net"))
from grapple_fake import GAME, HOME, Line, die_with_parent, procs, welcome

FRONT, WEB = "127.0.0.1:8876", "127.0.0.1:8877"
HEADLESS = ["--headless"] if "--headless" in sys.argv else [] # for a test of this very script


class Friend:
    def __init__(self, name, own):
        self.name, self.id, self.line, self.notes, self.doing, self.up = name, "u-" + secrets.token_hex(4), Line(), {}, "Menu", False
        env = {k: v for k, v in os.environ.items() if not k.startswith("GRAPPLE_")}
        env["GRAPPLE_LINK"], env["GRAPPLE_LINK_KEY"] = self.line.where, self.line.key
        if not own:
            env["XDG_DATA_HOME"] = os.path.join(HOME, name)
        self.p = subprocess.Popen(["godot", *HEADLESS, "--path", GAME, "--", f"--meet=ws://{WEB}/desiri"], env=env, start_new_session=True, preexec_fn=die_with_parent)
        procs.append(self.p)

    def greet(self):
        self.up = self.line.accept(60) and bool(self.line.hear(20, "hello"))
        if self.up:
            self.say(**{**welcome(can=["presence", "invites"]), "me": {"id": self.id, "name": self.name, "avatar": None}})

    def say(self, **what):
        try:
            self.line.say(**what)
        except OSError:
            self.up = False

    def tell_notes(self):
        self.say(t="invites", list=[{"id": i, "kind": "game", "from": {"id": n["by"].id, "name": n["by"].name, "avatar": None}, "expires": n["until"]} for i, n in self.notes.items()])


def friends_of(one, all_):
    one.say(t="friends", list=[{"id": o.id, "name": o.name, "avatar": None, "playing": o.up, "online": o.up, "doing": o.doing} for o in all_ if o is not one])


def main():
    procs.append(subprocess.Popen([f"{GAME}/build/front", "-listen", FRONT, "-ws", WEB], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True, preexec_fn=die_with_parent))
    all_ = [Friend("You", True), Friend("Mika", False)]
    for one in all_:
        one.greet()
    print("both are there", flush=True)
    while any(one.p.poll() is None for one in all_):
        for one in all_:
            if not one.up or one.p.poll() is not None:
                one.up = False
                time.sleep(0.05)
                continue
            try:
                said = one.line.hear(0.05)
            except OSError:
                said = ""
            if said == "":
                one.up = False
            if not said:
                continue
            if said["t"] == "friends":
                friends_of(one, all_)
            elif said["t"] == "state":
                one.doing = said["text"]
                for o in all_:
                    if o is not one and o.up:
                        friends_of(o, all_)
            elif said["t"] == "invite":
                to = next(o for o in all_ if o.id == said["to"])
                one.say(t="invited", to=to.id, ok=to.up, **({} if to.up else {"error": "offline"}))
                to.notes = {i: n for i, n in to.notes.items() if n["by"] is not one}
                to.notes["n-" + secrets.token_hex(4)] = {"by": one, "code": said["code"], "until": int(time.time() + 900)}
                to.tell_notes()
                print(f"{one.name} invites {to.name}", flush=True)
            elif said["t"] == "answer":
                note = one.notes.pop(said["id"], None)
                one.say(t="answered", id=said["id"], ok=note is not None, **({} if note else {"error": "gone"}))
                one.tell_notes()
                if note and said["yes"]:
                    one.say(t="join", code=note["code"])
                    print(f"{one.name} comes", flush=True)


main()
