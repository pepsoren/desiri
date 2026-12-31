#!/usr/bin/env python3
"""Writes tests/sound/music_flow.json: what the rules of the music make of made-up matches, worked out by the program they were written with
(class Flow in the first track's code/play.py). tests/sound/music_flow_test.gd plays the same matches through ui/music_order.gd.
  <python with numpy, scipy, soundfile> tools/music/reference.py <that code folder> [matches]
Flow has six faults the game does not have; they are mended here, so that everything else can be compared to the sample:
  1 a block of running that is taken back is no longer counted, so nobody walks after one block instead of two
  2 the drums that answer play on until the lift takes over, also if their file ends before that
  3 when the way up is called off they go back to what they were, instead of swelling to where the lift would have been
  4 from a quiet section to the menu there are no falling drums: it has nothing to fall from
  5 a menu asked for after the last note has died away begins now, not back then
  6 a way down that begins just after another way was called off lets the old block come back first, instead of swelling up all along the way"""
import inspect, json, os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); CODE = sys.argv[1]; MANY = int(sys.argv[2]) if len(sys.argv) > 2 else 16
sys.argv = ['x']; sys.path.insert(0, CODE)
import numpy as np, play, textwrap
from play import *


def mended(method, *changes):
    s = textwrap.dedent(inspect.getsource(getattr(Flow, method)))
    for a, b in changes: assert s.count(a) == 1, (method, a); s = s.replace(a, b)
    space = {}; exec(s, vars(play), space); return space[method]


class Mended(Flow):
    def __init__(s, seed): super().__init__(seed); s.chosen = []; s.back = 0
    def choose(s, state, now, opening=False): k = super().choose(state, now, opening); s.chosen.append([state, k]); return k
    def drop(s, g):
        if g['kind'] == 'block' and B[g['nm']]['state'] == 'run' and s.state == 'run': s.runs -= 1                                             # 1
        super().drop(g)
    up = mended('up', ("s.ramp(s.drive, 'tops', w, int(.05 * SR), 0); s.drive['out'] = w + BEAT; s.drive = None", "s.over_to(w, loud, made)"),       # 2
                ("s.leave(g, t, k, h); n = s.sections(", "s.leave(g, t, k, h); was = s.was_drive if had else None; n = s.sections("),
                ("w = t - L\n", "w = t - L; had = bool(s.drive)\n"),
                ("if not loud: s.ramp(n,", "s.br['drive'] = was\n    if not loud: s.ramp(n,"))
    def over_to(s, w, loud, made):
        d = s.was_drive = s.drive; s.drive = None
        if d['end'] < w:
            m = s.bridge(s.other('drive'), d['end'], d['end'], s.at(d['env']['tops'], d['end'])); s.ramp(m, 'tops', d['end'], w - d['end'], .62 if loud else 1.1); s.ramp(m, 'tops', w, int(.05 * SR), 0); m['out'] = w + BEAT; made.append(m)
        else: s.ramp(d, 'tops', w, int(.05 * SR), 0); d['out'] = w + BEAT
    def unplan(s, now):                                                                                                                             # 3
        d = s.br and s.br.get('drive')
        if d and d.get('out', 1 << 60) > now + s.MARGIN + BEAT and d['end'] > now + s.AHEAD: s.ramp(d, 'tops', s.beat(now), BEAT, .4 if s.state in LOUD else .62); d.pop('out', None); s.drive = d
        elif d: s.ramp(d, 'tops', s.beat(now), BEAT, 0)
        b = s.br and s.beat(now) + BEAT // 2; super().unplan(now); s.back = b or s.back                                                                     # 6
    down = mended('down', ("R = t - b; s.ramp(g, 'low', b, R // 2, .45); s.ramp(g, 'low', b + R // 2, R // 4, .2); s.ramp(g, 'low', b + R // 4 * 3, R // 4, 0)",
                           "e = max(b, s.back); R = t - e; s.ramp(g, 'low', e, R // 2, .45); s.ramp(g, 'low', e + R // 2, R // 4, .2); s.ramp(g, 'low', e + R // 4 * 3, R // 4, 0)"),
                  ("t < g['end'] and s.ramp(g, 'mids', w, t - w, .35)", "w = max(w, e); t < g['end'] and s.ramp(g, 'mids', w, t - w, .35)"),
                  ("f = s.bridge(s.other('fall'), t, b, 0.0); s.ramp(f, 'tops', b, BAR, 1.6); s.ramp(g, 'tops', b, BAR, 0); made.append(f); f['out'] = t + 4 * BAR",      # 4
                           "s.ramp(g, 'tops', b, BAR, 0)\n    if s.state in LOUD: f = s.bridge(s.other('fall'), t, b, 0.0); s.ramp(f, 'tops', b, BAR, 1.6); made.append(f); f['out'] = t + 4 * BAR"))

    menu = mended('menu', ("a = s.on(now)['end'];", "a = max(s.on(now)['end'], now + s.MARGIN);"))                                                               # 5


def news(seed):
    """As in trans/interrupt.py, and some leave in the middle of it."""
    r = np.random.default_rng(seed); t = r.uniform(3, 30); door = t + 52.37; ev = [(t, 'pick', door)]
    if r.random() < .6: t2 = t + r.uniform(1, 28); door = t2 + (20 if r.random() < .6 else 10); ev.append((t2, 'move', door))
    u = door
    while u < door + 60:
        u += r.choice([.4, 1.2, 3, 9, 16]) * r.uniform(.6, 1.4); k = str(r.choice(['enemy', 'enemy', 'scuffle', 'steal', 'safe']))
        if k in ('enemy', 'scuffle'): L = u + (r.uniform(2, 8) if k == 'enemy' else r.uniform(0, 1.5)); ev += [(float(q), 'sign', 0) for q in np.append(np.arange(u, L, .4), L)]
        else: ev.append((u, k, 0))
    if r.random() < .7: ev.append((u + 1, str(r.choice(['won', 'lost'])), 0)); u += r.uniform(3, 7)
    ev = [e for e in ev if e[0] < u + 1.5] + [(u + 1.5, 'menu', 0)]; ev.sort(key=lambda q: q[0]);          # nobody hits you in the menu
    return [(round(a, 4), b, round(float(c), 4)) for a, b, c in ev], round(u + 14, 2)


T = lambda t: int(round(t * SR)); out = []
for seed in range(MANY):
    ev, until = news(seed); p = Mended(seed); p.block(track.first('menu', B), 0); p.state = 'menu'; todo = list(ev)
    for now in range(0, T(until), 960):
        while todo and T(todo[0][0]) <= now:
            _, w, x = todo.pop(0); {'pick': lambda: p.pick(now, T(x)), 'move': lambda: p.move(now, T(x)), 'sign': lambda: p.sign(now), 'steal': lambda: p.steal(now), 'safe': lambda: p.safe(now), 'menu': lambda: p.menu(now)}.get(w, lambda: p.finish(now, w))()
        p.tick(now)
    sounds = [[g['nm'], int(g['a']), int(g['frm']), {k: [round(float(g['env'][k][0][3]), 6)] + [[int(q[0]), int(q[1]), round(float(q[2]), 6), round(float(q[3]), 6)] for q in g['env'][k][1 if g['env'][k][0][0] < 0 else 0:]] for k in g['stems']}] for g in p.seg]
    out.append(dict(events=ev, until=until, chosen=p.chosen, changes=[[int(a), b] for a, b in p.changes], sounds=sounds))
with open(HERE + '/../../tests/sound/music_flow.json', 'w') as f: f.write('[\n' + ',\n'.join(json.dumps(o, separators=(',', ':')) for o in out) + '\n]\n')
print(len(out), 'matches,', sum(len(o['sounds']) for o in out), 'sounds,', sum(len(o['changes']) for o in out), 'changes')
