#!/usr/bin/env python3
"""Network tests. Starts a headless server and scripted clients on this machine with a bad connection between
them, compares what each shooter saw with what the server decided, and checks the results against the targets.

  python3 tests/net/run.py            everything, about 5 minutes; each part below on its own takes a minute or less
  python3 tests/net/run.py lag 100    one connection: 0, 50, 100, 150 or bad (100 ms, 3% loss, jitter)
  python3 tests/net/run.py ten        10 players
  python3 tests/net/run.py cheat | rules | host | rejoin
  python3 tests/net/run.py norewind   proves the checks can fail
"""
import json, os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from netrig import Guard, Proxy

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.dirname(os.path.dirname(HERE))
LOGS = os.path.join(GAME, ".godot", "net-test-logs")
SERVER = 8820 + int(os.environ.get("PORT_SHIFT", 0))  # so that two parts can run at the same time
PROXY = SERVER + 1
SCENE = "res://tests/net/net_test.tscn"
FOUR = ["shooter", "target", "mover", "hider"]
failures = []


def check(ok, text):
    print(("  ok    " if ok else "  FAIL  ") + text)
    if not ok:
        failures.append(text)


def result(log):
    text = open(log, errors="replace").read()
    errors = [l for l in text.splitlines() if "SCRIPT ERROR" in l or l.startswith("ERROR")]
    for line in text.splitlines():
        if line.startswith("RESULT "):
            return json.loads(line[7:]), errors
    raise SystemExit(f"no result in {log}:\n" + text[-1500:])


def cpu_seconds(pid):
    f = open(f"/proc/{pid}/stat").read().rsplit(")", 1)[1].split()
    return (int(f[11]) + int(f[12])) / os.sysconf("SC_CLK_TCK")


def joined(log, count, limit=5.0):
    """Waits for the server to have let `count` players in: roles go by join order, and on a lossy link a later client can get in first."""
    end = time.time() + limit
    while time.time() < end and open(log, errors="replace").read().count("JOINED ") < count:
        time.sleep(0.05)


def swapped(log, clients):
    """Clients the server gave another one's role, because a busy PC started them out of order: a digger in a
    walker's hero does nothing, and the test then blames the game."""
    given = dict((int(w[2]), w[1]) for w in (l.split() for l in open(log, errors="replace") if l.startswith("JOINED ")) if len(w) == 3)
    return [(c["role"], given[c["id"]]) for c in clients if c.get("id") in given and given[c["id"]] != c.get("role")]


def play(name, roles, rtt=0, loss=0, jitter=0, seconds=20, extra=(), server_role="server", SCENE=SCENE, again=True):
    os.makedirs(LOGS, exist_ok=True)
    gap, warm = 0.3, 5
    life = warm + seconds + len(roles) * gap
    logs = [f"{LOGS}/{name}-{i}.log" for i in range(len(roles) + 1)]
    with Guard() as guard:
        guard.room_for(len(roles) + 1)
        proxy = Proxy(PROXY, SERVER, rtt, loss, jitter)
        proxy.start()
        try:
            server = guard.godot(GAME, logs[0], SCENE, "--", "--role=" + server_role, f"--port={SERVER}", f"--order={','.join((['shooter'] if server_role == 'host' else []) + roles)}",
                                 f"--warm={warm + len(roles) * gap}", f"--life={life}", *extra)
            time.sleep(1.5)
            clients = []
            for i, role in enumerate(roles):
                left = (len(roles) - i) * gap
                clients.append(guard.godot(GAME, logs[i + 1], SCENE, "--", f"--role={role}", f"--port={PROXY}", f"--seed={i}",
                                           f"--warm={warm - 1.5 + left}", f"--life={life + 0.7 - i * gap}", *extra))
                if loss: # nothing is lost otherwise, and waiting would hold the last one back while the others fight
                    joined(logs[0], i + 1 + (server_role == "host"))
                time.sleep(gap)
            time.sleep(warm)
            for log in logs: # a script that does not even load: every minute after this is wasted
                broken = [l for l in open(log, errors="replace") if "Parse Error" in l or "Compile Error" in l]
                if broken:
                    sys.exit(f"  FAIL  {os.path.basename(log)}: {broken[0].strip()}")
            a, t, cpu = proxy.snapshot(), time.time(), cpu_seconds(server.pid)
            time.sleep(seconds * 0.7)
            b, dt, cpu = proxy.snapshot(), time.time() - t, cpu_seconds(server.pid) - cpu
            for p in [*clients, server]:
                p.wait(seconds + 20)
        finally:
            proxy.close()
    s, errors = result(logs[0])
    cs = []
    for log in logs[1:]:
        c, e = result(log)
        cs.append(c)
        errors += e
    wrong = swapped(logs[0], cs)
    if wrong and again:
        print(f"  (joined out of order {wrong}: once more)")
        return play(name, roles, rtt, loss, jitter, seconds, extra, server_role, SCENE, again=False)
    if wrong:
        check(False, f"everybody has the role they play {wrong}")
    rate = lambda k: round(sum(b[x][k] - a[x][k] for x in b if x in a) / max(1, len(b)) / dt * 8 / 1000, 1)
    s["kbit"] = {"up": rate("up_bytes"), "down": rate("down_bytes")}
    s["cpu_percent"] = round(100 * cpu / dt, 1)
    s["held_ms"], s["errors"] = proxy.mean_delay_ms(), errors
    if "--haste" in extra: # the case is only worth something if every machine really had the item
        had = [s.get("haste", 0), *(c.get("haste", 0) for c in cs)]
        check(min(had) > 0, f"everybody had attack speed bought, on their own machine too {had}")
    return s, cs


def shots(server, clients):
    """Joins each shot as seen on the shooter's screen with the server's verdict on the same command.
    A shot the server never heard of counts as lost, unless it is from before or after the measuring."""
    out = {}
    for c in clients:
        verdicts = {int(t): v for t, v in server["judged"].get(str(c["id"]), {}).items()}
        for tick, (kind, seen, meant) in c["shots"].items():
            if not verdicts or not min(verdicts) <= int(tick) <= max(verdicts):
                continue
            hit = verdicts.get(int(tick), 0)
            k = out.setdefault(kind, {"n": 0, "seen": 0, "kept": 0, "extra": 0, "counted": 0})
            k["n"] += 1
            k["seen"] += seen != 0
            k["kept"] += seen != 0 and hit == seen
            k["extra"] += hit != 0 and hit != seen
            k["counted"] += hit == meant  # on the one it was meant for: for shots that must miss
    return out


def share(k):
    return 100 * k["kept"] / k["seen"] if k and k["seen"] else 0.0


def moving(clients):
    """Corrections of the scripted mover by what it was doing: count, share of ticks, biggest in cm."""
    out = {}
    for c in clients:
        for phase, n in c["ticks"].items():
            e = c["corrections"].get(phase, [])
            o = out.setdefault(phase, [0, 0, 0.0])
            o[0] += n
            o[1] += len(e)
            o[2] = max([o[2], *e])
    return out


def report(name, s, cs):
    print(f"\n== {name}   delay really added: {s['held_ms']['up']} ms up, {s['held_ms']['down']} ms down, clients measured {cs[0]['rtt']:.0f} ms round trip")
    m = moving(cs)
    print("  corrections " + ", ".join(f"{p} {e}/{n} max {x * 100:.1f} cm" for p, (n, e, x) in m.items()))
    k = shots(s, cs)
    print("  shots       " + ", ".join(f"{a}: {v['n']} fired, {v['seen']} hit on screen, {v['kept']} of those counted, {v['extra']} counted extra" for a, v in k.items()))
    h = next((c["hitches"] for c in cs if c["role"] == "shooter"), [0, 0])
    print(f"  others      drawn {cs[0]['view_age_ms']:.0f} ms behind the shooter's clock, {h[1]} hitches in {h[0]} ticks, server rewound {s['rewound_ms']:.0f} ms on average")
    t = s["tick_ms"]
    print(f"  server      {t['mean']:.2f} ms per tick, p99 {t['p99']:.2f}, max {t['max']:.2f}, cpu {s['cpu_percent']}%   {s['counts']}")
    print(f"  bandwidth   per client {s['kbit']['up']} kbit/s up, {s['kbit']['down']} down")
    check(not s["errors"], f"no script errors {s['errors'][:3]}")
    return m, k


LAG = [("0 ms", 0, 0, 0), ("50 ms", 50, 0, 0), ("100 ms", 100, 0, 0), ("150 ms", 150, 0, 0), ("100 ms, 3% loss, 15 ms jitter", 100, 3, 15)]
rows = []


def lag(cases=LAG):
    for name, rtt, loss, jitter in cases:
        s, cs = play(f"lag{rtt}-{loss}", FOUR, rtt, loss, jitter)
        m, k = report(name, s, cs)
        mover = moving([c for c in cs if c["role"] == "mover"])
        n, e, x = sum(v[0] for v in m.values()), sum(v[1] for v in m.values()), max(v[2] for v in m.values())
        check(set(mover) - {"strafe"} == {"run", "turn", "jump", "wall", "ramp", "door"}, "the mover did every kind of movement")
        m2 = next(c for c in cs if c["role"] == "mover")
        check(m2.get("through", 0) < -16.2 and -27.7 < m2.get("stopped", 0) < -27.3, f"the mover walked through its own door (z {m2.get('through', 0):.1f}) and not the other (z {m2.get('stopped', 0):.1f})")
        check(x < 0.02 if not loss else e < n * 0.01, f"no visible correction: {e} in {n} ticks, biggest {x * 100:.1f} cm")
        check(k.get("true", {}).get("seen", 0) > 40 and share(k["true"]) >= 95, f"true shots counted: {share(k.get('true')):.1f}%")
        check(share(k.get("edge")) >= 95, f"edge shots counted: {share(k.get('edge')):.1f}%")
        check(k.get("old", {}).get("n", 0) > 10 and k["old"]["counted"] == 0, "shots at where the target was 500 ms ago miss")
        check(k.get("wall", {}).get("n", 0) > 10 and k["wall"]["counted"] == 0, "shots through a wall miss")
        zero = {"counted": 0, "n": 0, "kept": 0, "seen": 0}
        k = {a: k.get(a, zero) for a in ("true", "edge", "old", "wall")}
        rows.append([name, f"{e} / {n}", f"{x * 100:.1f}", f"{share(k['true']):.1f}% ({k['true']['kept']}/{k['true']['seen']})", f"{share(k['edge']):.1f}%",
                     f"{k['old']['counted']}/{k['old']['n']}", f"{k['wall']['counted']}/{k['wall']['n']}", f"{s['kbit']['up']:.0f} / {s['kbit']['down']:.0f}"])


def norewind():
    """The checks must be able to fail."""
    for rtt in (50, 100, 150):
        s, cs = play(f"norewind{rtt}", FOUR[:2], rtt, seconds=8, extra=["--norewind"])
        m, k = report(f"{rtt} ms, rewind OFF", s, cs)
        # at 50 ms the others are drawn so little behind that it varies from run to run: enough that lag() would fail
        check(share(k.get("true")) < (95 if rtt == 50 else 70), f"with rewind off the hit rate drops: {share(k.get('true')):.1f}%")


def ten():
    s, cs = play("ten", ["brawler"] * 10, 100, 0, 0, seconds=25)
    m, k = report("10 players, 100 ms, all shooting", s, cs)
    check(s["players"] == 10, f"{s['players']} players")
    check(s["tick_ms"]["p99"] < 4, f"server tick under 4 ms: mean {s['tick_ms']['mean']:.2f}, p99 {s['tick_ms']['p99']:.2f}, worst {s['tick_ms']['max']:.2f}")
    check(share(k["true"]) >= 95, f"true shots counted: {share(k['true']):.1f}%")


def cheat():
    roles = ["speeder", "dodger", "rapid", "teleporter", "backtracker", "lagger", "garbler"]
    s, cs = play("cheat", roles, 100, seconds=25)
    print("\n== cheaters, 100 ms")
    by = {v["role"]: v for v in s["moved"].values()}
    for r, v in by.items():
        print(f"  {r:12} {v}")
    print(f"  server       {s['tick_ms']}  {s['counts']}")
    check(not s["errors"], f"no script errors {s['errors'][:3]}")
    check(s["players"] == len(roles) - 1 and cs[-1].get("left"), f"only the one who floods was thrown out ({cs[-1].get('left')}), and the server is still running")
    check(20 < by["speeder"]["in_3_s"] <= 7 * 3 + 0.5, f"eight times the commands: {by['speeder']['in_3_s']} m in 3 s, honest is 21")
    check(by["lagger"]["in_3_s"] <= 7 * (3 + 0.45), f"silence then a burst: {by['lagger']['in_3_s']} m in 3 s")
    check(0 < by["rapid"]["shots_in_1_s"] <= 7 and by["rapid"]["shots_in_10_s"] <= 53, f"endless gun: {by['rapid']['shots_in_1_s']} shots in 1 s, {by['rapid']['shots_in_10_s']} in 10 s")
    check(by["teleporter"]["in_1_tick"] < 0.25, f"moved own body 5 m: server saw at most {by['teleporter']['in_1_tick']} m in a tick")
    tele = cs[3]["corrections"]
    check(sum(map(len, tele.values())) > 5, f"and it was pulled back {sum(map(len, tele.values()))} times")
    f = shots(s, cs).get("forged", {"n": 0, "counted": 0})
    check(f["n"] > 15 and f["counted"] <= f["n"] * 0.05, f"claimed to see 500 ms ago: {f['counted']} of {f['n']} counted")


def host():
    """A player hosting: the host shoots from this machine, others over the bad connection. Everyone can die."""
    s, cs = play("host", ["target", "mover"], 100, seconds=20, extra=["--mortal"], server_role="host")
    s["shots"] = s.get("shots", {})
    m, k = report("hosting, 100 ms, deaths on", s, cs)
    k = shots(s, [s])
    check(k["true"]["seen"] > 20 and share(k["true"]) >= 95, f"the host's own true shots counted: {k['true']['kept']}/{k['true']['seen']}")
    check(len(s["deaths"]) > 0 and all(c["deaths"] in (s["deaths"], s["deaths"][:-1]) for c in cs), # the last one may come just as they leave
          f"everyone heard of the same deaths: {s['deaths']}, " + "; ".join(str(c["deaths"]) for c in cs if c["deaths"] != s["deaths"]))
    check(s["players"] == 3, f"{s['players']} players")
    check(sum(v[1] for v in m.values()) == 0, "dying is not a correction, and there is no other")
    slid = [c["slid"] for c in cs if "slid" in c]
    check(slid and max(slid) < 0.3, f"your view stays where you saw yourself die: moved {max(slid or [9]) * 100:.0f} cm at most")


def rejoin():
    s, cs = play("rejoin", ["target", "hider"], 50, seconds=8, extra=["--rejoin=5"])
    print("\n== both clients leave and join again")
    check(not s["errors"], f"no script errors {s['errors'][:3]}")
    check(s["players"] == 2 and all(c["players"] == 2 and c["gone"] == 0 for c in cs), f"players: server {s['players']}, clients {[c['players'] for c in cs]}")
    check(all(sum(c["ticks"].values()) > 200 for c in cs), "and they move again")
    check(sum(len(e) for c in cs for e in c["corrections"].values()) == 0, "without corrections")


def rules():
    log = f"{LOGS}/rules.log"
    os.makedirs(LOGS, exist_ok=True)
    with Guard() as guard:
        guard.room_for(1)
        guard.godot(GAME, log, "res://tests/net/rules_test.tscn").wait(70)
    r, errors = result(log)
    print("\n== rules, with bots on one server")
    for text, ok in r["checks"]:
        check(ok, text)
    check(not errors, f"no script errors {errors[:3]}")


def main():
    what = sys.argv[1] if len(sys.argv) > 1 else "all"
    if what in ("lag", "all"):
        which = sys.argv[2] if len(sys.argv) > 2 else ""
        lag([c for c in LAG if not which or which == ("bad" if c[2] else str(c[1]))])
    if what in ("rules", "all"):
        rules()
    if what in ("host", "all"):
        host()
    if what in ("rejoin", "all"):
        rejoin()
    if what in ("norewind", "all"):
        norewind()
    if what in ("ten", "all"):
        ten()
    if what in ("cheat", "all"):
        cheat()
    if rows:
        head = ["connection", "corrections / ticks", "biggest cm", "true shots counted", "edge shots", "old counted", "wall counted", "kbit/s up / down"]
        print("\n| " + " | ".join(head) + " |\n|" + "---|" * len(head))
        for r in rows:
            print("| " + " | ".join(r) + " |")
    print(f"\n{len(failures)} failed" if failures else "\nall passed")
    sys.exit(bool(failures))


if __name__ == "__main__":
    main()
