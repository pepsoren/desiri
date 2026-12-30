"""What only one side of Valla has: the passage two households have dug to each other under the rock, from the village by the gorge to the green court of the others. Where it comes out there are doors in the walls on that side; on the turned side the same doors are shut."""
from homes import *; import kit, green
from finish import smooth
MATS = ('rock', 'hewn', 'dirt', 'wood', 'metal', 'indoor', 'glow', 'leaf', 'woven', 'cloth', 'void', 'crew', 'earth')
class only:
    """what is drawn within stands in the west ('w') or in the east ('e') only"""
    def __init__(s, half): s.h = half
    def __enter__(s): kit.SIDE.update({m: f'{m}@{s.h}' for m in MATS}); s.k = len(bag.solid), len(bag.lamps)
    def __exit__(s, *_):
        kit.SIDE.clear(); k = np.array([1, 1, 1] if s.h == 'w' else [-1, 1, -1]); bag.once += [np.asarray(q).reshape(-1, 3) * k for q in bag.solid[s.k[0]:]]; del bag.solid[s.k[0]:]; bag.lamps_once += [list(np.array(p) * k) for p in bag.lamps[s.k[1]:]]; del bag.lamps[s.k[1]:]
LONG = PASS.cum[-1]
SHAPE = np.array([(-1, 0), (-.5, 0), (0, 0), (.5, 0), (1, 0), (1.06, .30), (1.04, .62), (.86, .84), (.48, .97), (0, 1), (-.48, .97), (-.86, .84), (-1.04, .62), (-1.06, .30)])      # across and up: a floor, walls that lean out a little, a round roof
def wide(d): e = min(d, LONG - d); return PASS_W(d) * (1 - .10 * np.exp(-(e / 1.2) ** 2))
def high(d): e = min(d, LONG - d); return 2.52 + .62 * (PASS_W(d) - 1.15) / 1.45 - .06 * np.exp(-(e / 1.2) ** 2)
def along(d):
    if d < .01 or d > LONG - .01: return -(PASS_A if d < 1 else PASS_B)['f']['n']      # square to the hole it ends in
    t = PASS.pt(min(d + .25, LONG)) - PASS.pt(max(d - .25, 0)); return t / np.hypot(*t)
def place(d): t = along(d); return On(PASS.pt(d), float(np.interp(d, PASS.cum, PASS.h)), V3(-t[1], t[0]), t)      # x across, z along
def section(d, r):
    S = place(d); w, h = wide(d), high(d); e = np.clip(min(d, LONG - d) / 1.2, 0, 1); q = SHAPE * [w, h]; k = np.r_[np.zeros(5), np.ones(9)] * e; m = q - [0, h * .45]; m /= np.hypot(*m.T)[:, None]; q = q + m * (k * r.uniform(-.05, .09, len(q)))[:, None]; return np.array([S.p(*p) for p in q])
def passage():
    r = rng('passage'); ds = np.linspace(0, LONG, int(LONG / .62) + 1); Q = [section(d, r) for d in ds]; n = len(SHAPE); T_ = {'dirt': [], 'rock': []}
    for d, a, b in zip(ds, Q, Q[1:]):
        c = (a.mean(0) + b.mean(0)) / 2
        for j in range(n):
            i = (j + 1) % n
            for t in ((a[j], a[i], b[i]), (a[j], b[i], b[j])): t = np.array(t); T_['dirt' if j < 4 else 'rock'].append(t if np.cross(t[1] - t[0], t[2] - t[0]) @ (c - t.mean(0)) > 0 else t[::-1])
    with only('w'):
        for m, col in (('dirt', C['sand2']), ('rock', C['cave'])):
            V = np.concatenate(T_[m]); F = np.arange(len(V)).reshape(-1, 3); N = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); N = np.repeat(N / np.linalg.norm(N, axis=1, keepdims=True), 3, 0); bag.add(m, V, smooth(V, N, F, 50.), col, F, True, True); bag.solid.append(V)
        for d in np.arange(3.4, LONG - 1.5, 4.7):                                    # props, as in the other dug ways
            if abs(d - CELLAR) < 1.6: continue
            S, w, h, col = place(d), wide(d), high(d), tint(C['wood'], r, .1); [S.box('wood', s * (w - .01), h * .42, 0, .16, h * .84, .20, col, .02) for s in (-1, 1)]; S.box('wood', 0, h * .90, 0, 2 * w * .92, .18, .24, col * .9, .03, solid=True)
        for d, s in ((4.9, 1), (12.6, -1), (20.0, 1), (34.6, -1), (39.6, 1)): S = place(d); w, h = wide(d), high(d); lamp(S.p(s * w * .97, h * .76), S.R[:, 0] * -s, r)
        S = place(CELLAR); c = S.p(0, high(CELLAR) - .42, 0); tube('metal', [c + UP * .5, c + UP * .1], .02, C['iron'], 5); [lathe('metal', c, q[::e], C['iron'], n=12) for q in [[(0, .13), (.05, .12), (.22, 0), (.23, -.05)]] for e in (1, -1)]; lathe('glow', c, [(0, .03), (.12, -.03), (.10, -.16), (0, -.2)], C['white'], n=10); bag.lamps.append([*(c - UP * .22)])
        # the store of both houses, where it is widest
        for kind, d, s, L in (('rack', CELLAR - .2, 1, 2.8), ('jars', CELLAR + .9, -1, 2.2), ('crates', CELLAR - 1.4, -1, 1.9)):
            l, dp, h = KIND[kind]; l = L; S = place(d); t = V3(*(S.R[[0, 2], 0])) * -s; o = On(S.p(s * (min(wide(d - l / 2), wide(d + l / 2), wide(d)) * 1.0 - dp / 2 + .04), 0)[[0, 2]], S.o[1], V3(t[1], -t[0]), t); DRAW[kind](o, l, dp, h, rng('store', kind)); bag.hull([o.p(x, y, z) for x in (-l / 2, l / 2) for y in (-.05, h) for z in (-dp / 2, dp / 2)])
        for d in np.arange(LONG - 9.5, LONG - .8, .62):                                # roots and leaves come in from the green court
            if r.random() < .75: S = place(d); w, h = wide(d), high(d); x = r.uniform(-.75, .75); green.ivy(S.p(x * w, h * (1 - .30 * abs(x) ** 2.4) - .10), S.R[:, 2], r.uniform(.5, 1.0), r.uniform(.18, .42), r, 'leaf2' if r.random() < .6 else 'leaf')
        for d in np.arange(.8, LONG - .5, .16):                                       # crumbs along the foot of the walls
            s = 1 if r.random() < .5 else -1; S = place(d); k = r.uniform(.03, .10); r.random() < .6 and cbox('rock', S.p(s * (wide(d) - r.uniform(-.03, .20)), k * .2), V3(1, .6, .8) * k, axes(*r.uniform(0, 180, 3)), tint(C['cave'] * .9, r, .1), .02, .02, r=r)
def doors():
    """open where the passage ends, shut on the other half"""
    w, h, dp = PORCH; hole_ = G.box(-w / 2, -.05, w / 2, h)
    for q, open_, shut, end in ((PASS_A, 'w', 'e', 0), (PASS_B, 'e', 'w', LONG)):
        r = rng('porch', end); S = On(q['o'], q['floor'], q['f']['t'], q['f']['n'])
        with only(shut): S.flat('hewn', hole_.difference(arch2(1.04, 2.12, 10, 0, 0)), 0, C['rock'] * .98); door(S, 0, r); S.box('hewn', 0, 2.36, .02, 1.5, .10, .06, HEW, .015); v = [S.p(*p) for p in ((-w / 2, -.1), (w / 2, -.1), (w / 2, h), (-w / 2, h))]; bag.solid.append(np.array([v[0], v[1], v[2], v[0], v[2], v[3]]))
        with only(open_):
            a = arch2(1.94, 2.44, 14, 0, 0).union(G.box(-.97, -.05, .97, .2)); slab('hewn', hole_.difference(a), S.p(0, 0), S.R[:, 0], UP, S.R[:, 2], .30, C['rock'] * .98, HEW * .8, back=True, solid=True)
            ring_ = arch2(2.36, 2.64, 14, 0, 0).difference(a.buffer(.001)).difference(G.box(-3, -1, 3, .0)); slab('hewn', ring_, S.p(0, 0, .05), S.R[:, 0], UP, S.R[:, 2], .05, HEW); S.box('hewn', 0, 2.62, .03, .34, .34, .14, HEW, .03)      # a band of better stone round it, and its key
            d = 0 if end == 0 else LONG; m = place(d); out = SHAPE * [wide(d), high(d)]; B = On(q['o'] - q['f']['n'] * dp, q['floor'], q['f']['t'], q['f']['n']); g = G.Polygon(out * [np.sign((m.R[:, 0] * ([1, 1, 1] if end == 0 else [-1, 1, -1])) @ B.R[:, 0]), 1])
            back = hole_.difference(g.buffer(.0005)); B.flat('rock', back, 0, C['cave']); v = tri2(back).reshape(-1, 2); bag.solid.append(np.array([B.p(*p) for p in v]))
            On(q['o'] - q['f']['n'] * dp, q['floor'], -q['f']['t'], -q['f']['n']).flat('rock', shapely.affinity.scale(g.difference(hole_.buffer(-.08)), -1, 1, origin=(0, 0)), 0, C['cave'])      # and where the passage is the wider of the two, seen from within
            lamp(S.p(0, 2.86, .02), S.R[:, 2], r)
