"""Shared pieces for the network tests: a UDP proxy that makes a bad connection, and a process guard.

The proxy delays, jitters and drops packets in BOTH directions, and counts what really crossed the wire.
The guard starts every godot process at nice 19 in its own group and kills all of them on any exit path.
"""
import atexit, ctypes, heapq, os, random, select, signal, socket, subprocess, threading, time

MAX_GODOT = 11
UDP_IP_HEADER = 28


class Proxy(threading.Thread):
    """Clients talk to `listen`; everything is passed on to `server` and back, half the round trip each way."""

    def __init__(self, listen: int, server: int, rtt_ms=0.0, loss_pct=0.0, jitter_ms=0.0, seed=1, host="127.0.0.1", biggest=65536):
        super().__init__(daemon=True)
        self.one_way, self.loss, self.jitter = rtt_ms / 2000.0, loss_pct / 100.0, jitter_ms / 1000.0
        self.server = (host, server)
        self.rng = random.Random(seed)
        self.biggest = biggest               # bytes of ours in one packet; longer ones never arrive, as over some VPNs
        self.sizes = {"up": [], "down": []}
        self.too_big = {"up": 0, "down": 0}
        self.sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self.sock.bind(("127.0.0.1", listen))
        self.sock.setblocking(False)
        self.up, self.back = {}, {}          # client address -> socket to the server, and the reverse
        self.stats = {}                      # client address -> counters
        self.held = {"up": [0.0, 0], "down": [0.0, 0]}  # total real delay, packets: proves both ways are delayed
        self.lost = {"up": 0, "down": 0}
        self.running = True

    def run(self):
        queue, n = [], 0
        while self.running:
            now = time.perf_counter()
            while queue and queue[0][0] <= now:
                _, _, way, born, sock, data, dest = heapq.heappop(queue)
                self.held[way][0] += now - born
                self.held[way][1] += 1
                try:
                    sock.sendto(data, dest)
                except OSError:
                    pass
            wait = min(0.02, max(0.0, queue[0][0] - time.perf_counter())) if queue else 0.02
            ready, _, _ = select.select([self.sock, *self.back], [], [], wait)
            for s in ready:
                for _ in range(64):
                    try:
                        data, addr = s.recvfrom(4096)
                    except (BlockingIOError, ConnectionError):
                        break
                    if s is self.sock:
                        if addr not in self.up:
                            u = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
                            u.setblocking(False)
                            self.up[addr], self.back[u] = u, addr
                            self.stats[addr] = {"up_bytes": 0, "up_packets": 0, "down_bytes": 0, "down_packets": 0}
                        way, out, dest, client = "up", self.up[addr], self.server, addr
                    else:
                        client = self.back[s]
                        way, out, dest = "down", self.sock, client
                    self.stats[client][way + "_bytes"] += len(data) + UDP_IP_HEADER
                    self.stats[client][way + "_packets"] += 1
                    self.sizes[way].append(len(data))
                    if len(data) > self.biggest:
                        self.too_big[way] += 1
                        continue
                    if self.rng.random() < self.loss:
                        self.lost[way] += 1
                        continue
                    born = time.perf_counter()
                    delay = max(0.0, self.one_way + self.rng.uniform(-self.jitter, self.jitter))
                    n += 1
                    heapq.heappush(queue, (born + delay, n, way, born, out, data, dest))

    def snapshot(self):
        return {a: dict(s) for a, s in self.stats.items()}

    def mean_delay_ms(self):
        return {w: round(1000 * t / c, 1) if c else 0.0 for w, (t, c) in self.held.items()}

    def close(self):
        self.running = False
        if self.is_alive():
            self.join(1)
        for s in [self.sock, *self.back]:
            s.close()


def godot_running() -> int:
    """How many godot processes exist on the whole machine, ours or not."""
    count = 0
    for pid in filter(str.isdigit, os.listdir("/proc")):
        try:
            with open(f"/proc/{pid}/comm") as f:
                count += "godot" in f.read()
        except OSError:
            pass
    return count


def _die_with_parent():
    ctypes.CDLL(None).prctl(1, signal.SIGKILL)  # PR_SET_PDEATHSIG: even kill -9 on the runner leaves nothing


class Guard:
    """Owns every child. `with Guard() as g: g.godot(...)`."""

    def __init__(self):
        self.procs = []
        atexit.register(self.stop)
        for s in (signal.SIGINT, signal.SIGTERM, signal.SIGHUP):
            signal.signal(s, lambda *_: (self.stop(), os._exit(130)))

    def __enter__(self):
        return self

    def __exit__(self, *_):
        self.stop()

    def room_for(self, n: int, patience=120):
        end = time.time() + patience
        while godot_running() + n > MAX_GODOT:
            if time.time() > end:
                raise SystemExit(f"{godot_running()} godot processes already running, no room for {n} more")
            time.sleep(1)

    def godot(self, project: str, log: str, *args: str) -> subprocess.Popen:
        with open(log, "w") as f:
            p = subprocess.Popen(["nice", "-n", "19", "godot", "--headless", "--path", project, *args],
                                 stdout=f, stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL,
                                 start_new_session=True, preexec_fn=_die_with_parent)
        self.procs.append(p)
        return p

    def stop(self):
        for sig in (signal.SIGTERM, signal.SIGKILL):
            alive = [p for p in self.procs if p.poll() is None]
            for p in alive:
                try:
                    os.killpg(p.pid, sig)
                except ProcessLookupError:
                    pass
            end = time.time() + 2
            for p in alive:
                try:
                    p.wait(max(0.01, end - time.time()))
                except subprocess.TimeoutExpired:
                    pass
        self.procs = [p for p in self.procs if p.poll() is None]
