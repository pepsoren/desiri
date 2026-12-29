"""Shared pieces for the tests of private rooms: the door with real Godots behind it, and what is said to it in bytes."""
import hashlib, hmac, json, os, random, re, signal, socket, subprocess, time

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.dirname(os.path.dirname(HERE))
YES, NO, WAIT, FULL, LATER = range(5)


class Door:
    """deploy/front on ports base (UDP), base+1 (web), base+2 and base+3 (the shared match), and rooms from base+4."""

    def __init__(self, guard, base, log, *game, **env):
        self.base, self.log, self.env = base, log, {**os.environ, "DESIRI_BLOCK_SECONDS": "1", "DESIRI_NEW_PER_MINUTE": "600", **env}
        self.p = subprocess.Popen(["nice", "-n", "19", f"{GAME}/build/front", "-listen", f":{base}", "-ws", f"127.0.0.1:{base + 1}", "-game", f"127.0.0.1:{base + 2}",
                                   "-tell", f"127.0.0.1:{base + 3}", "-rooms", str(base + 4), "--", "godot", "--headless", "--path", GAME, "--", "--server",
                                   f"--port={base + 2}", f"--front={base + 3}", "--map=city", *game],
                                  stdout=open(log, "w"), stderr=subprocess.STDOUT, start_new_session=True, env=self.env)
        guard.procs.append(self.p)
        for _ in range(80):
            if self.ask()["up"]:
                return
            time.sleep(0.25)
        raise SystemExit("the door did not open:\n" + self.text()[-2000:])

    def ask(self):
        return json.loads(subprocess.run([f"{GAME}/build/front", "-ask", f"127.0.0.1:{self.base}"], capture_output=True, text=True).stdout)

    def text(self):
        return open(self.log, errors="replace").read()

    def games(self):
        """The Godots behind it: port -> pid."""
        out = {}
        for pid in filter(str.isdigit, os.listdir("/proc")):
            try:
                said = open(f"/proc/{pid}/cmdline").read().split("\0")
            except OSError:
                continue
            if f"--front={self.base + 3}" in said:
                out[int([a for a in said if a.startswith("--port=")][-1][7:])] = int(pid)
        return out

    def rooms(self):
        return {port: pid for port, pid in self.games().items() if port >= self.base + 4}

    def until(self, done, patience):
        end = time.time() + patience
        while time.time() < end:
            if done():
                return True
            time.sleep(0.1)
        return bool(done())


def _prime(bits):
    while True:
        n = random.getrandbits(bits) | 3 << (bits - 2) | 1
        if any(n % p == 0 for p in (3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37, 41, 43, 47, 53, 59, 61)):
            continue
        d, s = n - 1, 0
        while d % 2 == 0:
            d, s = d // 2, s + 1
        for a in (2, 3, 5, 7, 11, 13, 17):
            x = pow(a, d, n)
            if x not in (1, n - 1) and not any((x := x * x % n) == n - 1 for _ in range(s - 1)):
                break
        else:
            if n % 65537 != 1:
                return n


class Key:
    """An RSA key for the secret to come back under."""

    def __init__(self, bits=2048):
        import base64
        p, q = _prime(bits // 2), _prime(bits // 2)
        self.n, self.d = p * q, pow(65537, -1, (p - 1) * (q - 1))

        def part(kind, body):
            size = bytes([len(body)]) if len(body) < 128 else bytes([0x82]) + len(body).to_bytes(2, "big")
            return bytes([kind]) + size + body
        whole = lambda i: part(2, i.to_bytes(i.bit_length() // 8 + 1, "big"))
        body = part(0x30, part(0x30, bytes.fromhex("06092a864886f70d0101010500")) + part(3, b"\0" + part(0x30, whole(self.n) + whole(65537))))
        text = base64.b64encode(body).decode()
        self.pem = ("-----BEGIN PUBLIC KEY-----\n" + "\n".join(text[i:i + 64] for i in range(0, len(text), 64)) + "\n-----END PUBLIC KEY-----\n").encode()

    def open(self, sealed):
        clear = pow(int.from_bytes(sealed, "big"), self.d, self.n).to_bytes(256, "big")
        return clear[clear.index(b"\0", 2) + 1:].decode()


class Stranger:
    """Somebody at an address of their own (127.0.0.x), who speaks to the door in bytes."""

    def __init__(self, base, last=1):
        self.to = ("127.0.0.1", base)
        self.s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self.s.bind((f"127.0.0.{last}", 0))

    def say(self, data, patience=0.4):
        self.s.setblocking(False)
        try:
            while self.s.recv(4096):
                pass
        except OSError:
            pass
        self.s.settimeout(patience)
        self.s.sendto(data, self.to)
        try:
            return self.s.recv(4096)
        except socket.timeout:
            return b""

    def ticket(self):
        return self.say((b"DESIRI?\x01" + os.urandom(8)).ljust(256, b"\0"), 1)[16:32]

    def opening(self, key, ticket=None, nonce=None):
        return (b"DESIRI*\x01" + (self.ticket() if ticket is None else ticket) + (nonce or os.urandom(8)) + key.pem).ljust(512, b"\0")

    def open(self, key, patience=20.0):
        """(how it went, "room-secret")"""
        words, end = self.opening(key), time.time() + patience
        while time.time() < end:
            a = self.say(words)
            if a and a[16] != WAIT:
                return a[16], key.open(a[17:]) if a[16] == YES else ""
            time.sleep(0.2)
        return -1, ""

    def key(self, code, ticket=None, proof=None):
        """The words that lead into a room."""
        room, secret = code.split("-", 1)
        ticket = self.ticket() if ticket is None else ticket
        return b"DESIRI=\x01" + ticket + (proof or hmac.new(secret.encode(), ticket, hashlib.sha256).digest()) + bytes([len(room)]) + room.encode()

    def about(self, code, ticket=None, proof=None):
        """How the door says it stands with that code, -1 for silence."""
        a = self.say((self.key(code, ticket, proof) + b"noncenon").ljust(256, b"\0"))
        return a[16] if len(a) == 17 and a[8:16] == b"noncenon" else -1
