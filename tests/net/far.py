#!/usr/bin/env python3
"""Measures play from far away. It only measures and lists: nothing here passes or fails, except being thrown out.

  python3 tests/net/far.py judged 200 1 20            exact, on this machine: every shot on screen against the verdict
  python3 tests/net/far.py play home-server 200 1 20  a real match with bots on a real server (added delay ms, loss %, jitter ms)
  python3 tests/net/far.py play home-server 0 0 0 --whole     one click, and the match to its end
  python3 tests/net/far.py web 200 1                  the WebSocket way against UDP, both with real delay and loss (netem)
"""
import json, os, socket, subprocess, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import run
from netrig import Guard, Proxy

GAME, LOGS = run.GAME, run.LOGS
SCENE = "res://tests/net/far_test.tscn"
PORT = 8930 + int(os.environ.get("PORT_SHIFT", 0))


def numbers(log):
    text = open(log, errors="replace").read()
    line = next((l for l in text.splitlines() if l.startswith("RESULT ")), None)
    if not line:
        raise SystemExit(f"no result in {log}:\n{text[-2000:]}")
    r = json.loads(line[7:])
    r["errors"] = [l for l in text.splitlines() if "SCRIPT ERROR" in l]
    return r


def tell(name, r):
    play = max(1.0, r["age"] - r.get("inside", r["age"]))
    rtt, lead = sorted(r["rtt"]) or [0], sorted(r["lead"]) or [0]
    pulled = sorted(r["pulled"])
    print(f"\n== {name}")
    print(f"  menu          {r['menu']}")
    print(f"  in after      {r.get('inside', 0) - r.get('clicked', 0):.2f} s{'  (by WebSocket)' if r.get('by_web') else ''}, played {play:.0f} s, still in: {r['here']} {r['left']}")
    print(f"  round trip    middle {rtt[len(rtt) // 2]} ms, worst {rtt[-1]}; others drawn {lead[len(lead) // 2] / 60 * 1000:.0f} ms behind own commands (worst {lead[-1] / 60 * 1000:.0f})")
    print(f"  shots         {r['shots']} fired, {r['seen']} hit on screen, {r['kept']} of those confirmed ({100 * r['kept'] / max(1, r['seen']):.0f}%), {r['confirmed']} hits in all, {r['damage']} damage, died {r['deaths']} times")
    print(f"  pulled back   {len(pulled)} times in {r['ticks']} ticks, middle {pulled[len(pulled) // 2] * 100 if pulled else 0:.0f} cm, worst {pulled[-1] * 100 if pulled else 0:.0f} cm")
    print(f"  silences      {len(r['gaps'])} over 150 ms, longest {max(r['gaps'] or [0])} s, {r['snapshots'] / play:.0f} snapshots drawn a second")
    print(f"  events        {[e for e in r['events'] if e[1] in ('match_start', 'round_end', 'match_end')]}")
    if r["errors"]:
        print(f"  ERRORS        {r['errors'][:3]}")


def client(guard, name, at, web="", life=60, extra=()):
    log = f"{LOGS}/far-{name}.log"
    return log, guard.godot(GAME, log, SCENE, "--", f"--at={at}", f"--web={web}", f"--life={life}", *extra)


def judged(rtt, loss, jitter):
    name = f"{rtt:g} ms, {loss:g}% loss, {jitter:g} ms jitter"
    s, cs = run.play(f"judged{rtt:g}-{loss:g}", run.FOUR, rtt, loss, jitter)
    m, k = run.report(name, s, cs)
    for kind in ("true", "edge", "old", "wall"):
        v = k.get(kind, {"kept": 0, "seen": 0, "counted": 0, "n": 0})
        print(f"  {kind:6} {v['counted']} of {v['n']} counted" if kind in ("old", "wall") else f"  {kind:6} {run.share(v):.1f}% of {v['seen']} hits on screen counted")


def play(host, rtt, loss, jitter, whole):
    name = f"{host.split('.')[0]}-{rtt:g}-{loss:g}"
    with Guard() as g:
        g.room_for(1)
        at, proxy = host if ":" in host else f"{host}:8810", None
        if rtt or loss:
            proxy = Proxy(PORT, int(at.split(":")[1]), rtt, loss, jitter, host=socket.gethostbyname(at.split(":")[0]))
            proxy.start()
            at = f"127.0.0.1:{PORT}"
        log, p = client(g, name, "game" if whole and not proxy else at, life=1500 if whole else 75, extra=["--whole"] if whole else [])
        p.wait(1600)
        if proxy:
            proxy.close()
    tell(f"{host}, {rtt:g} ms added, {loss:g}% loss each way, {jitter:g} ms jitter", numbers(log))


def web(rtt, loss):
    if os.getuid() != 0 or not os.environ.get("FAR_INSIDE"): # a network of our own, where we may spoil the wire
        os.execvpe("unshare", ["unshare", "-rn", sys.executable, *sys.argv], {**os.environ, "FAR_INSIDE": "1"})
    from hostile import shared_server
    b = PORT + 1
    sh = lambda c: subprocess.run(c, shell=True, check=True)
    sh("ip link set lo mtu 1500 up")
    sh("tc qdisc add dev lo root handle 1: prio bands 3 priomap 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0")
    sh(f"tc qdisc add dev lo parent 1:3 handle 30: netem delay {rtt / 2}ms {rtt * 0.05}ms loss {loss}% limit 100000")
    for port in (b, b + 1):
        for side in ("sport", "dport"):
            sh(f"tc filter add dev lo protocol ip parent 1: prio 1 u32 match ip {side} {port} 0xffff flowid 1:3")
    with Guard() as g:
        g.room_for(4)
        shared_server(g, b, f"far-web-{rtt:g}")
        logs = [client(g, f"udp-{rtt:g}", f"127.0.0.1:{b}"), client(g, f"web-{rtt:g}", "127.0.0.1:9", f"ws://127.0.0.1:{b + 1}/desiri")]
        for _, p in logs:
            p.wait(100)
    print(subprocess.run("tc -s qdisc show dev lo | grep -A2 netem", shell=True, capture_output=True, text=True).stdout)
    for what, (log, _) in zip(("UDP", "WebSocket"), logs):
        tell(f"{what}, {rtt:g} ms, {loss:g}% loss each way", numbers(log))


if __name__ == "__main__":
    os.makedirs(LOGS, exist_ok=True)
    a = [x for x in sys.argv[1:] if not x.startswith("--")]
    if a[0] == "judged":
        judged(*map(float, a[1:4]))
    elif a[0] == "play":
        play(a[1], *map(float, a[2:5]), "--whole" in sys.argv)
    else:
        web(*map(float, a[1:3]))
