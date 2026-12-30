"""Two hundred years of growth: ivy on the walls and over every edge, grass and moss in the floors, trees where soil has gathered. The tree and the hanging leaves are the hill's."""
from city import *; import city
def frond(p, dn, o, L_, w, c, n_, r):
    """a hanging twig full of small leaves: a strip with a saw's edge"""
    s = V3(-o[2], 0, o[0]); m = max(3, min(7, int(L_ / (w * 1.5)) + 1)); V, C, F = [], [], []
    for k in range(m):
        t0 = k / m; t1 = (k + 1.45) / m; q = p + dn * L_ * t0 - V3(0, L_ * .10 * t0 ** 2, 0) + n_ * (.02 + .02 * (k % 2)); ww = w * (1.15 - .75 * t0) * r.uniform(.85, 1.15); z = q + dn * L_ * (t1 - t0); b_ = len(V); V += [q, q - s * ww + dn * L_ / m * .55 + n_ * .02, q + s * ww + dn * L_ / m * .55 + n_ * .02, z - s * ww * .30, z + s * ww * .34]; g = .72 + .5 * t0; C += [c * g * .8, c * g, c * g, c * g * 1.3, c * g * 1.3]; F += [(b_, b_ + 1, b_ + 3), (b_, b_ + 3, b_ + 4), (b_, b_ + 4, b_ + 2)]
    F = np.array(F); bag.add('leaf', np.array(V), np.tile(n_, (len(V), 1)), np.array(C), np.r_[F, F[:, ::-1]], False)
def tree(x, y, s, r, col='leaf', h=None, clear=2.65):
    """a straight clear trunk to over head height, then a big soft crown with strands hanging from it, none lower than 2.5 m"""
    h = P.height(x, y) if h is None else h; b = V3(x, h, y); a = r.uniform(0, 6.28); lean = V3(np.cos(a), 0, np.sin(a)); side = V3(-lean[2], 0, lean[0]); rt = .20 + .045 * s; low_ = b[1] + clear; H_ = max(3.7, 1.75 * s + 1.5, low_ - b[1] + 1.05 * s * .5 + .25); T = b + lean * .35 * s + V3(0, H_, 0)
    lathe('wood', b, [(rt + .16, -.6), (rt + .07, .04), (rt + .01, .4), (rt, 1.2), (rt * .92, 2.3), (0, 2.3)], C['bark'] * .9, None, 12); a_ = np.arange(12) * np.pi / 6; bag.hull([b + V3(np.cos(q) * (rt + .01), z, np.sin(q) * (rt + .01)) for q in a_ for z in (-.1, 2.25)])
    t = np.linspace(0, 1, 5)[:, None]; p = (b + V3(0, 2.2, 0)) + (T - b - V3(0, 2.2, 0)) * t + side * np.sin(t * 3.1) * .12 * s; tube('wood', p, np.interp(t[:, 0], [0, 1], [rt * .93, .13]), C['bark'] * .9, 10); w_ = np.interp(t[:, 0], [0, 1], [rt * .93, .13]); [bag.hull([m + V3(np.cos(q) * k, 0, np.sin(q) * k) for m, k in ((p[i], w_[i]), (p[i + 1], w_[i + 1])) for q in a_]) for i in range(4)]; R_ = 1.05 * s; cs = [T + V3(0, .35 * s, 0)] + [T + V3(np.cos(q) * R_ * .66, r.uniform(0, .3) * s, np.sin(q) * R_ * .66) for q in np.arange(5) * 1.256 + a]
    for i, c in enumerate(cs):
        e = R_ * (.70 if i == 0 else r.uniform(.46, .58)); d_ = unit(c - (T - V3(0, .3 * s, 0))); x_ = unit(np.cross(d_, V3(.3, .1, 1))); y_ = np.cross(d_, x_); O_ = [x_ * np.cos(v_) + y_ * np.sin(v_) for v_ in np.arange(8) * np.pi / 4]; q_ = [(T - V3(0, .3 * s, 0), .12 * s ** .5), ((T + c) / 2, .08), (c, .05)]; [bag.hull([m + o_ * w * .95 for m, w in ab for o_ in O_]) for ab in zip(q_, q_[1:])]; tube('wood', [T - V3(0, .3 * s, 0), (T + c) / 2, c], [.12 * s ** .5, .08, .05], C['bark'], 5); bag.on = True; ball('leaf', c, e * 1.0, C[col] * .8, int(r.integers(1e6)), .06, (12, 7), (1, .66, 1)); bag.on = False
        for el, m, l in ((1.25, 9, .45), (.95, 15, .5), (.6, 20, .6), (.25, 24, .8), (-.1, 24, 1.0), (-.35, 16, .8)):
            for k in range(m):
                q = 6.283 * (k + r.uniform(-.45, .45)) / m; o = V3(np.cos(q), 0, np.sin(q)); p = c + o * e * np.cos(el) * r.uniform(.94, 1.04) + V3(0, e * .66 * np.sin(el) + .03, 0); l_ = min(e * l * r.uniform(.6, 1.3) * (.8 if el < .1 else 1), max(p[1] - low_, .15)); frond(p, unit(o * max(np.sin(el), .04) * 1.1 - V3(0, 1, 0) * (np.cos(el) if el > 0 else 1)), o, l_, e * r.uniform(.075, .125), tint(C[col], r, .17), unit(o * np.cos(el) + V3(0, np.sin(el) + .25, 0)), r)
def ivy(p, n_, w, l, r, col='leaf2'):
    """leaves hanging over an edge: p a point on it, n_ outward"""
    A_x = unit(np.cross(n_, (0, 1, 0)))
    for k in range(int(w * 6)):
        x = r.uniform(-w/2, w/2); e = l * r.uniform(.25, 1) * (1 - (x / w * 1.6) ** 2 * .6); c = p + A_x * x + n_ * r.uniform(.05, .14) + V3(0, .1, 0); m = max(3, int(e / .16)); kk = tint(C[col], r, .14)
        for j in range(m): z = r.uniform(.12, .2) * (1.15 - .5 * j / m); q = c - V3(0, e * j / m, 0) + A_x * (.09 * (1 if j % 2 else -1) + r.normal() * .03) + n_ * .013 * ((j * 3 + k * 5) % 8); w_ = A_x * z * .75; V = np.array([q + V3(0, z * .5, 0) - n_ * .02, q - w_ + n_ * .04, q + w_ + n_ * .04, q - V3(0, z * 1.1, 0) + n_ * .02]); F = np.array([(0, 1, 2), (1, 3, 2)]); bag.add('leaf', V, np.tile(unit(n_ + V3(0, .6, 0)), (4, 1)), np.array([kk * .6, kk, kk, kk * 1.4]) * r.uniform(.8, 1.15), np.r_[F, F[:, ::-1]], False)

def noise(u, v, seed):
    """soft hills and hollows, 0 to 1"""
    r = np.random.default_rng(seed); k = r.normal(0, 1, (12, 2)); k = k / np.linalg.norm(k, axis=1)[:, None] * r.uniform(.35, 1.5, (12, 1)); return np.clip(.5 + np.sin(np.outer(u, k[:, 0]) + np.outer(v, k[:, 1]) + r.uniform(0, 6.3, 12)).sum(1) / 7.5, 0, 1)
def leaves(P_, N_, T_, r, size=.135, col='leaf2'):
    """many leaves at once, each lying nearly flat on the wall and pointing down: middles, wall normals, wall directions"""
    n = len(P_)
    if not n: return
    a = r.normal(0, .55, n); z = size * r.uniform(.7, 1.35, n); dn = -UP * np.cos(a)[:, None] + T_ * np.sin(a)[:, None]; sd = np.cross(N_, dn); lift = N_ * r.uniform(.02, .10, n)[:, None]; c0 = P_ + lift; k = r.uniform(.72, 1.35, n)[:, None] * np.where(r.random(n)[:, None] < .5, C[col], C['leaf'])
    V = np.stack([c0 - dn * z[:, None] * .6, c0 - sd * z[:, None] * .55 + N_ * .03, c0 + dn * z[:, None] + N_ * .03, c0 + sd * z[:, None] * .55 + N_ * .03], 1).reshape(-1, 3); i = np.arange(n)[:, None] * 4; m = N_ + UP * .5; m /= np.linalg.norm(m, axis=1)[:, None]; K = np.stack([k * .62, k, k * 1.25, k], 1).reshape(-1, 3); bag.add('leaf', V, np.repeat(m, 4, 0), K, np.r_[i + [0, 1, 2], i + [0, 2, 3]], False)
def wall(f, left, foot, r, much=1.):
    """ivy on a house front: thick under the roof and round the breaks, a few arms down to the street"""
    a, lo, c, hi = left.bounds; A_ = (c - a) * (hi - lo); n = int(A_ * 26); seed = int(r.integers(1e9))
    if n < 20 or r.random() > .86 * much: return
    u, v = r.uniform(a, c, n), r.uniform(max(lo, foot), hi, n); h = (v - foot) / max(hi - foot, 1); g = noise(u * 1.1, v * .55, seed); want = r.uniform(.50, .66) - (h - .62) * .34 + np.where(v < foot + 2.5, .13, 0); ok = (g > want) & shapely.contains_xy(left.buffer(-.05), u, v); u, v = u[ok], v[ok]; P_, N_, T_ = [], [], []
    for x, y in zip(u, v): t, nn = f.dirs(x) if isinstance(f, Bent) else (f.t, f.n); P_.append(T3(f.at(x), y)); N_.append(T3(nn, 0)); T_.append(T3(t, 0))
    leaves(np.array(P_).reshape(-1, 3), np.array(N_).reshape(-1, 3), np.array(T_).reshape(-1, 3), r)
    for _ in range(int((c - a) / 3)):                                              # the old stems that carry it
        x = r.uniform(a + .2, c - .2); y1 = foot + r.uniform(.5, .95) * (hi - foot); L = [f.at(np.clip(x + np.sin(q * 1.3 + x) * .3, a, c), .02) for q in range(5)]; Y_ = np.linspace(foot, y1, 5); all(left.contains(G.Point(x, y)) for y in np.arange(foot + .5, y1 + .3, .5)) and noise(np.array([x * 1.1]), np.array([y1 * .55]), seed)[0] > .5 and tube('wood', [T3(q, y) for q, y in zip(L, Y_)], [.045, .04, .03, .022, .012], C['bark'], 5)
def edge(p, q, h, n, l, r, thick=1.):
    """leaves hanging over an edge between two places"""
    L = np.hypot(*(q - p)); x = 0
    while x < L:
        w = r.uniform(.7, 2.2)
        if r.random() < .55 * thick: ivy(T3(p + (q - p) * min(1, (x + w / 2) / L), h), T3(n, 0), w, l * r.uniform(.5, 1.2), r)
        x += w
def tuft(p, h, r, n=7, col='leaf2', wide=.05):
    """long soft blades bending out from one root"""
    for _ in range(n):
        a = r.uniform(0, 6.28); l = h * r.uniform(.65, 1.15); o = V3(np.cos(a), 0, np.sin(a)); w = V3(-o[2], 0, o[0]) * .024 * (1 + l); b = np.asarray(p, float) + o * r.uniform(.0, wide) - UP * .02; t = np.linspace(0, 1, 4); V = np.concatenate([[b + o * l * .5 * q ** 1.7 + UP * l * (q - .2 * q * q) + w * e * (1 - q * .95) for e in (-1, 1)] for q in t]); i = np.arange(3) * 2; c = tint(C[col], r, .18); bag.add('leaf', V, np.tile(unit(UP + o * .4), (8, 1)), np.repeat([c * .6, c * .85, c, c * 1.25], 2, 0), np.r_[np.c_[i, i + 1, i + 3], np.c_[i, i + 3, i + 2]], False)
STREETS = lambda: shapely.unary_union([P._p(OPEN), GALLERY])
def trees():
    """in what still holds earth, on the roofs where it has blown together, and out of the broken rooms, towards the light"""
    r = rng('trees'); used = []; H = {b['i']: b for b in BUILD}; S = STREETS()
    for t in THINGS:
        if t['kind'] == 'planter' and (np.hypot(*(V3(*t['at']) - V3(-67.6, -2.2))) < 1 or np.hypot(*(V3(*t['at']) - V3(-41, -33.86))) < 1 or abs(np.hypot(*t['at']) - 24.6) < .3): q = V3(*t['at']); tree(*q, 1.75, r, 'leaf2', ground(q) + 1.08, 2.4); used.append(q)
    for b in sorted(BITES, key=lambda b: -b['p'].area)[:6]:
        f = b['f']; u = sum(b['u']) / 2 + r.uniform(-.6, .6); q = f.at(np.clip(u, f.g.bounds[0] + .8, f.g.bounds[2] - .8), -1.2)
        if b['p'].contains(G.Point(q).buffer(.35)) and all(np.hypot(*(q - k)) > 9 for k in used) and abs((P.height(*q) or 0) - b['y']) < .1: tree(*q, r.uniform(1.05, 1.45), r, 'leaf' if r.random() < .5 else 'leaf2', b['y']); used.append(q)
    for b in BUILD:
        rim = b['p'].buffer(-1.5)
        for _ in range(40):
            if rim.is_empty: break
            x0, y0, x1, y1 = rim.bounds; q = V3(r.uniform(x0, x1), r.uniform(y0, y1)); pt = G.Point(q)
            if rim.contains(pt) and S.distance(pt) < 3.2 and q[0] < -3 and all(np.hypot(*(q - k)) > 13 for k in used) and abs((P.height(*q) or 0) - b['h']) < .05 and all(k['p'].distance(pt) > 1 for k in BITES): tree(*q, r.uniform(1.7, 2.7), r, 'leaf' if r.random() < .5 else 'leaf2', b['h']); used.append(q); break
    print('trees', len(used), [tuple(q.round(1)) for q in used])
def arc(a0, a1, rad_, h, out, l, r, thick=1.):
    A_ = np.linspace(a0, a1, max(2, int(abs(a1 - a0) * rad_ / 57 / 2.2)))
    for a, b in zip(A_, A_[1:]): p, q = V3(*rad(a, rad_)), V3(*rad(b, rad_)); edge(p, q, h, unit((p + q) / 2) * out, l, r, thick)
def hanging():
    """over the edges of what is broken or bridges a street: never lower than 2.5 m where one walks beneath"""
    r = rng('hanging'); arc(181, 203.5, 33.0, GAL + 1.05, -1, 1.7, r, .9); arc(103.5, 115, 20.98, MID + 3.62, -1, 1.1, r); arc(246, 256.5, 20.98, MID + 3.62, -1, 1.1, r); arc(116, 170, 21.0, MID + 1.08, -1, 2.0, r, .55); arc(190, 244, 21.0, MID + 1.08, -1, 2.0, r, .55)
    for f, d in ((RN, N3), (RS, S3)):
        for e, dd in ((-1, d + .3), (1, d + 1.4)): q, t = f.side(dd, 0); m = V3(-t[1], t[0]); edge(q - m * 5.2, q + m * 5.2, 6.42, t * e, 1.25, r)
    for x, e in ((-64.6, -1), (-63.6, 1)): edge(V3(x, -6.5), V3(x, 1.8), 6.42, V3(e, 0), 1.25, r)
    edge(V3(-5.4, -29.6), V3(-.1, -29.6), 7.04, V3(0, 1), 1.1, r, .8); edge(V3(-5.4, -33.8), V3(-5.4, -29.6), 7.04, V3(-1, 0), 1.7, r, 1.2)     # the picture house
    x0, y0, x1, y1 = WELL.bounds                                                    # light falls in here, so everything reaches down for it
    for p, q, n in (((x0, y0), (x1, y0), (0, 1)), ((x1, y1), (x0, y1), (0, -1)), ((x0, y1), (x0, y0), (1, 0)), ((x1, y0), (x1, y1), (-1, 0))): [edge(V3(*p), V3(*q), ROOF + h, V3(*n), 1.5, r, 1.3) for h in (.1, 2.2)]
    for f in fronts():                                                              # over the broken edges, and from the balconies
        a, lo, c, hi = f.g.bounds
        if f.at((a + c) / 2)[0] > -.3: continue
        if f.side == 'facade' and f.tag.startswith('house') and not f.inner:
            for x0, x1, h in tops(f.g):
                k = (lambda x: f.dirs(x)[1]) if isinstance(f, Bent) else (lambda x: f.n)
                x = x0
                while x < x1 - .4:
                    w = min(r.uniform(.8, 2.4), x1 - x); m = x + w / 2; g = max([q for o in (.3, 1.2) for e in (x, m, x + w) for q in [P.height(*f.at(e, o), under=h - .5)] if q is not None], default=None)
                    if g is not None and h - g > 4.2 and r.random() < (.62 if h < H_top(f) - .4 else .34): ivy(T3(f.at(m), h + .05), T3(k(m), 0), w, min(r.uniform(.9, 3.6), h - g - 2.6), r)
                    x += w
        elif f.side == 'balcony' and c - a > 1 and r.random() < .8: ivy(T3(f.at((a + c) / 2), hi + .02), T3(f.n, 0), c - a, .9, r)
    for a in np.arange(92, 268, 9): r.random() < .5 and ivy(T3(V3(*rad(a, TANK[0] + .16)), TANK[1] + .1), T3(V3(*rad(a, 1)), 0), 1.3, r.uniform(.6, 1.6), r)
def H_top(f): return next((b['h'] for b in BUILD if f'house{b["i"]}' == f.tag), 0)
def growing():
    """in every joint and along every foot of a wall: grass; in the shallow water: reeds and leaves lying on it"""
    r = rng('growing'); n = 0; doors = [V3(*d['face']) for q in DOORS for d in q['doors']]; clear = shapely.unary_union([G.LineString([f.pt(s) for s in np.arange(0, f.cum[-1], 1.)]).buffer(2.3) for f in (RN, RS)] + [G.box(a[0] - w / 2, min(a[1], b[1]), a[0] + w / 2, max(a[1], b[1])) for a, _, b, _, w in STAIRS])
    def put(p, h, tall):
        nonlocal n
        if h is None or p[0] > .1 or clear.contains(G.Point(p)) or any(np.hypot(*(d - p)) < 1.5 for d in doors): return
        tuft(T3(p, h), tall, r, int(r.integers(4, 8)), 'leaf2' if r.random() < .6 else 'leaf', .10); n += 1
    for f in fronts():
        if f.side in ('thing', 'inner', 'balcony', 'train', 'tower') or f.g.area < 1.5: continue
        a, lo, c, hi = f.g.bounds; seed = int(r.integers(1e9)); dark = roofed(f)
        for u in np.arange(a + .1, c, .24):
            if r.random() > (.15 if dark else 1.) * 1.5 * (noise(np.array([u * 1.6]), np.zeros(1), seed)[0] - .16): continue
            p = f.at(u, r.uniform(.03, .30)); h = P.height(*p, under=lo + 3.4)
            if h is not None and not f.g.intersection(G.LineString([(u, -20), (u, h + .3)])).is_empty and h > LOW + .2: put(p, h, r.uniform(.12, .42))
    for t in THINGS:                                                                # round what has not moved for two centuries
        L = t['p'].buffer(.10).exterior
        for d in np.arange(0, L.length, .3): q = L.interpolate(d); r.random() < .42 and put(V3(q.x, q.y), P.height(q.x, q.y, under=ground(t['at']) + 1.2), r.uniform(.10, .34)) if P.height(q.x, q.y, under=ground(t['at']) + 1.) is not None and P.height(q.x, q.y, under=ground(t['at']) + 1.) < ground(t['at']) + .6 else None
    near = shapely.unary_union([b['p'] for b in BUILD]).buffer(1.98, join_style='mitre').boundary.intersection(P._p(OPEN).buffer(-.3))   # along the kerb
    for g in shapely.get_parts(near):
        for d in np.arange(0, g.length, .34): q = g.interpolate(d); p = V3(q.x, q.y) + r.normal(0, .05, 2); p[0] < 0 and r.random() < .34 and put(p, P.height(*p), r.uniform(.07, .20))
    wet = BASIN.difference(U(ISLE, BRIDGE)).intersection(HALF).buffer(-.5); edge_ = wet.boundary
    for k in range(26):                                                            # reeds in clumps under the quay, and pads on the water before them
        q = edge_.interpolate(r.uniform(0, edge_.length)); c = V3(q.x, q.y)
        if c[0] > -1 or abs((P.height(*c) or 9) - LOW) > .05: continue
        for _ in range(int(r.integers(5, 13))): p = c + r.normal(0, .42, 2); h = P.height(*p); h is not None and abs(h - LOW) < .05 and tuft(T3(p, LOW + .06), r.uniform(.30, .52), r, 5, 'leaf', .05)
        for _ in range(int(r.integers(6, 16))):
            p = c + r.normal(0, 1.1, 2); h = P.height(*p); z = r.uniform(.10, .24); a0 = r.uniform(0, 6.28)
            if h is None or abs(h - LOW) > .05 or p[0] > -.3: continue
            a = a0 + np.linspace(.18, 6.1, 9); V = np.r_[[T3(p, LOW + .115)], np.c_[p[0] + z * np.cos(a), np.full(9, LOW + .118), p[1] + z * np.sin(a)]]; i = np.arange(1, 9); cc = tint(C['leaf2'], r, .15); bag.add('leaf', V, np.tile(UP, (10, 1)), np.r_[[cc * .7], np.tile(cc, (9, 1))], np.c_[np.zeros(8, int), i + 1, i], False)
    print('tufts', n)
