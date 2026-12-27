#!/usr/bin/env python3
"""Merjensy over the network: a server and scripted clients with a bad connection between them.

  python3 tests/net/merjensy.py lag 100    one connection: 0, 100 or bad (100 ms, 3% loss, jitter)
  python3 tests/net/merjensy.py ten        ten Merjensys and their thirty lamps: packet sizes, time per tick
  python3 tests/net/merjensy.py cheat      a client that says nothing has to wait
Without arguments: all of it, about 3 minutes. Each part takes under a minute.
"""
import os, socket, sys


def free_ports():
    """Ports nobody else has, so that copies of this can run side by side."""
    for shift in range(5400 + os.getpid() % 40 * 20, 9000, 20):
        try:
            held = []
            for port in (8820 + shift, 8821 + shift):
                s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
                held.append(s)
                s.bind(("0.0.0.0", port))
            return shift
        except OSError:
            pass
        finally:
            for s in held:
                s.close()
    raise SystemExit("no free ports")


os.environ.setdefault("PORT_SHIFT", str(free_ports()))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import run
from run import check

SCENE = "res://tests/net/merjensy_test.tscn"
FOUR = ["lamper", "rival", "friend", "breaker"]  # crews 0 1 0 1
LAG = {"0": (0, 0, 0), "100": (100, 0, 0), "bad": (100, 3, 15)}


def play(*a, **k):
    return run.play(*a, SCENE=SCENE, **k)


def ids(s, c):
    return str(c["id"])


def throws(s, cs):
    """Each throw as its owner saw it against the server's: [n, the same spot, odd ones]"""
    n, same, odd = 0, 0, []
    for c in cs:
        if not c["throws"]:
            continue
        there = {int(k.split(":")[1]): v for k, v in s["throws"].items() if int(k.split(":")[0]) == c["id"]}
        if not there:
            continue
        for tick, at in c["throws"].items():
            if not min(there) <= int(tick) <= max(there):
                continue
            n += 1
            got = there.get(int(tick))
            ok = got is not None and sum((a - b) ** 2 for a, b in zip(at, got)) < 0.05 ** 2
            same += ok
            if not ok:
                odd.append((c["role"], tick, at, got))
    return n, same, odd


def beams(s, cs):
    n, same, hits, odd = 0, 0, 0, []
    for c in cs:
        there = {int(k.split(":")[1]): v for k, v in s["beams"].items() if int(k.split(":")[0]) == c["id"]}
        if not there or not c["beams"]:
            continue
        for tick, met in c["beams"].items():
            if min(there) <= int(tick) <= max(there):
                n += 1
                hits += met
                same += there.get(int(tick)) == met
                if there.get(int(tick)) != met:
                    odd.append((c["role"], int(tick), met, there.get(int(tick))))
    return n, same, hits, odd


def racks(s, cs):
    """The owner's own rack, command by command."""
    """[commands compared, the same, the longest run of different ones]"""
    n, same, longest = 0, 0, 0
    for c in cs:
        there = s["racks"].get(ids(s, c))
        if not there or not c["racks"]:
            continue
        run_of = 0
        for tick in sorted(c["racks"], key=int):
            if tick in there:
                n += 1
                ok = there[tick] == c["racks"][tick]
                same += ok
                run_of = 0 if ok else run_of + 1
                longest = max(longest, run_of)
    return n, same, longest


def at_tick(changes, tick, none=None):
    value = none
    for t, v in changes:
        if t > tick:
            break
        value = v
    return value


def backs(s, cs):
    """What others see on her back."""
    looks, off = 0, []
    for c in cs:
        for slot, changes in c["drawn"].items():
            truth = s["drawn"].get(slot, [])
            for tick, count in changes:
                if not truth or tick > truth[-1][0] + 600:
                    continue
                looks += 1
                if count not in [at_tick(truth, tick + d) for d in range(-3, 4)]:
                    off.append((c["role"], slot, tick, count))
    return looks, off


def lamps(s, cs):
    """What each client knew about every lamp against the server."""
    seen, wrong = 0, []
    last = max((v["gone"] for v in s["lamps"].values() if v["gone"] < 1 << 27), default=0)
    for c in cs:
        for key, b in c["lamps"].items():
            truth = s["lamps"].get(key)
            if not truth:
                # one that had gone before the server began to keep count
                continue
            seen += 1
            moved = sum((a - x) ** 2 for a, x in zip(b["at"], truth["at"])) > 0.05 ** 2
            # health only ever falls here: everything the client saw, the server had
            made_up = [h for h in b["hp"] if h not in truth["hp"]]
            still = truth["gone"] > 1 << 27 and b["gone"] > 1 << 27
            gone = not still and abs(b["gone"] - truth["gone"]) > 2 and truth["gone"] < last - 60
            if moved or made_up or gone:
                wrong.append((c["role"], key, b["at"], truth["at"], b["hp"], truth["hp"], b["gone"], truth["gone"]))
    return seen, wrong


def reveals(s, cs):
    """Who was told what. Returns (leaks, told, late or unfounded, missed, seen looks, seen wrong)."""
    leaks, told, unfounded, missed, warned, wrong_warned = [], 0, [], [], 0, []
    crews = {c["slot"]: c["crew"] for c in cs}
    for c in cs:
        mine, other = c["crew"], 1 - c["crew"]  # shows is kept by "the crew that sees:the slot seen"
        for slot in c["outlined_ever"]:
            key = f"{mine}:{slot}"
            if int(slot) == c["slot"] or crews.get(int(slot)) == c["crew"] or not any(v for _, v in s["shows"].get(key, [])):
                leaks.append((c["role"], c["crew"], slot))
        for tick, slot, on in c["outlines"]:
            if not on:
                continue
            told += 1
            truth = s["shows"].get(f"{mine}:{slot}", [])
            if not truth or tick >= truth[0][0] + 45 and not any(at_tick(truth, tick - d, False) for d in range(-6, 45)):
                unfounded.append((c["role"], slot, tick))
        # everything the server showed for long enough reached the crew
        for key, changes in s["shows"].items():
            crew, slot = key.split(":")
            if int(crew) != c["crew"] or not c["outlines"]:
                continue
            first, last = c["outlines"][0][0], c["outlines"][-1][0]
            for (t0, on), (t1, _) in zip(changes, changes[1:]):
                if on and t1 - t0 >= 30 and first <= t0 and t1 + 30 <= last:
                    got = [e for e in c["outlines"] if e[1] == int(slot)]
                    was = lambda t: at_tick([(e[0], e[2]) for e in got], t, False)
                    if not any(was(t) for t in range(t0, t1 + 45, 3)):
                        missed.append((c["role"], slot, t0, t1))
        for tick, on in c["seen"]:
            if on:
                warned += 1
                truth = s["shows"].get(f"{other}:{c['slot']}", [])
                if truth and tick >= truth[0][0] + 45 and not any(at_tick(truth, tick - d, False) for d in range(-6, 45)):
                    wrong_warned.append((c["role"], tick))
    return leaks, told, unfounded, missed, warned, wrong_warned


def subsequence(small, big):
    at = iter(big)
    return all(any(x == y for y in at) for x in small)


def health(s, cs):
    bad, ups = [], 0
    for c in cs:
        mine = [c["hp"][k] for k in sorted(c["hp"], key=int)]
        truth = s["hp"].get(ids(s, c), [])
        ups += sum(b > a for a, b in zip(mine, mine[1:]))
        if not subsequence(mine, truth):
            bad.append((c["role"], mine[:20], truth[:30]))
    return bad, ups


def lag(which):
    rtt, loss, jitter = LAG[which]
    s, cs = play(f"merj{which}", FOUR, rtt, loss, jitter, seconds=26, extra=["--fast"])
    t = s["tick_ms"]
    used = {}
    for a in s["acts"]:
        used[a["ability"]] = used.get(a["ability"], 0) + 1
    print(f"\n== two Merjensys, {which}   clients measured {cs[0]['rtt']:.0f} ms, drawn {cs[0]['view_age_ms']:.0f} ms behind")
    print(f"  server {t['mean']:.2f} ms per tick, p99 {t['p99']:.2f}   per client {s['kbit']['up']} kbit/s up, {s['kbit']['down']} down")
    print(f"  used {used}")
    check(not s["errors"], f"no script errors {s['errors'][:3]}")
    fixes = [c.get("fixes", 0) for c in cs]
    ran = run.moving(cs)
    n, e, x = sum(v[0] for v in ran.values()), sum(v[1] for v in ran.values()), max(v[2] for v in ran.values())
    check((x < 0.02 and e == 0) if not loss else e < n * 0.01 and x < 0.5, f"no visible correction of movement: {e} in {n} ticks, biggest {x * 100:.1f} cm")
    th = throws(s, cs)
    check(th[0] >= 16 and (th[1] == th[0] if not loss else th[1] >= th[0] * 0.9), f"a throw goes where the thrower's screen said: {th[1]} of {th[0]} {th[2][:3]}")
    rk = racks(s, cs)
    # a lamp broken by the other crew is the server's news: the owner's count follows one trip later
    check(rk[0] > 2000 and rk[1] >= rk[0] * 0.95 and rk[2] <= (30 if not loss else 45), f"own rack count is the server's: {rk[1]} of {rk[0]} commands, never wrong for more than {rk[2] / 60:.2f} s")
    bk = backs(s, cs)
    check(bk[0] >= 30 and len(bk[1]) <= bk[0] * (0.02 if not loss else 0.05), f"others see the right number on her back ({bk[0]} changes) {bk[1][:3]}")
    lp = lamps(s, cs)
    check(lp[0] >= 80 and len(lp[1]) <= (0 if not loss else lp[0] * 0.02), f"all agree where every lamp is, how whole and until when ({lp[0]} looks) {lp[1][:2]}")
    bm = beams(s, cs)
    check(bm[0] > 150 and bm[2] > 20 and bm[1] >= bm[0] * (0.95 if not loss else 0.92), f"a beam that looked like it hit did: {100 * bm[1] / max(1, bm[0]):.1f}% of {bm[0]} ({bm[2]} hits)")
    hb, ups = health(s, cs)
    check(not hb and ups > 50 and s["healed"] > 100, f"health on every screen is only what the server said; {s['healed']:.0f} healed, {ups} rises seen {hb[:1]}")
    leaks, told, unfounded, missed, warned, wrong_warned = reveals(s, cs)
    check(not leaks and s["leaks"] == 0, f"nobody was ever sent an outline they may not know {leaks[:3]}")
    check(told >= 5 and not unfounded, f"every outline on a screen was the server's ({told}) {unfounded[:3]}")
    check(len(missed) <= (0 if not loss else 1), f"and every one that lasted arrived {missed[:3]}")
    check(warned >= 3 and not wrong_warned, f"those seen were told, only when they were ({warned}) {wrong_warned[:3]}")
    check(used.get("lamp", 0) >= 16 and used.get("overload", 0) >= 2 and used.get("light", 0) >= 2 and used.get("broken", 0) >= 1, "everything was used, and lamps were broken")


def ten():
    s, cs = play("merjten", ["lamper", "rival", "lamper", "rival"], 100, seconds=25, extra=["--fast", "--bots=6", "--sturdy"])
    t, z = s["tick_ms"], s["sizes"]
    used = {}
    for a in s["acts"]:
        used[a["ability"]] = used.get(a["ability"], 0) + 1
    print(f"\n== ten Merjensys (4 clients, 6 on the server), 100 ms: {used}")
    print(f"  server {t['mean']:.2f} ms per tick, median {t['p50']:.2f}, p99 {t['p99']:.2f}, worst {t['max']:.2f}, cpu {s['cpu_percent']}%")
    print(f"  snapshot mean {z['sum'] / max(1, z['n']):.0f} bytes, biggest {z['snapshot']} (up to {z['things']} things in one), reveals biggest {z['reveals']}")
    print(f"  bandwidth per client {s['kbit']['up']} kbit/s up, {s['kbit']['down']} down   most lamps standing per owner {sorted(s['most_out'].values())}")
    check(not s["errors"], f"no script errors {s['errors'][:3]}")
    check(s["players"] == 10 and len(s["most_out"]) == 10 and sum(s["most_out"].values()) >= 27, f"ten of them, {sum(s['most_out'].values())} lamps at most")
    check(z["snapshot"] < 1350 and z["reveals"] < 1350, f"every packet fits in one datagram: {z['snapshot']} and {z['reveals']} bytes")
    check(t["mean"] < 4.0, f"server time per tick: {t['mean']:.2f} ms")
    leaks = reveals(s, cs)[0]
    check(not leaks and s["leaks"] == 0, f"nobody sent what they may not know {leaks[:3]}")


def cheat():
    s, cs = play("merjcheat", ["faker", "rival"], 100, seconds=26, extra=["--sturdy"])
    by = [a for a in s["acts"] if a["role"] == "faker"]
    got = {}
    for a in by:
        got.setdefault(a["ability"], []).append(a["tick"])
    print("\n== a cheating Merjensy, 100 ms:", {k: len(v) for k, v in got.items()})
    check(not s["errors"], f"no script errors {s['errors'][:3]}")
    lamp = got.get("lamp", [])
    gaps = [b - a for a, b in zip(lamp, lamp[1:])]
    check(len(lamp) >= 5 and min(gaps) >= 238, f"never two throws within the 4 s they take: {len(lamp)} throws, closest {min(gaps or [0]) / 60:.2f} s")
    me = next(c for c in cs if c["role"] == "faker")
    check(s["most_out"].get(str(me["slot"]), 0) <= 3, f"never more than three standing: {s['most_out']}")
    over = got.get("overload", [])
    check(1 <= len(over) <= 3 and all(b - a >= 600 for a, b in zip(over, over[1:])), f"Overload only every 10 s: {len(over)}, {[round((b - a) / 60, 1) for a, b in zip(over, over[1:])]} s apart")
    check("light_windup" not in got, "and no ultimate without the charge")


def main():
    what = sys.argv[1] if len(sys.argv) > 1 else "all"
    if what not in ("lag", "ten", "cheat", "all"):
        sys.exit(__doc__)
    if what in ("lag", "all"):
        for w in LAG if len(sys.argv) < 3 else [sys.argv[2]]:
            lag(w)
    for name, part in {"ten": ten, "cheat": cheat}.items():
        if what in (name, "all"):
            part()
    print(f"\n{len(run.failures)} failed" if run.failures else "\nall passed")
    sys.exit(bool(run.failures))


main()
