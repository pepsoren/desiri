"""Old town: plaster and timber over stone, holes in the roofs, some of it patched."""
from layout import *; from walls import C_, shade, Run, tri2, flags, stone, _lean, NEAR, REACH
class Loc:
    """u along the front, v into the house, h plan height"""
    def __init__(s, c, R): s.c, s.R = np.asarray(c, float), R; s.U = np.array([R[0, 0], 0, R[1, 0]]); s.V = np.array([R[0, 1], 0, R[1, 1]]); s.Y = np.array([0, 1., 0])
    def __call__(s, u, v, h): q = s.c + s.R @ [u, v]; return np.array([q[0], h - OFF, q[1]])
    def ax(s): return np.stack([s.U, s.Y, s.V], 1)
def wood(r): return shade([C_['timber'], C_['timber2'], C_['timber3']][r.integers(3)], r, .12)
def bm(a, b, w, d, r, col=None, up=(0, 1, 0), bevel=.03, rough=.012, mat='wood'): beam(mat, a, b, w, d, wood(r) if col is None else col, bevel, rough, up, r=r)
class Face:
    """one wall of a house seen from outside: s to the right along A, h up"""
    def __init__(s, O, A, N): s.O, s.A, s.N = np.asarray(O, float), unit(A), unit(N)
    def p(s, a, h, out=0.): return s.O + s.A * a + np.array([0, h - OFF - s.O[1], 0]) + s.N * out
    def panel(s, mat, poly, col, out=0., t=.3, **k): slab(mat, A.translate(poly, 0, -OFF - s.O[1]), s.O + s.N * out, s.A, (0, 1, 0), s.N, t, col, **k)
def levels(y0, y1, r, course=.5):
    """the courses of a house, the same all round it: walls, corners and door posts are laid on them"""
    n = max(1, int(round((y1 - y0) / course))); t = np.linspace(y0, y1, n + 1); t[1:-1] += r.uniform(-.05, .05, n - 1); return t
def stones(F, w0, w1, h0, h1, holes, r, pal, course=.5, long=(.55, 1.2), out=(.012, .027), ys=None, taken=(), ends=None):
    """whole stones between what is there already: corner stones (ends: how far they reach in, per course), door posts (taken: course, from, to, how high), openings. Never one over another, and none left out: beside an arch they are cut to it"""
    fr = frame(F.A); ys = levels(h0, h1, r, course) if ys is None else ys; q0, q1, n_ = F.p(0, OFF)[[0, 2]], F.p(1, OFF)[[0, 2]], F.N[[0, 2]]; put = lambda: (r.uniform(*out), shade(pal[r.integers(len(pal))], r))
    def lay(g):
        a, y, b, z = g.bounds; e, c = put()
        if b - a < .05 or z - y < .05: return
        if g.area > .985 * (b - a) * (z - y): cbox('stone', F.p((a + b) / 2, (y + z) / 2, e - .13), ((b - a) / 2 - .009, (z - y) / 2 - .009, .13), fr, c, .04, .008, 0, r); return
        for k in shapely.get_parts(g.buffer(-.009, join_style='mitre')):
            if k.geom_type == 'Polygon' and k.area > .004: stone(q0, q1, n_, _lean(np.array(k.exterior.coords)[:-1]), e, c, .035, 'stone', .13)
    for k, (y, z) in enumerate(zip(ys, ys[1:])):
        if z < h0 + .05 or y > h1 - .05: continue
        y = max(y, h0); e = ends[k] if ends is not None else (0, 0); row = G.box(w0 + e[0], y, w1 - e[1], z).difference(shapely.unary_union([G.box(a, y - .1, b, v) for q, a, b, v in taken if q == k]))
        if holes is not None and not holes.is_empty: row = row.difference(holes)
        for part in shapely.get_parts(row):
            if part.geom_type != 'Polygon' or part.area < .01: continue
            a, _, b, _ = part.bounds; n = max(1, int(round((b - a) / np.mean(long) + r.uniform(-.3, .3)))); t = np.linspace(a, b, n + 1); t[1:-1] += r.uniform(-.24, .24, n - 1) * (b - a) / n; bits = [q for u, v in zip(t, t[1:]) for q in shapely.get_parts(part.intersection(G.box(u, y - 1, v, z + 1))) if q.geom_type == 'Polygon' and q.area > 1e-4]
            while len(bits) > 1:                                  # a chip too small to be a stone belongs to the one beside it
                i = min(range(len(bits)), key=lambda i: bits[i].area)
                if bits[i].area > .05 and min(np.ptp(np.array(bits[i].bounds).reshape(2, 2), axis=0)) > .12: break
                j = max((j for j in range(len(bits)) if j != i), key=lambda j: bits[i].intersection(bits[j]).length); g = shapely.unary_union([bits[i], bits[j]])
                if bits[i].intersection(bits[j]).length < .03 or g.geom_type != 'Polygon': break
                bits = [q for m, q in enumerate(bits) if m not in (i, j)] + [g]
            for g in bits: lay(g)
def keyed(ys, y, th):
    """how much higher the stone in an arch's crown is than its neighbours: up to the next course, so that no chip is left over it"""
    t = [] if ys is None else [q - y - th - .012 for q in ys if .06 < q - y - th < .5]; return min(t) if t else .12
def crown(x, y, w, up, rise, th=.32, ys=None):
    """what an arch and the ring of stones round its head take up"""
    R_ = (w * w / 4 + rise * rise) / (2 * rise); yc = y + up + rise - R_; a1 = np.arcsin(w / 2 / R_); a = np.linspace(-a1, a1, 25); n = max(5, int(w / .34) // 2 * 2 + 1); k = np.linspace(-a1 / n, a1 / n, 3); arc = lambda a, q: np.c_[x + np.sin(a) * q, yc + np.cos(a) * q]
    return shapely.unary_union([low_arch(w, up, rise, x, y), G.Polygon(np.r_[arc(a, R_ + th), arc(a, R_ - .05)[::-1]]), G.Polygon(np.r_[arc(k, R_ + th + keyed(ys, y + up + rise, th)), arc(k, R_)[::-1]])]).buffer(.012, join_style='mitre')
def low_arch(w, up, rise, x, y, n=8):
    """an opening `up` high at its sides and `rise` more in the middle: the same line the plan's way through has"""
    k = Vault((0, 0), (0, 1), w, 0, up, rise); u = np.r_[-w / 2, -np.cos(np.linspace(0, np.pi, n + 1))[1:-1] * w / 2, w / 2]; return G.Polygon([(x - w / 2, y), *zip(x + u, y + k.over(u)), (x + w / 2, y)])
def voussoirs(F, x, y, w, up, rise, r, pal, th=.32, out=NEAR, jamb=True, ys=None):
    """wedges round a low arch, squared stones down its sides. ys: on these courses; says which part of each course they take"""
    R_ = (w * w / 4 + rise * rise) / (2 * rise); yc = y + up + rise - R_; a1 = np.arcsin(w / 2 / R_); n = max(5, int(w / .34) // 2 * 2 + 1); a = np.linspace(-a1, a1, n + 1)
    for a0, b0 in zip(a, a[1:]):
        m = (a0 + b0) / 2; key = abs(m) < 1e-6; t = th + (keyed(ys, y + up + rise, th) if key else 0); q = R_ + t / 2; d = F.A * np.sin(m) + np.array([0, np.cos(m), 0]); cbox('stone', F.p(x + np.sin(m) * q, yc + np.cos(m) * q, out - .15), (t / 2, (b0 - a0) * q / 2 * .97, .15), np.stack([d, np.cross(F.N, d), F.N], 1), shade(pal[r.integers(len(pal))], r), .03, .006, 0, r)
    if ys is not None:
        got = []; rows = [(k, max(u, y - .15), min(v, y + up + .08)) for k, (u, v) in enumerate(zip(ys, ys[1:]))]; rows = [q for q in rows if q[2] - q[1] > .06]; low = None
        if len(rows) > 1 and rows[-1][2] - rows[-1][1] < .24: low = rows.pop()[0]; rows[-1] = (*rows[-1][:2], y + up + .08)      # no thin one under the arch
        for k, u, v in rows:
            for sg in (-1, 1):
                if v - u > .06: l = (.26, .18)[k % 2]; cbox('stone', F.p(x + sg * (w / 2 + l), (u + v) / 2, out - .15), (l, (v - u) / 2 - .008, .15), frame(F.A), shade(pal[r.integers(len(pal))], r), .03, .004, 0, r); got += [(q, x + sg * (w / 2 + l) - l, x + sg * (w / 2 + l) + l, v) for q in ((k, low) if low == k + 1 else (k,))]
        return got
    if jamb:
        for sg in (-1, 1):
            z = y - .15
            while z < y + up - .05: ch = min(r.uniform(.38, .6), y + up + .1 - z); l = r.uniform(.17, .25); cbox('stone', F.p(x + sg * (w / 2 + l), z + ch / 2, out - .15), (l, ch / 2 - .01, .15), frame(F.A), shade(pal[r.integers(len(pal))], r), .03, .006, 0, r); z += ch
def window(F, x, y, w, h, r, kind, deep=.045, near=False):
    """dark behind, a frame, and what is left of the rest. near: where a body can come nothing stands out"""
    k_ = .3 if near else 1.; z = lambda front, half: min(front, NEAR if near else .06) - half
    F.panel('plain', G.box(x - w/2, y, x + w/2, y + h), C_['black'] * .6, -deep, .02)
    for a, b in (((x - w/2 - .12, y - .07), (x + w/2 + .12, y - .07)), ((x - w/2 - .1, y + h + .06), (x + w/2 + .1, y + h + .06)), ((x - w/2 - .05, y), (x - w/2 - .05, y + h)), ((x + w/2 + .05, y), (x + w/2 + .05, y + h))): bm(F.p(*a, z(.09, .08)), F.p(*b, z(.09, .08)), .16, .16, r, up=F.N)
    if kind == 0:
        for k in (1, 2): bm(F.p(x - w/2 + w * k / 3, y, -.045), F.p(x - w/2 + w * k / 3, y + h * (1 if k == 1 else r.uniform(.4, 1)), -.045), .06, .05, r, up=F.N)
        bm(F.p(x - w/2, y + h * .5, -.045), F.p(x + w/2, y + h * .5, -.045), .06, .05, r, up=F.N)
    elif kind == 1:
        for k in range(3): q = y + h * (.18 + .3 * k); bm(F.p(x - w/2 - .2, q + r.normal() * .1 * k_, z(.12, .025)), F.p(x + w/2 + .2, q + r.normal() * .14 * k_, z(.12, .025)), .05, .24, r, up=(0, 1, 0))
    if kind in (0, 2):
        for sg in (-1, 1):
            if r.random() < .22: continue
            tilt = r.normal() * (12 if r.random() < .3 and not near else 1.5); c = F.p(x + sg * (w / 2 + w * .26 + .08), y + h / 2, z(.13, .03)); B = frame(F.A) @ axes(0, tilt); [cbox('wood', c + B @ V3((k - .5) * w * .24, 0, 0), (w * .115, h / 2, .03), B, wood(r) * .95, .012, .004, 0, r) for k in (0, 1)]; near or [cbox('wood', c + B @ V3(0, q * h * .3, .045), (w * .22, .05, .02), B, wood(r) * .8, .01, 0) for q in (-1, 1)]
def door(F, x, y, w, up, rise, r, kind=0):
    """shut: boards in the arch, a hand's breadth back"""
    F.panel('wood', low_arch(w, up, rise, x, y), C_['timber3'] * .55, -.055, .02); n = 5; R_ = (w * w / 4 + rise * rise) / (2 * rise)
    for k in range(n): u = -w/2 + w * (k + .5) / n; e = abs(u) + w / n / 2; hh = up + np.sqrt(R_ ** 2 - e ** 2) - (R_ - rise); cbox('wood', F.p(x + u, y + hh / 2, -.05), (w / n / 2 - .008, hh / 2, .03), frame(F.A), wood(r), .012, .003, 0, r)
    for q in (.22, .66): cbox('metal', F.p(x - .03, y + (up + rise) * q, -.012), (w * .44, .05, .012), frame(F.A), C_['iron'], .008)
    if kind == 2: cbox('metal', F.p(x + .1, y + (up + rise) * .5, -.01), (w * .3, up * .14, .02), frame(F.A) @ axes(0, 3), C_['rust'], .01, .004, 0, r)
def tiles(L, side, W, D, eave, rise, over, holes, r, cols, step=.36, rows=.62):
    """one slope: side -1 front, 1 back. eave: plan height at the wall line"""
    run = D / 2 + over; sl = rise / (D / 2); Ls = np.hypot(run, run * sl); dn = unit(L.V * side - np.array([0, sl, 0])); n = unit(np.cross(L.U, dn)); n = n if n[1] > 0 else -n; top = L(0, 0, eave + rise); w0 = W / 2 + .38; m = int(2 * w0 / step); u = np.linspace(-w0, w0, m + 1); a = np.linspace(0, np.pi, 4); prof = np.c_[np.cos(a), np.sin(a)]; k = int(np.ceil(Ls / rows)); F0 = []
    under = G.box(-w0 + .02, 0, w0 - .02, Ls - .02)
    slab('wood', under, top + n * .045, L.U, dn, n, .11, C_['timber3'] * .8, back=True)
    for i in range(m):
        um = (u[i] + u[i+1]) / 2; j0 = r.uniform(-.06, .06)
        for j in range(k):
            s0, s1 = j * rows + j0, min((j + 1) * rows + j0 + .06, Ls + r.uniform(-.03, .01)); s0 = max(s0, 0)
            if s1 - s0 < .1 or holes.contains(G.Point(um, (s0 + s1) / 2)): continue
            off = r.normal() * .012; rad = step * .5; q0, q1 = top + L.U * (um + off) + dn * s0 + n * .02, top + L.U * (um + off * .5) + dn * s1 + n * (.075 + r.uniform(0, .02)); V = np.concatenate([q + np.outer(prof[:, 0] * rad * 1.02, L.U) + np.outer(prof[:, 1] * rad * .62, n) for q in (q0, q1)] + [q1[None] - n * .03]); N = np.concatenate([np.outer(prof[:, 0], L.U) + np.outer(prof[:, 1], n)] * 2 + [dn[None]]); z = np.arange(3); edge = not holes.is_empty and holes.distance(G.Point(um, (s0 + s1) / 2)) < .7; F_ = np.r_[np.c_[z, z + 1, z + 5], np.c_[z, z + 5, z + 4]]; t = V[F_[0]]; F_ = F_ if np.cross(t[1] - t[0], t[2] - t[0]) @ N[1] > 0 else F_[:, ::-1]; c = shade(cols[r.integers(len(cols))], r, .13); bag.add('roof', V, N, c, F_, False)
            E = np.r_[V[4:8], q1[None]]; Fe = np.array([(4, b, b + 1) for b in range(3)]); t = E[Fe[1]]; Fe = Fe if np.cross(t[1] - t[0], t[2] - t[0]) @ dn > 0 else Fe[:, ::-1]; bag.add('roof', E, np.tile(dn, (5, 1)), c * .45, Fe, False)
            if edge or j == 0: bag.add('roof', np.r_[V[:4], q0[None] - n * .03], np.tile(-dn, (5, 1)), c * .45, Fe, False)      # and its upper end, where no tile lies over it
            bag.add('roof', V[[0, 3, 7, 4]], np.tile(-n, (4, 1)), c * .4, np.array([(0, 1, 2), (0, 2, 3)]), False)      # shut from below
    c_ = top + dn * (Ls + .06) / 2 - n * .10; cbox('wood', c_, (w0 + .02, .035, (Ls + .06) / 2), np.stack([L.U, n, np.cross(L.U, n)], 1), C_['timber3'] * .75, .01, 0, 0)       # boards under all of it: shut from below and where tiles are gone
    if not holes.is_empty:                                    # bare planks where tiles are gone
        s_ = 0.
        while s_ < Ls - .3:
            b_ = r.uniform(.17, .24)
            for q in shapely.get_parts(holes.buffer(.12).intersection(G.box(-w0 + .1, s_, w0 - .1, min(s_ + b_, Ls - .15)))):
                if q.is_empty or q.area < .02: continue
                x0, _, x1, _ = q.bounds; cbox('wood', top + L.U * (x0 + x1) / 2 + dn * (s_ + b_ / 2) + n * .05, ((x1 - x0) / 2, .03, b_ / 2 - .006), np.stack([L.U, n, np.cross(L.U, n)], 1), wood(r) * .8, .01, .004, 0, r)
            s_ += b_
def roof(L, W, D, eave, rise, r, cols, holes=1, over=.55, patch=False, walls=True):
    run = np.hypot(D / 2 + over, (D / 2 + over) * rise / (D / 2)); hs = {-1: [], 1: []}
    for k in range(holes): sd = [-1, 1][(k + r.integers(2)) % 2]; x, y, q = r.uniform(-W * .32, W * .32), r.uniform(run * .15, run * .6), r.uniform(.8, 1.5); hs[sd] += [G.Point(x + a, y + b).buffer(q * c, quad_segs=3) for a, b, c in ((0, 0, 1), (r.uniform(-1.2, 1.2), r.uniform(-.6, .8), .75), (r.uniform(-1, 1), r.uniform(.3, 1.2), .6))]
    for sd in (-1, 1): tiles(L, sd, W, D, eave, rise, over, shapely.unary_union(hs[sd]) if hs[sd] else G.Polygon(), r, cols)
    w0 = W / 2 + .38; x = -w0
    while x < w0 - .1: w = r.uniform(.45, .6); r.random(); tube('roof', [L(x, 0, eave + rise + .08), L(min(x + w + .06, w0), 0, eave + rise + .10)], .17, shade(cols[0], r) * .9, 7); x += w
    sl = rise / (D / 2)
    for e in (-1, 1):                                         # boards along the gables
        for sd in (-1, 1): bm(L(e * (W / 2 + .36), 0, eave + rise - .02), L(e * (W / 2 + .36), sd * (D / 2 + over), eave - over * sl - .02), .10, .30, r, C_['timber3'] * 1.1)
    if patch:
        sd = [-1, 1][r.integers(2)]; dn = unit(L.V * sd - np.array([0, sl, 0])); n = unit(np.cross(L.U, dn)); n = n if n[1] > 0 else -n; x, y = r.uniform(-W * .2, W * .2), run * .5
        for k in range(9): a = L(x + (k - 4) * .17, 0, eave + rise); tube('metal', [a + dn * (y - .9) + n * .13, a + dn * (y + .9) + n * .13], .095, C_['rust'] * (1.1 if k % 2 else .9), 6)
    w1 = W / 2 + .40; bag.hull([L(u, np.cos(a) * .16, eave + rise + .09 + np.sin(a) * .16) for u in (-w1, w1) for a in np.arange(8) * np.pi / 4]); walls and bag.hull([L(u, v, z) for u in (-W / 2, W / 2) for v, z in ((-D / 2, eave), (D / 2, eave), (0, eave + rise), (0, eave - .4))])
    for sd in (-1, 1): e = np.array([0, -(over + .015) * sl, 0]) + L.V * sd * (D / 2 + over + .015); n = unit(np.cross(L.U, unit(L.V * sd - np.array([0, sl, 0])))); n = n if n[1] > 0 else -n; bag.hull([L(u, 0, eave) + q + n * z for u in (-w1, w1) for q in (np.array([0, rise, 0]), e) for z in (.12, -.12)])
PLA = ['plaster', 'plaster2', 'plaster3', 'plaster', 'plaster2']; ROOFS = [['roof', 'roof2', 'roof3'], ['slate', 'roof3', 'slate'], ['roof2', 'roof3', 'roof']]
SP = [C_['stone'], C_['stone2'], C_['warm'], C_['stone']]
def faces(h, L, jut=0.):
    W, D = h.W, h.D; j = jut if isinstance(jut, dict) else dict.fromkeys(('front', 'back', 'left', 'right'), jut); f, b, l, r_ = j['front'], j['back'], j['left'], j['right']; q = lambda u, v: L(u, v, OFF)
    return dict(front=(Face(q(-W/2 - l, -D/2 - f), L.U, -L.V), W + l + r_), back=(Face(q(W/2 + r_, D/2 + b), -L.U, L.V), W + l + r_), left=(Face(q(-W/2 - l, D/2 + b), -L.V, -L.U), D + f + b), right=(Face(q(W/2 + r_, -D/2 - f), L.V, L.U), D + f + b))
def before(F, w, n=9, out=.3):
    """the ground along the foot of a wall: heights at n places from one end to the other; None where masonry stands against it"""
    g = [];
    for a in np.linspace(.05, .95, n) * w: p = F.p(a, OFF, out); q = P.height(p[0], p[2], 13); full = P.height(p[0], p[2]); g.append(q)
    return np.array([q if q is not None else np.nan for q in g])
def frames(F, w, y0, y1, mid, ho, r):
    """a plastered ground storey: dark joints between its foot stones, over them a sill, posts and a brace here and there, all of it flush"""
    F.panel('stone', G.box(0, y0, w, y1 - .1).difference(ho), C_['seam'], .003, .01); o = NEAR - .12; free = lambda a, b: not ho.intersects(G.box(a, y1, b, mid)); xs = [q for q in np.linspace(.75, w - .75, max(2, int(round((w - 1.5) / 1.5)) + 1)) if free(q - .22, q + .22)]
    if mid - y1 < .9: return
    e = [.57] + [q for g in getattr(ho, 'geoms', [ho]) if not g.is_empty and g.bounds[1] < y1 + .12 and g.bounds[3] > y1 for q in (g.bounds[0] - .3, g.bounds[2] + .3)] + [w - .57]
    for a, b in sorted(zip(e[::2], e[1::2])): b - a > .5 and bm(F.p(a, y1 - .02, o), F.p(b, y1 - .02, o), .2, .24, r)
    bm(F.p(0, mid - .12, o), F.p(w, mid - .12, o), .2, .24, r)
    for x in xs: bm(F.p(x, y1 + .06, o), F.p(x, mid - .2, o), .19, .24, r, up=F.N)
    for k, (a, b) in enumerate(zip(xs, xs[1:])):
        if b - a < 2.2 and free(a, b) and k % 2 == 0: bm(F.p(a + .08, y1 + .12, o - .012), F.p(b - .08, mid - .26, o - .012), .15, .22, r, up=F.N)
def house(h, i, r):
    L = Loc(h.c, h.R); W, D = h.W, h.D; pc = shade(C_[PLA[i % 5]], r, .08); stone_low = i % 3 != 1; mid, top = h.mid, h.top; lo = faces(h, L)
    land = {n: np.where((g := before(F, w)) > top - 3, np.nan, g) for n, (F, w) in lo.items()}; low = {n: np.nanmin(g) if np.isfinite(g).any() else h.base for n, g in land.items()}; high = {n: np.nanmax(g) if np.isfinite(g).any() else -9. for n, g in land.items()}; shut = {n: ~np.isfinite(g) for n, g in land.items()}
    at = lambda n, s: float(np.interp(s / lo[n][1], np.linspace(.05, .95, 9)[~shut[n]], land[n][~shut[n]])) if (~shut[n]).any() else None
    clear = lambda n, a, b: not shut[n][[int(np.clip(round((q / lo[n][1] - .05) / .9 * 8), 0, 8)) for q in (a, b)]].any()
    rq = rng('courses', i); plast = not (stone_low or h.mode); ys = levels(min(low.values()) - .3, mid - (.24 if plast else .1), rq); reach = {n: np.zeros((len(ys) - 1, 2)) for n in lo}; big = (.3, .2) if plast else (.42, .26)
    # corner stones, long one way and then the other, on the courses of the walls they hold together
    for u, v, n, m in ((-1, -1, 'front', 'left'), (1, -1, 'front', 'right'), (-1, 1, 'back', 'left'), (1, 1, 'back', 'right')):
        for k, (y0, y) in enumerate(zip(ys, ys[1:])):
            for a, b in (big, big[::-1], (.2, .2)) if k % 2 else (big[::-1], big, (.2, .2)):      # as long as the masonry it stands in
                if all(P.within(*L(u * (W/2 - q), v * (D/2 - p), 0)[[0, 2]], z_) for q in (.1, 2 * a - .08) for p in (.1, 2 * b - .08) for z_ in (y0 + .05, y - .05)):
                    cbox('stone', L(u * (W/2 - a + NEAR - .004), v * (D/2 - b + NEAR - .004), (y0 + y) / 2), (a, (y - y0) / 2 - .008, b), L.ax(), shade(SP[rq.integers(4)], rq), .035, .002, 0, rq); reach[n][k, int((n == 'front') == (u > 0))] = 2 * a - NEAR + .004; reach[m][k, int((m == 'right') == (v > 0))] = 2 * b - NEAR + .004; break
    for n, (F, w) in lo.items():                              # ---- the ground storey, from below the lowest ground beside it
        hol = []; hol2 = []; wins = []; taken = []; base = low[n] - .3; near = lambda y: y < high[n] + REACH
        ways = [({'front': u + W / 2, 'back': W / 2 - u}[m], a, z, up, ri) for m, u, a, z, up, ri in h.open if m == n]
        if h.mode == 2:
            for d in DOORS:
                if d['room'] == 0:
                    q = np.linalg.solve(h.R, d['o'] - h.c); s_ = {'front': q[0] + W / 2, 'back': W / 2 - q[0], 'left': D / 2 - q[1], 'right': q[1] + D / 2}[n]; on_ = {'front': q[1] < -D / 2 + .1, 'back': q[1] > D / 2 - .1, 'left': q[0] < -W / 2 + .1, 'right': q[0] > W / 2 - .1}[n]
                    if on_: ways.append((s_, d['w'], d['z0'], d['spring'], d['rise']))
        for x, a, z, up, ri in ways: g_ = at(n, x); hol.append(low_arch(a, up, ri, x, z).union(G.box(x - a / 2, z - (.7 if g_ is None or g_ > z - .3 else 0), x + a / 2, z + .1))); taken += voussoirs(F, x, z, a, up, ri, r, SP, ys=ys); hol2 += [crown(x, z, a, up, ri, ys=ys), hol[-1]]
        if h.mode == 0 and n in ('front', 'back'):
            x, a, up = (W * (.3 if i % 2 else .68), 1.5, 2.1) if n == 'front' else (w * .35, 1.3, 1.95)
            if clear(n, x - a, x + a): z = max(at(n, x - a / 2), at(n, x), at(n, x + a / 2)); door(F, x, z, a, up, .3, r, i % 3 if n == 'front' else 1); hol.append(low_arch(a, up, .3, x, z)); taken += voussoirs(F, x, z, a, up, .3, r, SP, .28, ys=ys); hol2 += [crown(x, z, a, up, .3, .28, ys=ys), G.box(x - a / 2 - .13, z - .45, x + a / 2 + .13, z + .01)]; cbox('stone', F.p(x, z - .22, NEAR - .15), (a / 2 + .12, .22, .15), frame(F.A), C_['stone'], .03); wins.append((W - x if n == 'front' else w * .76, 1.0, .95, 1.05))
        if n in ('left', 'right') and h.mode != 2: wins.append((w * .5, 1.1, .9, 1.0))
        for x, up, a, b in wins:
            if not clear(n, x - a, x + a) or at(n, x) + up + b > mid - .3: continue
            y = at(n, x) + up; hol.append(G.box(x - a/2, y, x + a/2, y + b)); hol2.append(hol[-1].buffer(.12, join_style='mitre')); window(F, x, y, a, b, r, r.integers(0, 3), near=near(y))
        ho = shapely.unary_union(hol) if hol else G.Polygon(); F.panel('stone' if stone_low or h.mode else 'plaster', G.box(0, base, w, mid).difference(ho), pc if not (stone_low or h.mode) else C_['seam'], 0, .09); sheet('wood', G.box(0, base, w, mid).difference(ho), lambda p, F=F: F.p(0, 0, -.003) + p[:, :1] * F.A + p[:, 1:] * V3(0, 1, 0), -F.N, C_['black'])
        ho2 = shapely.unary_union(hol2) if hol2 else None
        if not plast: stones(F, 0, w, base + .02, mid, ho2, r, SP, .5, (.55, 1.3), ys=ys, taken=taken, ends=reach[n])
        else: y1 = high[n] + .5 if high[n] > 0 else base + .9; y1 = ys[np.abs(ys - y1).argmin()]; stones(F, 0, w, base + .02, y1, ho2, r, SP, ys=ys, taken=taken, ends=reach[n]); frames(F, w, base + .02, y1, mid, ho, r)
    if h.mode:
        for v in np.arange(-D/2 + .9, D/2 - .5, 1.15): bm(L(-W/2 + .4, v, mid - .32), L(W/2 - .4, v, mid - .32), .2, .22, r); bag.hull([L(q * (W/2 - .4), v + a, mid - .32 + b) for q in (-1, 1) for a in (-.09, .09) for b in (-.1, .1)])
        bm(L(0, -D/2 + .4, mid - .46), L(0, D/2 - .4, mid - .46), .28, .2, r); bag.hull([L(a, q * (D/2 - .4), mid - .46 + b) for q in (-1, 1) for a in (-.13, .13) for b in (-.09, .1)]); h.mode == 1 and lamp(L(-W * .25, .35, mid - .72), r)
    # ---- the storey over it, a little further out where nobody walks close by
    jut = {n: (.38 if h.mode != 0 or i % 3 else .22) if high[n] + 2.3 < mid and not shut[n].any() else 0. for n in lo}; fw = faces(h, L, jut)
    if any(jut.values()): bag.hull([L(u, v, z) for u in (-W / 2 - jut['left'], W / 2 + jut['right']) for v in (-D / 2 - jut['front'], D / 2 + jut['back']) for z in (mid - .06, top)])
    W2, D2 = W + jut['left'] + jut['right'], D + jut['front'] + jut['back']; L2 = Loc(h.c + h.R @ [(jut['right'] - jut['left']) / 2, (jut['back'] - jut['front']) / 2], h.R); rise = D2 * (.44 + .05 * (i % 3))       # the roof sits on the storey under it
    for n, (F, w) in fw.items():
        close = lambda y: y < high[n] + REACH; hol = []; ns = 3 if n in ('front',) and W > 8.2 else 2 if n in ('front', 'back') else 1; hh = min(1.35, top - mid - 1.1); T = .24; o_ = -.075 if jut[n] == 0 else -.06
        for k in range(ns):
            x = w * (k + .5) / ns + r.normal() * .1; y = mid + .75
            if shut[n].all(): continue
            hol.append(G.box(x - .48, y, x + .48, y + hh)); window(F, x, y, .96, hh, r, int(r.choice([0, 0, 1, 2, 2])), near=close(y) or jut[n] == 0)
        poly = G.box(0, mid, w, top)
        if n in ('left', 'right'): d2 = w / 2; poly = shapely.unary_union([poly, G.Polygon([(0, top), (w, top), (d2, top + rise)])]); y = top + .25; hol.append(G.box(d2 - .35, y, d2 + .35, y + .9)); window(F, d2, y, .7, .9, r, 1 if r.random() < .5 else 3)
        F.panel('plaster', poly.difference(shapely.unary_union(hol)) if hol else poly, pc, 0, .3 if jut[n] else .09); xs = [0.12, w - .12] + [w * k / ns for k in range(1, ns)]
        for y in (mid + .12, top - .1): bm(F.p(-.04 if jut[n] else 0, y, o_), F.p(w + (.04 if jut[n] else 0), y, o_), .2, T + (.04 if jut[n] else 0), r)
        for x in xs: bm(F.p(x, mid + .2, o_), F.p(x, top - .2, o_), .2, T, r, up=F.N)
        for k in range(ns):                                   # braces
            if r.random() < .75 or ns == 1: a, b = w * k / ns + .2, w * (k + .5) / ns - .62; sg = 1 if k % 2 == 0 else -1; m = w * (2 * k + 1) / ns; e = lambda q: q if sg > 0 else m - q; bm(F.p(e(a), mid + .3 if r.random() < .5 else top - .3, o_ - .02), F.p(e(b), (top - .3) if r.random() < .5 else mid + .5, o_ - .02), .15, .2, r, up=F.N)
        if jut[n]: sheet('wood', G.box(0, 0, w, .45), lambda p, F=F: F.p(0, mid - .02) + p[:, :1] * F.A - p[:, 1:] * F.N, V3(0, -1, 0), C_['timber3'] * .6); sheet('wood', G.box(0, 0, w, .45), lambda p, F=F: F.p(0, mid - .0195) + p[:, :1] * F.A - p[:, 1:] * F.N, V3(0, 1, 0), C_['black'])
        if n in ('front', 'back') and jut[n]:
            for x in np.arange(.5, w - .2, .85): bm(F.p(x, mid - .03, .07), F.p(x, mid - .03, -.6), .18, .2, r)
        elif n in ('left', 'right'): bm(F.p(w / 2, top, o_), F.p(w / 2, top + .2, o_), .2, .2, r, up=F.N); bm(F.p(w * .22, top + .05, o_ - .01), F.p(w / 2 - .1, top + rise * .82, o_ - .01), .14, .16, r, up=F.N); bm(F.p(w * .78, top + .05, o_ - .01), F.p(w / 2 + .1, top + rise * .82, o_ - .01), .14, .16, r, up=F.N)
    roof(L2, W2, D2, top, rise, r, [C_[c] for c in ROOFS[i % 3]], [1, 2, 0, 1, 2, 1, 1, 2, 1, 0, 1][i % 11], patch=i % 4 == 1)
    if i % 2 == 0:                                            # a chimney
        q = L(W * .28, D * .16, top + rise * .55); [cbox('stone', q + V3(0, k * .42, 0), (.42 - .01 * k, .215, .36), L.ax(), shade(SP[r.integers(4)], r), .05, .004, 0, r, solid=True) for k in range(5)]; cbox('stone', q + V3(0, 2.1, 0), (.52, .09, .46), L.ax(), C_['dark'], .03, solid=True); 0 and bag.hull([q + L.ax() @ V3(a * .40, z, b * .34) for a in (-1, 1) for b in (-1, 1) for z in (-.6, 2.0)]); None
    return L, fw
def footbridge(r):
    a, b = V3(*FB[0]), V3(*FB[1]); d = b - a; W = np.hypot(*d); c = (a + b) / 2; R = np.array([[d[0], -d[1]], [d[1], d[0]]]) / W; L = Loc(c, R); D = 2.3; z0, z1 = FBZ
    for sg, F in ((-1, Face(L(-W/2, -D/2, OFF), L.U, -L.V)), (1, Face(L(W/2, D/2, OFF), -L.U, L.V))):
        hol = [G.box(W * k - .4, z0 + .9, W * k + .4, z0 + 1.7) for k in (.3, .5, .7)]; F.panel('plaster', G.box(0, z0, W, z1).difference(shapely.unary_union(hol)), C_['plaster'] * .95, 0, .2)
        for q in hol: b_ = q.bounds; window(F, (b_[0] + b_[2]) / 2, b_[1], .8, .8, r, int(r.integers(0, 2)))
        for y in (z0 + .1, z1 - .1): bm(F.p(0, y, -.06), F.p(W, y, -.06), .22, .22, r)
        for k in (.2, .4, .6, .8): bm(F.p(W * k, z0 + .2, -.06), F.p(W * k, z1 - .2, -.06), .18, .22, r, up=F.N)
        for k in (.02, .8): bm(F.p(W * k + .2, z0 + .25, -.05), F.p(W * (k + .17), z1 - .3, -.05), .14, .18, r, up=F.N)
    slab('wood', G.box(-W/2, -D/2, W/2, D/2), L(0, 0, z0 - .012), L.U, L.V, V3(0, -1, 0), .1, C_['timber3'] * .7)
    for x in np.arange(-W/2 + 2.2, W/2 - 2, .9): beam('wood', L(x, -D/2 - .25, z0 - .08), L(x, D/2 + .25, z0 - .08), .2, .22, wood(r), .03, 0, solid=True)
    for e in (-1, 1):
        for v in (-.8, .8):
            p = [L(e * (W/2 - .45 - 1.9 * np.sin(t)), v, z0 - .2 - 2.0 * (1 - np.sin(t)) * 1.0) for t in np.linspace(0, np.pi / 2, 5)]; [beam('wood', p[k], p[k+1], .22, .26, wood(r), .025, 0, solid=True) for k in range(4)]
    for e in (-1, 1): sheet('plaster', G.Polygon([(-D/2, z0), (D/2, z0), (D/2, z1), (0, z1 + .98), (-D/2, z1)]), lambda p, e=e: np.array([L(e * W/2, a, z) for a, z in p]), L.U * e, C_['plaster'] * .9)
    bag.hull([L(u, v, z) for u in (-W/2, W/2) for v, z in ((-D/2, z1 - .3), (D/2, z1 - .3), (-D/2, z1), (D/2, z1), (0, z1 + 1.))]); [sheet('plaster', G.Polygon([(-D/2, z1 - .3), (D/2, z1 - .3), (D/2, z1), (0, z1 + .98), (-D/2, z1)]), lambda p, e=e: np.array([L(e * (W/2 + 1.3), a, z) for a, z in p]), L.U * e, C_['plaster'] * .9) for e in (-1, 1)]; [cbox('plaster', L(e * (W/2 + .65), 0, z1 - .2), (.655, .22, D/2), L.ax(), C_['plaster'] * .9, .01, solid=True) for e in (-1, 1)]; roof(L, W + 2.6, D, z1, 1.0, r, [C_[c] for c in ROOFS[0]], 1, .4)
def lamp(p, r):
    """still working after all this time: pale green"""
    lathe('metal', p, [(0, .16), (.16, .16), (.15, .2), (.03, .3), (0, .32)], C_['iron'], None, 9); lathe('metal', p, [(0, -.24), (.1, -.24), (.14, -.18), (.12, -.16), (0, -.16)], C_['iron'], None, 9); lathe('glow', p, [(.105, -.16), (.115, 0), (.105, .16)], V3(.35, .95, .75), None, 9); [tube('metal', [p + V3(np.cos(a) * .13, -.17, np.sin(a) * .13), p + V3(np.cos(a) * .13, .17, np.sin(a) * .13)], .012, C_['iron'], 4) for a in np.arange(4) * 1.57]; tube('metal', [p + V3(0, .3, 0), p + V3(0, .75, 0)], .015, C_['iron'], 4); bag.lamps.append([float(q) for q in p]); bag.hull([p + V3(np.cos(a) * .14, z, np.sin(a) * .14) for a in np.arange(8) * np.pi / 4 for z in (-.22, .3)])
def rope(a, b, sag=.8, rad=.025, col='rope', n=9):
    t = np.linspace(0, 1, n)[:, None]; tube('wood', a + (b - a) * t - V3(0, 1, 0) * (4 * sag * t * (1 - t)), rad, C_[col], 5)
def awning(L, u0, u1, h, out, r, F, col='canvas'):
    """a canvas on two poles, sagging"""
    m, k = 7, 5; g = np.array([[F.p(u0 + (u1 - u0) * i / (m - 1), h - .75 * j / (k - 1) - .22 * np.sin(np.pi * i / (m - 1)) * np.sin(np.pi * (.15 + .85 * j / (k - 1))) + (.06 * r.normal() if j == k - 1 else 0), .1 + out * j / (k - 1)) for j in range(k)] for i in range(m)]); du, dv = np.gradient(g, axis=0), np.gradient(g, axis=1); N = np.cross(dv, du); N /= np.linalg.norm(N, axis=-1, keepdims=True); N *= np.sign(N[..., 1:2]); i, j = np.mgrid[:m-1, :k-1]; p = (i * k + j).ravel(); F_ = np.r_[np.c_[p, p + 1, p + k + 1], np.c_[p, p + k + 1, p + k]]; V = g.reshape(-1, 3); t = V[F_[0]]; F_ = F_ if np.cross(t[1] - t[0], t[2] - t[0])[1] > 0 else F_[:, ::-1]
    bag.on = True; bag.add('cloth', V, N.reshape(-1, 3), C_[col], F_); bag.on = False; bag.add('cloth', V - V3(0, .02, 0), -N.reshape(-1, 3), C_[col] * .6, F_[:, ::-1])
    for i in (0, m - 1): foot = g[i, -1] * [1, 0, 1]; y = P.height(foot[0], foot[2], h) or h - 3; bm(V3(foot[0], y - OFF - .1, foot[2]) + F.N * .1, g[i, -1] + V3(0, .15, 0), .1, .1, r); rope(g[i, -1], V3(foot[0], y - OFF, foot[2]) + F.N * .8, .02)
def dress():
    LS = []
    for i, h in enumerate(H): r = rng('house', i); LS.append(house(h, i, r))
    r = rng('town'); footbridge(r)
    for a, b in ((0, 6), (1, 7), (3, 8), (4, 9), (5, 10), (1, 6)):   # lines across the street, a few rags on them
        p, q = [LS[k][1]['front'][0].p(H[k].W * r.uniform(.3, .7), H[k].top - r.uniform(.3, .8), .1) for k in (a, b)]; c3 = r.uniform(.2, .8, 3)
        if G.LineString([p[[0, 2]], q[[0, 2]]]).distance(G.LineString(FB)) < 2.5: continue
        rope(p, q, 1.0, .022)
        for t in c3: c = p + (q - p) * t - V3(0, 4 * t * (1 - t), 0); cbox('cloth', c - V3(0, .4, 0), (.24, .38, .012), frame(q - p) @ axes(0, 0, r.normal() * 8), C_[['canvas', 'canvas2', 'bone'][r.integers(3)]] * .8, .01, .05, 0, r)
if __name__ == '__main__': P.build(); dress(); print({k: sum(map(len, v[3])) for k, v in bag.b.items()})
