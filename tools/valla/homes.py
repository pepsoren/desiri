"""What people have made of the canyon: houses carved into its flat walls, single rooms high in the rest of it, what they keep before their doors, lamps, washing."""
from city import *; import things as T
from things import frame_of, lamp, van, hang, boxpts
HEW = C['wash']
def jamb(S, g, deep, mat, col):
    """the sides of a hole cut `deep` into a flat wall"""
    p = np.array(G.polygon.orient(g).exterior.coords); m = V3(*g.representative_point().coords[0])
    for a, b in zip(p, p[1:]):
        if np.hypot(*(b - a)) < 1e-4: continue
        n = V3(-(b - a)[1], (b - a)[0]); n /= np.hypot(*n); n = n if (m - a) @ n > 0 else -n; V = np.array([S.p(*a), S.p(*b), S.p(*b, -deep), S.p(*a, -deep)]); bag.add(mat, V, np.tile(S.R[:, 0] * n[0] + UP * n[1], (4, 1)), col, np.array([[0, 1, 2], [0, 2, 3]]), False)
def hole(S, g, deep, r, col=HEW, back='void'):
    jamb(S, g, deep, 'hewn', col * .8); S.flat(back, g, -deep, C['black'] * .8 if back == 'void' else col * .72); return g
def shutter(S, x, y, w, h, deep, r):
    """what closes a window: boards, one side of them ajar, or a cloth"""
    k = r.random(); c = tint(C['shut'] if r.random() < .6 else C['wood'], r, .14)
    if k < .45:
        for s in ((-1, 1) if r.random() < .5 else (int(r.choice([-1, 1])),)): S.box('wood', x + s * w * .27, y + h * .43, -deep * .45, w * .44, h * .82, .05, c, .012); [S.box('wood', x + s * w * .27, y + h * q, -deep * .45 + .035, w * .42, .07, .03, c * .7, .008) for q in (.16, .68)]
    elif k < .72: hang(On(S.p(x, 0, -deep * .35)[[0, 2]], S.o[1], S.R[[0, 2], 0], S.R[[0, 2], 2]), 0, y + h * .9, w * .8, h * r.uniform(.5, .8))
def door(S, x, r, w=1.04, h=2.12):
    """shut, and as good as level with the wall: one runs along it without catching"""
    g = arch2(w, h, 10, x, 0); hole(S, g, .045, r, back='hewn'); c = tint(C['door'] if r.random() < .55 else C['wood'], r, .12); q = g.buffer(-.05); n = 5
    for i in range(n): p = q.intersection(G.box(x - w / 2 + w * i / n + .008, 0, x - w / 2 + w * (i + 1) / n - .008, 3)); p.is_empty or S.flat('wood', p, -.03 + .006 * (i % 2), c * r.uniform(.86, 1.12))
    for y in (.45, 1.55): S.box('metal', x, y, -.018, w * .86, .07, .02, C['iron2'], .006)
    lathe('metal', S.p(x + w * .3, 1.02, -.02), [(0, .0), (.05, .0), (.05, .025), (0, .03)], C['bronze'], frame(S.R[:, 0]) @ axes(0, 90) if False else np.stack([S.R[:, 0], S.R[:, 2], -UP], 1), 10)
def balcony(S, x, y, w, r):
    """boards on two beams, well over anybody's head"""
    c = tint(C['wood'], r, .1); d = .95; S.box('wood', x, y, d / 2, w, .10, d, c, .02, solid=True)
    for q in (-.5, .5): S.box('wood', x + q * (w - .3), y - .14, .42, .13, .18, 1.0, c * .7, .02); S.bar('wood', (x + q * (w - .3), y - .85, .02), (x + q * (w - .3), y - .18, .72), .05, c * .65, 6)
    for q in np.linspace(-.5, .5, max(3, int(w / .55) + 1)): S.box('wood', x + q * (w - .10), y + .48, d - .06, .06, .9, .06, c * .8, .012)
    S.box('wood', x, y + .95, d - .06, w, .08, .10, c, .02); S.box('wood', x, y + .52, d - .06, w - .1, .05, .05, c * .8, .01); bag.solid.append(boxpts(S.p(x, y + .5, d - .06), np.abs(S.R @ V3(w / 2, .5, .05)) + .0) if False else np.zeros((0, 3)))
    if r.random() < .6: q = x + r.uniform(-.25, .25) * w; o = On(S.p(q, 0, d + .0)[[0, 2]], S.o[1], S.R[[0, 2], 0], S.R[[0, 2], 2]); hang(o, 0, y + .97, r.uniform(.7, 1.1), r.uniform(.8, 1.2))
    if r.random() < .7: pot(S.p(x + r.choice([-1, 1]) * (w / 2 - .3), y + .05, .3), r.uniform(.20, .28), r)
def pot(p, s, r, col=None):
    c = tint(C['jar'] if col is None else col, r, .14); lathe('indoor', p, [(0, 0), (s * .62, 0), (s * .98, s * .75), (s, s * 1.15), (s * .72, s * 1.75), (s * .5, s * 1.95), (s * .60, s * 2.12), (s * .48, s * 2.12), (s * .4, s * 1.7), (0, s * 1.6)], c, n=12)
def awning(S, x, y, w, d, r):
    """a cloth on two poles out of the wall"""
    X = np.linspace(-w / 2, w / 2, 7); Z = np.linspace(0, d, 4); V = np.array([S.p(x + a, y - b * .34 - .05 * np.sin((a / w + .5) * np.pi) * b / d, b + .02) for b in Z for a in X]); i, j = np.mgrid[:3, :6]; e = (i * 7 + j).ravel(); F = np.r_[np.c_[e, e + 1, e + 8], np.c_[e, e + 8, e + 7]]; n = unit(UP + S.R[:, 2] * .34); bag.add('crew', V, np.tile(n, (len(V), 1)), np.repeat(np.where(np.arange(6) % 2, .50, .43), 1)[np.minimum(np.tile(np.arange(7), 4), 5)][:, None] * np.ones(3), F, False)
    for s in (-1, 1): S.bar('wood', (x + s * w / 2, y - .02, 0), (x + s * w / 2, y - d * .34, d), .028, C['wood'], 5)
    S.bar('wood', (x - w / 2 - .05, y - d * .34, d), (x + w / 2 + .05, y - d * .34, d), .03, C['wood'], 5)
def doves(S, x, y, nx, ny, r):
    """rows of small holes where pigeons live"""
    out = []
    for i in range(nx):
        for j in range(ny):
            g = arch2(.17, .22, 4, x + (i - (nx - 1) / 2) * .34, y + j * .36)
            if r.random() < .93: out.append(hole(S, g, .22, r))
    S.box('hewn', x, y - .09, .05, nx * .34 + .1, .07, .16, HEW, .02); return out
def fronts_():
    """carved as their old churches were: doors at the foot, windows with balconies over them, holes for the pigeons under the edge"""
    for k, f in enumerate(FRONTS):
        r = rng('front', k); w = f['w']; L = [q for q in P.walls if q['op']['side'] == 'rock' and Rock.front(q) and FRONT.geoms[k].distance(G.Point(q['p'].mean(0))) < .06] if FRONT.geom_type != 'LineString' else []
        u = lambda q: (q - f['o']) @ f['t']; g = shapely.unary_union([shapely.make_valid(G.Polygon([(u(q['p'][0]), q['lo'][0]), (u(q['p'][1]), q['lo'][1]), (u(q['p'][1]), q['hi'][1]), (u(q['p'][0]), q['hi'][0])])).buffer(.004, join_style='mitre') for q in L]).buffer(-.004, join_style='mitre')
        F0 = ground(f['o'] + f['n'] * .5); S = On(f['o'], F0, f['t'], f['n']); g = A.translate(g, 0, -F0); x0, y0, x1, y1 = g.bounds; holes = []; ok = lambda q: g.buffer(-.06).contains(q)
        low_ = max([y for y in (F0,)]) ; put = lambda q, deep, **kw: holes.append(hole(S, q, deep, r, **kw)) if ok(q) and not any(q.distance(h) < .10 for h in holes) else None
        free = lambda x: not any(np.hypot(*(V3(*d['face']) - f['o'] - f['t'] * x)) < 2.0 for q in DOORS for d in q['doors']) and not g.intersection(G.box(x - .6, .15, x + .6, 2.2)).area < 2.4
        # the foot: doors, and between them arches only as deep as a finger
        n = max(1, int(w // 3.4)); X = [(-w / 2 + w * (i + .5) / n) for i in range(n)]
        for i, x in enumerate(X):
            if free(x) and (i + k) % 2 == 0 or n == 1 and free(x): door(S, x, r); holes.append(arch2(1.04, 2.12, 10, x, 0)); awning(S, x, 2.98, 1.9, .95, r) if r.random() < .55 else S.box('hewn', x, 2.36, .02, 1.5, .10, .06, HEW, .015)
            elif free(x): [put(arch2(.72, 1.75, 8, x + q, .35), .045, back='hewn') for q in (-.5, .5)]
        S.box('hewn', (x0 + x1) / 2, 2.80, .05, x1 - x0 - .3, .13, .16, HEW, .03)
        # first floor
        m = max(2, int(w // 2.3)); X = [(-w / 2 + w * (i + .5) / m) for i in range(m)]; bal = -9
        for i, x in enumerate(X):
            ww, hh = r.uniform(.95, 1.2), r.uniform(1.75, 2.1); q = arch2(ww, hh, 10, x, 3.35)
            if not ok(q): continue
            put(q, .55); shutter(S, x, 3.35, ww, hh, .55, r); S.box('hewn', x, 3.27, .05, ww + .4, .12, .18, HEW, .03); S.box('hewn', x, 3.35 + hh + .16, .04, ww + .5, .10, .14, HEW, .03)
            if x - bal > 2.6 and r.random() < .6 and -w / 2 + 1.2 < x < w / 2 - 1.2: balcony(S, x, 3.12, 2.3, r); bal = x
        # above: a row of narrow arches, cut deep, then the pigeons
        S.box('hewn', (x0 + x1) / 2, 5.95, .05, x1 - x0 - .4, .14, .18, HEW, .03); c = int((w - 1.0) // 1.05)
        for i in range(c):
            x = -w / 2 + w * (i + .5) / c; q = arch2(.62, 1.45, 8, x, 6.3)
            if ok(q): put(q, .40 if r.random() < .75 else .10, back='void' if r.random() < .75 else 'hewn'); S.box('hewn', x + w / c / 2, 7.0, .03, .16, 1.45, .10, HEW, .03) if i < c - 1 else None
        for x in np.arange(-w / 2 + 1.4, w / 2 - 1.2, 3.0):
            if y1 > 9.6 and ok(G.box(x - 1, 8.3, x + 1, 9.4)): holes += doves(S, x + r.uniform(-.2, .2), 8.35, int(r.integers(4, 7)), int(r.integers(2, 4)), r)
        S.box('hewn', (x0 + x1) / 2, min(y1 - .45, 12), .06, x1 - x0 - .3, .22, .22, HEW, .04)
        ends = []
        for e, s_ in ((x0, -1), (x1, 1)):
            q = g.intersection(G.box(min(e, e - s_ * .06), -9, max(e, e - s_ * .06), 40)).bounds
            if both(SKY).contains(G.Point(f['o'] + f['t'] * (e + s_ * .15) - f['n'] * .03)):      # it stands a little proud of the rock there: its edge goes back into it
                v = [S.p(e, q[1], 0), S.p(e, q[3], 0), S.p(e, q[3], -.14), S.p(e, q[1], -.14)]; v = v if s_ < 0 else v[::-1]; n = np.cross(v[1] - v[0], v[2] - v[0]); v = v if n @ S.R[:, 0] * s_ > 0 else v[::-1]
                bag.add('hewn', np.array(v), np.tile(S.R[:, 0] * s_, (4, 1)), C['rock'] * .98, np.array([(0, 1, 2), (0, 2, 3)]), True)
            else: ends.append(G.box(min(e - s_ * .02, e + s_ * .30), q[1], max(e - s_ * .02, e + s_ * .30), q[3]))      # on into the rock beside it, which then grows out of it
        S.flat('hewn', shapely.unary_union([g.difference(shapely.unary_union(holes))] + ends), 0, C['rock'] * .98)
def rooms_above():
    """single rooms high in the rock: a frame cut square, a dark arch, now and then a ladder of pegs up to it"""
    r = rng('rooms above'); k = skin_(); done = [f['o'] for f in FRONTS]; W = [w for w in k['R'].w if w['op']['tag'] == 'rock2' and np.hypot(*(w['p'][1] - w['p'][0])) > .35 and w['hi'].min() - w['lo'].max() > 6.5]; r.shuffle(W); n = 0
    for w in W:
        c = w['p'].mean(0); F0 = max(w['lo']); y = F0 + r.uniform(3.7, 6.6)
        if n >= 46 or any(np.hypot(*(c - d)) < 3.6 for d in done) or FRONT.distance(G.Point(c)) < 2.6 or c[0] > -1.5: continue
        i = k['R'].tree.query_ball_point(c, 1.6); nn = (k['R'].n[i] * k['R'].l[i][:, None]).sum(0); nn /= np.hypot(*nn); t = V3(-nn[1], nn[0]); hits = [meet(T3(c + nn * 4 + t * a, y + b), T3(-nn, 0), 7.5) for a in (-1.0, -.35, .35, 1.0) for b in (-.1, .5, 1.0, 1.5, 2.0, 2.5)]
        if any(h is None for h in hits): continue
        z = max((h[[0, 2]] - c) @ nn for h in hits); back = min((h[[0, 2]] - c) @ nn for h in hits)
        if z - back > 1.0 or z > 1.7: continue
        S = On(c + nn * (z + .10), y, t, nn); ww, hh = r.uniform(.8, 1.05), r.uniform(1.3, 1.7); two = r.random() < .4; g = [arch2(ww * (.8 if two else 1), hh, 8, q, .30) for q in ((-.55, .55) if two else (0,))]; fw = (2.4 if two else ww + .8)
        slab('hewn', G.box(-fw / 2, 0, fw / 2, hh + .7).difference(shapely.unary_union(g)), S.p(0, 0), S.R[:, 0], UP, S.R[:, 2], z - back + .5, HEW * .98, solid=True)
        for q in g: S.flat('void', q, -.42, C['black'] * .8); shutter(S, q.centroid.x, .30, q.bounds[2] - q.bounds[0], hh, .4, r)
        S.box('hewn', 0, hh + .78, .03, fw + .3, .16, .30, HEW, .04); S.box('hewn', 0, .02, .05, fw + .16, .12, .26, HEW, .03)
        if r.random() < .25: hang(On(S.p(0, 0, .16)[[0, 2]], S.o[1], t, nn), 0, .02, ww, r.uniform(.8, 1.3))
        if r.random() < .3: [S.bar('wood', (-fw / 2 - .35 + .1 * (q % 2), -.2 - q * .36 + .9, -1.0), (-fw / 2 - .35 + .1 * (q % 2), -.2 - q * .36 + .9, .18), .035, C['wood'], 5) for q in range(int((y - F0 - 2.8) / .36) + 1)]
        done.append(c); n += 1
    print('rooms above', n)
def cones():
    """fairy chimneys: soft rock under a hard cap that has kept the rain off"""
    for i, (x, y, R_, h) in enumerate(CONE):
        r = rng('cone', i); g = min(q for a in np.arange(0, 6.2, .7) for q in [P.height(x + np.cos(a) * (R_ + .4), y + np.sin(a) * (R_ + .4), under=4)] if q is not None); b = V3(x, g, y); prof = [(R_, -.4), (R_, 2.7)]
        for q in np.arange(3.1, h - 1.4, .8): t = (q - 2.7) / (h - 1.4 - 2.7); prof += [(R_ * (1 - .52 * t ** 1.15) + r.uniform(0, .10), q), (R_ * (1 - .52 * t ** 1.15) - .03, q + .42)]
        e = R_ * .48; prof += [(e, h - 1.4), (e * .92, h - 1.25)]; lathe('rock', b, prof, C['rock'], n=24); lathe('rock', b + UP * (h - 1.25) + V3(.08, 0, -.05), [(0, 0), (e * 1.5, .05), (e * 1.72, .35), (e * 1.55, .85), (e * .9, 1.15), (0, 1.22)], C['rock2'] * .78, axes(20 * i, 4, 3), 14)
        a = np.arange(12) * np.pi / 6; bag.hull([b + V3(np.cos(k) * R_, q, np.sin(k) * R_) for k in a for q in (2.6, 2.75)] + [b + V3(np.cos(k) * e, h - 1.3, np.sin(k) * e) for k in a]); bag.hull([b + V3(np.cos(k) * e * 1.6, q, np.sin(k) * e * 1.6) for k in a for q in (h - 1.2, h - .4)])
        if h > 7:
            for _ in range(2 + (h > 9)): a_ = r.uniform(0, 6.28); q = r.uniform(3.4, max(3.6, h - 3.6)); t = (q - 2.7) / (h - 4.1); rr = R_ * (1 - .52 * max(t, 0) ** 1.15); n = V3(np.cos(a_), np.sin(a_)); S = On(V3(x, y) + n * (rr + .03), g + q, V3(-n[1], n[0]), n); slab('hewn', G.box(-.62, 0, .62, 1.55).difference(arch2(.72, 1.15, 8, 0, .18)), S.p(0, 0), S.R[:, 0], UP, S.R[:, 2], .6, HEW, solid=True); S.flat('void', arch2(.72, 1.15, 8, 0, .18), -.4, C['black'] * .8); S.box('hewn', 0, 1.6, .02, 1.5, .12, .2, HEW, .03)
def arch():
    """over the middle, from wall to wall: what is left of a roof that the river has carried away. Half of it; the other half is the same turned round"""
    K = np.array([(0, 5.2, -14.9), (0, 7.4, -14.5), (0, 9.4, -13.4), (0, 11.0, -11.4), (0, 12.1, -8.6), (0, 12.8, -5.0), (0, 13.05, -2.2), (0, 13.05, 0)]); W = np.interp(np.arange(8), [0, 1, 2, 3, 4, 5, 6, 7], [3.2, 3.5, 3.6, 3.1, 2.6, 2.25, 2.1, 2.05]); H = np.array([2.9, 3.0, 2.8, 2.3, 1.9, 1.6, 1.45, 1.4]); s = np.linspace(0, 7, 22); P_ = np.stack([np.interp(s, np.arange(8), K[:, i]) for i in range(3)], 1); W, H = np.interp(s, np.arange(8), W), np.interp(s, np.arange(8), H); m = 26; a = np.linspace(0, 2 * np.pi, m + 1)[:-1]; Q = []
    for i, p in enumerate(P_):
        d = unit(P_[min(i + 1, len(P_) - 1)] - P_[max(i - 1, 0)]) if i < len(P_) - 1 else V3(0, 0, 1); up = unit(np.cross(V3(1, 0, 0), -d)); up = up if up[1] > 0 or abs(up[1]) < .2 and up[2] < 0 else -up; k = min(1., -p[2] / 3.) ; c, z = np.cos(a), np.sin(a); f = 1 + k * .09 * waves(a * 2.2, np.full(m, i * .5), 21, .6, 1.4)
        V = p + np.outer(np.sign(c) * abs(c) ** .8 * W[i] * f, V3(1, 0, 0)) + np.outer(np.sign(z) * abs(z) ** .8 * H[i] * f, up); q = V[:, 1] + tilt(V[:, 0], V[:, 2]) * k; h = BANDS[np.searchsorted(BANDS[:, 0], q) - 1, 1]; o = V - p; V = V + o / np.linalg.norm(o, axis=1)[:, None] * (h[:, None] - .4) * .38 * (k if k > .02 else 0) * (abs(c) > .3)[:, None]; Q.append(V)
    Q = np.array(Q); Tt = []
    for i in range(len(Q) - 1):
        for j in range(m):
            e = (j + 1) % m; mid = (P_[i] + P_[i + 1]) / 2
            for t in ((Q[i, j], Q[i, e], Q[i + 1, e]), (Q[i, j], Q[i + 1, e], Q[i + 1, j])): t = np.array(t); n = np.cross(t[1] - t[0], t[2] - t[0]); Tt.append(t if n @ (t.mean(0) - mid) > 0 else t[::-1])
    Tt = np.array(Tt); drawn('rock', Tt, None, C['rock'] * .97, 42.); bag.solid.append(Tt.reshape(-1, 3))
def gates():
    """the two gates of a base: thick, and worked like the fronts, with a row of blind arches over the way"""
    for f, d in ((over, GO), (under, GU)):
        for at, back in ((d, -1), (d + 1.4, 1)):
            q, t = f.side(at, 0); a_, b_ = f.side(at, -5.6)[0], f.side(at, 5.6)[0]; t = unit(b_ - a_); c = (a_ + b_) / 2; n = V3(-t[1], t[0]); n = n if (f.pt(at + back) - f.pt(at)) @ n > 0 else -n; S = On(c, HOME, t, n); w = float(np.hypot(*(b_ - a_)))
            for s in (-1, 1): S.box('hewn', s * (3.7 + .95), .16, .0, 1.94, .36, .08, HEW * .9, .02); S.box('hewn', s * (3.7 + .95), 2.98, .04, 2.0, .20, .26, HEW, .03); S.box('hewn', s * 3.98, 3.9, .02, .30, 1.6, .16, HEW, .03)
            S.box('hewn', 0, 4.66, .05, w + .1, .20, .28, HEW, .03); S.box('hewn', 0, 6.62, .08, w + .2, .24, .42, HEW, .05)
            m = int(w // 1.12); X = [-w / 2 + w * (i + .5) / m for i in range(m)]; g = shapely.unary_union([arch2(.66, 1.3, 8, x, 4.94) for x in X]); slab('hewn', G.box(-w / 2, 4.74, w / 2, 6.56).difference(g), S.p(0, 0, .16), S.R[:, 0], UP, S.R[:, 2], .16, C['rock'] * 1.02, solid=True); [S.flat('hewn', q, .012, C['cave'] * .34) for q in shapely.get_parts(g)]
def under_bridge():
    """what carries the old road: beams along it and ribs across, with the rust that has run out of them"""
    d0, d1 = E0 - .5, E1 + .5; n = int((d1 - d0) / 2.6); ds = np.linspace(d0, d1, n + 1)
    def beam(a, b, w, h, col):
        d = b - a; L = np.linalg.norm(d); x = d / L; z = unit(np.cross(x, UP)); cbox('concrete', (a + b) / 2 - UP * h / 2, (L / 2 + .02, h / 2, w / 2), np.stack([x, np.cross(z, x), z], 1), col, .03, solid=True)
    P3 = lambda d, o: T3(over.side(d, o)[0], float(over(over.side(d, o)[0][None])[0]) - .48)
    for o in (-3.5, -1.2, 1.2, 3.5): [beam(P3(a, o), P3(b, o), .42, .46, C['deck'] * .92) for a, b in zip(ds, ds[1:])]
    for d in ds[1:-1]: beam(P3(d, -3.5), P3(d, 3.5), .30, .30, C['deck'] * .84)
    r = rng('under bridge')
    for s in (-1, 1):
        for d in np.arange(d0 + .8, d1 - .5, 1.9):
            q, t = over.side(d, s * 3.92); m = V3(-t[1], t[0]); m = m if (q - over.pt(d)) @ m > 0 else -m; import green; drop = [P.height(*(q + t * a + m * .35), under=9) for a in (-1.1, -.5, 0, .5, 1.1)]
            if r.random() < .7 and all(h is not None and h < float(over(q[None])[0]) - 2.2 for h in drop):      # only where it can hang down
                 green.ivy(T3(q, float(over(q[None])[0]) + r.choice([-.05, .72])) + T3(m, 0) * .04, T3(m, 0), r.uniform(1.2, 2.2), r.uniform(.8, 1.9), r, 'leaf2' if r.random() < .5 else 'leaf')
# ---- what feet and wheels have left on the ground ---------------------------------------------------------------------------------------------
def underfoot():
    """old paving before the fronts and round the middle, ruts where the carts go, chips of rock where the walls shed them: none of it higher than a sole"""
    r = rng('underfoot'); taken = shapely.unary_union([t['p'].buffer(.05) for t in THINGS] + [disc(k[2] + .1, 14, k[:2]) for k in CONE] + LEGS + [STEP, RISE, BK]); n = 0
    def stone(p, col):
        nonlocal n
        p = p.buffer(-.022, join_style='mitre')
        if p.is_empty or p.geom_type != 'Polygon' or p.intersects(taken) or not SKY.buffer(-.05).contains(p) or p.bounds[2] > .3: return
        q = np.array(p.exterior.coords)[:-1]; h = [P.height(*k, under=P.height(*q.mean(0), under=3.0) + .4) if P.height(*q.mean(0), under=3.0) is not None else None for k in q]
        if any(k is None for k in h) or max(h) - min(h) > .16: return
        q3 = np.c_[q[:, 0], h, q[:, 1]]; c, *_ = np.linalg.lstsq(np.c_[q, np.ones(len(q))], np.array(h), rcond=None); nn = unit(V3(-c[0], 1, -c[1]))
        if abs(q @ c[:2] + c[2] - h).max() > .012: return
        sheet('hewn', p, lambda k: np.c_[k[:, 0], k @ c[:2] + c[2] + .014, k[:, 1]], nn, col); n += 1
    for f in FRONTS:
        z = .06
        while z < 2.7:
            d = r.uniform(.46, .72); x = -f['w'] / 2 + r.uniform(0, .3)
            while x < f['w'] / 2 - .3:
                w = r.uniform(.55, 1.05); e = lambda a, b: f['o'] + f['t'] * a + f['n'] * b; j = r.normal(0, .02, 8)
                if r.random() < 1.05 - z / 2.9: stone(G.Polygon([e(x + j[0], z + j[1]), e(x + w + j[2], z + j[3]), e(x + w + j[4], z + d + j[5]), e(x + j[6], z + d + j[7])]), tint(C['rock2'] * 1.02, r, .09))
                x += w
            z += d
    for c0, rings, less in ((V3(0, 0), (.9, .85, .95, .9, 1.0, .9, 1.05), 0.), (V3(*BASE), (.95, .9, 1.0, .9, 1.0), .12)):       # round the cart's two places
        R0 = 3.4 if less == 0 else 2.6
        for i, w in enumerate(rings):
            m = max(8, int(2 * np.pi * (R0 + w / 2) / 1.15)); m += m % 2; o = r.uniform(0, 1)
            for k in range(m):
                a, b = 360 * (k + o) / m, 360 * (k + 1 + o) / m
                if r.random() < .97 - .10 * i and noise_(c0 + (R0 * np.cos(np.radians(a)), R0 * np.sin(np.radians(a)))) > .30 + less + .035 * i: stone(A.translate(sector(R0, R0 + w, a, b, 2), *c0), tint(C['rock2'] * 1.04, r, .08))
            R0 += w
    for f, skip in ((over, (E0 - .5, E1 + .5)), (under, (0, 0))):
        for o in (-1.5, 1.5):
            d = 7.0
            while d < f.cum[-1] - 5:
                l = r.uniform(2.5, 8.)
                if not (skip[0] - l < d < skip[1]) and not GORGE.buffer(1).intersects(G.LineString([f.pt(d), f.pt(d + l)])) and min(f.pt(d)[0], f.pt(d + l)[0]) < 0: ribbon('sand', f, d, min(d + l, f.cum[-1] - 4), o + r.normal(0, .06), r.uniform(.16, .26), C['track'] * .74, .022)
                d += l + r.uniform(.4, 2.6)
    m = 0
    for w in P.walls:                                                            # chips under the walls, in heaps, not everywhere
        l = np.hypot(*(w['p'][1] - w['p'][0]))
        if w['op']['side'] != 'rock' or w['op']['tag'] != 'rock2' or w['hi'].min() - w['lo'].max() < 5 or r.random() > l * .30: continue
        c = w['p'].mean(0) + w['n'] * .22
        for _ in range(int(r.integers(5, 15))):
            p = c + r.normal(0, [.42, .42], 2); s_ = r.uniform(.03, .13); h = P.height(*p, under=w['lo'].max() + .5)
            if h is None or not SKY.contains(G.Point(p)) or G.Point(p).within(taken) or p[0] > 0: continue
            cbox('rock', T3(p, h + s_ * .25), V3(1, .6, .8) * s_, axes(*r.uniform(0, 180, 3)), tint(C['rock'] * .92, r, .1), .02, .02, r=r); m += 1
    print('stones', n, 'chips', m)
def noise_(p): return float(np.clip(.5 + .5 * waves(np.array([p[0]]), np.array([p[1]]), 41, .25, .8)[0], 0, 1))
# ---- the dug ways ---------------------------------------------------------------------------------------------------------------------------
def timber():
    """old props in the dug ways, let into the rock: they say how far one has come"""
    r = rng('timber'); D = U(DUG, SKY)
    for f, w in ((NORTH, 4.8), (SOUTH, 4.6), (BURROW, 4.2)):
        for d in np.arange(1.2, f.cum[-1] - .6, 2.9):
            c = f.pt(d); a, b = f.side(d, -w / 2)[0], f.side(d, w / 2)[0]
            if SKY.buffer(.5).contains(G.Point(c)) or any(D.contains(G.Point(c + (q - c) * 1.12)) or not D.contains(G.Point(c + (q - c) * .93)) for q in (a, b)): continue
            h = float(f(c[None])[0]); t = unit(b - a); S = On(c, h, t, V3(-t[1], t[0])); col = tint(C['wood'], r, .1); [S.box('wood', s * (w / 2 + .04), 1.34, 0, .20, 2.72, .24, col, .02) for s in (-1, 1)]; S.box('wood', 0, 2.77, 0, w + .3, .22, .28, col * .9, .03, solid=True); [S.box('wood', s * (w / 2 - .16), 2.62, 0, .34, .12, .22, col * .8, .02) for s in (-1, 1)]
def sails():
    """cloth stretched over the camp against the sun: seen from far, that is somebody's home"""
    r = rng('sails'); c = V3(*BASE); h = HOME + 6.4
    for k, (A_, B_, C_) in enumerate((((150, .3), (222, .0), (196, -1.5)), ((250, .2), (318, .1), (282, -1.6)), ((28, .0), (100, .3), (66, -1.4)))):
        P3 = [meet(T3(c, h + e), T3(V3(*rad(a, 1)), 0), 20) for a, e in (A_, B_)]
        if any(q is None for q in P3): print('no wall for a sail', k); continue
        a, b = P3; e = T3(c + V3(*rad(C_[0], 3.2)), h + C_[1] * .4); n = 9; V = []; F = []
        for i in range(n + 1):
            for j in range(n + 1 - i): u, v = i / n, j / n; w = 1 - u - v; V.append(a * u + b * v + e * w - UP * (1.5 * (u * v + v * w + w * u)) + (T3(c, h) - (a + b + e) / 3) * [1, 0, 1] * .12 * (u * v + v * w + w * u) * 3)
        ix = lambda i, j: sum(n + 1 - q for q in range(i)) + j
        for i in range(n):
            for j in range(n - i): F.append((ix(i, j), ix(i + 1, j), ix(i, j + 1))); j < n - i - 1 and F.append((ix(i + 1, j), ix(i + 1, j + 1), ix(i, j + 1)))
        V = np.array(V); F = np.array(F); m = np.cross(V[F[0, 1]] - V[F[0, 0]], V[F[0, 2]] - V[F[0, 0]]); F = F if m[1] > 0 else F[:, ::-1]; bag.add('crew' if k != 1 else 'cloth', V, np.tile(UP, (len(V), 1)), np.ones(3) * .5 if k != 1 else tint(C['cream'], r, .05), F, False, True)
        far_ = meet(e, T3(-V3(*rad(C_[0], 1)), .10), 26); far_ is not None and tube('wood', [e, (e + far_) / 2 - UP * .35, far_], .016, C['sack'], 4)
# ---- what stands about: each fills the very box one touches --------------------------------------------------------------------------------
def ruin(o, l, w, h, r):
    y = 0; rows = 3
    for j in range(rows):
        hh = h / rows; x = -l / 2
        while x < l / 2 - .05: ll = min(r.uniform(.5, 1.0), l / 2 - x); ll = l / 2 - x if l / 2 - x - ll < .3 else ll; o.box('hewn', x + ll / 2, y + hh / 2, 0, ll - .015, hh - .012, w - r.uniform(0, .05), tint(C['rock2'], r, .08), .035); x += ll
        y += hh
def block(o, l, w, h, r):
    y = 0
    for j, hh in enumerate(np.array([.30, .26, .24, .20]) * h):
        k = 2 if j % 2 else 3; X = np.sort(r.uniform(-.12, .12, k - 1)) + np.linspace(-.5, .5, k + 1)[1:-1]; E = np.r_[-.5, X, .5] * l
        for a, b in zip(E, E[1:]): o.box('hewn', (a + b) / 2, y + hh / 2, 0, b - a - .02, hh - .015, w - r.uniform(0, .06), tint(C['rock2'] * 1.05, r, .07), .05)
        y += hh
def boulder(o, l, w, h, r):
    """a piece of the wall that came down: the same bands in it, its corners gone"""
    m = 28; a = np.linspace(0, 2 * np.pi, m + 1)[:-1]; e = 5.5; k = (abs(np.cos(a)) ** e + abs(np.sin(a)) ** e) ** (-1 / e); q = r.uniform(0, 6.28, 3); Q = []
    for u, inn in ((-.05, .0), (.16, .02), (.18, -.05), (.34, -.045), (.36, .01), (.62, .0), (.64, -.06), (.84, -.05), (.93, -.07), (.98, -.13), (1., -.22)):
        wob = .018 * np.sin(3 * a + q[0]) + .014 * np.sin(7 * a + q[1] + u * 3); Q.append(np.array([o.p(np.cos(t) * k_ * (l / 2 + inn + g), h * u + .02 * np.sin(2 * t + q[2]) * (u > .9), np.sin(t) * k_ * (w / 2 + inn + g)) for t, k_, g in zip(a, k, wob)]))
    c = o.p(0, h / 2, 0); T_ = [t for A_, B_ in zip(Q, Q[1:]) for j in range(m) for i in ((j + 1) % m,) for t in ((A_[j], A_[i], B_[i]), (A_[j], B_[i], B_[j]))] + [(Q[-1][j], Q[-1][(j + 1) % m], o.p(0, h * 1.01, 0)) for j in range(m)]
    T_ = np.array(T_); n = np.cross(T_[:, 1] - T_[:, 0], T_[:, 2] - T_[:, 0]); f = (n * (T_.mean(1) - c)).sum(1) < 0; f[:] = f[:2 * m].mean() > .5; T_[f] = T_[f][:, ::-1]; drawn('rock', T_, None, tint(C['rock'] * .95, r, .05), 40.)
def jars(o, l, w, h, r):
    o.box('hewn', 0, .17, 0, l, .34, w, tint(C['rock2'], r), .04); n = int(l / .84)
    for i in range(n): c = tint([C['jar'], C['jar2'], C['cream']][int(r.integers(3))], r, .10); s = .40; lathe('indoor', o.p(-l / 2 + l * (i + .5) / n, .32, r.uniform(-.06, .06)), [(0, 0), (.27, 0), (.42, .24), (.43, .44), (.30, .66), (.22, .72), (.26, .80), (.20, .80), (.17, .7), (0, .7)], c, n=16); lathe('wood', o.p(-l / 2 + l * (i + .5) / n, 1.11, 0), [(0, -.01), (.23, -.01), (.23, .03), (0, .03)], C['wood'], n=12)
def bed(o, l, w, h, r):
    """earth behind a low wall of stones, and what one eats growing in it"""
    for s in (-1, 1): ruin(On(o.p(0, 0, s * (w / 2 - .13))[[0, 2]], o.o[1], o.R[[0, 2], 0], o.R[[0, 2], 2]), l, .26, h, r); ruin(On(o.p(s * (l / 2 - .13), 0, 0)[[0, 2]], o.o[1], o.R[[0, 2], 2], o.R[[0, 2], 0]), w - .5, .26, h, r)
    o.box('earth', 0, h - .18, 0, l - .4, .16, w - .4, C['earth'], .02); import green
    for x in np.arange(-l / 2 + .45, l / 2 - .35, .36):
        for z in np.arange(-w / 2 + .42, w / 2 - .3, .36): green.tuft(o.p(x + r.normal(0, .04), h - .12, z + r.normal(0, .04)), r.uniform(.28, .5), r, 7, 'leaf2' if r.random() < .6 else 'leaf', .08)
def rack(o, l, w, h, r):
    """shelves cut to the wall, full of what keeps: baskets, jars, sacks"""
    c = tint(C['wood'], r, .1); o.box('wood', 0, h / 2, -w / 2 + .03, l, h, .05, c * .75, .01); [o.box('wood', s * (l / 2 - .04), h / 2, 0, .08, h, w, c, .015) for s in (-1, 0, 1) if s or True]
    for y in (.08, .82, 1.56, h - .05): o.box('wood', 0, y, 0, l, .06, w, c, .012)
    for y in (.11, .85, 1.59):
        x = -l / 2 + .32
        while x < l / 2 - .2:
            if abs(x) < .24: x = .3
            k = r.random(); z = r.uniform(-.02, .08)
            if k < .4: lathe('woven', o.p(x, y, z), [(0, 0), (.20, 0), (.25, .36), (.23, .36), (.2, .3), (0, .3)], tint(C['straw'], r, .12), n=12)
            elif k < .7: pot(o.p(x, y, z), .21, r)
            else: ball('cloth', o.p(x, y + .20, z), .24, tint(C['sack'], r, .1), int(r.integers(99)), .05, (10, 7), (1, .9, .9))
            x += .52
def well(o, l, w, h, r):
    for s in (-1, 1): ruin(On(o.p(0, 0, s * (w / 2 - .18))[[0, 2]], o.o[1], o.R[[0, 2], 0], o.R[[0, 2], 2]), l, .36, h, r); ruin(On(o.p(s * (l / 2 - .18), 0, 0)[[0, 2]], o.o[1], o.R[[0, 2], 2], o.R[[0, 2], 0]), w - .7, .36, h, r)
    o.box('wet', 0, h - .28, 0, l - .6, .04, w - .6, C['teal'], .01); [o.box('wood', s * .5, h + .0, 0, .10, .08, w - .1, C['wood'], .02) for s in (-1, 1)]; o.box('wood', 0, h + .02, .25, l * .62, .05, w * .42, C['wood2'], .02); lathe('wood', o.p(.35, h + .04, .3), [(0, 0), (.15, 0), (.18, .26), (.16, .26), (.13, .05), (0, .05)], C['wood'], n=10)
def tank(o, l, w, h, r):
    """of the old world: a steel box for water, still tight"""
    c = tint(C['tile2'], r, .08); o.box('metal', 0, h / 2 + .06, 0, l - .06, h - .16, w - .06, c, .06); [o.box('metal', x, h / 2 + .04, 0, .08, h - .10, w, c * .8, .015) for x in np.linspace(-l / 2 + .04, l / 2 - .04, 5)]; [o.box('metal', 0, y, 0, l, .10, w, C['rust'], .02) for y in (.06, h - .05)]
    o.box('metal', -.5, h + .03, .2, .6, .08, .6, C['rust2'], .03); tube('metal', [o.p(l / 2 - .3, .5, w / 2 - .02), o.p(l / 2 - .3, .5, w / 2 + .03)], .06, C['bronze'], 8)
def oven(o, l, w, h, r):
    ruin(o, l, w, .72, r); o.box('stucco', 0, .95, 0, l - .06, h - .74, w - .06, C['wash'] * .72, .20); S = On(o.p(0, 0, w / 2)[[0, 2]], o.o[1], o.R[[0, 2], 0], o.R[[0, 2], 2]); S.flat('void', arch2(.6, .36, 8, 0, .78), -.02 + .012, C['black']); lathe('indoor', o.p(-l * .28, h - .02, -w * .2), [(0, 0), (.13, 0), (.12, .16), (.09, .16), (0, .1)], C['jar2'], n=10)
def crates(o, l, w, h, r):
    X = np.r_[-.5, -.5 + r.uniform(.30, .40), .5 - r.uniform(.25, .32), .5] * l
    for a, b in zip(X, X[1:]):
        for y0, y1 in ((0, h * .5), (h * .5, h)):
            c = tint(C['wood'], r, .16); o.box('wood', (a + b) / 2, (y0 + y1) / 2, 0, b - a - .02, y1 - y0 - .012, w - .02, c, .015)
            for y in (y0 + .06, y1 - .06): o.box('wood', (a + b) / 2, y, 0, b - a, .07, w, c * .78, .01)
DRAW = dict(ruin=ruin, block=block, boulder=boulder, jars=jars, bed=bed, rack=rack, well=well, tank=tank, oven=oven, crates=crates, van=van)
def things():
    for t in THINGS: o, l, w, h = frame_of(t); DRAW[t['kind']](o, l, w, h, rng(t['kind'], *t['at']))
# ---- lamps: at the doors, in the tunnels, on the stairs -------------------------------------------------------------------------------------
def on_wall(c, y, d=None):
    """the wall nearest to a place, at that height: rock, front or tunnel"""
    c = V3(*c); best = None
    for w in P.walls:
        if w['op']['side'] in ('thing', 'rail') or not (w['lo'].max() < y - .1 and w['hi'].min() > y + .3): continue
        a, b = w['p']; l = np.hypot(*(b - a))
        if l < .05 or (c - a) @ w['n'] < 0: continue
        q = a + (b - a) * np.clip((c - a) @ (b - a) / l ** 2, .02, .98); s = np.hypot(*(q - c))
        if best is None or s < best[0]: best = (s, q, w['n'])
    return best[1], best[2]
def lamps():
    r = rng('lamps')
    for q in DOORS:
        for d in q['doors']: a = V3(*d['at'])[[0, 2]]; o = V3(*d['out']); p, n = on_wall(a - o * .6, q['floor'] + 2.35); lamp(T3(p, q['floor'] + 2.42), T3(n, 0), r)
    for x, z, h in LAMPS:
        g = [k for k in [P.height(x, z, under=v) for v in (-1.5, .5, 2.0, 3.6)] if k is not None]
        if not g: print('no floor for a lamp at', x, z); continue
        g = min(g, key=lambda k: abs(k - h)); p, n = on_wall((x, z), g + 2.55); lamp(T3(p, g + 2.62), T3(n, 0), r)
    for (x0, y0, x1, y1), f in ((ROOMS[0].bounds, GOR), (ROOMS[1].bounds, HIGH)):
        for u in (.27, .73): c = V3((x0 + (x1 - x0) * u), f + 2.75, (y0 + y1) / 2); tube('metal', [c + UP * .5, c + UP * .1], .02, C['iron'], 5); [lathe('metal', c, q[::e], C['iron'], n=12) for q in [[(0, .13), (.05, .12), (.22, 0), (.23, -.05)]] for e in (1, -1)]; lathe('glow', c, [(0, .03), (.12, -.03), (.10, -.16), (0, -.2)], C['white'], n=10); bag.lamps.append([*(c - UP * .22)])
LAMPS = [(-33.0, -26.4, -.4), (-38.2, -29.4, -1.1), (-44.6, -25.6, -2.2), (-36.0, 25.6, -2.2), (-40.0, 27.4, .3), (-45.0, 24.6, 2.6), (-62.0, 2.2, 1.4), (-56.4, 1.2, -.2), (-19.0, .4, .5), (-18.6, 5.6, 3.2), (-13.6, 5.0, 3.4),
         (-26.0, 30.4, -2.3), (-20.0, 24.0, -2.3), (-24.6, -31.0, 0), (-15.6, -24.0, 0), (-55.2, -31.0, -2.3), (-46.8, -17.0, -2.3), (-52.4, 29.6, 2.6), (-60.0, 19.0, 2.6), (-83.0, 3.0, 1.5), (-74.5, -8.2, 1.5), (-66.5, -5.4, 1.5), (-66.6, 12.4, 1.5), (-33.6, 6.6, -2.3), (-26.6, 6.0, -1.3), (-22.4, -7.2, 0), (-33.0, -14.6, 1.6), (-51.6, -8.0, -2.3), (-31.0, 16.0, -2.3), (-9.0, -13.0, 0), (-8.0, 14.6, 0)]
# ---- lines with washing from wall to wall, over every head ------------------------------------------------------------------------------------
def lines():
    r = rng('lines'); n = 0
    for x, z, deg, h in ((-29.0, -15.0, 62, 6.2), (-24.2, 2.0, 4, 5.6), (-27.0, 17.0, 88, 6.0), (-57.0, 16.6, 78, 7.4), (-51.4, -14.6, 20, 5.4), (-65.4, 9.0, 40, 7.0), (-65.0, -7.0, -36, 7.0), (-36.0, 11.0, 34, 5.0), (-24.0, -24.0, 24, 6.4), (-54.0, -22.0, 80, 6.0)):
        g = ground((x, z)); d = V3(np.cos(np.radians(deg)), 0, np.sin(np.radians(deg))); a, b = (meet((x, g + h, z), d * s, 22) for s in (-1, 1))
        if a is None or b is None: continue
        L = np.linalg.norm(b - a); q = np.linspace(0, 1, 13); at = lambda u: a + (b - a) * u - UP * .045 * L * 4 * u * (1 - u); tube('wood', [at(u) for u in q], .014, C['sack'], 4); u = .12
        while u < .86:
            w = r.uniform(.5, 1.0)
            if r.random() < .72: p = at(u); o = On(p[[0, 2]], 0, unit((b - a)[[0, 2]]), V3(-unit((b - a)[[0, 2]])[1], unit((b - a)[[0, 2]])[0])); own = r.random() < .3; hang(o, 0, p[1], w, r.uniform(.5, 1.2), 'crew' if own else 'cloth', None if own else tint([C['cream'], C['sack'], C['straw'], C['teal'] * 1.3, C['jar'] * 1.1][int(r.integers(5))], r, .12)); n += 1
            u += (w + r.uniform(.1, .6)) / L
    print('washing', n)
