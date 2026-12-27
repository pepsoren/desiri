"""Props of the terrace, the workshops in the houses and the rim. Same rules as things.py."""
from things2 import *; from places import _boxpts
VERD = C_['bronze2'] * 1.35                                   # old bronze, green: never the cart's amber
def hoop(c, R, rad, col, n=28, d=8, mat='metal'):
    """a ring round the first two axes of R"""
    tube(mat, [c + R[:, 0] * rad * np.cos(a) + R[:, 1] * rad * np.sin(a) for a in np.linspace(0, 2 * np.pi, n + 1)[:-1]], .02, col, d, closed=True)
# ---- those who look at the stars
@kind(1.0, 1.0, 1.55)
def spyglass(t, r, s=1.):
    """a small telescope on three legs, looking up over the wall it stands at"""
    top = t(0, .08, 1.08)
    for a in (90, 210, 330): q = np.radians(a); beam('wood', t(.42 * np.cos(q), .06 + .42 * np.sin(q), .0), top + V3(0, -.02, 0), .055, .055, wood(r), .01, r=r)
    round_(t, 0, .08, .5, [(0, 0), (.2, 0), (.2, .025), (0, .025)], C_['timber2'], n=12); round_(t, 0, .08, 1.04, [(0, 0), (.07, 0), (.07, .1), (0, .12)], C_['iron'], 'metal', 12)
    a, b = t(-.34, .22, 1.0), t(.36, -.1, 1.5); e = unit(b - a); tube('metal', [a, a + e * .22], .05, C_['iron'], 12); tube('metal', [a + e * .18, a + e * .56], .068, VERD, 14); tube('metal', [a + e * .54, b], .088, VERD * .85, 14)
    for q in (.2, .55, .84): tube('metal', [a + e * q, a + e * (q + .035)], .1 if q > .5 else .08, C_['iron'] * 1.2, 14)
    bag.hull([t(u, v, h) for u, v, h in ((-.4, -.17, 0), (.4, -.17, 0), (0, .5, 0), (-.1, .0, 1.08), (.1, .0, 1.08), (0, .2, 1.08))]); bag.hull([p + d for p in (a, b) for d in (V3(0, .07, 0), V3(0, -.07, 0), t.ax()[:, 2] * .07, -t.ax()[:, 2] * .07)])
@kind(.96, .96, 1.62)
def armillary(t, r, s=1.):
    """rings of old bronze round a small globe, on a stone foot: it shows how the sky turns"""
    box(t, 0, 0, .06, .9, .9, .14, 'stone', shade(C_['stone2'], r), r, .03); round_(t, 0, 0, .12, [(0, 0), (.3, 0), (.3, .08), (.21, .16), (.19, .5), (.26, .6), (.26, .68), (0, .68)], shade(C_['stone'], r), 'stone', 16)
    c = t(0, 0, 1.2); A_ = t.ax(); R = .38; tube('metal', [t(0, 0, .78), t(0, 0, .86)], .05, C_['iron'], 10)
    hoop(c, np.stack([A_[:, 0], A_[:, 1], A_[:, 2]], 1), R, VERD); hoop(c, np.stack([A_[:, 0], A_[:, 2], A_[:, 1]], 1), R, VERD * .85)
    q = axes(0, 0, 24); B_ = A_ @ q; hoop(c, np.stack([B_[:, 0], B_[:, 2], B_[:, 1]], 1), R * .92, VERD * 1.15); hoop(c, np.stack([B_[:, 1], B_[:, 2], B_[:, 0]], 1), R * .92, VERD)
    tube('metal', [c - B_[:, 1] * R, c + B_[:, 1] * R], .012, C_['iron'], 6); ball('metal', c, .1, C_['iron'] * 1.5, 2, 0., (14, 9)); round_(t, 0, 0, .8, [(0, 0), (.09, 0), (.05, .04), (0, .04)], C_['iron'], 'metal', 10)
    bag.hull([t(.27 * np.cos(a), .27 * np.sin(a), h) for a in np.arange(8) * np.pi / 4 for h in (.12, .8)]); bag.hull([c + d * R for d in (A_[:, 0], -A_[:, 0], A_[:, 1], -A_[:, 1], A_[:, 2], -A_[:, 2])] + [c + (A_[:, i] * a + A_[:, j] * b) * R * .7 for i, j in ((0, 1), (1, 2), (0, 2)) for a in (-1, 1) for b in (-1, 1)])
@kind(1.7, .72, .84)
def charts(t, r, s=1.):
    """a table with star charts: one lies open under two stones, the others are rolled"""
    for u in (-.72, .72): box(t, u, 0, .39, .08, .56, .78, r=r)
    box(t, 0, 0, .3, 1.4, .06, .09, r=r); box(t, 0, 0, .8, 1.7, .72, .06, r=r)
    box(t, -.22, .02, .838, .9, .56, .012, 'soft', C_['bone'] * 1.1, r, .003); hoop(t(-.22, .02, .846), np.stack([t.ax()[:, 0], t.ax()[:, 2], t.ax()[:, 1]], 1) , .2, C_['slate'], 20, 4, 'soft') if False else None
    for R_, w_ in ((.2, .008), (.12, .006)): a = np.linspace(0, 2 * np.pi, 25)[:-1]; q = lambda k: np.array([t(-.22 + k * np.cos(b), .02 + k * np.sin(b), .8455) for b in a]); V = np.r_[q(R_ + w_), q(R_ - w_)]; j = np.arange(24); k = (j + 1) % 24; F = np.r_[np.c_[j, k, k + 24], np.c_[j, k + 24, j + 24]]; F = F if np.cross(V[F[0][1]] - V[F[0][0]], V[F[0][2]] - V[F[0][0]])[1] > 0 else F[:, ::-1]; bag.add('soft', V, np.tile(t.ax()[:, 1], (48, 1)), C_['slate'] * .7, F, False)
    for u, v in ((-.6, .22), (.14, -.18)): ball('stone', t(u, v, .865), .045, C_['stone'], 3, .08, (8, 5), (1, .6, 1))
    for k, (v, l) in enumerate(((-.2, .5), (-.1, .42), (.01, .5))): tube('soft', [t(.56 - l / 2, v, .872), t(.56 + l / 2 - .06, v + .03, .872)], .04, C_['bone'] * (1.05 - .12 * k), 9)
    bag.hull(_boxpts(t(0, 0, .8), V3(.845, .035, .355), t.ax())); [bag.hull(_boxpts(t(u, 0, .39), V3(.045, .39, .28), t.ax())) for u in (-.72, .72)]
@kind(.5, .5, .75, round_=True)
def scrolls(t, r, s=1.):
    """a tall basket full of rolled charts"""
    round_(t, 0, 0, 0, [(0, 0), (.16, 0), (.21, .42), (.19, .42), (.15, .03), (0, .03)], C_['rope'], 'soft', 14)
    for z in (.08, .24, .4): q = .16 + .05 * z / .42; round_(t, 0, 0, z, [(q - .01, -.016), (q + .012, 0), (q - .01, .016)], C_['rope'] * .7, 'soft', 14)
    for k in range(7): a = k * 2.4; R_ = .035 + .013 * k; o = V3(np.cos(a), 0, np.sin(a)); tube('soft', [t(o[0] * R_ * .8, o[2] * R_ * .8, .06), t(o[0] * R_ * 1.5, o[2] * R_ * 1.5, r.uniform(.56, .74))], .032, C_['bone'] * r.uniform(.8, 1.15), 8)
    bag.hull([t(.2 * np.cos(a), .2 * np.sin(a), h) for a in np.arange(8) * np.pi / 4 for h in (0, .45)] + [t(.1 * np.cos(a), .1 * np.sin(a), .66) for a in np.arange(6) * np.pi / 3])
# ---- the workshops
@kind(1.7, .95, 1.75)
def loom(t, r, s=1.):
    """an upright loom with half a cloth on it"""
    for u in (-.78, .78): beam('wood', t(u, .12, 0), t(u, -.3, 1.75), .1, .1, wood(r), .012, r=r); box(t, u, 0, .05, .1, .86, .1, r=r); beam('wood', t(u, .36, .06), t(u, -.06, .82), .07, .07, wood(r), .01, r=r)
    q = lambda h: .12 - .42 * h / 1.75
    for h, d in ((1.6, .055), (.38, .07)): tube('wood', [t(-.86, q(h) + .02, h), t(.86, q(h) + .02, h)], d, wood(r), 10)
    for k in range(5): h = .5 + .13 * k; box(t, 0, q(h) + .06, h, 1.3, .02, .13, 'soft', shade([C_['bone'], C_['moss2'], C_['bone'], C_['canvas2'], C_['bone']][k], r, .06), None, .004, rough=0., tip=axes(0, 0, 0))
    for k in range(17): u = -.6 + .075 * k; tube('soft', [t(u, q(1.12) + .055, 1.12), t(u, q(1.6) + .06, 1.6)], .006, C_['bone'], 4)
    box(t, 0, q(1.18) + .06, 1.18, 1.44, .05, .06, r=r)
    bag.hull([t(u, v, h) for u in (-.84, .84) for v, h in ((-.12, .3), (.2, .3), (-.36, 1.75), (-.2, 1.75))]); [bag.hull([t(u + e, v, h) for e in (-.055, .055) for v, h in ((-.43, 0), (.43, 0), (.43, .1), (.0, .86), (-.43, .1))]) for u in (-.78, .78)]
@kind(2.0, .7, .98)
def workbench(t, r, s=1., of='joiner'):
    """a bench of thick boards with a vice, a half-made thing on it and shavings under it"""
    for u in (-.8, .8):
        for v in (-.22, .22): box(t, u, v, .4, .11, .11, .8, r=r)
        box(t, u, 0, .2, .07, .4, .09, r=r)
    box(t, 0, 0, .24, 1.64, .44, .04, r=r); [box(t, 0, v, .84, 2., .225, .09, r=r) for v in (-.235, 0, .235)]
    box(t, -.7, .37, .78, .34, .06, .2, r=r); tube('metal', [t(-.7, .38, .74), t(-.7, .5, .74)], .02, C_['iron'], 7); tube('wood', [t(-.8, .47, .74), t(-.6, .47, .74)], .012, C_['timber2'], 6)
    if of == 'joiner':
        box(t, .25, -.02, .94, 1.0, .16, .1, r=r); box(t, .1, -.02, 1.02, .22, .07, .07, 'wood', C_['timber3'], r); box(t, -.32, .1, .895, .4, .05, .02, 'metal', C_['iron'] * 1.5, r, .004); box(t, .5, .22, .9, .12, .09, .05, r=r)
    else:
        [box(t, -.1 + .13 * k, -.05, .895 + .0 * k, .1, .5, .025, r=r) for k in range(5)]; round_(t, .65, -.05, .885, [(.2, 0), (.215, 0), (.215, .04), (.2, .04)], C_['iron'] * 1.3, 'metal', 16)
    for k in range(6): ball('soft', t(r.uniform(-.55, .55), r.uniform(-.12, .16), .27 + r.uniform(0, .02)), r.uniform(.05, .09), C_['rope'] * r.uniform(1., 1.3), k, .25, (7, 5), (1.3, .5, 1))
    bag.hull(_boxpts(t(0, 0, .84), V3(1., .045, .345), t.ax())); [bag.hull(_boxpts(t(u, 0, .4), V3(.055, .4, .28), t.ax())) for u in (-.8, .8)]; bag.hull(_boxpts(t(0, 0, .14), V3(.8, .13, .21), t.ax()))
# ---- the rim: people fish over the edge
@kind(2.3, .5, 1.8, wall=True)
def nets(t, r, s=1.):
    """a net hung over a frame to dry, with its floats"""
    q = lambda h: .14 - .3 * h / 1.8
    for u in (-1.05, 1.05): beam('wood', t(u, .14, 0), t(u, -.16, 1.8), .08, .08, wood(r), .012, r=r)
    tube('wood', [t(-1.14, q(1.68), 1.68), t(1.14, q(1.68), 1.68)], .04, wood(r), 9)
    top = lambda u: 1.7; low = lambda u: .28 + .1 * np.sin(u * 5) + .05 * np.sin(u * 11); n = 15; us = np.linspace(-.98, .98, n)
    P_ = lambda u, k: t(u, q(top(u) + (low(u) - top(u)) * k) + .055 + .035 * np.sin(np.pi * k) * (1 + .5 * np.sin(u * 7)), top(u) + (low(u) - top(u)) * k)
    for i in range(-8, n):                                    # its two sets of threads cross each other
        for sg in (1, -1):
            l = [(i + 8 * k / 6) if sg > 0 else (n - 1 - i - 8 * k / 6) for k in range(7)]; p = [P_(np.interp(j, np.arange(n), us), k / 6) for k, j in enumerate(l) if 0 <= j <= n - 1]
            if len(p) > 1: tube('soft', p, .0075, C_['rope'] * 1.15, 4, caps=False)
    tube('soft', [P_(u, 1.) for u in us], .018, C_['rope'], 6)
    for k in range(6): round_(t, us[1 + 2 * k + (k > 2)], q(low(us[1 + 2 * k + (k > 2)])) + .06, low(us[1 + 2 * k + (k > 2)]) - .05, [(0, 0), (.045, .01), (.055, .05), (.045, .09), (0, .1)], C_['timber2'] * 1.2, 'wood', 9)
    bag.hull([t(u, v, h) for u in (-1.1, 1.1) for v, h in ((.0, .0), (.2, .0), (-.2, 1.76), (-.06, 1.76))])
@kind(3.2, 1.2, .78)
def boat(t, r, s=1.):
    """a small boat turned over on two blocks, so that the rain runs off it"""
    for u in (-.9, .9): box(t, u, 0, .06, .2, 1.0, .12, r=r)
    L_ = 1.58; m, k = 17, 9; g = np.zeros((m, k, 3)); w = lambda x: .56 * np.sqrt(max(0, 1 - abs(x) ** 2.6)) + .015; dp = lambda x: .56 - .06 * x * x
    for i in range(m):
        x = -1 + 2 * i / (m - 1)
        for j in range(k): a = np.pi * j / (k - 1); g[i, j] = t(x * L_, np.cos(a) * w(x), .13 + .05 * x * x + dp(x) * np.sin(a) ** .75)
    c0 = C_['plaster2'] * .8
    for i in range(m - 1):
        for j in range(k - 1):
            V = np.array([g[i, j], g[i + 1, j], g[i + 1, j + 1], g[i, j + 1]]); n = np.cross(V[2] - V[0], V[3] - V[1]); n = unit(n if np.linalg.norm(n) > 1e-9 else V3(0, 1, 0)); n = n if n @ (V.mean(0) - t(0, 0, .2)) > 0 else -n
            col = (C_['bone'] * .85 if j in (0, k - 2) else shade(c0, np.random.default_rng(j + 3), .12)); [bag.add('wood', V - n * .02 * e, np.tile(n * (1 - 2 * e), (4, 1)), col * (1 - .5 * e), np.array([(0, 1, 2), (0, 2, 3)]), False) for e in (0, 1)]
    for j in (0, k - 1): tube('wood', [g[i, j] for i in range(m)], .03, C_['timber2'], 7)
    tube('wood', [g[i, k // 2] + V3(0, .012, 0) for i in range(m)], .032, C_['timber3'] * 1.2, 7)
    bag.hull([p for i in range(0, m, 2) for p in g[i, ::2]]); [bag.hull(_boxpts(t(u, 0, .07), V3(.1, .07, .5), t.ax())) for u in (-.9, .9)]
