"""A small internet on this machine, for the tests of tests/net/meet.py: network namespaces without root, nothing in them
reaches the real net. The namespace this runs in is the net itself, with the meeting point and two STUN servers in it.
Around it stand houses, each a router with a line of its own and computers behind it, all with the same 192.168.1.x inside.

  home = net.house("friendly")        keeps the port, and lets in only who was spoken to: most routers
  net.house("moody")                  another port for everybody it talks to: symmetric
  net.house("deaf")                   no UDP at all, as in some offices
  net.house("open")                   lets everybody in, to the first computer
  net.house("friendly", rtt=60, loss=1, computers=2, v6=True)
  net.house(inside="100.64.0")        a carrier with people who have no address but one of its own
  net.house().next_to_server()        the house the meeting point stands in: it sees the addresses inside
"""
import ctypes, os, signal, socket, struct, subprocess, sys, threading

SERVER, STARS = "203.0.113.10", ["203.0.113.11", "203.0.113.12"]
STAR6 = "2001:db8:0:1:0:0:0:11" # as Godot writes it
TOOLS = "/run/current-system/sw/bin"


def inside():
    """Starts this script again in a net of its own, once."""
    if not os.environ.get("HOUSES_INSIDE"):
        os.execvpe("unshare", ["unshare", "-Urn", sys.executable, *sys.argv], {**os.environ, "HOUSES_INSIDE": "1", "PATH": TOOLS + ":" + os.environ["PATH"]})


def sh(*lines, at=None):
    for line in lines:
        got = subprocess.run((at or []) + ["sh", "-c", line], capture_output=True, text=True)
        if got.returncode:
            raise SystemExit(f"{line}: {got.stderr}")


def _die_with_parent():
    ctypes.CDLL(None).prctl(1, signal.SIGKILL)


def _space(guard):
    """A namespace, and what has to stand before a command that is to run in it."""
    p = subprocess.Popen(["unshare", "-n", "sleep", "3600"], start_new_session=True, preexec_fn=_die_with_parent)
    guard.procs.append(p)
    ours = os.readlink("/proc/self/ns/net")
    while os.readlink(f"/proc/{p.pid}/ns/net") == ours or open(f"/proc/{p.pid}/comm").read() != "sleep\n":
        pass
    at = ["nsenter", "-t", str(p.pid), "-n"]
    sh("ip link set lo up", at=at)
    return p.pid, at


class House:
    def __init__(self, net, number, kind, computers, rtt, loss, v6, inside="192.168.1"):
        self.inside, self.kind, self.address = inside, kind, f"203.0.113.{20 + number}"
        self.pid, self.router = _space(net.guard)
        line = self.line = f"h{number}"
        sh(f"ip link add {line} type veth peer name wan netns {self.pid}", f"ip link set {line} master br0 up")
        sh(f"ip addr add {self.address}/24 dev wan", "ip link set wan up", "ip link add lan type bridge", f"ip addr add {inside}.1/24 dev lan", "ip link set lan up",
           "echo 1 > /proc/sys/net/ipv4/ip_forward", at=self.router)
        if rtt or loss: # half of it each way, on this house's own line
            self.wire = f"netem delay {rtt / 2}ms {rtt * 0.02}ms loss {loss}% limit 100000"
            sh(f"tc qdisc add dev {line} root {self.wire}")
            sh(f"tc qdisc add dev wan root {self.wire}", at=self.router)
        rules = ["iptables -P INPUT DROP", "iptables -A INPUT -i lan -j ACCEPT", "iptables -P FORWARD DROP", "iptables -A FORWARD -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT",
                 "iptables -A FORWARD -i lan -o wan -j ACCEPT", "iptables -t nat -A POSTROUTING -o wan -j MASQUERADE" + (" --random-fully" if kind == "moody" else "")]
        if kind == "deaf":
            rules.insert(3, "iptables -A FORWARD -p udp -j DROP")
        if kind == "open":
            rules += [f"iptables -t nat -A PREROUTING -i wan -p udp --dport 1024:65535 -j DNAT --to-destination {inside}.10", "iptables -A FORWARD -i wan -p udp -j ACCEPT"]
        if v6:
            sh("echo 1 > /proc/sys/net/ipv6/conf/all/forwarding", f"ip -6 addr add 2001:db8:0:1::{20 + number:x}/64 dev wan nodad", f"ip -6 addr add 2001:db8:{number + 1:x}00::1/64 dev lan nodad",
               "ip6tables -P FORWARD DROP", "ip6tables -A FORWARD -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT", "ip6tables -A FORWARD -i lan -o wan -j ACCEPT",
               "ip6tables -A FORWARD -p icmpv6 -j ACCEPT", "ip -6 route add default via 2001:db8:0:1::1", at=self.router)
            sh(f"ip -6 route add 2001:db8:{number + 1:x}00::/64 via 2001:db8:0:1::{20 + number:x}")
        sh(*rules, f"ip route add default via 203.0.113.1", at=self.router)
        self.computers = []
        for i in range(computers):
            pid, at = _space(net.guard)
            sh(f"ip link add pc{i} type veth peer name eth0 netns {pid}", f"ip link set pc{i} master lan up", at=self.router)
            sh(f"ip addr add {inside}.{10 + i}/24 dev eth0", "ip link set eth0 up", f"ip route add default via {inside}.1", at=at)
            if v6:
                sh(f"ip -6 addr add 2001:db8:{number + 1:x}00::{10 + i}/64 dev eth0 nodad", f"ip -6 route add default via 2001:db8:{number + 1:x}00::1", at=at)
            self.computers.append(at)

    def next_to_server(self):
        sh(f"iptables -t nat -I POSTROUTING -d {SERVER} -j ACCEPT", at=self.router)
        sh(f"ip route add {self.inside}.0/24 via {self.address}")
        return self

    def carried(self):
        """Bytes in and out over its line until now."""
        line = next(l for l in open("/proc/self/net/dev") if l.strip().startswith(self.line + ":")).split(":")[1].split()
        return [int(line[8]), int(line[0])]

    def cable(self, there):
        sh(f"ip link set wan {'up' if there else 'down'}" + (" && ip route replace default via 203.0.113.1" if there else ""), at=self.router)


class Net:
    def __init__(self, guard):
        self.guard, self.houses = guard, []
        sh("ip link set lo up", "ip link add br0 type bridge", "ip link set br0 up", "ip -6 addr add 2001:db8:0:1::1/64 dev br0 nodad", f"ip -6 addr add {STAR6}/64 dev br0 nodad",
           *[f"ip addr add {a}/24 dev br0" for a in ("203.0.113.1", SERVER, *STARS)], "echo 1 > /proc/sys/net/ipv6/conf/all/forwarding")
        for a in STARS + [STAR6]:
            threading.Thread(target=star, args=(a,), daemon=True).start()

    def house(self, kind="friendly", computers=1, rtt=0.0, loss=0.0, v6=False, inside="192.168.1"):
        self.houses.append(House(self, len(self.houses), kind, computers, rtt, loss, v6, inside))
        return self.houses[-1]


def star(address, port=3478):
    """A STUN server: says from where it was asked."""
    six = ":" in address
    s = socket.socket(socket.AF_INET6 if six else socket.AF_INET, socket.SOCK_DGRAM)
    s.bind((address, port))
    while True:
        b, a = s.recvfrom(2048)
        if len(b) < 20 or b[:2] != b"\0\1" or b[4:8] != b"\x21\x12\xa4\x42":
            continue
        ip = socket.inet_pton(socket.AF_INET6 if six else socket.AF_INET, a[0])
        body = b"\0" + (b"\2" if six else b"\1") + bytes(x ^ y for x, y in zip(struct.pack(">H", a[1]), b[4:6])) + bytes(x ^ y for x, y in zip(ip, b[4:20]))
        s.sendto(b"\1\1" + struct.pack(">H", len(body) + 4) + b[4:20] + b"\0\x20" + struct.pack(">H", len(body)) + body, a)
