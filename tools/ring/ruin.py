"""Two hundred years of falling down: rooms torn open, what is left of the storeys above, the holes in the water tower, and the rubble below all of it.
What lies about is to look at, not to hide behind: nothing here is touched, so nothing of it is higher than a knee, and it keeps to the walls and off the carts' ways."""
from city import *
def chunk(mat, c, s, R, col, r):
    """a broken piece: a block whose corners have all gone their own way"""
    q = np.array([(x, y, z) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)], float) * (1 - r.uniform(0, .42, (8, 3))) * s @ R.T + c; F = np.array([(0, 1, 3), (0, 3, 2), (4, 6, 7), (4, 7, 5), (0, 4, 5), (0, 5, 1), (2, 3, 7), (2, 7, 6), (0, 2, 6), (0, 6, 4), (1, 5, 7), (1, 7, 3)])
    V = q[F.ravel()]; n = np.cross(V[1::3] - V[0::3], V[2::3] - V[0::3]); m = V.reshape(-1, 3, 3).mean(1) - c; f = (n * m).sum(1) < 0; F = np.arange(36).reshape(-1, 3); F[f] = F[f][:, ::-1]; n[f] *= -1; bag.add(mat, V, np.repeat(n / np.linalg.norm(n, axis=1, keepdims=True).clip(1e-9), 3, 0), col, F, False, True)
STUFF = [('brick', 'brick', .46), ('concrete', 'deck', .30), ('concrete', 'stone', .14), ('brick', 'brick2', .10)]
def clear_():
    """where nothing lies: the carts' ways, the stairs, before the doors"""
    global _CLEAR
    if '_CLEAR' not in globals(): _CLEAR = shapely.unary_union([G.LineString([f.pt(s) for s in np.arange(0, f.cum[-1], 1.)]).buffer(2.9) for f in (RN, RS)] + [G.box(a[0] - w / 2, min(a[1], b[1]), a[0] + w / 2, max(a[1], b[1])) for a, _, b, _, w in STAIRS] + [G.Point(d['face']).buffer(1.9) for q in DOORS for d in q['doors']] + [t['p'].buffer(.02) for t in THINGS]); shapely.prepare(_CLEAR)
    return _CLEAR
def heap(p, t, n, w, d, h, r, top=None):
    """rubble that has slid down a wall: at p on its foot, w wide along t, d out along n, h high at the wall, where the last of it lies loose"""
    p, t, n = V3(*p), V3(*t), V3(*n); y0 = P.height(*(p + n * .35), under=top); C_ = clear_(); k = int(w * d * 24)
    if y0 is None: return
    for i in range(k):
        u, v = r.normal(0, .27) * w, abs(r.normal(0, .42)) * d + .04; q = p + t * u + n * v
        if q[0] > -.1 or C_.contains(G.Point(q)): continue
        y = P.height(*q, under=y0 + .5)
        if y is None or abs(y - y0) > .45: continue
        lift = h * max(0, 1 - v / d) * max(0, 1 - (abs(u) / (w * .62)) ** 2); s = r.uniform(.04, .15) * (1.6 if r.random() < .15 else 1) * V3(1.25, .7, 1); mat, c, _ = STUFF[np.searchsorted(np.cumsum([q[2] for q in STUFF]), r.random() * .999)]; chunk(mat, T3(q, y + lift * r.uniform(.35, 1) + s[1] * .5), s, axes(*(r.uniform(0, 360), *r.normal(0, 24, 2))), tint(C[c], r, .16), r)
    for _ in range(max(1, int(w * .9))):                                            # a few big pieces against the wall itself
        u = r.uniform(-.42, .42) * w; q = p + t * u + n * r.uniform(.10, .26); y = P.height(*q, under=y0 + .5)
        if q[0] > -.1 or C_.contains(G.Point(q)) or y is None or abs(y - y0) > .45: continue
        s = V3(r.uniform(.22, .48), r.uniform(.16, .30), r.uniform(.05, .08)); R = np.stack([T3(t, 0), UP, T3(n, 0)], 1) @ axes(r.normal() * 9, r.normal() * 14, -r.uniform(14, 34)); chunk('concrete' if r.random() < .5 else 'plasterB', T3(q, y + s[1] * .75), s, R, C['deck'] if r.random() < .5 else np.ones(3) * .44, r)
        if r.random() < .5: e = T3(q, y + s[1] * 1.5); tube('metal', [e, e + UP * .18 + T3(t, 0) * r.normal() * .1, e + UP * .30 + T3(n, 0) * r.uniform(.05, .2) + T3(t, 0) * r.normal() * .2], .009, C['rust'], 4)
def lump(p, t, n, r, top=None):
    """a piece of a front that fell flat and broke: plaster on one side, brick through and through"""
    p, t, n = V3(*p), V3(*t), V3(*n); w, d = r.uniform(.5, 1.05), r.uniform(.35, .65); q = p + n * (d + .12); y = P.height(*q, under=top); C_ = clear_()
    if y is None or q[0] > -1 or C_.intersects(G.Point(q).buffer(max(w, d))) or any(abs((P.height(*(q + t * a * w + n * b * d), under=y + .6) or 9) - y) > .22 for a in (-1, 1) for b in (-1, 1)): return False
    R = np.stack([T3(t, 0), UP, T3(n, 0)], 1) @ axes(r.normal() * 16, r.normal() * 3, r.uniform(4, 11)); c = T3(q, y + .20 + d * .06); slab(('plasterA', 'plasterB', 'plasterC')[int(r.integers(3))] if r.random() < .7 else 'brick', rough_(-w, w, -d, d, r, .22, .3), c, R[:, 0], R[:, 2], R[:, 1], .24, np.ones(3) * .44, tint(C['brick'], r)); return True
def trash(p, h, r):
    """what people left: paper, tins, bottles, a box gone soft"""
    k = r.random(); a = r.uniform(0, 360)
    if k < .5: cbox('paper', T3(p, h + .012), (r.uniform(.07, .15), .004, r.uniform(.10, .20)), axes(a, r.normal() * 3, r.normal() * 3), tint(C['paper'], r, .2), .002)
    elif k < .72: lathe('metal', T3(p, h + .034), [(0, -.06), (.034, -.06), (.034, .06), (0, .06)], tint(C[('steel', 'rust', 'red', 'teal')[int(r.integers(4))]], r, .2), axes(a, 0, 90), 7)
    elif k < .86: lathe('glass', T3(p, h + .034), [(0, -.11), (.035, -.11), (.036, .04), (.014, .08), (.014, .13), (0, .13)], C['glass2'] * r.uniform(.7, 1.3), axes(a, 0, 88), 7)
    elif k < .95: cbox('wood', T3(p, h + .02), (r.uniform(.3, .7), .018, r.uniform(.04, .07)), axes(a, r.normal() * 3), tint(C['wood'], r, .2), .006)
    else: cbox('paper', T3(p, h + .10), (.17, .10, .13), axes(a, r.normal() * 7, r.normal() * 7), C['wood'] * 1.5, .02, .02)
SPOTS = [((-37.5, -1.19), (0.975, 0.221), (0.221, -0.975), 2.4), ((-38.48, -2.5), (0, 1), (1, 0), 2.0)]      # the designer's: the corner of the gallery
def rubble():
    r = rng('rubble'); F = [f for f in fronts() if f.side in ('facade', 'quay', 'inner', 'gate') and f.g.area > 3]; n = 0; far_ = []
    for b in BITES + HOLES:                                                         # under every break, on the street and on the floor that broke
        f = b['f']; u = sum(b['u']) / 2; w = b['u'][1] - b['u'][0]; q = f.at(u, .02); foot = P.height(*f.at(u, .4), under=b['y'] - 1); t, m = dirs_(f, u); heap(q, t, m, min(w * 1.05, 8), 1.55, .46, r, b['y'] - 1); far_.append(q); n += 1; [lump(f.at(u + z * w * .3 + r.normal() * .3, r.uniform(.1, .5)), t, m, r, b['y'] - 1) for z in (-1, 1) if r.random() < .8]; abs(b['d'] - 3.1) > 1e-6 and heap(f.at(u, -b['d'] + .25), t, m, w * .7, b['d'] * .7, .42, r, b['y'] + .6)
    for f in F:                                                                     # and wherever else a wall has shed
        a, lo, c, hi = f.g.bounds
        if f.side == 'quay' or f.inner or c - a < 2: continue
        for u in np.arange(a + 1.2, c - .8, 3.1):
            q = f.at(u + r.normal() * .5, .02); h = P.height(*f.at(u, .4), under=lo + 3.6)
            if r.random() > .62 or q[0] > -.5 or h is None or any(np.hypot(*(q - k)) < 2.6 for k in far_): continue
            heap(q, *dirs_(f, u), r.uniform(1.2, 3.4), r.uniform(.6, 1.2), r.uniform(.12, .32), r, lo + 3.6); far_.append(q); n += 1
    for p, t, m, w in SPOTS:
        heap(p, t, m, w, 1.15, .42, r)
        for _ in range(22): q = V3(*p) + V3(*t) * r.uniform(-.5, .5) * w + V3(*m) * (abs(r.normal()) * .75 + .1); h = P.height(*q); h is not None and abs(h - GAL) < .2 and trash(q, h, r)
    for f in F:                                                                     # what the wind has swept against the walls
        a, lo, c, hi = f.g.bounds
        if f.inner: continue
        for u in np.arange(a + .4, c - .4, 1.3):
            p = f.at(u, abs(r.normal()) * .45 + .12); h = P.height(*p, under=lo + 3.6)
            if r.random() < .34 and p[0] < -.2 and h is not None and not clear_().contains(G.Point(p)) and h > LOW + .2: trash(p, h, r)
    print('heaps', n)
# ---- the houses ------------------------------------------------------------------------------------------------------------------------
def rough_(x0, x1, y0, y1, r, bite=.34, step=.42):
    """the outline of a hole that nobody cut: within the box, bitten in from all its sides, by hands' breadths and by finger's breadths"""
    p = []
    for a, b, n in (((x0, y0), (x1, y0), (0, 1)), ((x1, y0), (x1, y1), (-1, 0)), ((x1, y1), (x0, y1), (0, -1)), ((x0, y1), (x0, y0), (1, 0))):
        a, b, n = V3(*a), V3(*b), V3(*n); L = np.hypot(*(b - a)); m = max(3, int(L / step)); e = np.r_[r.uniform(.15, 1, m + 1)] * bite * (1.15 - .75 * np.sin(np.linspace(0, np.pi, m + 1))); k = max(1, int(step / .13)) * m; t = (np.arange(k) + .5) / k; q = np.interp(t * m, np.arange(m + 1), e) + r.normal(0, .055, k) * min(1, bite * 3)
        p += [a + (b - a) * (z + r.uniform(-.3, .3) / k) + n * max(w, .002) for z, w in zip(t, q)]
    g = G.Polygon(p).buffer(0); return max(shapely.get_parts(g), key=lambda k: k.area)
def dirs_(f, u): return f.dirs(u) if isinstance(f, Bent) else (f.t, f.n)
def torn():
    """in the corners of a room without a front hangs what is left of that front; along a break that goes up to the roof its bricks stand out like teeth"""
    r = rng('torn')
    for b in HOLES:
        f = b['f']; (u0, u1), y0, y1 = b['u'], b['y'], b['top']; left = G.box(u0, y0, u1, y1).difference(rough_(u0, u1, y0 - .3, y1, r))
        for o, g in pieces(f, left):
            for q in shapely.get_parts(g):
                if q.geom_type == 'Polygon' and q.area > .01: slab('brick', q, o.p(0, 0, -.005), o.R[:, 0], UP, o.R[:, 2], .28, tint(C['brick'], r, .06), C['brick2'], back=True)
    for b in BITES:
        f = b['f']
        for u, s in ((b['u'][0], 1), (b['u'][1], -1)):
            if (P.height(*f.at(u - s * .25, -.3)) or 0) < b['y'] + 1: continue
            top = min(b['top'], P.height(*f.at(u - s * .25, -.3))); y = b['y']; o = across(f, u, .1)
            while y < top - .2: h = r.uniform(.22, .5); w = r.uniform(.04, .55) * (.5 + .5 * (y < top - 1.5)); o.box('brick', u + s * (w / 2 - .06), y + h / 2, -.15, w + .12, h - .01, .27, tint(C['brick'], r), .02, rough=.015); y += h
def floors_():
    """the edges of broken floors: iron out of them, and a piece that hangs from it"""
    r = rng('floors')
    for b in BITES + HOLES:
        f = b['f']; (u0, u1), y = b['u'], b['y']; w = u1 - u0; o = across(f, (u0 + u1) / 2, min(w, 1.)); d = b['d']
        for u in np.arange(u0 + .3, u1 - .2, .34):
            if r.random() < .42: o = across(f, u, .2); a = o.p(u, y - .12, -.05); tube('metal', [a, a + o.R[:, 2] * r.uniform(.15, .3), a + o.R[:, 2] * r.uniform(.3, .5) - UP * r.uniform(.05, .45) + o.R[:, 0] * r.normal() * .12], .012, C['rust'], 4)
        for x in np.arange(u0 + .05, u1 - .1, 1.3): e = min(1.3, u1 - x) - .02; r.random() < .8 and across(f, x + e / 2, e).box('concrete', x + e / 2, y - .14, -.02, e, .24, .10, tint(C['deck'], r), .02, rough=.02)      # one sees how thick the floor was
        if w > 3.2 and b['top'] - y > 3.6 and d > 2.4:                                # a floor from above, down at one end
            x = r.uniform(u0 + 1.2, u1 - 1.2); o = across(f, x, .4); a, e = o.p(x, y + 2.7, -d + .15), o.p(x + r.normal() * .3, y + .10, -r.uniform(.5, 1.0)); beam('concrete', a, e, r.uniform(1.0, 1.7), .17, C['deck'], .02, .03, r=r); m = unit(e - a)
            for k in (-.4, 0, .4): tube('metal', [e + o.R[:, 0] * k, e + o.R[:, 0] * k + m * .3, e + o.R[:, 0] * k + m * .45 + UP * r.uniform(-.1, .2)], .012, C['rust'], 4)
def stands():
    """where the top storey fell in, its front wall still stands here and there: the places, the same for all who ask"""
    global _ST
    if '_ST' in globals(): return _ST
    r = rng('standing'); _ST = []; H = {b['i']: b for b in BUILD}
    for f in sorted(fronts(), key=lambda f: (-round(f.g.area, 2), *f.at(f.g.bounds[0]).round(2))):
        if f.side != 'facade' or not f.tag.startswith('house') or f.inner or below(f): continue
        b = H[int(f.tag[5:])]
        for x0, x1, h in tops(f.g):
            if h < b['h'] - .05 or x1 - x0 < 2.6 or f.at((x0 + x1) / 2)[0] > -2.5: continue
            w = min(r.uniform(3.2, 7.5), x1 - x0); u0 = x0 if r.random() < .5 else x1 - w; q = f.at(u0 + w / 2)
            if r.random() < .75 and all(np.hypot(*(q - k['mid'])) > 9 for k in _ST): _ST.append(dict(f=f, b=b, u0=u0, w=w, h=h, mid=q))
    return _ST
def pieces(f, g):
    """a shape on a front, laid on each of its flat pieces"""
    if not isinstance(f, Bent): return [(On(f.o, 0, f.t, f.n), h) for h in shapely.get_parts(g) if h.geom_type == 'Polygon' and h.area > .003]
    return [(On(q.at(a - u0), 0, q.t, q.n), h) for u0, u1, q, a in f.k for h in shapely.get_parts(g.intersection(G.box(u0, -99, u1, 99))) if h.geom_type == 'Polygon' and h.area > .003]
def standing():
    """walls with the sky in their windows"""
    r = rng('walls')
    for s in stands():
        f, b, u0, w, h = s['f'], s['b'], s['u0'], s['w'], s['h']; S = style(b['i']); a, lo, c, hi = f.g.bounds; m = max(5, int(w / .42)); X = np.linspace(u0, u0 + w, m + 1); peak = r.uniform(.1, .9); Y = np.clip(3.4 - 2.9 * abs(np.linspace(0, 1, m + 1) - peak) ** 1.2 * r.uniform(.9, 1.5) + r.normal(0, .22, m + 1), .15, 3.6); g = G.Polygon([(X[0], h - .02)] + [v for i in range(m) for v in ((X[i], h + Y[i]), (X[i + 1], h + Y[i]))] + [(X[-1], h - .02)]).buffer(0)
        bay = (c - a) / max(1, int(round((c - a) / S['w']))); ww = min({'tall': 1.05, 'plain': 1.15, 'arched': 1.15, 'wide': 1.6}[S['kind']], bay - .7)
        for i in range(24):
            k = opening(S['kind'], a + bay * (i + .5), h + .85, ww, 1.55)
            if u0 + .3 < k.bounds[0] and k.bounds[2] < u0 + w - .3: g = g.difference(k)
        off = r.uniform(-.7, .7); worn = rough_(u0 - .2, u0 + w + .2, h + .5 + r.uniform(0, .9), h + 4.5, r, .5, .4)
        for q in shapely.get_parts(g):
            if q.geom_type != 'Polygon' or q.area < .12 or q.bounds[1] > h + .1: continue
            for o, z in pieces(f, q):
                at = lambda p, o=o: o.p(0, 0, -.33) + p[:, :1] * o.R[:, 0] + p[:, 1:] * UP; O = o.p(0, 0, -.02); slab('brick', z, O, o.R[:, 0], UP, o.R[:, 2], .31, C['brick'], C['brick2'], solid=True); z2 = z.difference(worn); z2.is_empty or sheet(S['paint'], z2.buffer(-.02), lambda p, o=o: o.p(0, 0, -.004) + p[:, :1] * o.R[:, 0] + p[:, 1:] * UP, o.R[:, 2], np.ones(3) * S['v']); sheet('brick', z, at, -o.R[:, 2], C['brick2'])
        o = across(f, u0 + w * peak, .4); beam('wood', o.p(u0 + w * peak, h + 1.9, -.4), o.p(u0 + w * peak + off, h + .06, -2.8), .16, .2, C['wood2'], .02)
    print('walls standing', len(stands()))
# ---- the water tower ---------------------------------------------------------------------------------------------------------------------
TORN = [(7.0, 19.2, 4.0, 3.3), (17.9, 17.0, 2.3, 1.75), (22.9, 18.9, 1.5, 1.7), (12.9, 15.0, .9, .7), (2.0, 15.7, 1.55, 1.2), (25.3, 15.0, .75, .85), (14.4, 19.0, .35, .3), (15.4, 18.0, .2, .2), (20.4, 14.8, .4, .3), (10.9, 14.6, .22, .2)]      # metres round the tank and up, half sizes
def tank():
    """riveted plates, some gone: one looks through it at the sky"""
    R0, y0, y1 = TANK; r = rng('tank'); L = np.pi * R0; c = C['rust2'] * 1.25
    def hole(s, y, a, b): q = np.linspace(0, 2 * np.pi, max(7, int(6 * (a + b))) + 1)[:-1]; k = r.uniform(.74, 1.16, len(q)); return G.Polygon(np.c_[s + a * np.cos(q) * k, y + b * np.sin(q) * k]).buffer(0)
    H = [hole(*q) for q in TORN]; gone = shapely.unary_union(H); step = L / 36
    def at(p, rad_): a = np.pi / 2 + p[:, 0] / R0; return np.c_[np.cos(a) * rad_, p[:, 1], np.sin(a) * rad_], np.c_[np.cos(a), 0 * a, np.sin(a)]
    def put(g, rad_, col, sg=1, mat='metal'):
        for p in shapely.get_parts(g):
            if p.geom_type != 'Polygon' or p.area < 1e-4: continue
            for i in range(int(p.bounds[0] / step), int(p.bounds[2] / step) + 1):
                q = p.intersection(G.box(i * step, -9, (i + 1) * step, 99)); T = tri2(q)
                if not len(T): continue
                V, N = at(T.reshape(-1, 2), rad_); F = np.arange(len(V)).reshape(-1, 3); k = (np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]) * N[F[:, 0]]).sum(1) * sg < 0; F[k] = F[k][:, ::-1]; bag.add(mat, V, N * sg, col, F, False, True)
    sheet_ = G.box(0, y0, L, y1).difference(gone); put(sheet_, R0, c * .8); put(sheet_, R0 - .05, c * .62, -1)
    for i in range(18):
        for j in range(3): h0 = y0 + (y1 - y0) * j / 3; k = tint(c if r.random() < .75 else C['iron'] * 1.2, r, .12, .04); r.random() < .93 and put(G.box(i * L / 18 + .03, h0 + .04, (i + 1) * L / 18 - .03, h0 + (y1 - y0) / 3 - .04).difference(gone.buffer(.05)), R0 + .025, k)
    for g in shapely.get_parts(gone.intersection(G.box(0, y0, L, y1))):                                # its torn edge, and plate bent outwards along it
        e = np.array(G.polygon.orient(g).exterior.coords)
        for a, b in zip(e, e[1:]):
            if min(a[1], b[1]) > y1 - .02: continue
            q = np.array([a, b]); A_, N = at(q, R0 - .05); B_, _ = at(q, R0 + .025); bag.add('metal', np.r_[A_, B_], np.r_[N, N], C['rust'], np.array([(0, 1, 3), (0, 3, 2), (0, 3, 1), (0, 2, 3)]), False)
            l = np.hypot(*(b - a))
            if l > .28 and r.random() < .5: m = (a + b) / 2; ins = np.array(g.centroid.coords[0]) - m; ins = ins / max(np.hypot(*ins), .01) * min(.7, l * r.uniform(.5, .9)); T_, N2 = at((m + ins * r.uniform(.3, .8))[None], R0 + r.uniform(.2, .6)); V = np.r_[B_, T_]; n = unit(np.cross(V[1] - V[0], V[2] - V[0])); bag.add('metal', V, np.tile(n, (3, 1)), tint(C['rust'], r), np.array([(0, 1, 2)]), False); bag.add('metal', V, np.tile(-n, (3, 1)), tint(C['rust2'], r), np.array([(0, 2, 1)]), False)
    for y, w in ((y0, .16), (y0 + (y1 - y0) / 3, .07), (y0 + (y1 - y0) * 2 / 3, .07), (y1, .16)):      # the hoops, broken where the big hole is
        for i in range(36):
            if gone.contains(G.Point((i + .5) * step, min(y, y1 - .05))): continue
            lathe('metal', (0, 0, 0), [(R0, y - w), (R0 + w, y - w), (R0 + w, y + w), (R0, y + w)], C['iron'], None, 1, 90 + i * 5, 95 + i * 5)
    lathe('metal', (0, 0, 0), [(0, y0 - 1.0), (R0 * .55, y0 - .7), (R0, y0 + .02)], c * .7, None, 20, 90, 270)      # its belly, from below and from within
    lathe('metal', (0, 0, 0), [(R0 - .05, y0 + .04), (R0 * .55, y0 - .66), (0, y0 - .96)], c * .5, None, 20, 90, 270)
    prof = [(R0 + .3, y1 + .1), (R0 * .75, y1 + 1.2), (R0 * .5, y1 + 2.2), (.6, y1 + 3.0), (0, y1 + 3.4)]          # the roof: sheets on rafters, the ones over the hole long gone
    for i in range(20):
        a = 90 + i * 9; s = np.radians(i * 9 + 4.5) * R0
        for j, (p, q) in enumerate(zip(prof, prof[1:])):
            if abs(s - TORN[0][0]) < 4.4 - j * .5 or abs(s - TORN[2][0]) < 2.4 - j * .5 or r.random() < .34: continue
            k = tint(C['iron'], r, .10); lathe('metal', (0, 0, 0), [p, q], k, None, 1, a, a + 9); lathe('metal', (0, 0, 0), [(q[0], q[1] - .04), (p[0], p[1] - .04)], C['iron2'] * .7, None, 1, a, a + 9)
        if i % 2 == 0: z = np.radians(a); d = V3(np.cos(z), 0, np.sin(z)); [beam('metal', d * p[0] * .99 + UP * (p[1] - .12), d * q[0] + UP * (q[1] - .12), .09, .14, C['iron2'], .01) for p, q in zip(prof[:3], prof[1:4])]
# ---- the station's maps --------------------------------------------------------------------------------------------------------------------
GLYPH = dict(M='00 04 22 44 40', E='40 00 04 44|02 32', T='04 44|24 20', R='00 04 34 43 32 02|22 40', O='10 01 03 14 34 43 41 30 10', D='00 04 24 42 41 30 00', A='00 24 40|11 31', N='00 04 40 44')
def write(o, s, x, y, h, z, col, thick=.13):
    for ch in s:
        for l in GLYPH[ch].split('|'):
            p = [V3(int(q[0]) * .19, int(q[1]) * .25) * h + [x, y] for q in l.split()]; o.flat('white', G.LineString(p).buffer(h * thick / 2, cap_style='flat', join_style='mitre'), z, col)
        x += h * 1.02
    return x
def maps():
    """the net as it was, on two boards on the platform: five lines, the ring in the middle, damp, torn, half of it bleached away"""
    lines_ = [('red', [(-.95, .34), (-.55, .34), (-.36, .16), (-.36, -.10), (-.14, -.32), (.60, -.32)]), ('teal', [(-.80, -.40), (-.52, -.12), (.10, -.12), (.42, .20), (.95, .20)]), ('leaf2', [(-.40, .44), (-.10, .14), (-.10, -.44)]), ('wood', [(.30, .44), (.30, .02), (.66, -.34), (.92, -.34)]), ('line', [(-.9, .02), (-.62, .02), (-.40, .24), (.12, .24), (.12, -.2), (.36, -.44)])]
    for k, x in enumerate((-51.55, -47.45)):
        r = rng('map', k); o = On((x, 28.4), DECK, V3(-1, 0), V3(0, -1)); y = 1.55; w, h = 1.10, .62; o.box('metal', 0, y, .008, 2 * w + .14, 2 * h + .14, .03, C['iron'], .012); o.box('wood', 0, y, .016, 2 * w + .02, 2 * h + .02, .03, C['wood2'], .004)
        page = G.box(-w, y - h, w, y + h)                                             # torn off at the corners, and a strip out of it
        cut = [G.Polygon([(sx * w * 1.02, y + sy * h * 1.02), (sx * (w - r.uniform(.15, .5)), y + sy * h * 1.02), (sx * (w - r.uniform(.05, .3)), y + sy * (h - r.uniform(.05, .2))), (sx * w * 1.02, y + sy * (h - r.uniform(.15, .5)))]) for sx in (-1, 1) for sy in (-1, 1) if r.random() < .75] + [rough_(q - .13, q + .13, y - h * 1.1, y - h * r.uniform(.1, .5), r, .06, .09) for q in (r.uniform(-.7, .7),)] + [rough_(q - .1, q + .12, v - .08, v + .08, r, .05, .07) for q, v in zip(r.uniform(-.9, .9, 3), r.uniform(y - .5, y + .5, 3))]
        page = page.difference(shapely.unary_union(cut)); o.flat('paper', page, .036, tint(C['paper'] * 1.1, r, .05)); on_ = lambda g, z, m, c: (lambda q: q.is_empty or o.flat(m, q, z, c))(g.intersection(page.buffer(-.004)))
        for _ in range(5): q, v = r.uniform(-w, w), r.uniform(y - h, y + h); on_(rough_(q - r.uniform(.1, .4), q + r.uniform(.1, .4), v - .2, v + .15, r, .1, .1), .0385, 'paper', C['paper'] * r.uniform(.62, .86))      # damp
        on_(G.box(-w + .05, y + h - .15, w - .05, y + h - .04), .041, 'white', C['tile2']); write(o, 'METRO', -w + .10, y + h - .127, .066, .0435, C['white']); on_(G.Polygon([(q, v * .82 + y - .06) for q, v in [(-1.0, -.10), (-.5, -.22), (.1, -.16), (.6, -.26), (1.05, -.18), (1.05, -.26), (.6, -.34), (.1, -.24), (-.5, -.30), (-1.0, -.18)]]), .041, 'paper', C['teal'] * 1.9)      # the river it is named after no more
        for j, (c, p) in enumerate(lines_):
            q = G.LineString([(a, v * .92 + y - .06) for a, v in p]); on_(q.buffer(.017, cap_style='flat', join_style='mitre'), .0435 + j * .0022, 'white', C[c] * r.uniform(1.0, 1.35))
            for s in np.arange(.07, q.length, .19 if j % 2 else .155): e = q.interpolate(s); on_(e.buffer(.021), .0555, 'white', C['black'] * 1.5); on_(e.buffer(.013), .0575, 'white', C['white']); s_ = 1 if r.random() < .5 else -1; on_(G.box(e.x + .03, e.y + s_ * .035 - .006, e.x + .03 + r.uniform(.05, .11), e.y + s_ * .035 + .006), .0555, 'white', C['black'] * 2.2)
        c = G.Point(-.10, y - .06); on_(c.buffer(.19, quad_segs=10).difference(c.buffer(.163, quad_segs=10)), .0545, 'white', C['black'] * 2)      # the ring
        e = r.uniform(-.8, .6); o.box('paper', e, y - h - .03, .045, .24, .16, .006, C['paper'] * .9, .002)      # what has come loose
        for s in (-1, 1): o.box('metal', s * (w + .045), y, .03, .05, 2 * h + .14, .04, C['iron'], .01)
        for q in (y + h + .045, y - h - .045): o.box('metal', 0, q, .03, 2 * w + .14, .05, .04, C['iron'], .01)
def wear(): torn(); floors_(); standing(); tank(); maps(); rubble()
