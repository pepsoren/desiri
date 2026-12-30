"""How Valla is drawn: rock laid down in bands, which water has cut and wind has eaten, and the houses people have carved into it.
Up to 2.7 m over any floor a wall is just where one touches it; what bulges higher up is touched as it is drawn."""
from draw import *
from finish import smooth, scene
C.update({k: lin(v) for k, v in dict(rock='c4bcb0', rock2='a59c90', cap='8f867a', sand='a59a86', sand2='8f8573', bed='5f6a66', green='5f6f42', yard='a39a8a', track='968b78', cave='b0a698', wash='cfc8ba', door='4b5f60', shut='57706e', jar='9a6a52', jar2='7c5646', straw='a08e62', sack='8d8069', bronze='54635c', road='6a6c69').items()})
C['bark'], C['leaf'], C['leaf2'] = lin('4d4236'), lin('43603c'), lin('6b8747')
# ---- rock -----------------------------------------------------------------------------------------------------------------------------
from scipy.spatial import cKDTree
def _bands():
    """hard and soft layers, one over the other through the whole canyon: how high each begins, how far it stands out"""
    r = rng('bands'); y, out = -12., []; hard = False
    while y < 60: out.append((y, r.uniform(.62, 1.) if hard else r.uniform(.0, .28))); y += r.uniform(.35, .95) if hard else r.uniform(.8, 2.1); hard = not hard
    return np.array(out)
BANDS = _bands()
tilt = lambda x, z: .030 * x - .022 * z + .40 * np.sin(x * .10 + z * .07) + .22 * np.sin(z * .21 - x * .06)      # the layers lie a little askew: the shader paints them with the same line (place.gdshaderinc, strata)
def waves(x, z, seed, lo, hi, n=9):
    r = np.random.default_rng(seed); a = r.uniform(0, 6.283, n); k = r.uniform(lo, hi, n); return sum(np.sin(x * np.cos(b) * q + z * np.sin(b) * q + p) for b, q, p in zip(a, k, r.uniform(0, 6.283, n))) / n ** .5
FRONT = shapely.unary_union([G.LineString([f['o'] - f['t'] * f['w'] / 2, f['o'] + f['t'] * f['w'] / 2]) for f in FRONTS])
def down():
    """behind what stands against it the rock goes on to the ground"""
    for w in P.walls:
        if w['op']['side'] not in ('rock', 'leg', 'cave', 'room'): continue
        q = w['p'].mean(0) + w['n'] * .06; t = next((t for t in THINGS if t['p'].distance(G.Point(q)) < .02), None)
        if t is not None and w['lo'].min() < ground(t['at']) + 3.4: w['lo'] = np.minimum(w['lo'], ground(t['at']) - .1)
class Rock:
    """every wall of rock as one skin: how far it stands out depends only on the place, so all pieces meet"""
    def __init__(s, sides=('rock', 'leg')):
        down()
        s.w = [w for w in P.walls if w['op']['side'] in sides and np.hypot(*(w['p'][1] - w['p'][0])) > 1e-3 and not s.front(w)]
        m = np.array([w['p'].mean(0) for w in P.walls if w['op']['side'] in sides]); n = np.array([w['n'] for w in P.walls if w['op']['side'] in sides]); l = np.array([np.hypot(*(w['p'][1] - w['p'][0])) for w in P.walls if w['op']['side'] in sides]); k = m[:, 0] > -4; s.over = [(w['p'][0], w['p'][1], w['lo']) for w in s.w if s.hangs(w)]; s.lip = shapely.STRtree([G.LineString([a, b]) for a, b, _ in s.over]); s.m, s.n, s.l = np.r_[m, -m[k]], np.r_[n, -n[k]], np.r_[l, l[k]]; s.tree = cKDTree(s.m); s.q = {}; s.fix = {}; s.seen = {}; s.even()
    def corners(s, w):
        (a, b) = w['p']; m = max(1, int(np.ceil(np.hypot(*(b - a)) / (2.4 if w['op']['tag'] in ('rock0', 'rock1') else 1.3)))); return [(u, np.round(a + (b - a) * u, 3) if 0 < u < 1 else (a if u == 0 else b)) for u in np.linspace(0, 1, m + 1)]
    def even(s):
        """where the rock begins to stand out rises and falls slowly along a wall, never from one hand's breadth to the next"""
        for w in s.w: [s.place(q) for _, q in s.corners(w)]
        k = list(s.q); p = np.array(k); h = np.array([s.q[i]['start'] for i in k]); near = p[:, 0] > -4; A, H = np.r_[p, -p[near]], np.r_[h, h[near]]; t = cKDTree(A)
        s.fix = {i: float((H[j] - 1.3 * np.hypot(*(A[j] - q).T)).max()) for i, q, j in zip(k, p, t.query_ball_point(p, 3.))}; s.q = {}
    @staticmethod
    def hangs(w):
        """does it begin over a mouth, with nothing under it?"""
        c = w['p'].mean(0)[None]; lo = w['lo'].mean(); return lo > -8 and w['beyond'] is not None and all(abs(float(k[1](c)[0]) - lo) > .08 for k in P.faces[w['beyond']][1])
    def lips(s, c):
        """how high such a mouth is at a corner of the plan: there the rock begins level with what one sees from inside"""
        out = []
        for i in s.lip.query(G.Point(c).buffer(.02)):
            a, b, lo = s.over[i]; d = b - a; t = np.clip((c - a) @ d / max(d @ d, 1e-12), 0, 1)
            if np.hypot(*(a + d * t - c)) < .02: out.append(round(float(lo[0] + (lo[1] - lo[0]) * t), 4))
        return sorted(set(out))
    @staticmethod
    def front(w): return w['hi'].max() > 8 and all(FRONT.distance(G.Point(q)) < .06 for q in w['p'])
    def place(s, q):
        """of one corner of the plan: which way is out, how much, where it may begin, what lies on top"""
        k = (round(q[0], 3), round(q[1], 3))
        if k in s.q: return s.q[k]
        c = V3(*q); turn = 1
        if abs(c[0]) < .02 and c[1] < 0: c = -c; turn = -1                               # on the seam both halves agree
        i = s.tree.query_ball_point(c, 1.1) or [int(s.tree.query(c)[1])]; d = np.hypot(*(s.m[i] - c).T); n = (s.n[i] * (s.l[i] * np.exp(-(d / .6) ** 2) + 1e-6)[:, None]).sum(0); even = np.hypot(*n) / (s.l[i] * np.exp(-(d / .6) ** 2) + 1e-6).sum(); n = n / max(np.hypot(*n), 1e-6) if np.hypot(*n) > 1e-3 else s.n[i[0]]
        if k in s.seen: low, near, tops = s.seen[k]
        else:
          around = [P.height(*(c + .38 * V3(np.cos(a), np.sin(a))), under=8.4) for a in np.arange(0, 6.2, .785)]; low = [h for h in around + [P.height(*(c + 1.0 * V3(np.cos(a), np.sin(a))), under=8.4) for a in np.arange(0, 6.2, .785)] if h is not None and h < 8.4]; near = SKY.distance(G.Point(c)) < 1.5 or c[0] > -2
          tops = {round(h, 1) for a in np.arange(0, 6.2, .785) for h in [P.height(*(c + .38 * V3(np.cos(a), np.sin(a))))] if h is not None and h > 5}
          s.seen[k] = low, near, tops
        start = s.fix.get(k, max(low) + 2.7 if low and near else (min(tops) if tops else 9.) - .2)
        much = (.62 + .38 * waves(*c, 3, .25, .6)) * np.clip((FRONT.distance(G.Point(c)) - .15) / 1.3, 0, 1); bulge = .30 * np.clip(.4 + waves(*c, 5, .5, 1.1), 0, 2) * np.clip((FRONT.distance(G.Point(c)) - .15) / 1.3, 0, 1); off = tilt(*c)
        lips = s.lips(V3(*q))
        rows = np.r_[BANDS[:, 0] - .07, BANDS[:, 0] + .07] - off; how = np.r_[np.r_[BANDS[:1, 1], BANDS[:-1, 1]], BANDS[:, 1]]; extra = [start, start + .7] + [t + e for t in tops for e in (-.45, -.12, 0)] + [t + e for t in lips for e in (0, .12, .45)]; Y = np.r_[rows, extra]; H = np.r_[how, [np.interp(0, [0], [BANDS[max(np.searchsorted(BANDS[:, 0], y + off) - 1, 0), 1]]) for y in extra]]; o = np.argsort(Y, kind='stable')
        keep = np.clip((even - .35) / .35, 0, 1); much, bulge = much * keep, bulge * keep                 # in a sharp corner it stands still: which way is out turns there from one step to the next
        s.q[k] = r = dict(c=c * turn, n=n * turn, start=start, much=max(much, .12 * (much > 0)), bulge=bulge, tops=sorted(tops), lips=lips, Y=Y[o], H=H[o]); return r
    def out(s, r, y, h):
        up = np.clip((y - r['start']) / .9, 0, 1); up = up * up * (3 - 2 * up); rim = min([np.clip(abs(y - t) / .45, 0, 1) ** .6 for t in r['tops']] + [np.clip((y - t) / .45, 0, 1) ** .6 for t in r['lips']], default=1.); return up * rim * (r['much'] * (.10 + .75 * h) + r['bulge'])
    def column(s, q, lo, hi):
        r = s.place(q)
        if 'O' not in r: r['O'] = np.array([s.out(r, y, h) for y, h in zip(r['Y'], r['H'])])
        k = (r['Y'] > lo + .02) & (r['Y'] < hi - .02); y = np.r_[lo, r['Y'][k], hi]; o = np.interp(y, r['Y'], r['O'])      # on the line between its steps, wherever a piece begins or ends: so pieces of other heights beside it meet it
        if FRONT.distance(G.Point(q)) < .062: q = np.array(FRONT.interpolate(FRONT.project(G.Point(q))).coords[0]) if FRONT.geom_type == 'LineString' else np.array(shapely.shortest_line(FRONT, G.Point(q)).coords[0])      # the rock beside a cut front begins on that front, not a hand's breadth before it
        return np.c_[q[0] + r['n'][0] * o, y, q[1] + r['n'][1] * o], y, r['start']
    def mesh(s):
        T, N, hard = [], [], []
        for w in s.w:
            (a, b), lo, hi = w['p'], np.maximum(w['lo'], -9), w['hi']; outer = w['op']['tag'] in ('rock0', 'rock1'); cols = [s.column(q, lo[0] + (lo[1] - lo[0]) * u, hi[0] + (hi[1] - hi[0]) * u) for u, q in s.corners(w)]
            n3 = T3(w['n'], 0); turned = np.cross(T3(b - a, 0), UP) @ n3 < 0      # which side is out follows from the plan, not from each small face: some stand steeply askew
            for (A_, ya, sa), (B_, yb, sb) in zip(cols, cols[1:]):
                i = j = 0
                while i < len(ya) - 1 or j < len(yb) - 1:
                    if j == len(yb) - 1 or i < len(ya) - 1 and ya[i + 1] <= yb[j + 1]: t_ = (A_[i], B_[j], A_[i + 1]); top = ya[i + 1]; i += 1
                    else: t_ = (A_[i], B_[j], B_[j + 1]); top = yb[j + 1]; j += 1
                    T.append(t_[::-1] if turned else t_); N.append(n3); hard.append(top > min(sa, sb) + .02 and not outer)
        T, N = np.array(T), np.array(N); c = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); k = np.linalg.norm(c, axis=1) > 1e-6; return T[k], N[k], np.array(hard)[k]
def drawn(mat, T, N, col, most=46.):
    """a skin of loose triangles, lit as one; edges sharper than `most` stay edges"""
    F = np.arange(len(T) * 3).reshape(-1, 3); V = T.reshape(-1, 3); c = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); c /= np.linalg.norm(c, axis=1, keepdims=True).clip(1e-9); n = smooth(V, np.repeat(c, 3, 0), F, most); bag.add(mat, V, n, col, F, False, True)
_R = {}
def skin_():
    """the rock, made once: also what other things ask where it is"""
    if not _R: R = Rock(); T, N, up = R.mesh(); _R.update(R=R, T=T, N=N, up=up)
    return _R
def meet(p, d, far=12.):
    """where a line from here first meets the rock, or None"""
    p, d = np.asarray(p, float), unit(np.asarray(d, float)); T = skin_()['T']; h = scene(T).run(np.float32([p]), np.float32([d]), output=1); return p + d * float(h['tfar'][0]) if h['geomID'][0] >= 0 and h['tfar'][0] < far else None
def rock():
    k = skin_(); T, N, up = k['T'], k['N'], k['up']; V = T.reshape(-1, 3); g = .93 + .10 * waves(V[:, 0], V[:, 2], 9, .05, .2) * .6; drawn('rock', T, N, C['rock'] * g[:, None]); bag.solid.append(T[up].reshape(-1, 3)); print('rock', len(T))
# ---- floors ---------------------------------------------------------------------------------------------------------------------------
FLOOR = dict(sand=('sand', 'sand'), track=('sand', 'track'), yard=('sand', 'yard'), bed=('bed', 'bed'), green=('meadow', 'green'), top=('cap', 'cap'), steps=('hewn', 'rock2'), slab=('hewn', 'rock2'), road=('road', 'road'), deck=('concrete', 'deck'), cave=('dirt', 'sand2'), room=('hewn', 'rock2'), column=('hewn', 'rock2'))
def floors():
    """one soft ground: its light runs over all the pieces"""
    soft = {}
    for f, col in P.faces:
        if col and col[0][2]['side'] == 'thing':
            g, op = P.floor[next(k for k, q in enumerate(P.faces) if q[0] is f)]; T = tri2(f); k = FLOOR.get(op['mat'], FLOOR['sand']); under = next((h for d, h in DIGS if d.buffer(.05).contains(f.representative_point())), None)
            if under is not None: g = under if callable(under) else (lambda q, h=under: np.full(len(q), h)); k = FLOOR['room' if not callable(under) else 'cave']
            p = T.reshape(-1, 2); len(p) and soft.setdefault(k[0], []).append((np.c_[p[:, 0], g(p), p[:, 1]], C[k[1]], 1))
        for c in col:
            for g, up in ((c[1], 1), (c[0], -1)):
                if g is None: continue
                m = c[2]['mat'] if up > 0 else (c[3] or c[2])['mat']; k = FLOOR.get(m)
                if up < 0: k = ('rock', 'cave') if (c[3] or c[2])['side'] in ('cave', 'room', 'rock', 'gate') else ('concrete', 'deck')
                if k is None: continue
                T = tri2(f)
                if not len(T): continue
                p = T.reshape(-1, 2).round(4); h = g(p).round(4); soft.setdefault(k[0], []).append((np.c_[p[:, 0], h, p[:, 1]], C[k[1]], up))
                if up > 0: hem(f, g, k[0], C[k[1]])
    for mat, l in soft.items():
        V = np.concatenate([q[0] for q in l]); K = np.concatenate([np.tile(q[1], (len(q[0]), 1)) for q in l]); u = np.concatenate([np.full(len(q[0]), q[2]) for q in l])
        if mat in ('sand', 'meadow', 'bed'):                                     # where the ground breaks off one sees the rock in it
            Q = V.reshape(-1, 3, 3); n = np.cross(Q[:, 1] - Q[:, 0], Q[:, 2] - Q[:, 0]); n /= np.linalg.norm(n, axis=1, keepdims=True).clip(1e-9); cliff = (abs(n[:, 1]) < .62) & (u.reshape(-1, 3)[:, 0] > 0)
            if cliff.any(): drawn('rock', Q[cliff] * 1., n[cliff] * np.sign(n[cliff, 1:2]), C['rock'] * .95); k = np.repeat(~cliff, 3); V, K, u = V[k], K[k], u[k]
        F = np.arange(len(V)).reshape(-1, 3); n = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); n *= (np.sign(n[:, 1]) * u[F[:, 0]])[:, None]; n /= np.linalg.norm(n, axis=1, keepdims=True).clip(1e-9); N = np.repeat(n, 3, 0); bag.add(mat, V, smooth(V, N, F, 30.) if mat in ('sand', 'meadow', 'bed', 'dirt') else N, K, F)
    steps()
def steps():
    """hewn steps on every slope one climbs"""
    for a, ha, b, hb, w in STAIRS + WAYS_UP:
        a, b = V3(*a), V3(*b); L = np.hypot(*(b - a)); d = (b - a) / L; m = V3(-d[1], d[0]); n = int(round(abs(ha - hb) / .17)); r = rng('steps', *a)
        for i in range(n): u = L * (i + .5) / n; h = ha + (hb - ha) * (i + .5) / n; cbox('hewn', T3(a + d * u, h - .085), (w / 2 - .02, .085, L / n / 2 - .004), np.stack([T3(m, 0), UP, np.cross(T3(m, 0), UP)], 1), tint(C['rock2'], r, .06), .014)
WAYS_UP = []
# ---- everything else that is just a wall ------------------------------------------------------------------------------------------------
PLAIN = dict(cave=('rock', 'cave'), room=('hewn', 'wash'), deck=('concrete', 'deck'), gate=('hewn', 'rock'), column=('hewn', 'rock2'), block=('hewn', 'rock2'))
def walls():
    """drawn from the very corners of the floors and roofs they meet, so that nothing opens between them"""
    q = {}
    for w in P.walls:
        side = w['op']['side']; k = (('concrete', 'deck') if w['op']['mat'] == 'deck' else ('hewn', 'rock2')) if side == 'rail' else PLAIN.get(side)
        if k is None or np.hypot(*(w['p'][1] - w['p'][0])) < 1e-4: continue
        (a, b), lo, hi = w['p'], np.maximum(w['lo'], -9), w['hi']; v = [T3(a, lo[0]), T3(b, lo[1]), T3(b, hi[1]), T3(a, hi[0])]; n = T3(w['n'], 0)
        for t in ((0, 1, 2), (0, 2, 3)):
            t = np.array([v[i] for i in t]); c = np.cross(t[1] - t[0], t[2] - t[0])
            if np.linalg.norm(c) > 1e-7: q.setdefault(k, []).append((t if c @ n > 0 else t[::-1], n))
    for (mat, col), l in q.items(): V = np.concatenate([t for t, _ in l]).round(4); N = np.repeat([n for _, n in l], 3, 0); F = np.arange(len(V)).reshape(-1, 3); bag.add(mat, V, smooth(V, N, F, 46.), C[col], F, True, True)
# ---- far away ---------------------------------------------------------------------------------------------------------------------------
def far():
    """the plateau the canyon is cut into, and what else the weather has left standing on it"""
    r = rng('far')
    for f, col in P.faces:                                                       # the higher steps of the rock, which nobody sees from down there: for the picture from above
        if col and col[-1][2]['tag'] in ('rock0', 'rock1') and len(T := tri2(f)): q = T.reshape(-1, 2); h = np.asarray(col[-1][1](q)) - .03; V = np.c_[q[:, 0], h, q[:, 1]]; [bag.add('rock', V * k, np.tile(UP, (len(V), 1)), C['cap'] * .8, np.arange(len(V)).reshape(-1, 3), False) for k in ([1, 1, 1], [-1, 1, -1])]
    for p in shapely.get_parts(LAND.buffer(420).difference(LAND.buffer(-1.5))): T = tri2(p); q = T.reshape(-1, 2); bag.add('rock', np.c_[q[:, 0], np.full(len(q), 19.4), q[:, 1]], np.tile(UP, (len(q), 1)), C['cap'] * .8, np.arange(len(q)).reshape(-1, 3), False)
    for i in range(46):
        a = r.uniform(0, 2 * np.pi); d = r.uniform(1.25, 3.4); c = V3(np.cos(a) * 95, np.sin(a) * 58) * d
        if LAND.buffer(22).contains(G.Point(c)): continue
        R_, h = r.uniform(7, 24), r.uniform(12, 34) * (.7 + .3 * d); butte(c, R_, 19.0, 19.0 + h, r)
def butte(c, R_, y0, y1, r):
    m = 22; a = np.linspace(0, 2 * np.pi, m + 1)[:-1]; k = 1 + .16 * np.sin(a * 2 + r.uniform(0, 6)) + .10 * np.sin(a * 3 + r.uniform(0, 6)) + .06 * np.sin(a * 7 + r.uniform(0, 6)); ys = [y0]; hs = [.2]
    for y, h in BANDS * [1.9, 1]:
        if y0 < y < y1: ys += [y - .1, y + .1]; hs += [hs[-1], h]
    ys.append(y1); hs.append(hs[-1]); ys, hs = np.array(ys), np.array(hs); t = (ys - y0) / (y1 - y0); w = R_ * (1.25 - .45 * t ** .6 + .10 * hs) * np.where(t < .28, 1 + .7 * (1 - t / .28) ** 1.6, 1)
    V = np.stack([np.c_[c[0] + np.cos(a) * k * q, np.full(m, y), c[1] + np.sin(a) * k * q] for q, y in zip(w, ys)]); T = []
    for i in range(len(ys) - 1):
        for j in range(m): e = (j + 1) % m; T += [(V[i, j], V[i, e], V[i + 1, e]), (V[i, j], V[i + 1, e], V[i + 1, j])]
    top = V[-1]; T += [(top[j], top[(j + 1) % m], T3(c, y1 + .4)) for j in range(m)]; T = np.array(T); n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); o = T.mean(1) - np.array([c[0], (y0 + y1) / 2, c[1]]); f = (n * (o * [1, .15, 1])).sum(1) < 0; T[f] = T[f][:, ::-1]; drawn('rock', T, None, C['rock'] * .85, 40.)
