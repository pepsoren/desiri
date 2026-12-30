"""Two hundred years of growth, where the water is: the court of trees, the gardens, along the stream; and what hangs from every ledge."""
from homes import *; import green; from scipy.spatial import cKDTree
from green import tree, ivy, tuft, leaves, noise, edge
TREES = [(-19.6, -20.4, 1.9), (-26.4, -26.6, 2.1), (-17.4, -28.0, 1.5), (-29.0, -20.4, 1.4), (-18.6, -15.6, 1.2), (-48.6, 26.6, 1.8), (-57.6, 25.6, 1.4), (-47.4, 21.4, 1.2), (-33.0, 22.4, 1.5), (-19.6, 28.0, 1.4), (-78.0, -4.6, 1.5), (-76.4, 12.2, 1.6), (-58.6, -28.2, 1.3)]
def clearway(p, d): return min(G.LineString(f.p).distance(G.Point(p)) for f in (over, under)) > d
def trees():
    r = rng('trees'); used = 0
    for x, z, s in TREES:
        if not clearway((x, z), 3.3) or shapely.unary_union([t['p'] for t in THINGS]).distance(G.Point(x, z)) < .5 or not SKY.contains(G.Point(x, z)): print('no room for a tree at', x, z); continue
        tree(x, z, s, r, 'leaf2' if r.random() < .5 else 'leaf', None, 2.7); used += 1
    for f in P.faces: pass
    k = skin_(); L = LAND.intersection(HALF).buffer(-3); n = 0                                             # small ones up on the rim, against the sky
    for _ in range(400):
        a, b, c, d = L.bounds; x, z = r.uniform(a, c), r.uniform(b, d); e = SKY.distance(G.Point(x, z))
        if n < 13 and L.contains(G.Point(x, z)) and 1.6 < e < 9 and x < -2.5 and r.random() < .5:
            h = P.height(x, z)
            if h is not None and h > 9: tree(x, z, r.uniform(.8, 1.3), r, 'leaf' if r.random() < .5 else 'leaf2', h, 1.2); n += 1
    print('trees', used, n)
def ledges():
    """places along the walls of the canyon: a point, the way out, the floor under it"""
    R = skin_()['R']; out = []
    for w in R.w:
        l = np.hypot(*(w['p'][1] - w['p'][0]))
        if w['op']['tag'] == 'rock2' and w['hi'].min() - w['lo'].max() > 5 and l > .15: out.append((w, l))
    return out
VINES = []
def vine(p, n_, *a):
    """ivy that will be laid on what is really behind it: see cling"""
    b = bag.b.get(('leaf', False)); i = len(b[0]) if b else 0; ivy(p, n_, *a); VINES.append((i, len(bag.b[('leaf', False)][0]), n_))
def cling():
    """every leaf no further from the rock than a hand; where there is none behind it, none"""
    b = bag.b[('leaf', False)]; own = [skin_()['T']]
    for f in FRONTS: a, c = (f['o'] + f['t'] * q * (f['w'] / 2 + .3) for q in (-1, 1)); v = [T3(a, -3), T3(c, -3), T3(c, 19), T3(a, 19)]; own += [np.array([[v[0], v[1], v[2]], [v[0], v[2], v[3]]])]
    k = [(j, n) for i, e, n in VINES for j in range(i, e)]; M = np.array([b[0][j].mean(0) for j, _ in k]); N_ = np.array([n for _, n in k]); h = scene(np.concatenate(own)).run(np.float32(M + N_ * 1.4), np.float32(-N_), output=1); gap = np.where(h['geomID'] >= 0, h['tfar'] - 1.4, 99.); gone = 0
    for (j, n), g in zip(k, gap):
        if g > 1.6: b[0][j] = b[0][j] * 0 + [0, -30, 0]; gone += 1; continue          # out of sight: the lists stay as they are
        b[0][j] = b[0][j] - n * (g - np.clip(g, .035, .12))
    print('laid on the rock', len(k) - gone, 'nothing behind', gone)
def hanging():
    """from the ledges and over the rim, more where the canyon is wet; and ivy where a wall is in shade"""
    r = rng('hanging'); n = m = 0; wet = U(TREE, GARDEN, P._p(G.LineString(STREAM).buffer(5)))
    for w, l in ledges():
        c = w['p'].mean(0); near = np.clip(1 - wet.distance(G.Point(c)) / 9, 0, 1); front = FRONT.distance(G.Point(c)) < .3; F0 = w['lo'].max(); q = skin_()['R'].place(np.round(w['p'][0], 3)); nn = T3(q['n'], 0)
        if r.random() < l * (.28 + .5 * near): p = T3(c, w['hi'].mean() - .02) + nn * .12; vine(p, nn, min(1.6, l + .8), r.uniform(1.2, 3.6) * (1 + near), r, 'leaf2' if r.random() < .6 else 'leaf'); n += 1
        if front: continue
        if r.random() < l * (.10 + .55 * near):
            y = F0 + r.uniform(4., 8.); h = meet(T3(c, y) + nn * 4, -nn, 6)
            if h is not None: vine(h + nn * .06, nn, r.uniform(.8, 1.8), min(r.uniform(.8, 2.4), y - F0 - 2.75), r, 'leaf2' if r.random() < .6 else 'leaf'); n += 1
        s = noise(c[:1] * .35, c[1:] * .35, 77)[0] + .25 * near
        if s > .62:                                                               # ivy lying on the wall, from the foot up: as flat as paint
            k = int(l * 560 * (s - .5)); u = r.uniform(0, 1, k); v = F0 + 2.6 * r.random(k) ** 1.2; g = noise(u * l * 1.2 + c[0] * 1.3, v * .8 + c[1] * 1.3, 5) > .54 + .05 * (v - F0) / 2.6; P_ = np.stack([w['p'][0][0] + (w['p'][1] - w['p'][0])[0] * u, v, w['p'][0][1] + (w['p'][1] - w['p'][0])[1] * u], 1)[g]
            if len(P_) > 3: P_ = P_[[len(q) > 9 for q in cKDTree(P_).query_ball_point(P_, .30)]]                     # no leaf alone
            if len(P_): t = T3(unit(w['p'][1] - w['p'][0]), 0); o = T3(w['n'], 0); leaves(P_, np.tile(o, (len(P_), 1)), np.tile(t, (len(P_), 1)), r, .12); m += len(P_)
    for f in FRONTS:
        for _ in range(int(f['w'] / 2.5)): u = r.uniform(-.5, .5) * f['w']; p = f['o'] + f['t'] * u; h = P.height(*(p - f['n'] * .5)); h and h > 8 and vine(T3(p, h) + T3(f['n'], 0) * .1, T3(f['n'], 0), r.uniform(1, 2.2), r.uniform(.8, 2.2), r)
    cling(); print('hanging', n, 'leaves', m)
# ---- the stream ---------------------------------------------------------------------------------------------------------------------------
_s = np.arange(D2 + 1.5, D3 - 1.0, 1.0); STREAM = [tuple(under.side(d, 2.6 * np.sin(d * .19 + .6) + .8)[0]) for d in _s]
STREAM = [(-19.4, 26.4), (-21.6, 25.2)] + STREAM + [(-56.6, -20.0), (-55.8, -23.4), (-52.6, -24.6), (-51.0, -28.2)]
def bed_():
    q = P._p(shapely.union_all([G.LineString(STREAM[i:i + 2]).buffer(1.05 + .55 * np.sin(i * .8) + .2 * np.sin(i * 2.3)) for i in range(len(STREAM) - 1)])).buffer(.6).buffer(-.5); g = U(q, A.scale(disc(2.2, 20, (-20.0, 26.2)), 1.2, 1), disc(2.0, 20, (-51.4, -28.0))).intersection(SKY).difference(U(*[t['p'].buffer(-.05) for t in THINGS], STEP)); return U(*[p for p in shapely.get_parts(g) if p.geom_type == 'Polygon' and p.area > .3])
def water():
    """ankle deep, from a spring under the village to a hole in the rock among the cones: nobody can hide in it"""
    g = bed_(); T_ = tri2(grid(g, .8)); q = T_.reshape(-1, 2); h = np.array([ground(p) if ground(p) is not None else 9 for p in np.round(q, 3)]); ok = (h.reshape(-1, 3) < GOR + .055).any(1); q = T_[ok].reshape(-1, 2); bag.add('water', np.c_[q[:, 0], np.full(len(q), GOR + .06), q[:, 1]], np.tile(UP, (len(q), 1)), C['teal'], np.arange(len(q)).reshape(-1, 3), False); print('water', len(q) // 3)
    r = rng('stones'); L = g.boundary
    b = P._p(U(*[G.LineString([L.interpolate(d).coords[0] for d in (a, a + .9)]).buffer(.34 + .22 * np.sin(a * .9) + .10 * np.sin(a * 2.3)) for a in np.arange(0, L.length, .8)])).difference(g.buffer(-.4)).intersection(SKY).difference(U(*[t['p'] for t in THINGS], STEP)); Tb = tri2(grid(b, .5)); q = Tb.reshape(-1, 2); hb = np.array([ground(p) for p in q]); k = np.repeat((hb.reshape(-1, 3).max(1) < GOR + .5) & (np.ptp(hb.reshape(-1, 3), 1) < .4), 3); q, hb = q[k], hb[k]; F = np.arange(len(q)).reshape(-1, 3); V = np.c_[q[:, 0], hb + .016, q[:, 1]]; c = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])[:, 1] < 0; F[c] = F[c][:, ::-1]; bag.add('mud', V, np.tile(UP, (len(V), 1)), C['bed'] * .62, F)      # wet all along it
    for d in np.arange(0, L.length, .26):                                                 # round stones along its edge, no higher than a sole
        p = L.interpolate(d); p = V3(p.x, p.y) + r.normal(0, .12, 2); h = P.height(*p, under=.4)
        if h is None or h > GOR + .1 or r.random() < .35: continue
        s = r.uniform(.07, .16) if r.random() < .7 else r.uniform(.2, .36); ball('bed', T3(p, h), s, tint(C['rock2'] * .8, r, .14), int(r.integers(99)), .08, (8, 5), (1, .32, 1))
def growing():
    """grass at the foot of every wall and round what stands still, reeds along the stream, meadow under the trees"""
    r = rng('growing'); n = 0; B = bed_(); doors = [V3(*d['at'])[[0, 2]] for q in DOORS for d in q['doors']]; T0 = [(t['p'], ground(t['at'])) for t in THINGS]
    clear = shapely.unary_union([G.LineString(f.p).buffer(2.2) for f in (over, under)] + [STEP, RISE, TOP, BK])
    def put(p, tall, col=None, m=None):
        nonlocal n
        if p[0] > .05 or not SKY.contains(G.Point(p)) or clear.contains(G.Point(p)) or any(np.hypot(*(d - p)) < 1.4 for d in doors): return
        h = P.height(*p, under=3.3)
        if h is None: return
        tuft(T3(p, h), tall, r, m or int(r.integers(4, 8)), col or ('leaf2' if r.random() < .6 else 'leaf'), .10); n += 1
    for w, l in ledges():
        c = w['p'].mean(0); wet = np.clip(1 - U(TREE, GARDEN).distance(G.Point(c)) / 6, 0, 1); s = noise(c[:1] * .5, c[1:] * .5, 31)[0]
        for u in np.arange(0, l, .22): r.random() < .25 + .9 * (s - .3) + .4 * wet and put(w['p'][0] + (w['p'][1] - w['p'][0]) * u / l + w['n'] * r.uniform(.04, .32), r.uniform(.14, .46))
    for q, _ in T0:
        L = q.buffer(.12).exterior
        for d in np.arange(0, L.length, .3): p = L.interpolate(d); r.random() < .5 and put(V3(p.x, p.y), r.uniform(.12, .36))
    for g, many in ((TREE, 260), (GARDEN, 150)):                                          # in the open it stays under the knee, in patches
        a, b, c, d = g.bounds
        for _ in range(many):
            p = V3(r.uniform(a, c), r.uniform(b, d))
            if SKY.contains(G.Point(p)) and g.contains(G.Point(p)) and noise(p[:1] * .45, p[1:] * .45, 8)[0] > .5: [put(p + r.normal(0, .25, 2), r.uniform(.10, .26), None, 5) for _ in range(3)]
    L = B.boundary
    for _ in range(44):
        q = L.interpolate(r.uniform(0, L.length)); c = V3(q.x, q.y)
        if SKY.contains(G.Point(c)) and (P.height(*c, under=.4) or 9) < GOR + .1: [put(c + r.normal(0, .30, 2), r.uniform(.34, .62), 'leaf', 5) for _ in range(int(r.integers(5, 12)))]
    print('tufts', n)
