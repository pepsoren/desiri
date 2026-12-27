"""What the city is put together from: fronts, stones, windows, tiles, cloth, lamps. The hill's kit (work/hill/build), cut down to what is used here."""
from kit import *
C_ = {k: lin(v) for k, v in dict(stone='7d8079', stone2='6c7473', warm='8a8170', dark='434a4c', seam='23292b', pale='aaa28b', pale2='958d78', outer='56686a', outer2='4c5d61',
    timber='5d4431', timber2='7a5a3e', timber3='402f25', iron='3b4244', rust='5c3d33', bronze='46513f', glass='7fb09c', rope='7d6a4c', black='14191c', leaf='35503a', leaf2='4a6a42', sack='8a7a5c', floor='807c6e', floor2='74736a',
    tile='74463a', tile2='623c31', tile3='56433b', slate='4d5d66', slate2='3f4e58', slate3='5c6a6e', madder='7c332b', bone='b5ae9b', ink='2e3a44').items()}
SP = [C_['stone'], C_['stone2'], C_['warm'], C_['stone']]; PALE = [C_['pale'], C_['pale2'], C_['pale']]
NEAR = .045                                                   # how far anything may stand out of its wall where a body can come
Y3 = np.array([0, 1., 0])
def shade(c, r, v=.12, warm=.05): return np.clip(c * (1 + r.normal() * v) * (1 + np.array([1, 0, -1]) * r.normal() * warm), 0, 1.5)
def wood(r): return shade([C_['timber'], C_['timber2'], C_['timber3']][r.integers(3)], r, .12)
def bm(a, b, w, d, r, col=None, up=(0, 1, 0), bevel=.03, rough=.012, mat='wood'): beam(mat, a, b, w, d, wood(r) if col is None else col, bevel, rough, up, r=r)
class Loc:
    """u along the ridge, v across, h height"""
    def __init__(s, c, U): s.c = np.asarray(c, float); s.U = unit(V3(*U)); s.V = np.cross(s.U, Y3); s.Y = Y3
    def __call__(s, u, v, h): return s.c * [1, 0, 1] + s.U * u + s.V * v + Y3 * h
    def ax(s): return np.stack([s.U, s.Y, s.V], 1)
class Face:
    """one wall seen from outside: s to the right along A from its left end, h height"""
    def __init__(s, axis, c, lo, hi, side):
        s.N = V3(side, 0, 0) if axis == 'x' else V3(0, 0, side); s.A = np.cross(-s.N, Y3); s.w = hi - lo; a = lo if s.A.sum() > 0 else hi; s.O = V3(c, 0, a) if axis == 'x' else V3(a, 0, c); s.axis = axis
    def at(s, v): return float((v - s.O[2 if s.axis == 'x' else 0]) * s.A.sum())      # a place in the world, along the wall
    def p(s, a, h, out=0.): return s.O + s.A * a + Y3 * h + s.N * out
    def panel(s, mat, poly, col, out=0., t=.3, **k): slab(mat, poly, s.O + s.N * out, s.A, (0, 1, 0), s.N, t, col, **k)
def levels(y0, y1, r, course=.5): n = max(1, int(round((y1 - y0) / course))); t = np.linspace(y0, y1, n + 1); t[1:-1] += r.uniform(-.04, .04, n - 1); return t
def stones(F, w0, w1, h0, h1, holes, r, pal, course=.5, long=(.55, 1.2), out=(.012, .027), ys=None, ends=None):
    """whole stones round the openings, never one over another. ends: how far the corner stones reach in, per course"""
    hs = [g for g in getattr(holes, 'geoms', [holes]) if not g.is_empty] if holes is not None else []; fr = frame(F.A); ys = levels(h0, h1, r, course) if ys is None else ys
    lay = lambda a, b, y, z: b - a > .07 and z - y > .07 and cbox('stone', F.p((a + b) / 2, (y + z) / 2, r.uniform(*out) - .13), ((b - a) / 2 - .009, (z - y) / 2 - .009, .13), fr, shade(pal[r.integers(len(pal))], r), .04, .008, 0, r)
    for k, (y, z) in enumerate(zip(ys, ys[1:])):
        if z < h0 + .05 or y > h1 - .05: continue
        e = ends[k] if ends is not None else (0, 0); cut = []
        for h_ in hs:
            i_ = h_.buffer(.02).intersection(G.box(-99, y, 99, z))
            if i_.area < 1e-4: continue
            a, u, b, v = i_.bounds; cut.append((a, b)); lay(max(a, w0 + e[0]), min(b, w1 - e[1]), y, u) if u - y > .12 else None; lay(max(a, w0 + e[0]), min(b, w1 - e[1]), v, z) if z - v > .12 else None
        at = w0 + e[0]
        for a, b in sorted(cut) + [(w1 - e[1], 1e3)]:
            a = min(a, w1 - e[1])
            if a - at > .07:
                n = max(1, int(round((a - at) / np.mean(long) + r.uniform(-.3, .3)))); t = np.linspace(at, a, n + 1); t[1:-1] += r.uniform(-.24, .24, n - 1) * (a - at) / n; [lay(p, q, y, z) for p, q in zip(t, t[1:])]
            at = max(at, b)
def ring_of(F, x, y, w, h, r, pal, th=.26, out=.10, deep=.16):
    """wedges round a round head, squared stones down its sides, a sill"""
    R_ = w / 2; yc = y + h - R_; n = max(5, int(np.pi * R_ / .34) // 2 * 2 + 1); a = np.linspace(-np.pi / 2, np.pi / 2, n + 1); fr = frame(F.A)
    for a0, b0 in zip(a, a[1:]):
        m = (a0 + b0) / 2; key = abs(m) < 1e-6; t = th + (.10 if key else 0); q = R_ + t / 2; d = F.A * np.sin(m) + Y3 * np.cos(m); cbox('stone', F.p(x + np.sin(m) * q, yc + np.cos(m) * q, out + (.03 if key else 0) - deep), (t / 2, (b0 - a0) * q / 2 * .97, deep), np.stack([d, np.cross(F.N, d), F.N], 1), shade(pal[r.integers(len(pal))], r, .08), .03, .004, 0, r)
    for sg in (-1, 1):
        z = y
        while z < yc - .05: ch = min(r.uniform(.42, .62), yc - z); ch = yc - z if yc - z - ch < .2 else ch; cbox('stone', F.p(x + sg * (R_ + th / 2), z + ch / 2, out - deep), (th / 2, ch / 2 - .008, deep), fr, shade(pal[r.integers(len(pal))], r, .08), .03, .004, 0, r); z += ch
    cbox('stone', F.p(x, y - .09, out + .06 - deep), (R_ + th + .08, .09, deep), fr, shade(pal[0], r, .06), .035)
def arch_window(F, x, y, w, h, r, pal, cloth, kind, out=.10, deep=.30):
    """a round-headed opening, truly deep: what is left in it by kind: 0 bars, 1 one shutter gone, 2 both, 3 boarded up, 4 blind"""
    hole = arch2(w, h, 10, x, y); F.panel('plain', hole, C_['black'] * (.7 if kind != 4 else 2.2), -deep, .02)
    g = np.array(hole.exterior.coords)[:-1]; c = (C_['warm'] if kind == 4 else C_['stone2']) * .55       # its reveals
    for a, b in zip(g, np.roll(g, -1, 0)):
        m = (a + b) / 2; d = b - a; l = np.hypot(*d); n = V3(*(np.array([x, y + h * .5]) - m), 0); nn = F.A * -d[1] / l + Y3 * d[0] / l; nn = nn if nn @ (F.A * n[0] + Y3 * n[1]) > 0 else -nn
        V = np.array([F.p(*a), F.p(*b), F.p(*b, -deep), F.p(*a, -deep)]); f = np.array([(0, 1, 2), (0, 2, 3)]); bag.add('stone', V, np.tile(nn, (4, 1)), c, f)
    ring_of(F, x, y, w, h, r, pal, out=out); fr = frame(F.A)
    if kind == 0: [bm(F.p(x + w * (k - 1.5) / 4, y, -.1), F.p(x + w * (k - 1.5) / 4, y + h - .05 - abs(k - 1.5) * .12 * w, -.1), .05, .05, r, C_['iron'], up=F.N, mat='metal') for k in range(4)]; bm(F.p(x - w / 2, y + h * .45, -.1), F.p(x + w / 2, y + h * .45, -.1), .05, .05, r, C_['iron'], up=F.N, mat='metal')
    if kind == 3: [bm(F.p(x - w / 2 - .12, y + h * q + r.normal() * .05, out + .02), F.p(x + w / 2 + .12, y + h * q + r.normal() * .08, out + .02), .05, .22, r) for q in (.2, .48, .74)]
    if kind in (1, 2):
        for sg in (-1, 1)[:1 if kind == 1 else 2]:
            hh = h - w / 2; c = F.p(x + sg * (w / 2 + .26 + w * .27), y + hh / 2 + .05, max(out - .02, .06)); B = fr @ axes(0, r.normal() * 2); [cbox('wood', c + B @ V3((k - 1) * w * .17, 0, 0), (w * .08, hh / 2, .03), B, shade(cloth, r, .08), .012, .003, 0, r) for k in range(3)]; [cbox('wood', c + B @ V3(0, q * hh * .32, .04), (w * .24, .045, .02), B, shade(cloth, r, .05) * .7, .01) for q in (-1, 1)]
def round_window(F, x, y, R_, r, pal):
    """an eye in a gable, four bars across it"""
    hole = G.Point(x, y).buffer(R_, quad_segs=5); F.panel('plain', hole, C_['black'] * .7, -.2, .02); n = 12
    for k in range(n): m = 2 * np.pi * (k + .5) / n; q = R_ + .1; d = F.A * np.sin(m) + Y3 * np.cos(m); cbox('stone', F.p(x + np.sin(m) * q, y + np.cos(m) * q, -.02), (.12, np.pi * q / n * .96, .12), np.stack([d, np.cross(F.N, d), F.N], 1), shade(pal[r.integers(len(pal))], r, .08), .025, .003, 0, r)
    for a in (0, np.pi / 2): d = F.A * np.cos(a) + Y3 * np.sin(a); bm(F.p(x, y, -.08) - d * R_, F.p(x, y, -.08) + d * R_, .05, .05, r, C_['iron'], up=F.N, mat='metal')
    return hole
def moulding(F, a, b, y, r, col, h=.22, out=.16, ends=True):
    """a band of long stones along a wall, throwing a line of shadow"""
    n = max(1, int(round((b - a) / 1.6))); t = np.linspace(a, b, n + 1); t[1:-1] += r.uniform(-.2, .2, n - 1)
    for p, q in zip(t, t[1:]): cbox('stone', F.p((p + q) / 2, y, out - .22), ((q - p) / 2 - .006, h / 2, .22), frame(F.A), shade(col, r, .07), .05, .004, 0, r); cbox('stone', F.p((p + q) / 2, y - h * .72, out * .5 - .2), ((q - p) / 2 - .006, h * .24, .2), frame(F.A), shade(col, r, .07) * .9, .03)
def tiles(L_, side, W, D, eave, rise, r, cols, over=0., step=.36, rows=.62, gone=None, ends=.0):
    """one slope of a roof: side -1 or 1 across. gone: where only the boards are left"""
    run = D / 2 + over; sl = rise / (D / 2); Ls = np.hypot(run, run * sl); dn = unit(L_.V * side - np.array([0, sl, 0])); n = unit(np.cross(L_.U, dn)); n = n if n[1] > 0 else -n; top = L_(0, 0, eave + rise); w0 = W / 2 + ends; m = max(1, int(round(2 * w0 / step))); u = np.linspace(-w0, w0, m + 1); step = u[1] - u[0]; a = np.linspace(0, np.pi, 4); prof = np.c_[np.cos(a), np.sin(a)]; k = max(1, int(round(Ls / rows))); rows = Ls / k; gone = gone or G.Polygon()
    for i in range(m):
        um = (u[i] + u[i + 1]) / 2; j0 = r.uniform(-.05, .05)
        for j in range(k):
            s0, s1 = max(j * rows + j0, 0), min((j + 1) * rows + j0 + .06, Ls + r.uniform(-.02, .02))
            if s1 - s0 < .1 or gone.contains(G.Point(um, (s0 + s1) / 2)): continue
            off = r.normal() * .010; rad = step * .5; q0, q1 = top + L_.U * (um + off) + dn * s0 + n * .02, top + L_.U * (um + off * .5) + dn * s1 + n * (.075 + r.uniform(0, .02)); V = np.concatenate([q + np.outer(prof[:, 0] * rad * 1.02, L_.U) + np.outer(prof[:, 1] * rad * .62, n) for q in (q0, q1)]); N = np.concatenate([np.outer(prof[:, 0], L_.U) + np.outer(prof[:, 1], n)] * 2); z = np.arange(3); c = shade(cols[r.integers(len(cols))], r, .13); bag.add('roof', V, N, c, np.r_[np.c_[z, z + 1, z + 5], np.c_[z, z + 5, z + 4]], False)
            E = np.r_[V[4:8], q1[None] - n * .03]; Fe = np.array([(4, b, b + 1) for b in range(3)]); bag.add('roof', E, np.tile(dn, (5, 1)), c * .45, Fe, False)
    c_ = top + dn * Ls / 2 - n * .06; cbox('wood', c_, (w0, .05, Ls / 2), np.stack([L_.U, n, np.cross(L_.U, n)], 1), C_['timber3'] * .75, .01)
    if not gone.is_empty:
        s_ = 0.
        while s_ < Ls - .1:
            b_ = r.uniform(.17, .24)
            for q in shapely.get_parts(gone.buffer(.12).intersection(G.box(-w0 + .1, s_, w0 - .1, min(s_ + b_, Ls - .05)))):
                if q.is_empty or q.area < .02: continue
                x0, _, x1, _ = q.bounds; cbox('wood', top + L_.U * (x0 + x1) / 2 + dn * (s_ + b_ / 2) + n * .02, ((x1 - x0) / 2, .03, b_ / 2 - .006), np.stack([L_.U, n, np.cross(L_.U, n)], 1), wood(r) * .8, .01, .004, 0, r)
            s_ += b_
def ridge(L_, W, h, r, col):
    x = -W / 2
    while x < W / 2 - .1: w = r.uniform(.45, .6); tube('roof', [L_(x, 0, h + .04), L_(min(x + w + .06, W / 2), 0, h + .06)], .15, shade(col, r) * .9, 7); x += w
def gable_roof(c, U, W, D, eave, rise, r, cols, holes=0):
    """both slopes and the ridge over the body the game has: c the middle, U the way its ridge runs"""
    L_ = Loc(c, U); Ls = np.hypot(D / 2, rise); hs = {-1: [], 1: []}
    for k in range(holes): sd = [-1, 1][(k + r.integers(2)) % 2]; x, y, q = r.uniform(-W * .3, W * .3), r.uniform(Ls * .2, Ls * .6), r.uniform(.6, 1.1); hs[sd] += [G.Point(x + a, y + b).buffer(q * c_, quad_segs=3) for a, b, c_ in ((0, 0, 1), (r.uniform(-1, 1), r.uniform(-.5, .6), .75), (r.uniform(-.8, .8), r.uniform(.2, .9), .6))]
    for sd in (-1, 1): tiles(L_, sd, W, D, eave, rise, r, cols, gone=shapely.unary_union(hs[sd]) if hs[sd] else None)
    ridge(L_, W, eave + rise, r, cols[0]); return L_
def lamp(p, r):
    """still working after all this time: pale green"""
    lathe('metal', p, [(0, .16), (.16, .16), (.15, .2), (.03, .3), (0, .32)], C_['iron'], None, 9); lathe('metal', p, [(0, -.24), (.1, -.24), (.14, -.18), (.12, -.16), (0, -.16)], C_['iron'], None, 9); lathe('glow', p, [(.105, -.16), (.115, 0), (.105, .16)], V3(.35, .95, .75), None, 9); [tube('metal', [p + V3(np.cos(a) * .13, -.17, np.sin(a) * .13), p + V3(np.cos(a) * .13, .17, np.sin(a) * .13)], .012, C_['iron'], 4) for a in np.arange(4) * 1.57]; bag.lamps.append([float(q) for q in p])
def wall_lamp(F, a, h, r, out=.55):
    """on an iron arm beside what it marks"""
    q = F.p(a, h, out); lamp(q - Y3 * .42, r); tube('metal', [F.p(a, h - .30, .02), F.p(a, h - .05, .16), F.p(a, h + .03, .34), q + Y3 * 0], .026, C_['iron'], 6); tube('metal', [q, q - Y3 * .14], .014, C_['iron'], 4); cbox('metal', F.p(a, h - .2, .02), (.06, .2, .02), frame(F.A), C_['iron'], .01)
def hung_lamp(p, y_top, r): lamp(p, r); tube('metal', [p + Y3 * .3, V3(p[0], y_top, p[2])], .014, C_['iron'], 4)
def rope(a, b, sag=.5, rad=.022, col='rope', n=9): t = np.linspace(0, 1, n)[:, None]; tube('wood', a + (b - a) * t - Y3 * (4 * sag * t * (1 - t)), rad, C_[col], 5)
def cloth(g, col, r, stripes=None):
    """a sheet of cloth through a grid of points (m, k, 3); it throws a shadow. stripes: a second colour every other strip"""
    g = np.asarray(g, float); m, k = g.shape[:2]; du, dv = np.gradient(g, axis=0), np.gradient(g, axis=1); N = np.cross(dv, du); N /= np.linalg.norm(N, axis=-1, keepdims=True).clip(1e-9)
    for i in range(m - 1):
        V = g[i:i + 2].reshape(-1, 3); n = N[i:i + 2].reshape(-1, 3); j = np.arange(k - 1); F = np.r_[np.c_[j, j + 1, j + k + 1], np.c_[j, j + k + 1, j + k]]; t = V[F[0]]; F = F if np.cross(t[1] - t[0], t[2] - t[0]) @ n[0] > 0 else F[:, ::-1]; c = stripes if stripes is not None and i % 2 else col
        bag.on = True; bag.add('cloth', V + n * .008, n, c, F); bag.on = False; bag.add('cloth', V - n * .008, -n, c * .7, F[:, ::-1])
def banner(F, a, y1, w, h, col, mark, r):
    """hangs from a rod on a wall, its foot torn to a point"""
    m, k = 7, 6; t = np.linspace(0, 1, m); foot = h * (1 - .16 * np.abs(t - .5) * 2) + r.normal(0, .03, m); g = np.array([[F.p(a - w / 2 + w * t[i], y1 - foot[i] * j / (k - 1), .16 + .05 * np.sin(t[i] * 9 + j * .5) * j / k) for j in range(k)] for i in range(m)]); cloth(g, col, r)
    tube('metal', [F.p(a - w / 2 - .15, y1 + .03, .16), F.p(a + w / 2 + .15, y1 + .03, .16)], .03, C_['iron'], 6)
    for q in (-1, 1): bm(F.p(a + q * w * .4, y1 + .03, 0), F.p(a + q * w * .4, y1 + .03, .16), .05, .05, r, C_['iron'], mat='metal')
    R_ = w * .32
    # the haulers' sign, a hex nut, sewn on: it lies on the folds
    nut = G.Polygon([(np.cos(q) * R_, np.sin(q) * R_) for q in np.arange(6) * np.pi / 3]).difference(G.Point(0, 0).buffer(R_ * .5, 8)); y0 = y1 - h * .42
    fold = lambda u, v: .16 + .05 * np.sin((u / w + .5) * 9 + (h * .42 - v) / h * 2.5) * np.clip((h * .42 - v) / h, 0, 1) * 5 / 6
    sheet('cloth', grid(nut, .1), lambda q: np.array([F.p(a + u, y0 + v, fold(u, v) + .022) for u, v in q]), F.N, mark)
def awning(F, u0, u1, h, drop, out, col, stripes, r):
    """cloth from a rod on the wall down to a rope along its front: no poles in the way"""
    m, k = max(5, int((u1 - u0) / .42) // 2 * 2 + 1), 5; g = np.array([[F.p(u0 + (u1 - u0) * i / (m - 1), h - drop * j / (k - 1) - .12 * np.sin(np.pi * i / (m - 1)) * np.sin(np.pi * (.1 + .9 * j / (k - 1))), .06 + out * j / (k - 1)) for j in range(k)] for i in range(m)]); cloth(g, col, r, stripes); f = g[:, -1]
    lip = np.array([[q - Y3 * .24 * z + F.N * .01 for z in (0, 1)] for q in f]); cloth(lip, stripes if stripes is not None else col, r, col if stripes is not None else None); tube('wood', f + Y3 * .01, .025, C_['timber3'], 6)
    for i in (0, m // 2, m - 1): bm(F.p(u0 + (u1 - u0) * i / (m - 1), h - drop - .55, .02), f[i], .05, .06, r, C_['timber3'])
def crate(c, s, r, turn=0., col=None):
    """c its foot's middle, s (x, y, z) its size"""
    s = np.asarray(s, float); B = axes(turn); o = np.asarray(c, float) + Y3 * s[1] / 2; q = wood(r) if col is None else col; cbox('wood', o, s / 2 - .022, B, q * .85, .02, 0, 0, r); w = .05
    for a in range(3):                                        # its frame
        b, d = [k for k in range(3) if k != a]
        for u in (-1, 1):
            for v in (-1, 1): e = V3(0, 0, 0); e[b] = u * (s[b] / 2 - w); e[d] = v * (s[d] / 2 - w); h = V3(w, w, w); h[a] = s[a] / 2; cbox('wood', o + B @ e, h, B, shade(q, r, .06), .014, .003, 0, r)
def barrel(c, rad, h, r):
    c = np.asarray(c, float); q = wood(r); lathe('wood', c, [(rad * .84, 0), (rad * .97, h * .28), (rad, h * .5), (rad * .97, h * .72), (rad * .84, h), (0, h)], q, None, 14); [lathe('metal', c, [(rad * k_ + .012, h * a - .035), (rad * k_ + .016, h * a + .035)], C_['iron'], None, 14) for a, k_ in ((.12, .90), (.34, .985), (.66, .985), (.88, .90))]
def sack(c, s, r, turn=0.): ball('cloth', np.asarray(c, float) + Y3 * s[1] / 2, .5, shade(C_['sack'], r), int(r.integers(1e6)), .06, (10, 6), s, R=axes(turn))
def ivy(p, n_, w, l, r):
    """leaves hanging over an edge: p a point on it, n_ outward"""
    a = np.cross(Y3, n_)
    for k in range(int(w * 5)):
        x = r.uniform(-w / 2, w / 2); L_ = l * r.uniform(.35, 1) * (1 - abs(x) / w * .7); y = 0.
        while y < L_: s = r.uniform(.09, .17); c = p + a * (x + r.normal() * .05) - Y3 * y + n_ * r.uniform(.05, .13); d = unit(a * r.normal() + Y3 * -1.2); e = np.cross(n_, d); V = np.array([c + d * s, c + e * s * .7, c - d * s * .6, c - e * s * .7]); n = unit(n_ + Y3 * .5 + a * r.normal() * .4); bag.add('leaf', np.r_[V, V], np.tile(n, (8, 1)), shade(C_['leaf' if r.random() < .6 else 'leaf2'], r, .16), np.array([(0, 1, 2), (0, 2, 3), (6, 5, 4), (7, 6, 4)]), False); y += s * r.uniform(1.0, 1.7)
