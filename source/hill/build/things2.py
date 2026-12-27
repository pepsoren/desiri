"""More props: the yard, the street, the graves. Same rules as things.py."""
from things import *; from places import _boxpts; from houses import Face
# ---- the haulers' yard
@kind(.9, .42, .82)
def anvil(t, r, s=1.):
    """an anvil on its block, the hammer on it"""
    round_(t, 0, 0, 0, [(0, 0), (.24, 0), (.21, .42), (0, .42)], C_['timber3'] * 1.1, n=10); m = C_['iron'] * 1.25
    box(t, 0, 0, .46, .34, .24, .08, 'metal', m * .9, r, .015); box(t, 0, 0, .56, .2, .14, .14, 'metal', m * .8, r, .02); box(t, -.04, 0, .69, .46, .17, .13, 'metal', m, r, .02)
    tube('metal', [t(.18, 0, .70), t(.32, 0, .71), t(.43, 0, .735)], [.065, .045, .012], m, 8); tube('wood', [t(-.2, -.05, .775), t(.08, .05, .775)], .014, C_['timber2'], 6); box(t, .09, .055, .78, .06, .13, .055, 'metal', m * 1.1, r, .01)
    bag.hull(_boxpts(t(0, 0, .22), V3(.2, .22, .16), t.ax())); bag.hull(_boxpts(t(0, 0, .66), V3(.32, .15, .16), t.ax()))
@kind(2.4, .42, 1.9, wall=True)
def shelf(t, r, s=1., of='yard'):
    """a shelf on the wall with what a crew needs every day"""
    for u in (-1.12, 0, 1.12): box(t, u, 0, .95, .07, .38, 1.9, r=r)
    for h in (.12, .72, 1.3, 1.86): box(t, 0, 0, h, 2.36, .4, .05, r=r)
    box(t, 0, -.18, .95, 2.3, .03, 1.8, col=C_['timber3'] * .8, r=r)
    x = -1.; k = 0
    for h in (.145, .745, 1.325):
        for u0 in (-.56, .56):
            k += 1; c = shade([C_['canvas'], C_['rust'] * 1.4, C_['moss2'], C_['bone'], C_['timber2'], C_['iron'] * 1.4][k % 6], r, .1)
            if k % 3 == 0: [round_(t, u0 + e * .24, .02, h, [(0, 0), (.1, 0), (.125, .12), (.1, .26), (.07, .3), (.08, .33), (0, .33)], shade(C_['roof'], r, .15), 'soft', 12) for e in (-1, 0, 1)]
            elif k % 3 == 1: [box(t, u0, .02, h + .055 + .1 * j, .74 - .06 * j, .3, .095, 'soft', shade(c, r, .15), r, .035) for j in range(3)]
            else: box(t, u0 - .16, .02, h + .15, .46, .3, .3, r=r); ball('soft', t(u0 + .3, .02, h + .11), .15, c, k, .1, (9, 6), (1, .75, .95))
    bag.hull(_boxpts(t(0, 0, .955), V3(1.17, .945, .195), t.ax()))
@kind(2.0, .8, .66)
def cot(t, r, s=1.):
    """a bed of boards with a straw sack and a folded blanket"""
    for u in (-.9, .9):
        for v in (-.32, .32): box(t, u, v, .26, .09, .09, .52, r=r)
    for v in (-.36, .36): box(t, 0, v, .45, 2., .06, .16, r=r)
    box(t, 0, 0, .45, 1.9, .7, .06, r=r); box(t, .02, 0, .55, 1.86, .68, .16, 'soft', C_['canvas'] * .8, r, .06); box(t, -.72, 0, .65, .34, .5, .1, 'soft', C_['bone'] * .8, r, .045); box(t, .6, 0, .64, .5, .7, .07, 'soft', C_['moss2'] * .55, r, .03)
    bag.hull(_boxpts(t(0, 0, .315), V3(.98, .315, .38), t.ax()))
@kind(1.5, .55, .8)
def table(t, r, s=1.):
    """a work table by the wall: a cup, a lamp that is out, bread"""
    for u in (-.62, .62):
        for v in (-.19, .19): box(t, u, v, .37, .08, .08, .74, r=r)
    for v in (-.18, 0, .18): box(t, 0, v, .765, 1.5, .175, .05, r=r)
    round_(t, -.4, .05, .79, [(0, 0), (.045, 0), (.05, .1), (.04, .1), (.037, .015), (0, .015)], C_['roof'], 'soft', 10); ball('soft', t(.12, -.03, .845), .12, C_['rope'] * .8, 4, .06, (10, 6), (1.3, .6, .8)); box(t, .5, 0, .81, .3, .22, .035, 'soft', C_['bone'] * .8, r, .008)
    bag.hull(_boxpts(t(0, 0, .77), V3(.745, .028, .27), t.ax())); [bag.hull(_boxpts(t(u, 0, .37), V3(.05, .37, .24), t.ax())) for u in (-.62, .62)]
# ---- the street
@kind(2.2, 1.3, 2.75)
def stall(t, r, s=1., of='roots', cloth='canvas'):
    """a stall against a house: a slanted board full of goods under a cloth on two poles"""
    for u in (-1.02, 1.02): box(t, u, .56, 1.1, .09, .09, 2.2, r=r); box(t, u, -.55, .45, .08, .08, .9, r=r); box(t, u, 0, .62, .06, 1.1, .08, r=r)
    f = lambda v: .93 - .22 * (v + .55) / 1.1; tl = axes(0, 0, 0)
    for k in range(4): v = -.42 + .28 * k; box(t, 0, v, f(v), 2.1, .27, .045, r=r)
    box(t, 0, .58, .70, 2.1, .05, .2, r=r)
    for k in range(3):
        u = -.66 + .66 * k; c = [C_['rust'] * 1.5, C_['leaf2'] * 1.15, C_['rope'] * 1.1, C_['roof'] * 1.1][(k + dict(roots=0, cloth=1, pots=2)[of]) % 4]
        if of == 'cloth': [box(t, u, .1 - .02 * j, f(.1) + .055 + .065 * j, .5, .6 - .05 * j, .06, 'soft', shade([C_['canvas'], C_['canvas2'], C_['bone'], C_['moss2'], C_['rust']][(k + j) % 5], r, .12), r, .02) for j in range(3)]
        elif of == 'pots': [round_(t, u + .16 * (j % 2 * 2 - 1), -.2 + .32 * (j // 2), f(-.2 + .32 * (j // 2)) + .01, np.array([(0, 0), (.08, 0), (.13, .1), (.1, .2), (.07, .24), (.09, .27), (0, .27)]) * r.uniform(.8, 1.1), shade(C_['roof'], r, .2), 'soft', 12) for j in range(4)]
        else:
            for a, b in ((-.27, 0), (.27, 0)): box(t, u + a, .06, f(.06) + .09, .025, .8, .15, r=r)
            for v in (-.33, .45): box(t, u, v, f(v) + .08, .54, .025, .14, r=r)
            for j in range(9): v = -.2 + .25 * (j // 3); ball('soft', t(u - .17 + .17 * (j % 3), v, f(v) + .09 + r.uniform(0, .02)), r.uniform(.082, .1), shade(c, r, .15), j, .06, (8, 6))
    # its roof: a cloth with a hem, from the wall down over the poles
    m = 9; g = np.array([[t(1.14 * (2 * i / (m - 1) - 1), v, z - (.05 * np.sin(np.pi * (i % 2) / 1 + 0) if j == 3 else .035 * (1 - (2 * ((i % 4) / 4) - 1) ** 2))) for j, (v, z) in enumerate(((-.62, 2.74), (.05, 2.5), (.72, 2.22), (.74, 2.0)))] for i in range(m)]); i, j = np.mgrid[:m - 1, :3]; q = (i * 4 + j).ravel(); F = np.r_[np.c_[q, q + 1, q + 5], np.c_[q, q + 5, q + 4]]; V = g.reshape(-1, 3)
    st = np.tile((q // 4) % 2, 2); c_ = np.where(st[:, None], C_[cloth] * .95, C_['bone'] * .8); X = V[F]; n = np.cross(X[:, 1] - X[:, 0], X[:, 2] - X[:, 0]); n /= np.linalg.norm(n, axis=1, keepdims=True); sg = np.sign((n * (t.ax()[:, 1] + t.ax()[:, 2])).sum(1))[:, None]; n = n * sg
    for e in (0, 1): bag.add('soft', X.reshape(-1, 3) - np.repeat(n, 3, 0) * .008 * e, np.repeat(n * (1 - 2 * e), 3, 0), np.repeat(c_, 3, 0) * (1 - .45 * e), np.arange(len(X) * 3).reshape(-1, 3), False)
    dn = -(t.ax()[:, 1] + t.ax()[:, 2]) * .0057; lp = np.r_[g[:, 0], g[-1, 1:], g[-2::-1, 3], g[0, 2:0:-1]]; k_ = np.roll(lp, -1, 0); mid_ = g.reshape(-1, 3).mean(0)      # its hem all round
    for a, b in zip(lp, k_): V_ = np.array([a, b, b + dn, a + dn]); n_ = unit(np.cross(V_[1] - V_[0], dn)); n_ = n_ if n_ @ ((a + b) / 2 - mid_) > 0 else -n_; bag.add('soft', V_, np.tile(n_, (4, 1)), C_[cloth] * .7, np.array([(0, 1, 2), (0, 2, 3)]))
    box(t, 0, .56, 2.17, 2.2, .07, .07, r=r)
    bag.hull([t(u, v, h) for u in (-1.06, 1.06) for v, h in ((-.6, .0), (-.6, .95), (.6, .0), (.6, .8))]); bag.hull([t(u, v, h) for u in (-1.14, 1.14) for v, h in ((-.62, 2.74), (-.62, 2.7), (.74, 2.22), (.74, 2.02))]); [bag.hull(_boxpts(t(u, .56, 1.5), V3(.045, .75, .045), t.ax())) for u in (-1.02, 1.02)]
@kind(2.3, 1.15, 1.2)
def handcart(t, r, s=1., load='hay'):
    """a street cart standing on its two wheels and a prop, loaded high enough to hide behind"""
    for v in (-.5, .5): wheel_(t(.1, v, .44), t.ax()[:, 2], .44, r, .08, 8)
    tube('metal', [t(.1, -.5, .44), t(.1, .5, .44)], .035, C_['iron'], 7)
    for v in (-.36, .36): beam('wood', t(-1.12, v, .56), t(1.12, v, .56), .08, .1, wood(r), .012, r=r)
    for k in range(6): box(t, -.72 + .3 * k, 0, .63, .29, .84, .04, r=r)
    for v in (-.42, .42): [box(t, .03, v, h, 1.8, .035, .13, r=r) for h in (.74, .9)]; [box(t, u, v, .82, .06, .06, .38, r=r) for u in (-.8, .03, .86)]
    for u in (-.86, .92): [box(t, u, 0, h, .035, .84, .13, r=r) for h in (.74, .9)]
    box(t, -1., 0, .28, .07, .5, .56, r=r)
    if load == 'hay': [ball('soft', t(u, v, .95), e, shade(C_['rope'], r, .1) * 1.05, k, .13, (12, 7), (1, .5, .8)) for k, (u, v, e) in enumerate(((-.4, 0, .48), (.35, .03, .52), (0, -.05, .5)))]
    else: [box(t, u, v, z, .5, .34, .3, 'soft', shade(c, r, .1), r, .07) for u, v, z, c in ((-.55, -.2, .81, C_['canvas']), (-.52, .2, .82, C_['canvas2']), (.02, -.19, .81, C_['bone'] * .8), (.05, .2, .82, C_['canvas']), (.6, -.2, .81, C_['moss2']), (.61, .2, .82, C_['canvas2'] * .92), (-.25, 0, 1.06, C_['canvas']), (.3, .02, 1.05, C_['canvas2']))]
    bag.hull(_boxpts(t(.03, 0, .84), V3(.93, .35, .45), t.ax()) if load == 'hay' else [t(u, v, h) for h, us, w_ in ((.49, (-.9, .96), .45), (.97, (-.88, .92), .42), (1.2, (-.52, .58), .22)) for u in us for v in (-w_, w_)]); bag.hull(_boxpts(t(.1, 0, .44), V3(.36, .42, .54), t.ax())); bag.hull(_boxpts(t(-1., 0, .3), V3(.06, .28, .26), t.ax()))
# ---- the graves
@kind(.72, .3, 1.15)
def headstone(t, r, s=1., form=0):
    """an old stone, let into the ground, a little out of true"""
    h = 1.12; a = t.ax() @ axes(0, r.normal() * 2.2, r.normal() * 2); c = shade(GREY[r.integers(4)], r, .1); o = t(0, 0, -.12); W_, D_ = .33, .085
    top = [(W_ * np.cos(q), h - .28 + (.28 if form == 0 else .2) * np.sin(q)) for q in np.linspace(0, np.pi, 11)] if form < 2 else [(W_, h - .3), (.12, h - .06), (.12, h), (-.12, h), (-.12, h - .06), (-W_, h - .3)]
    p = np.array([(-W_, 0), (W_, 0)] + top); m = len(p); V = lambda e, k=1.: np.array([o + a @ V3(x * k, y if k == 1 else .02 + y * (1 - .035), D_ * e) for x, y in p])
    from shapely.geometry import Polygon as Pg
    for e in (-1, 1):
        A_, B_ = V(e * .78), V(e, .93); n = a[:, 2] * e; cc = B_.mean(0); i = np.arange(m); k = (i + 1) % m
        for x, y in zip(i, k): bag.add('stone', np.array([cc, B_[x], B_[y]]), np.tile(n, (3, 1)), c, np.array([(0, 1, 2)])); nn = unit(np.cross(A_[y] - A_[x], B_[x] - A_[x])); nn = nn if nn @ ((A_[x] + A_[y]) / 2 - o - a @ V3(0, h * .5, 0)) > 0 else -nn; bag.add('stone', np.array([A_[x], A_[y], B_[y], B_[x]]), np.tile(nn, (4, 1)), c * .95, np.array([(0, 1, 2), (0, 2, 3)]))
    A_, B_ = V(-.78), V(.78)
    for x in range(m): y = (x + 1) % m; nn = unit(np.cross(A_[y] - A_[x], B_[x] - A_[x])); nn = nn if nn @ ((A_[x] + A_[y]) / 2 - o - a @ V3(0, h * .5, 0)) > 0 else -nn; bag.add('stone', np.array([A_[x], A_[y], B_[y], B_[x]]), np.tile(nn, (4, 1)), c * .9, np.array([(0, 1, 2), (0, 2, 3)]))
    [cbox('stone', o + a @ V3(0, h * q, D_ + .004), (w, .018, .006), a, c * .55, .003) for q, w in ((.62, .17), (.52, .13), (.42, .15))]
    bag.hull(np.r_[V(-1), V(1)])
def ring_(t, r):
    # the town's ring, cut into the slab, a stroke under it
    a = np.linspace(0, 2 * np.pi, 25)[:-1]; q = lambda R, z: np.array([t(.42 + R * np.cos(b), R * np.sin(b), z) for b in a]); V = np.r_[q(.19, .3015), q(.14, .3015)]; j = np.arange(24); k = (j + 1) % 24; F = np.r_[np.c_[j, k, k + 24], np.c_[j, k + 24, j + 24]]; n = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])[:, 1] < 0; F[n] = F[n][:, ::-1]; bag.add('stone', V, np.tile(t.ax()[:, 1], (48, 1)), C_['stone'] * .5, F, False)
    box(t, -.2, 0, .2985, .8, .05, .006, 'stone', C_['stone'] * .5, r, .002)
@kind(1.9, .8, .26)
def slab(t, r, s=1.):
    """the stone that lies on a grave"""
    box(t, 0, 0, .06, 1.9, .8, .2, 'stone', shade(GREY[2], r, .08) * .8, r, .03); box(t, 0, 0, .2, 1.72, .64, .1, 'stone', shade(GREY[1], r, .08), r, .03); ring_(t, r)
@on_wall
def niche(p, n, s, r, hi, w=1.6, h=2.2):
    """a blind arch let into a long wall, a grave slab standing in it. p: on the wall at the floor"""
    F = Face(p - s * w * .5 * 0 + V3(0, 0, 0), s, n); R = np.stack([s, V3(0, 1, 0), n], 1); up = h - .5; rise = .5; sheet('stone', low_arch_(w, up, rise), lambda q: np.array([p + s * a + V3(0, b, 0) + n * .056 for a, b in q]), n, C_['seam'] * .8)
    for e in (-1, 1):                                         # jambs and arch stand a hand's breadth out of the wall
        z = -.1
        for k, d in enumerate((.5, .42, .48, .4)): cbox('stone', p + s * e * (w / 2 + .15) + V3(0, z + d / 2, 0) + n * .08, (.16 + .02 * (k % 2), d / 2 - .008, .1), R, shade(SP[r.integers(4)], r), .025, .004, 0, r); z += d
    a0 = np.linspace(0, np.pi, 8)
    for a, b in zip(a0, a0[1:]): m = (a + b) / 2; c = V3(0, up, 0) + s * np.cos(m) * (w / 2 + .15) + V3(0, np.sin(m) * (rise + .15), 0); t_ = unit(-s * np.sin(m) * (w / 2) + V3(0, np.cos(m) * rise, 0)); cbox('stone', p + c + n * .08, (.29, .16, .1), np.stack([t_, np.cross(n, t_), n], 1), shade(SP[r.integers(4)], r), .025, .004, 0, r)
    cbox('stone', p + V3(0, .06, 0) + n * .1, (w / 2 - .02, .1, .13), R, shade(SP[0], r), .025, .003, 0, r); q = p + V3(0, .16 + .7, 0) + n * .085; cbox('stone', q, (.42, .7, .05), R, shade(C_['stone2'], r) * 1.1, .03); [cbox('stone', q + V3(0, y, 0) + n * .053, (x, .02, .006), R, C_['stone'] * .5, .003) for y, x in ((.34, .22), (.2, .16), (.06, .2))]; ringy = np.linspace(0, 2 * np.pi, 13)[:-1]; tube('stone', [q + V3(0, .5 + .09 * np.sin(b), 0) + s * .09 * np.cos(b) + n * .05 for b in ringy], .016, C_['stone'] * .55, 5, closed=True)
    [box_body(p + s * e * (w / 2 + .15) + V3(0, up / 2, 0) + n * .09, (.17, up / 2, .1), R) for e in (-1, 1)]; box_body(p + V3(0, .8, 0) + n * .075, (.42, .8, .07), R); [bag.hull([p + s * np.cos(q) * g_ + V3(0, up + np.sin(q) * (g_ - w / 2 + rise), 0) + n * e for q in (a, b) for g_ in (w / 2, w / 2 + .3) for e in (0, .17)]) for a, b in zip(a0, a0[1:])]
low_arch_ = lambda w, up, rise: G.Polygon([(-w / 2, 0), (w / 2, 0)] + [(np.cos(a) * w / 2, up + np.sin(a) * rise) for a in np.linspace(0, np.pi, 12)])
@on_wall
def backdoor(p, n, s, r, hi, w=1.1, h=2.05):
    """a shut door in a house's back. p: on the wall at the floor. No thicker than a hand"""
    R = np.stack([s, V3(0, 1, 0), n], 1)
    cbox('wood', p + V3(0, h / 2, 0) + n * .005, (w / 2, h / 2, .02), R, C_['black'], .004)
    for k in range(5): cbox('wood', p + s * (-w / 2 + w * (k + .5) / 5) + V3(0, h / 2 + .01, 0) + n * .025, (w / 10 - .008, h / 2 - .01, .02), R, wood(r), .01, .003, 0, r)
    for q in (.24, .74): cbox('metal', p + V3(0, h * q, 0) + n * .05, (w * .44, .045, .01), R, C_['iron'], .006)
    for e in (-1, 1): cbox('wood', p + s * e * (w / 2 + .09) + V3(0, h / 2, 0) + n * .03, (.09, h / 2 + .02, .045), R, C_['timber3'] * 1.1, .015, .004, 0, r)
    cbox('wood', p + V3(0, h + .1, 0) + n * .025, (w / 2 + .24, .11, .05), R, C_['timber3'] * 1.1, .02, .004, 0, r); tube('metal', [p + s * w * .34 + V3(0, 1.0, 0) + n * .05, p + s * w * .34 + V3(0, 1.0, 0) + n * .085, p + s * w * .34 + V3(0, .87, 0) + n * .085], .012, C_['iron'] * 1.4, 6)
@on_wall
def backwindow(p, n, s, r, hi, w=.95, h=1.05, kind=2):
    """a small window in a house's back, shut. p: at its sill"""
    from houses import window; F = Face(p, s, n); window(F, 0, p[1] + OFF, w, h, r, kind)
