"""Old town: plaster and timber over stone, holes in the roofs, some of it patched."""
from layout import *; from walls import C_, shade, Run, tri2, flags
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
def stones(F, w0, w1, h0, h1, holes, r, pal, course=.5, long=(.55, 1.2), out=(.02, .08), skip=0.):
    hs = holes.buffer(.04) if holes is not None and not holes.is_empty else None; y = h0; fr = frame(F.A)
    while y < h1 - .1:
        ch = min(course * r.uniform(.85, 1.15), h1 - y); d = w0 - r.uniform(0, .4)
        while d < w1:
            w = r.uniform(*long); a, b = max(d, w0), min(d + w, w1); d += w
            if b - a < .12: continue
            g = G.box(a, y, b, y + ch); g = g.difference(hs) if hs is not None and hs.intersects(g) else g
            for q in getattr(g, 'geoms', [g]):
                if q.is_empty or q.area < .03 or r.random() < skip: continue
                a0, b0, a1, b1 = q.bounds
                if q.area < .72 * (a1 - a0) * (b1 - b0): continue
                cbox('stone', F.p((a0 + a1) / 2, (b0 + b1) / 2, r.uniform(*out) - .13), ((a1 - a0) / 2 - .01, (b1 - b0) / 2 - .01, .13), fr, shade(pal[r.integers(len(pal))], r), .045, .015, 0, r)
        y += ch
def voussoirs(F, x, h0, w, h, r, pal, th=.34, out=.09, jamb=True):
    R_ = w / 2; yc = h0 + h - R_; n = max(7, int(R_ * 3.3) * 2 + 1); a = np.linspace(0, np.pi, n + 1)
    for a0, a1 in zip(a, a[1:]):
        m = (a0 + a1) / 2; key = abs(m - np.pi / 2) < .1; q = R_ + th / 2 + (.05 if key else 0); d = F.A * np.cos(m) + np.array([0, np.sin(m), 0]); cbox('stone', F.p(x + np.cos(m) * q, yc + np.sin(m) * q, out - .16), ((th + (.12 if key else 0)) / 2, (a1 - a0) * q / 2 * .97, .18), np.stack([d, np.cross(F.N, d), F.N], 1), shade(pal[r.integers(len(pal))], r), .035, .012, 0, r)
    if jamb:
        for sg in (-1, 1):
            y = h0
            while y < yc - .05: ch = min(r.uniform(.38, .6), yc - y); cbox('stone', F.p(x + sg * (R_ + r.uniform(.15, .22)), y + ch / 2, out - .16), (r.uniform(.17, .25), ch / 2 - .01, .18), frame(F.A), shade(pal[r.integers(len(pal))], r), .035, .012, 0, r); y += ch
def window(F, x, y, w, h, r, kind, deep=.32):
    """dark behind, a frame, and what is left of the rest"""
    F.panel('plain', G.box(x - w/2, y, x + w/2, y + h), C_['black'] * .6, -deep, .02)
    for a, b in (((x - w/2 - .12, y - .07), (x + w/2 + .12, y - .07)), ((x - w/2 - .1, y + h + .06), (x + w/2 + .1, y + h + .06)), ((x - w/2 - .05, y), (x - w/2 - .05, y + h)), ((x + w/2 + .05, y), (x + w/2 + .05, y + h))): bm(F.p(*a, .02), F.p(*b, .02), .16, .16, r, up=F.N)
    if kind == 0:
        for k in (1, 2): bm(F.p(x - w/2 + w * k / 3, y, -.12), F.p(x - w/2 + w * k / 3, y + h * (1 if k == 1 else r.uniform(.4, 1)), -.12), .06, .06, r, up=F.N)
        bm(F.p(x - w/2, y + h * .5, -.12), F.p(x + w/2, y + h * .5, -.12), .06, .06, r, up=F.N)
    elif kind == 1:
        for k in range(3): z = y + h * (.18 + .3 * k); bm(F.p(x - w/2 - .2, z + r.normal() * .1, .10), F.p(x + w/2 + .2, z + r.normal() * .14, .10), .05, .24, r, up=(0, 1, 0))
    if kind in (0, 2):
        for sg in (-1, 1):
            if r.random() < .22: continue
            tilt = r.normal() * (12 if r.random() < .3 else 2); c = F.p(x + sg * (w / 2 + w * .26 + .08), y + h / 2, .10); B = frame(F.A) @ axes(0, tilt); [cbox('wood', c + B @ V3((k - .5) * w * .24, 0, 0), (w * .115, h / 2, .03), B, wood(r) * .95, .012, .006, 0, r) for k in (0, 1)]; [cbox('wood', c + B @ V3(0, q * h * .3, .045), (w * .22, .05, .02), B, wood(r) * .8, .01, 0) for q in (-1, 1)]
def door(F, x, y, w, h, r, kind=0):
    F.panel('wood', arch2(w, h, 8, x, y), C_['timber3'] * .55, -.26, .02); n = 4
    for k in range(n):
        if kind == 1 and k == 2: continue
        u = x - w/2 + w * (k + .5) / n; hh = h - w/2 + np.sqrt(max(0, (w/2)**2 - (abs(u - x) + w/8 * .6)**2)); cbox('wood', F.p(u, y + hh / 2, -.20), (w / n / 2 - .012, hh / 2, .04), frame(F.A) @ axes(0, r.normal() * .5), wood(r), .015, .008, 0, r)
    for q in (.25, .68): cbox('metal', F.p(x - .05, y + h * q, -.145), (w * .42, .05, .02), frame(F.A), C_['iron'], .01)
    if kind == 2: cbox('metal', F.p(x + .1, y + h * .62, -.12), (w * .3, h * .16, .025), frame(F.A) @ axes(0, 7), C_['rust'], .01, .01, 0, r)
def tiles(L, side, W, D, eave, rise, over, holes, r, cols, step=.36, rows=.62):
    """one slope: side -1 front, 1 back. eave: plan height at the wall line"""
    run = D / 2 + over; sl = rise / (D / 2); Ls = np.hypot(run, run * sl); dn = unit(L.V * side - np.array([0, sl, 0])); n = unit(np.cross(L.U, dn)); n = n if n[1] > 0 else -n; top = L(0, 0, eave + rise); w0 = W / 2 + .38; m = int(2 * w0 / step); u = np.linspace(-w0, w0, m + 1); a = np.linspace(0, np.pi, 4); prof = np.c_[np.cos(a), np.sin(a)]; k = int(np.ceil(Ls / rows)); F0 = []
    under = G.box(-w0 + .1, 0, w0 - .1, Ls - .12).difference(holes.buffer(-.12)) if not holes.is_empty else G.box(-w0 + .1, 0, w0 - .1, Ls - .12)
    slab('wood', under, top, L.U, dn, n, .07, C_['timber3'] * .8, back=True)
    for i in range(m):
        um = (u[i] + u[i+1]) / 2; j0 = r.uniform(-.06, .06)
        for j in range(k):
            s0, s1 = j * rows + j0, min((j + 1) * rows + j0 + .06, Ls + r.uniform(-.05, .08)); s0 = max(s0, 0)
            if s1 - s0 < .1 or holes.contains(G.Point(um, (s0 + s1) / 2)) or r.random() < .012: continue
            off = r.normal() * .012; rad = step * .5; q0, q1 = top + L.U * (um + off) + dn * s0 + n * .02, top + L.U * (um + off * .5) + dn * s1 + n * (.075 + r.uniform(0, .02)); V = np.concatenate([q + np.outer(prof[:, 0] * rad * 1.02, L.U) + np.outer(prof[:, 1] * rad * .62, n) for q in (q0, q1)] + [q1[None] - n * .03]); N = np.concatenate([np.outer(prof[:, 0], L.U) + np.outer(prof[:, 1], n)] * 2 + [dn[None]]); z = np.arange(3); F_ = np.r_[np.c_[z, z + 1, z + 5], np.c_[z, z + 5, z + 4]]; t = V[F_[0]]; F_ = F_ if np.cross(t[1] - t[0], t[2] - t[0]) @ N[1] > 0 else F_[:, ::-1]; c = shade(cols[r.integers(len(cols))], r, .13); bag.add('roof', V, N, c, F_, False)
            E = np.r_[V[4:8], q1[None] - n * .03]; Fe = np.array([(4, b, b + 1) for b in range(3)]); t = E[Fe[1]]; Fe = Fe if np.cross(t[1] - t[0], t[2] - t[0]) @ dn > 0 else Fe[:, ::-1]; bag.add('roof', E, np.tile(dn, (5, 1)), c * .45, Fe, False)
    if not holes.is_empty:                                    # bare rafters under it
        for x in np.arange(-w0 + .5, w0, .85):
            if holes.intersects(G.LineString([(x, 0), (x, Ls)])): bm(top + L.U * x - n * .12, top + L.U * x + dn * Ls * (1 if r.random() < .8 else r.uniform(.4, .8)) - n * .12, .12, .16, r, up=n)
        for s_ in (Ls * .33, Ls * .66): bm(top - L.U * w0 * .9 + dn * s_ - n * .02, top + L.U * w0 * .9 + dn * s_ - n * .02, .09, .06, r, up=n)
def roof(L, W, D, eave, rise, r, cols, holes=1, over=.55, patch=False):
    run = np.hypot(D / 2 + over, (D / 2 + over) * rise / (D / 2)); hs = {-1: [], 1: []}
    for k in range(holes): sd = [-1, 1][(k + r.integers(2)) % 2]; x, y, q = r.uniform(-W * .32, W * .32), r.uniform(run * .15, run * .6), r.uniform(.8, 1.5); hs[sd] += [G.Point(x + a, y + b).buffer(q * c, quad_segs=3) for a, b, c in ((0, 0, 1), (r.uniform(-1.2, 1.2), r.uniform(-.6, .8), .75), (r.uniform(-1, 1), r.uniform(.3, 1.2), .6))]
    for sd in (-1, 1): tiles(L, sd, W, D, eave, rise, over, shapely.unary_union(hs[sd]) if hs[sd] else G.Polygon(), r, cols)
    w0 = W / 2 + .38; x = -w0
    while x < w0 - .1: w = r.uniform(.45, .6); (r.random() < .1 and not patch) or tube('roof', [L(x, 0, eave + rise + .08), L(min(x + w + .06, w0), 0, eave + rise + .10)], .17, shade(cols[0], r) * .9, 7); x += w
    sl = rise / (D / 2)
    for e in (-1, 1):                                         # boards along the gables
        for sd in (-1, 1): bm(L(e * (W / 2 + .36), 0, eave + rise - .02), L(e * (W / 2 + .36), sd * (D / 2 + over), eave - over * sl - .02), .10, .30, r, C_['timber3'] * 1.1)
    if patch:
        sd = [-1, 1][r.integers(2)]; dn = unit(L.V * sd - np.array([0, sl, 0])); n = unit(np.cross(L.U, dn)); n = n if n[1] > 0 else -n; x, y = r.uniform(-W * .2, W * .2), run * .5
        for k in range(9): a = L(x + (k - 4) * .17, 0, eave + rise); tube('metal', [a + dn * (y - .9) + n * .26, a + dn * (y + .9) + n * .26], .095, C_['rust'] * (1.1 if k % 2 else .9), 6)
    bag.hull([L(u, v, z) for u in (-W / 2 - .3, W / 2 + .3) for v, z in ((-D / 2 - over * .8, eave - over * sl * .8), (D / 2 + over * .8, eave - over * sl * .8), (0, eave + rise), (0, eave - .4))])
PLA = ['plaster', 'plaster2', 'plaster3', 'plaster', 'plaster2']; ROOFS = [['roof', 'roof2', 'roof3'], ['slate', 'roof3', 'slate'], ['roof2', 'roof3', 'roof']]
SP = [C_['stone'], C_['stone2'], C_['warm'], C_['stone']]
def faces(h, L, jut=0.):
    W, D = h.W, h.D; z = L.c; q = lambda u, v: L(u, v, OFF); return dict(front=(Face(q(-W/2, -D/2 - jut), L.U, -L.V), W), back=(Face(q(W/2, D/2 + jut), -L.U, L.V), W), left=(Face(q(-W/2, D/2 + jut), -L.V, -L.U), D + 2 * jut), right=(Face(q(W/2, -D/2 - jut), L.V, L.U), D + 2 * jut))
def house(h, i, r):
    L = Loc(h.c, h.R); W, D = h.W, h.D; jut = .38 if h.mode != 0 or i % 3 else .22; pc = shade(C_[PLA[i % 5]], r, .08); stone_low = i % 3 != 1; mid, top, base = h.mid, h.top, h.base - .3; rise = D * (.46 + .05 * (i % 3)); lo = {}
    # ---- the ground storey
    for n, (F, w) in faces(h, L).items():
        hol = []; wins = []; sill = h.floor0 if n == 'front' else h.base
        if h.mode == 1 and n == 'front':
            for u in h.arches: hol.append(arch2(2.5, 2.78, 10, u + W / 2, float(h.fl(h.w([[u, -D / 2]]))[0]) - .02)); voussoirs(F, u + W / 2, h.front, 2.5, 2.78, r, SP)
        elif h.mode == 1 and n == 'back': y = float(h.fl(h.w([[0, D / 2]]))[0]); hol.append(arch2(2.2, 2.62, 8, W / 2 - h.back, y)); voussoirs(F, W / 2 - h.back, y, 2.2, 2.62, r, SP)
        elif h.mode == 2:
            for d in DOORS:
                if d['room'] == 0:
                    q = np.linalg.solve(h.R, d['o'] + d['d'] * 1.1 - h.c); s_ = {'front': q[0] + W / 2, 'back': W / 2 - q[0], 'left': D / 2 - q[1], 'right': q[1] + D / 2}[n]; near = {'front': q[1] < -D / 2 + 1.2, 'back': q[1] > D / 2 - 1.2, 'left': q[0] < -W / 2 + 1.2, 'right': q[0] > W / 2 - 1.2}[n]
                    if near and .9 < s_ < w - .9: hol.append(arch2(2.2, 2.66, 8, s_, d['z0'] - .02)); voussoirs(F, s_, d['z0'], 2.2, 2.66, r, SP)
        elif n == 'front' and h.mode == 0: x = W * (.3 if i % 2 else .68); door(F, x, sill, 1.5, 2.5, r, i % 3); hol.append(arch2(1.5, 2.5, 8, x, sill)); voussoirs(F, x, sill, 1.5, 2.5, r, SP, .3); wins.append((W - x, sill + 1.0, 1.0, 1.15))
        elif n == 'back' and h.mode == 0: x = w * .35; door(F, x, sill, 1.3, 2.3, r, 1); hol.append(arch2(1.3, 2.3, 8, x, sill)); wins.append((w * .74, sill + 1.1, .9, 1.0))
        if n in ('left', 'right') and h.mode != 2 and mid - sill > 2.4: wins.append((w * .5, sill + 1.15, .9, 1.05))
        for x, y, a, b in wins: hol.append(G.box(x - a/2, y, x + a/2, y + b)); window(F, x, y, a, b, r, r.integers(0, 3))
        ho = shapely.unary_union(hol) if hol else G.Polygon(); lo[n] = (F, w, ho); F.panel('stone' if stone_low or h.mode else 'plaster', G.box(0, base, w, mid).difference(ho), pc if not (stone_low or h.mode) else C_['dark'], 0 if not stone_low else -.03, .42)
        if stone_low or h.mode: stones(F, 0, w, base + .3, mid - .1, ho.buffer(.2) if hol else None, r, SP, .5, (.55, 1.3), skip=.03)
        else: stones(F, 0, w, base + .3, base + 1.1, ho, r, SP)
        if h.mode:                                            # inside
            T_i = .45; Fi = Face(F.O + F.A * w - F.N * T_i, -F.A, -F.N); hi = A.scale(ho, -1, 1, origin=(w / 2, 0)) if hol else None
            Fi.panel('stone', G.box(T_i, base, w - T_i, mid).difference(hi if hi is not None else G.Polygon()), C_['dark'], 0, .02); stones(Fi, T_i, w - T_i, base + .3, mid - .2, hi.buffer(.05) if hi is not None else None, r, [C_['stone2'], C_['warm'] * .8, C_['stone2'] * .85], .55, (.7, 1.5), (.0, .05), .06)
    if h.mode:
        for v in np.arange(-D/2 + .9, D/2 - .5, 1.15): bm(L(-W/2 + .4, v, mid - .32), L(W/2 - .4, v, mid - .32), .2, .22, r)
        bm(L(0, -D/2 + .4, mid - .52), L(0, D/2 - .4, mid - .52), .3, .28, r); h.mode == 1 and lamp(L(-W * .02, .6, mid - 1.05), r)
    # ---- the storey over it, a little further out
    fw = faces(h, L, jut); up = {}
    for n, (F, w) in fw.items():
        hol = []; ns = 3 if n in ('front',) and W > 8.2 else 2 if n in ('front', 'back') else 1; hh = min(1.35, top - mid - 1.1)
        for k in range(ns): x = w * (k + .5) / ns + r.normal() * .1; y = mid + .75; hol.append(G.box(x - .48, y, x + .48, y + hh)); window(F, x, y, .96, hh, r, int(r.choice([0, 0, 1, 2, 2])), .28)
        poly = G.box(0, mid, w, top)
        if n in ('left', 'right'): d2 = w / 2; poly = shapely.unary_union([poly, G.Polygon([(0, top), (w, top), (d2, top + rise * d2 / (D / 2) - (d2 / (D / 2) - 1) * rise)])]); y = top + .25; hol.append(G.box(d2 - .35, y, d2 + .35, y + .9)); window(F, d2, y, .7, .9, r, 1 if r.random() < .5 else 3)
        F.panel('plaster', poly.difference(shapely.unary_union(hol)), pc, 0, .3); xs = [0.12, w - .12] + [w * k / ns for k in range(1, ns)]; T = .24
        for y in (mid + .12, top - .1): bm(F.p(-.06, y, .03), F.p(w + .06, y, .03), .2, T + .04, r)
        for x in xs: bm(F.p(x, mid + .2, .03), F.p(x, top - .2, .03), .2, T, r, up=F.N)
        for k in range(ns):                                   # braces
            if r.random() < .75 or ns == 1: a, b = w * k / ns + .2, w * (k + .5) / ns - .62; sg = 1 if k % 2 == 0 else -1; m = w * (2 * k + 1) / ns; e = lambda q: q if sg > 0 else m - q; bm(F.p(e(a), mid + .3 if r.random() < .5 else top - .3, .01), F.p(e(b), (top - .3) if r.random() < .5 else mid + .5, .01), .15, .2, r, up=F.N)
        if n in ('front', 'back'):
            for x in np.arange(.5, w - .2, .85): bm(F.p(x, mid - .13, .16), F.p(x, mid - .13, -.8), .18, .2, r)
            sheet('wood', G.box(0, 0, w, jut), lambda p, F=F: F.p(0, mid - .02) + p[:, :1] * F.A - p[:, 1:] * F.N, V3(0, -1, 0), C_['timber3'] * .6)
        else: bm(F.p(w / 2, top, .03), F.p(w / 2, top + .2, .03), .2, .2, r, up=F.N); bm(F.p(w * .22, top + .05, .02), F.p(w / 2 - .1, top + rise * .82, .02), .14, .16, r, up=F.N); bm(F.p(w * .78, top + .05, .02), F.p(w / 2 + .1, top + rise * .82, .02), .14, .16, r, up=F.N)
    # corner stones, uneven, up the first storey and in places the second
    for u in (-1, 1):
        for v in (-1, 1):
            y = h.base - .2; k = 0
            while y < mid - .15: ch = min(r.uniform(.4, .58), mid - .05 - y); a, b = (.42, .26) if k % 2 else (.26, .42); cbox('stone', L(u * (W/2 - a + .09), v * (D/2 - b + .09), y + ch/2), (a, ch/2 - .008, b), L.ax(), shade(SP[r.integers(4)], r), .045, .02, 0, r); y += ch; k += 1
    base_attic = G.box(-W/2, -D/2, W/2, D/2); sheet('plain', base_attic, lambda p: np.array([L(a, b, top + .02) for a, b in p]), V3(0, 1, 0), C_['black'])
    roof(L, W, D, top, rise, r, [C_[c] for c in ROOFS[i % 3]], [1, 2, 0, 1, 2, 1, 1, 2, 1, 0, 1][i % 11], patch=i % 4 == 1)
    if i % 2 == 0:                                            # a chimney
        q = L(W * .28, D * .16, top + rise * .55); [cbox('stone', q + V3(0, k * .42, 0), (.42 - .01 * k, .2, .36), L.ax(), shade(SP[r.integers(4)], r), .05, .03, 0, r) for k in range(5)]; cbox('stone', q + V3(0, 2.1, 0), (.52, .09, .46), L.ax(), C_['dark'], .03)
    return L, fw
def footbridge(r):
    a, b = V3(*FB[0]), V3(*FB[1]); d = b - a; W = np.hypot(*d); c = (a + b) / 2; R = np.array([[d[0], -d[1]], [d[1], d[0]]]) / W; L = Loc(c, R); D = 2.3; z0, z1 = FBZ; z1 -= .5
    for sg, F in ((-1, Face(L(-W/2, -D/2, OFF), L.U, -L.V)), (1, Face(L(W/2, D/2, OFF), -L.U, L.V))):
        hol = [G.box(W * k - .4, z0 + .9, W * k + .4, z0 + 1.7) for k in (.3, .5, .7)]; F.panel('plaster', G.box(0, z0, W, z1).difference(shapely.unary_union(hol)), C_['plaster'] * .95, 0, .2)
        for q in hol: b_ = q.bounds; window(F, (b_[0] + b_[2]) / 2, b_[1], .8, .8, r, int(r.integers(0, 2)), .2)
        for y in (z0 + .1, z1 - .1): bm(F.p(0, y, .04), F.p(W, y, .04), .22, .28, r)
        for k in (.2, .4, .6, .8): bm(F.p(W * k, z0 + .2, .04), F.p(W * k, z1 - .2, .04), .18, .22, r, up=F.N)
        for k in (.02, .8): bm(F.p(W * k + .2, z0 + .25, .02), F.p(W * (k + .17), z1 - .3, .02), .14, .18, r, up=F.N)
    slab('wood', G.box(-W/2, -D/2, W/2, D/2), L(0, 0, z0), L.U, L.V, V3(0, -1, 0), .1, C_['timber3'] * .7)
    for x in np.arange(-W/2 + 2.2, W/2 - 2, .9): bm(L(x, -D/2 - .25, z0 - .08), L(x, D/2 + .25, z0 - .08), .2, .22, r)
    for e in (-1, 1):
        for v in (-.8, .8):
            p = [L(e * (W/2 - 1.9 - 1.9 * np.sin(t)), v, z0 - .2 - 2.0 * (1 - np.sin(t)) * 1.0) for t in np.linspace(0, np.pi / 2, 5)]; [bm(p[k], p[k+1], .22, .26, r) for k in range(4)]
    roof(L, W - 3.0, D, z1, 1.0, r, [C_[c] for c in ROOFS[0]], 1, .4)
def lamp(p, r):
    """still working after all this time: pale green"""
    lathe('metal', p, [(0, .32), (.03, .3), (.15, .2), (.16, .16), (.12, .16)], C_['iron'], None, 9); lathe('metal', p, [(.12, -.16), (.14, -.18), (.1, -.24), (0, -.24)], C_['iron'], None, 9); lathe('glow', p, [(.105, -.16), (.115, 0), (.105, .16)], V3(.35, .95, .75), None, 9); [tube('metal', [p + V3(np.cos(a) * .13, -.17, np.sin(a) * .13), p + V3(np.cos(a) * .13, .17, np.sin(a) * .13)], .012, C_['iron'], 4) for a in np.arange(4) * 1.57]; tube('metal', [p + V3(0, .3, 0), p + V3(0, .75, 0)], .015, C_['iron'], 4); bag.lamps.append([float(q) for q in p])
def rope(a, b, sag=.8, rad=.025, col='rope', n=9):
    t = np.linspace(0, 1, n)[:, None]; tube('wood', a + (b - a) * t - V3(0, 1, 0) * (4 * sag * t * (1 - t)), rad, C_[col], 5, caps=False)
def awning(L, u0, u1, h, out, r, F, col='canvas'):
    """a canvas on two poles, sagging"""
    m, k = 7, 5; g = np.array([[F.p(u0 + (u1 - u0) * i / (m - 1), h - .75 * j / (k - 1) - .22 * np.sin(np.pi * i / (m - 1)) * np.sin(np.pi * (.15 + .85 * j / (k - 1))) + (.06 * r.normal() if j == k - 1 else 0), .1 + out * j / (k - 1)) for j in range(k)] for i in range(m)]); du, dv = np.gradient(g, axis=0), np.gradient(g, axis=1); N = np.cross(dv, du); N /= np.linalg.norm(N, axis=-1, keepdims=True); N *= np.sign(N[..., 1:2]); i, j = np.mgrid[:m-1, :k-1]; p = (i * k + j).ravel(); F_ = np.r_[np.c_[p, p + 1, p + k + 1], np.c_[p, p + k + 1, p + k]]; V = g.reshape(-1, 3); t = V[F_[0]]; F_ = F_ if np.cross(t[1] - t[0], t[2] - t[0])[1] > 0 else F_[:, ::-1]
    bag.on = True; bag.add('cloth', V, N.reshape(-1, 3), C_[col], F_); bag.on = False; bag.add('cloth', V - V3(0, .02, 0), -N.reshape(-1, 3), C_[col] * .6, F_[:, ::-1])
    for i in (0, m - 1): foot = g[i, -1] * [1, 0, 1]; y = P.height(foot[0], foot[2], h) or h - 3; bm(V3(foot[0], y - OFF - .1, foot[2]) + F.N * .1, g[i, -1] + V3(0, .15, 0), .1, .1, r); rope(g[i, -1], V3(foot[0], y - OFF, foot[2]) + F.N * .8, .02)
def dress():
    LS = []
    for i, h in enumerate(H): r = rng('house', i); LS.append(house(h, i, r))
    r = rng('town'); footbridge(r)
    for i, (u0, u1, h_, out, c) in {1: (.6, 4.0, 2.95, 1.5, 'canvas'), 3: (4.6, 7.9, 2.9, 1.5, 'canvas2'), 6: (.8, 4.2, 2.8, 1.4, 'canvas'), 8: (4.2, 7.2, 2.9, 1.4, 'canvas'), 4: (.5, 3.6, 2.9, 1.3, 'canvas2')}.items(): F, w = faces(H[i], LS[i][0])['front']; awning(LS[i][0], u0, u1, H[i].floor0 + h_, out, r, F, c)
    for a, b in ((0, 6), (1, 7), (3, 8), (4, 9), (5, 10), (1, 6)):   # lines across the street, a few rags on them
        p, q = [LS[k][1]['front'][0].p(H[k].W * r.uniform(.3, .7), H[k].top - r.uniform(.3, .8), .1) for k in (a, b)]; rope(p, q, 1.0, .022)
        for t in r.uniform(.2, .8, 3): c = p + (q - p) * t - V3(0, 4 * t * (1 - t), 0); cbox('cloth', c - V3(0, .4, 0), (.24, .38, .012), frame(q - p) @ axes(0, 0, r.normal() * 8), C_[['canvas', 'canvas2', 'bone'][r.integers(3)]] * .8, .01, .05, 0, r)
if __name__ == '__main__': P.build(); dress(); print({k: sum(map(len, v[3])) for k, v in bag.b.items()})
