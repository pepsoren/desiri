#!/usr/bin/env python3
"""A grapple that is not one: starts the game headless as the launcher does, and walks through everything the two say to
each other (GAMES_CONTRACT.md, section 5), with a shared server of its own; then all the ways it can go wrong.
Stands alone: Python's own library, and `godot` in the path. Under a minute, ports 8861 to 8869 and free ones.

  python3 tests/net/grapple_fake.py [all | walk | social | hostile | alone]
"""
import atexit, ctypes, hashlib, hmac, json, os, secrets, select, shutil, signal, socket, struct, subprocess, sys, tempfile, threading, time, zlib

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.dirname(os.path.dirname(HERE))
SCENE = "res://tests/net/grapple_test.tscn"
DOOR, SERVER, TELL, ORDERS = 8861, 8862, 8863, 8864
HOME = tempfile.mkdtemp(prefix="grapple-fake-")
failures, procs = [], []
lock = threading.Lock()


def check(ok, text):
    with lock:
        print(("  ok    " if ok else "  FAIL  ") + text, flush=True)
        if not ok:
            failures.append(text)


# ---- what is started, and is always stopped

def stop():
    for sig in (signal.SIGTERM, signal.SIGKILL):
        for p in procs:
            if p.poll() is None:
                try:
                    os.killpg(p.pid, sig)
                except ProcessLookupError:
                    pass
        for p in procs:
            try:
                p.wait(2)
            except subprocess.TimeoutExpired:
                pass
    shutil.rmtree(HOME, ignore_errors=True)


atexit.register(stop)
for s in (signal.SIGINT, signal.SIGTERM, signal.SIGHUP):
    signal.signal(s, lambda *_: (stop(), os._exit(130)))


def die_with_parent():
    ctypes.CDLL(None).prctl(1, signal.SIGKILL)


class Game:
    """One godot. What it prints is kept, and its "SAW" lines are read."""

    def __init__(self, name, *args, where=None, key=None):
        env = {k: v for k, v in os.environ.items() if not k.startswith("GRAPPLE_")}
        env["XDG_DATA_HOME"] = os.path.join(HOME, name)
        os.makedirs(env["XDG_DATA_HOME"], exist_ok=True)
        if where is not None:
            env["GRAPPLE_LINK"], env["GRAPPLE_LINK_KEY"] = where, key
        self.log = os.path.join(HOME, name + ".log")
        self.at = 0
        self.seen = []
        self.p = subprocess.Popen(["nice", "-n", "19", "godot", "--headless", "--path", GAME, *args], stdout=open(self.log, "w"),
                                  stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL, start_new_session=True, env=env, preexec_fn=die_with_parent)
        procs.append(self.p)

    def text(self):
        return open(self.log, errors="replace").read()

    def read(self):
        whole = self.text()
        end = whole.rfind("\n") + 1
        for line in whole[self.at:end].splitlines():
            if line.startswith("SAW "):
                self.seen.append(json.loads(line[4:]))
        self.at = end

    def wait(self, what, patience=10.0, **like):
        """The next one of these, and everything before it is forgotten."""
        until = time.time() + patience
        while True:
            self.read()
            for i, one in enumerate(self.seen):
                if one["what"] == what and all(one.get(k) == v for k, v in like.items()):
                    del self.seen[:i + 1]
                    return one
            if time.time() > until or self.p.poll() is not None:
                return None
            time.sleep(0.02)

    def errors(self):
        return [l for l in self.text().splitlines() if any(w in l for w in ("SCRIPT ERROR", "Parse Error", "GRAPPLE", "net/grapple.gd"))]

    def do(self, port=ORDERS, **order):
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
            s.sendto(json.dumps(order).encode(), ("127.0.0.1", port))


class Line:
    """grapple's end: listens on a free port, and has the one connection."""

    def __init__(self):
        self.door = socket.create_server(("127.0.0.1", 0))
        self.where = "127.0.0.1:%d" % self.door.getsockname()[1]
        self.key = secrets.token_urlsafe(32)
        self.s, self.rest = None, b""

    def accept(self, patience=15.0):
        self.door.settimeout(patience)
        try:
            self.s, _ = self.door.accept()
        except OSError:
            return False
        return True

    def hear(self, patience=5.0, only=None):
        """The next line (of the kind `only`), None if there is none, "" once the game has closed."""
        until = time.time() + patience
        while True:
            while b"\n" in self.rest:
                line, self.rest = self.rest.split(b"\n", 1)
                what = json.loads(line)
                if only is None or what["t"] == only:
                    return what
            left = until - time.time()
            if left <= 0 or not select.select([self.s], [], [], left)[0]:
                return None
            try:
                more = self.s.recv(65536)
            except ConnectionError:
                return ""
            if not more:
                return ""
            self.rest += more

    def raw(self, data):
        try:
            self.s.sendall(data)
        except OSError:
            pass

    def say(self, **what):
        self.raw(json.dumps(what, ensure_ascii=False).encode() + b"\n")

    def close(self):
        for s in (self.s, self.door):
            if s:
                s.close()


def welcome(name="Zoë", **more):
    return {"t": "welcome", "v": 1, "me": {"id": "u-1", "name": name, "avatar": None}, "lang": "en", "join": None, **more}


def picture(name, wide, high):
    """A PNG that says it is that large. A small one is."""
    def part(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
    path = os.path.join(HOME, name)
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + part(b"IHDR", struct.pack(">IIBBBBB", wide, high, 8, 0, 0, 0, 0)) + part(b"IDAT", zlib.compress(b"\0" * ((wide + 1) * high if wide < 1000 else 65))) + part(b"IEND", b""))
    return path


class House(threading.Thread):
    """The door of the shared server (deploy/front, as far as the game sees it): answers questions, passes the rest on.
    Behind it is one private room, the one CODE names, as long as `room` says so."""

    def __init__(self, key):
        super().__init__(daemon=True)
        self.key, self.up, self.tickets, self.asked, self.room = bytes.fromhex(key), True, 0, 0, True
        name, secret = CODE.split("-", 2)[1:]
        self.right = b"T" * 16 + hmac.new(secret.encode(), b"T" * 16, hashlib.sha256).digest() + bytes([len(name)]) + name.encode()
        self.front = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self.front.bind(("127.0.0.1", DOOR))
        self.tell = socket.socket(socket.AF_INET, socket.SOCK_DGRAM) # the server says here who is on. Nobody listens
        self.tell.bind(("127.0.0.1", TELL))
        self.ways, self.back = {}, {}

    def run(self):
        while True:
            for s in select.select([self.front, self.tell, *self.back], [], [], 0.5)[0]:
                try:
                    data, who = s.recvfrom(4096)
                except OSError:
                    continue
                if s in self.back:
                    self.front.sendto(data, self.back[s])
                elif s is self.tell:
                    pass
                elif data[:7] == b"DESIRI?":
                    if self.up:
                        self.front.sendto(b"DESIRI!\x01" + data[8:16] + b"T" * 16 + bytes([1, 0, 10]) + self.key + b"\0\0", who)
                elif data[:7] == b"DESIRI=" and len(data) == 256:
                    self.asked += 1
                    end = 8 + len(self.right)
                    self.front.sendto(b"DESIRI#\x01" + data[end:end + 8] + bytes([0 if self.room and data[8:end] == self.right else 1]), who)
                elif data[:7] in (b"DESIRI+", b"DESIRI="):
                    self.tickets += data[8:] == self.right
                else:
                    if who not in self.ways:
                        way = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
                        self.ways[who], self.back[way] = way, who
                    self.ways[who].sendto(data, ("127.0.0.1", SERVER))


# ---- all of it as it should go

CODE = "home-r1-" + "s3cret_-" * 3


def walk():
    line = Line()
    Game("server", "--", "--server", f"--port={SERVER}", f"--front={TELL}", "--room")
    game = Game("walk", SCENE, "--", "--scripted", "--link", "--menu", "--test", f"--house=127.0.0.1:{DOOR}", f"--orders={ORDERS}", where=line.where, key=line.key)
    check(line.accept(), "the game comes")
    said = line.hear()
    check(bool(said) and set(said) == {"t", "v", "key", "build"} and said["t"] == "hello" and said["v"] == 1 and said["key"] == line.key and isinstance(said["build"], str), "its first word is hello, with the key and the build")
    started = game.wait("start")
    check(bool(started) and not started["env"], "the two variables are gone from the game")
    check(bool(started) and started["codes"] == "", "join codes: %s" % (started or {}).get("codes"))
    house = House(started["key"])
    house.start()
    check(line.hear(0.4) is None, "and it says nothing more before it is answered")
    face = picture("me.png", 128, 128)
    line.say(**{**welcome("  Zo\u202eë the very long-winded  "), "me": {"id": "u-1", "name": "  Zo\u202eë the very long-winded  ", "avatar": face, "more": 1}, "new": {}})
    me = game.wait("welcomed")
    check(bool(me) and me["me"] == {"id": "u-1", "name": "Zoë the very lon", "avatar": face}, "who plays: %s" % (me and me["me"]["name"]))
    check(bool(line.hear(20, "ready")), "ready, once the menu stands")
    now = game.wait("game", 5, name="Zoë the very lon")
    check(bool(now) and now["called"] == "Zoë the very lon" and now["saved"] == "Player", "that is the name in the menu, and not saved as if typed there")
    said = line.hear(5, "state")
    check(said == {"t": "state", "text": "Menu", "joinable": False}, f"state: {said}")

    game.do(do="friends")
    check(line.hear(3, "friends") == {"t": "friends"}, "asks for the friends")
    huge, script = picture("huge.png", 60000, 60000), os.path.join(HOME, "not.png")
    open(script, "w").write("#!/bin/sh\n" * 40)
    good = [{"id": f"f-{i}", "name": f"Friend {i}", "avatar": face if i % 2 else None, "playing": i == 3} for i in range(600)]
    bad = [None, 7, {"id": 3, "name": "x"}, {"id": "a b", "name": "x"}, {"id": "f", "name": ["x"]}]
    faces = [{"id": f"p-{i}", "name": "P", "avatar": a, "playing": "yes"} for i, a in enumerate([huge, script, HOME, HOME + "/none.png", "https://example.org/a.png", "res://icon.png", "//host/a.png", 5, "/dev/zero"])]
    line.say(t="friends", list=good + bad + faces)
    got = game.wait("friends")
    check(bool(got) and got["list"][:600] == [{**g, "avatar": g["avatar"] or "", "online": g["playing"], "doing": ""} for g in good], "600 of them, in a line of %d KB" % (len(json.dumps(good)) // 1024))
    check(bool(got) and len(got["list"]) == 609 and all(f["avatar"] == "" and f["playing"] is False for f in got["list"][600:]), "without those that are nobody, and no picture that is none")

    game.do(do="invite", to="f-3", code="desiri1:" + CODE)
    said = line.hear(3, "invite")
    check(said == {"t": "invite", "to": "f-3", "code": CODE}, "an invitation, its code as grapple takes it")
    line.say(t="invited", to="f-9", ok=True)
    line.say(t="invited", to="f-3", ok=False, error="offline")
    got = game.wait("invited")
    check(got == {"what": "invited", "on": "", "to": "f-3", "ok": False, "error": "offline"}, "how it went; what nobody asked about is not heard")
    game.do(do="invite", to="f-3", code="http://example.org")
    check(game.wait("asked") is not None and line.hear(0.3, "invite") is None, "a code that is none does not go out")
    game.do(do="pass", server="home")
    check(line.hear(3, "pass") == {"t": "pass", "server": "home"}, "asks for a pass")
    line.say(t="pass", id="p-77", secret="SECRET" * 6, expires=1798500000)
    got = game.wait("pass", 3)
    check(bool(got) and got["id"] == "p-77" and got["long"] == 36, "and has it")

    line.say(t="join", code="home-r1")
    check(bool(game.wait("game", 5, says="That match is over")), "a bad code: That match is over")
    line.say(t="join", code="elsewhere-r1-" + "a" * 20)
    game.wait("join")
    time.sleep(0.3)
    check(house.tickets == 0 and house.asked == 0, "a server it does not know: it goes nowhere")
    house.room = False
    line.say(t="join", code=CODE)
    dead = game.wait("game", 8, says="Connecting") and game.wait("game", 8, says="That match is over")
    check(bool(dead) and house.asked > 0 and house.tickets == 0, "a room that is no more: That match is over")
    house.room = True
    line.say(t="join", code=CODE)
    there = game.wait("game", 15, doing="Lobby")
    said = [line.hear(8, "state"), line.hear(6, "state")]
    check(bool(there) and house.tickets > 0 and {"t": "state", "text": "Lobby", "joinable": True} in said, f"a good one: it is in that room, {said[-1] or said[0]}")
    line.say(t="join", code=CODE)
    line.say(t="join", code="dead")
    gone = game.wait("game", 1.0, doing="Menu")
    check(gone is None, "the same place again, or a bad code: it stays there")

    house.up = False # the next one is a match of its own
    game.do(do="practice")
    check(bool(game.wait("game", 10, doing="Practice", there=True)), "in the practice yard")
    house.up = True
    house.key = b"\1" * 8
    line.say(t="join", code=CODE)
    gone = game.wait("game", 10, doing="Menu", there=False)
    check(bool(gone) and gone["name"] == "Zoë the very lon", "a code comes: it leaves the yard")
    check(line.hear(10, "update") == {"t": "update"} and bool(game.wait("game", 5, says="Update")), "that server is newer: grapple is told")
    line.close()
    check(bool(game.wait("closed", 5)), "grapple goes")
    time.sleep(0.5)
    check(game.p.poll() is None, "and the game stays")
    text = game.text()
    check(line.key not in text and "SECRETSECRET" not in text and CODE[8:] not in text, "no key, code or secret in what it prints")
    check(game.errors() == [], f"no errors {game.errors()[:3]}")


# ---- friends as the pages show them (net/social.gd)

def social():
    port = ORDERS + 3
    line = Line()
    game = Game("social", SCENE, "--", "--scripted", "--link", "--social", f"--orders={port}", where=line.where, key=line.key)
    line.accept()
    line.hear()
    line.say(**welcome(can=["presence", "invites", "requests", "add", 5, "x" * 40, "a b"]))
    got = game.wait("social", 5, on_=True)
    check(bool(got) and got["can_add"] and got["friends"] == [], "an account: it is shown, and one can add")
    check(line.hear(3, "friends") == {"t": "friends"}, "it asks for the friends by itself")
    people = [{"id": "f-1", "name": "zed", "avatar": None, "playing": False, "online": True, "doing": ""}, {"id": "f-2", "name": "Ann", "avatar": None, "playing": False, "online": False},
              {"id": "f-3", "name": "Bo", "avatar": None, "playing": False, "doing": "Rocket \u202eLeague" + "x" * 90}, {"id": "f-4", "name": "Cy", "avatar": None, "playing": True},
              {"id": "u-1", "name": "me", "avatar": None}, {"id": "f-5", "name": "abe", "avatar": None, "online": "yes", "doing": 7}]
    line.say(t="friends", list=people)
    got = game.wait("social", 5)
    check(bool(got) and [f["name"] for f in got["friends"]] == ["Cy", "Bo", "zed", "abe", "Ann"], "playing here, then online, then the others, each by name, without oneself")
    check(bool(got) and got["friends"][1]["doing"].startswith("Rocket League") and len(got["friends"][1]["doing"]) == 64 and got["friends"][3]["online"] is False, "what they are doing, made safe")
    line.say(t="friends", list=[{**people[0], "playing": True}])
    got = game.wait("social", 5)
    check(bool(got) and got["friends"][0]["playing"], "a new list without a question")

    # what waits for a yes or no
    now = time.time()
    def note(i, kind="game", **more):
        return {"id": f"n-{i}", "kind": kind, "from": {"id": f"f-{i}", "name": f"Friend {i}", "avatar": None}, "expires": int(now + 900), **more}
    line.say(t="invites", list=[note(1), note(2, "friend"), note(3, "party"), note(4, **{"from": None}), {"id": "a b"}, 7, note(5, expires=int(now + 3)), note(6, "friend", expires=None), note(7, expires=int(now - 5)), note(8, joinable=False)])
    got = game.wait("social", 5)
    check(bool(got) and [n["id"] for n in got["notes"]] == ["n-1", "n-2", "n-5", "n-6"], "invitations: what is none, or over, is not shown")
    check(bool(got) and got["notes"][1] == {"id": "n-2", "kind": "friend", "name": "Friend 2", "avatar": ""}, "with who it is from")
    until = time.time() + 6
    gone = None
    while time.time() < until and not (gone and len(gone["notes"]) == 3):
        gone = game.wait("social", 1) or gone
    check(bool(gone) and [n["id"] for n in gone["notes"]] == ["n-1", "n-2", "n-6"], "one that runs out goes by itself")
    game.do(port, do="s-answer", id="n-2", yes=True)
    check(line.hear(3, "answer") == {"t": "answer", "id": "n-2", "yes": True}, "a yes")
    got = game.wait("social", 3)
    check(bool(got) and [n["id"] for n in got["notes"]] == ["n-1", "n-6"], "it is off the list at once")
    line.say(t="answered", id="n-2", ok=False, error="failed")
    check(bool(game.wait("said", 3, text="Did not work", ok=False)), "it went wrong: that is said")
    game.do(port, do="s-answer", id="n-2", yes=False)
    check(line.hear(3, "answer") == {"t": "answer", "id": "n-2", "yes": False}, "and it was back: a no")
    line.say(t="answered", id="n-2", ok=True)
    line.say(t="invites", list=[note(1)])
    game.do(port, do="s-answer", id="n-99", yes=True)
    check(line.hear(0.4, "answer") is None, "nobody can answer what is not there")
    line.say(t="invites", list=[note(i) for i in range(200)])
    line.say(t="invites", list={"a": 1})
    got = game.wait("social", 3)
    while (more := game.wait("social", 0.5)):
        got = more
    check(bool(got) and len(got["notes"]) == 50, "never more than fifty")

    # asking somebody over
    game.do(port, do="s-invite", id="f-1")
    said = line.hear(4, "invite")
    check(said == {"t": "invite", "to": "f-1", "code": "meet-KTMR-" + "s3cret_-" * 3}, "in no game: one begins, and its code goes along once it is there")
    game.do(port, do="s-hosted")
    check(bool(game.wait("hosted", 3, times=1)), "quietly, and once")
    line.say(t="invited", to="f-1", ok=True)
    check(bool(game.wait("said", 3, text="Sent", ok=True)), "Sent")
    game.do(port, do="s-invite", id="f-1")
    check(line.hear(0.5, "invite") is None, "not the same friend twice in a minute")
    game.do(port, do="s-invite", id="f-2")
    line.hear(3, "invite")
    line.say(t="invited", to="f-2", ok=False, error="cannot_invite")
    check(bool(game.wait("said", 3, text="Takes no invites", ok=False)), "why it did not go")
    game.do(port, do="s-hosted")
    check(bool(game.wait("hosted", 3, times=1)), "the second one goes to the same game")
    game.do(port, do="s-leave")
    game.do(port, do="s-invite", id="f-3")
    time.sleep(0.3)
    game.do(port, do="s-leave")
    check(line.hear(0.6, "invite") is None and game.wait("said", 0.3) is None, "left before there was a code: nothing goes out, nothing is said")

    game.do(port, do="s-add", name="  mira\n ")
    check(line.hear(3, "add") == {"t": "add", "name": "mira"}, "a friend request")
    line.say(t="added", ok=False, error="unknown")
    check(bool(game.wait("said", 3, text="No such name", ok=False)), "nobody of that name")
    game.do(port, do="s-add", name=" ")
    check(line.hear(0.3, "add") is None, "no name, no request")
    line.say(t="me", me=None, can=[])
    got = game.wait("social", 3)
    check(bool(got) and not got["on_"] and got["friends"] == [] and not got["can_add"], "signed out over there: nothing of it is shown")
    line.say(t="me", me={"id": "u-2", "name": "Kit", "avatar": None}, can=["presence", "invites"])
    got = game.wait("social", 3, on_=True)
    check(bool(got) and not got["can_add"], "and in again, as somebody else")
    line.close()
    got = game.wait("social", 5, on_=False)
    check(bool(got) and not got["on_"] and got["friends"] == [] and got["notes"] == [], "grapple goes: nothing of it is shown any more")
    check(game.errors() == [], f"no errors {game.errors()[:3]}")


# ---- all the ways it can go wrong

def hostile():
    port = ORDERS + 1
    game = Game("hostile", SCENE, "--", "--scripted", "--link", f"--orders={port}")
    game.wait("start", 20)
    lines = {}

    def open_(on, answer=True):
        line = lines[on] = Line()
        game.do(port, do="open", on=on, where=line.where, key=line.key)
        line.accept(5)
        if not line.s or (line.hear(5) or {}).get("t") != "hello":
            check(False, f"{on}: no hello")
        if answer:
            line.say(**welcome())
            game.wait("welcomed", 5, on=on)
        return line

    def how(on):
        game.do(port, do="how", on=on)
        return game.wait("how", 5, on=on) or {}

    # addresses it must not go to, and keys that are none
    trap = Line()
    n = trap.where.split(":")[1]
    for i, (where, key) in enumerate([("localhost:" + n, trap.key), ("0.0.0.0:" + n, trap.key), ("127.0.0.2:" + n, trap.key), ("127.0.0.1:" + n + "\n", trap.key), ("127.0.0.1:" + n + "@example.org", trap.key),
                                      ("192.168.1.1:" + n, trap.key), ("127.0.0.1", trap.key), ("127.0.0.1:0", trap.key), ("127.0.0.1:99999", trap.key), ("[::1]:" + n, trap.key), (trap.where, "short"), (trap.where, trap.key + '"')]):
        game.do(port, do="open", on=f"trap{i}", where=where, key=key)
        got = game.wait("open", 5, on=f"trap{i}")
        if not got or got["tries"] or got["env"]:
            check(False, f"it tries {where!r}")
    check(not trap.accept(0.3), "only 127.0.0.1, and only with a key that can be one")

    for name, first in {"a web server": b"HTTP/1.1 400 Bad Request\r\n\r\n", "another version": json.dumps(welcome(v=2)).encode() + b"\n", "another message first": b'{"t":"join","code":"home-r-abc"}\n',
                        "nobody as me": json.dumps(welcome(me={"id": 4})).encode() + b"\n", "version as text": json.dumps(welcome(v="1")).encode() + b"\n"}.items():
        line = open_(name, answer=False)
        line.raw(first)
        check(line.hear(3) == "" and not how(name).get("up", True), f"wrong first answer ({name}): it hangs up")

    line = open_("signed out", answer=False)
    line.say(**welcome(me=None))
    check((game.wait("welcomed", 5, on="signed out") or {}).get("me") == {} and how("signed out")["linked"], "signed out: linked, and nobody by name")

    line = open_("slow", answer=False)
    for i, b in enumerate(json.dumps(welcome("Zoë"), ensure_ascii=False).encode() + b'\n{"t":"join","code":"home-r-ab'):
        line.raw(bytes([b]))
        if i % 12 == 0:
            time.sleep(0.004)
    got = game.wait("welcomed", 5, on="slow")
    time.sleep(0.1)
    line.raw(b'c"}\n{"t":"invited","to"')
    check(bool(got) and got["me"]["name"] == "Zoë" and bool(game.wait("join", 3, on="slow")) and how("slow")["linked"], "half lines are put together")

    line = open_("two at once", answer=False)
    line.raw(json.dumps(welcome(join="home-r-abc")).encode() + b'\n{"t":"what is this","x":[1]}\n\n'.replace(b"\n\n", b"\n") + b'{"t":"friends","list":[]}\n')
    check(bool(game.wait("welcomed", 3, on="two at once")) and bool(game.wait("join", 3, on="two at once")) and bool(game.wait("friends", 3, on="two at once")), "several in one piece; what it does not know it skips")

    line = open_("long")
    line.raw(b'{"t":"join","code":"' + b"a" * 200000 + b'"}\n')
    got = game.wait("join", 5, on="long")
    check(bool(got) and got["long"] < 300, "a long code is cut")
    line.raw(b"x" * 300000)
    check(line.hear(5) == "" and bool(game.wait("closed", 5, on="long")), "a line without an end: it hangs up")

    line = open_("rubbish")
    bad = [b"not json", b'"text"', b'{"no":"kind"}', b"\xff\xfe\x00\x01", b'{"t":"join","code":' + b"[" * 9000 + b"}"]
    for one in bad[:4]:
        line.raw(one + b"\n")
    check(how("rubbish")["linked"], "four bad lines are borne")
    line.raw(bad[4] + b"\n")
    check(line.hear(3) == "" and not how("rubbish")["up"], "the fifth is one too many")

    line = open_("types")
    for one in [{"t": "join", "code": 5}, {"t": "friends", "list": {"a": 1}}, {"t": "invited", "to": [], "ok": "yes"}, {"t": "pass", "id": 1, "secret": None, "expires": "x"}]:
        line.say(**one)
    check(how("types")["linked"], "wrong types are dropped")
    line.say(t=["join"])
    check(line.hear(3) == "", "and not for ever")

    line = open_("closing")
    game.do(port, do="invite", on="closing", to="f-1", code=CODE)
    line.hear(3, "invite")
    line.raw(b'{"t":"invited","to":"f-')
    line.close()
    got = game.wait("invited", 5, on="closing")
    check(bool(got) and got["error"] == "No answer" and bool(game.wait("closed", 5, on="closing")), "it closes in the middle: who waits for an answer is told")

    line = open_("state")
    for i in range(40):
        game.do(port, do="tell", on="state", text=f"{i} " + "x" * 90)
        time.sleep(0.02)
    first, second, third = line.hear(2, "state"), line.hear(5, "state"), line.hear(0.5, "state")
    check(bool(first) and bool(second) and third is None and second["text"].startswith("39 ") and len(second["text"]) == 64, "forty changes in a second: two are told, the last one too")

    line = open_("flood")
    for i in range(3000):
        line.raw(b'{"t":"unknown"}\n')
    line.say(t="join", code="home-r-abc")
    check(bool(game.wait("join", 5, on="flood")), "three thousand messages at once")
    check(game.p.poll() is None and game.errors() == [], f"no errors {game.errors()[:3]}")


# ---- the real game, with nobody to talk to

def alone():
    dead = Line()
    dead.door.close()
    mute = Line()
    traps = {n: Line() for n in ("server", "scripted")}
    games = {
        "no variables": Game("none", "--", "--scripted", "--link"),
        "a dead port": Game("dead", "--", "--scripted", "--link", where=dead.where, key=dead.key),
        "nobody answers": Game("mute", "--", "--scripted", "--link", where=mute.where, key=mute.key),
        "a dedicated server": Game("served", "--", "--server", f"--port={ORDERS + 2}", where=traps["server"].where, key=traps["server"].key),
        "a scripted run": Game("quiet", "--", "--scripted", where=traps["scripted"].where, key=traps["scripted"].key),
    }
    check(mute.accept(), "the real start of the game comes too")
    time.sleep(9)
    for name, game in games.items():
        lines = [l for l in game.text().splitlines() if "Multimesh" not in l] # that one is desiri_look/clapper.gd's, without a graphics card
        check(game.p.poll() is None and game.errors() == [] and not any("ERROR" in l for l in lines), f"{name}: it runs, and says nothing about it {[l for l in lines if 'ERROR' in l][:2]}")
    for name, trap in traps.items():
        check(not trap.accept(0.05), f"no line from a {name} run")


if __name__ == "__main__":
    began = time.time()
    which = sys.argv[1] if len(sys.argv) > 1 else "all"
    parts = {"walk": walk, "social": social, "hostile": hostile, "alone": alone}
    for part in (parts.values() if which == "all" else [parts[which]]):
        print(part.__name__)
        try:
            part()
        except Exception as e:
            check(False, f"{part.__name__}: {e!r}")
        for p in procs: # the next one has the computer to itself
            if p.poll() is None:
                os.killpg(p.pid, signal.SIGKILL)
                p.wait()
    print("grapple: %s, %d s" % ("all good" if not failures else "%d failed" % len(failures), time.time() - began))
    if failures and "--keep" in sys.argv:
        shutil.copytree(HOME, os.path.join(GAME, ".godot", "grapple-test-logs"), dirs_exist_ok=True)
    sys.exit(1 if failures else 0)
