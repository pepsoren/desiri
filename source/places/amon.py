"""Amon: mechanics in the stumps of office towers in a dark forest, seen from inside one of the workshops."""
from kit2 import *
r = rng('amon'); CON = [lin('6d726d'), lin('616763'), lin('787a71')]
g = lambda x, z: .22 + .34 * noise(np.asarray(x, float) * .16, np.asarray(z, float) * .16, 4) + 1.4 * ss(26, 60, np.abs(x)) + .9 * ss(-30, -75, z) - 1.9 * ss(4.6, 2.6, np.hypot(np.asarray(x, float) + 1.5, np.asarray(z, float) + 19)) - .22 * ss(.5, .1, np.abs(np.abs(x - 5 - 2 * np.sin(np.asarray(z, float) * .14)) - .9)) * ss(-4, -8, z)
G_ = lambda x, z: float(g(float(x), float(z)))
def gcol(x, y, z, up): n = noise(x * .5, z * .5, 7); return mixc(mixc(lin('4a3f34') * np.ones(3), lin('5c5041'), .5 + n), lin('3d4a35'), ss(20, 34, np.abs(x) + 8 * n)) * (.62 + .38 * ss(-.05, .35, y))[..., None]
land(g, -75, 75, -115, 5, .9, 'soft', gcol)
PAL = [lin(q) for q in ('5f6f6c', '6b524a', '6d6552', '4e5f68', '85806f', '5a4a40', '6f7a66')]
def bay(k, w, h, q):
    """one gap between two columns, closed with what was there: local x along, y up, z out"""
    if k == 0:                                                # planks
        x = -w / 2
        while x < w / 2 - .1: a = q.uniform(.16, .3); t = h * q.uniform(.9, 1.0) if q.random() < .85 else h * .55; cbox('wood', V3(x + a / 2, t / 2, q.normal() * .02), (a / 2 - .008, t / 2, .03), axes(0, 0, q.normal() * .8), wood(q) * .95, .01, .004, 0, q); x += a
    elif k == 1:                                              # sheet metal
        for i in range(3):
            for j in range(2): c = shade(PAL[q.integers(7)], q, .1); X = -w / 2 + (i + .5) * w / 3; cbox('metal', V3(X + q.normal() * .04, h * (.25 + .5 * j), .03 * (j + 1) * q.random()), (w / 6 + .05, h / 4 + .04, .02), axes(0, 0, q.normal() * 1.4), c, .01); [cbox('metal', V3(X + a * w / 9, h * (.25 + .5 * j), .055), (.022, h / 4, .02), None, c * .9, .008) for a in (-1, 0, 1)]
    elif k == 2:                                              # old window frames
        x = -w / 2; cbox('wood', V3(0, .2, -.02), (w / 2, .22, .05), None, wood(q), .01)
        while x < w / 2 - .5:
            a = min(q.uniform(.7, 1.5), w / 2 - x); t = h * q.uniform(.55, .85); c = [lin('8a8674'), wood(q), PAL[q.integers(7)]][q.integers(3)]; m = x + a / 2; lit = q.random() < .10; cbox('glowwin' if lit else 'metal', V3(m, .4 + t / 2, -.03), (a / 2 - .05, t / 2 - .04, .01), None, V3(1, 1, 1) if lit else lin('1f3033') * q.uniform(.7, 1.6), .004)
            for u in (x + .04, m, x + a - .04): cbox('wood', V3(u, .4 + t / 2, .02), (.035, t / 2, .04), None, c, .01)
            for v in (.4, .4 + t * q.uniform(.4, .65), .4 + t): cbox('wood', V3(m, v, .02), (a / 2, .035, .04), None, c, .01)
            cbox('metal', V3(m, (.4 + t + h) / 2, 0), (a / 2, (h - t - .4) / 2, .02), None, shade(PAL[q.integers(7)], q), .01); x += a
    elif k == 3:                                              # brick, with a hole for a window
        c = shade(lin('6d4a3e'), q); u = q.uniform(-w / 4, w / 4)
        for a, b, t0, t1 in ((-w / 2, u - .5, 0, h), (u + .5, w / 2, 0, h), (u - .5, u + .5, 0, .9), (u - .5, u + .5, 2.1, h)): b > a and t1 > t0 and cbox('stone', V3((a + b) / 2, (t0 + t1) / 2, 0), ((b - a) / 2, (t1 - t0) / 2, .14), None, shade(c, q, .06), .02, .02, 0, q)
        cbox('wood', V3(u, 2.12, .1), (.65, .07, .1), None, wood(q), .01); q.random() < .5 and cbox('wood', V3(u + .75, 1.5, .17), (.24, .6, .02), axes(0), shade(PAL[q.integers(7)], q), .01)
    elif k == 4:                                              # open, a rail, washing or tubs with greens
        [cbox('wood', V3(0, v, .0), (w / 2, .04, .04), axes(0, 0, q.normal()), wood(q), .01) for v in (.55, 1.0)]
        if q.random() < .6: washing(V3(-w / 2, h * .82, .1), V3(w / 2, h * .8, .1), q, 5, .1)
        else: [(cbox('metal', V3(a, .2, .3), (.38, .2, .22), None, shade(PAL[q.integers(7)], q), .03), [ball('leaf', V3(a + q.normal() * .16, .52, .3), 1, shade(lin('4d6a3e'), q, .2), q.integers(99), .3, (7, 5), (.24, .24, .22)) for _ in range(4)]) for a in np.arange(-w / 2 + .5, w / 2 - .3, .9)]
    else:                                                     # the side of a bus
        c = shade([lin('47656a'), lin('7f7a66'), lin('6d3f38')][q.integers(3)], q); cbox('metal', V3(0, .7, .06), (w / 2, .7, .08), None, c, .05); cbox('metal', V3(0, h * .84, .06), (w / 2, h * .15, .08), None, c, .06); [cbox('metal', V3(a, h * .55, .05), (.05, h * .2, .07), None, c, .02) for a in np.arange(-w / 2 + .05, w / 2, .95)]; cbox('metal', V3(0, h * .55, -.02), (w / 2, h * .2, .01), None, lin('1b2a2d')); cbox('metal', V3(0, 1.0, .15), (w / 2, .05, .01), None, lin('a39c86'), .004)
def tower(nx, nz, n, seed, B=3.5, H=3.15):
    q = rng('tower', seed); W, D = nx * B, nz * B
    for f in range(n + 1):
        y = f * H; top = f == n; bx = G.box(-W / 2 - .45, -D / 2 - .45, W / 2 + .45, D / 2 + .45)
        if f >= n - 1: bx = bx.difference(G.Polygon([(W * q.uniform(-.1, .3), -D), (W * .1, -D * .1), (W * .35, D * q.uniform(-.1, .4)), (W, D * .4), (W, -D)]))
        if f == n: bx = bx.difference(G.Polygon([(-W, D), (-W * .1, D), (-W * .2, D * .2), (-W, D * .1)]))
        slab('stone', bx, V3(0, y, 0), (1, 0, 0), (0, 0, 1), (0, 1, 0), .34, shade(CON[f % 3], q, .05)); slab('stone', bx, V3(0, y - .34, 0), (1, 0, 0), (0, 0, 1), (0, -1, 0), .02, CON[1] * .7)
        if top: 
            for i in range(nx + 1):
                for j in range(nz + 1):
                    p = V3(-W / 2 + i * B, y, -D / 2 + j * B)
                    if bx.buffer(-.2).contains(G.Point(p[0], p[2])) and q.random() < .8: t = q.uniform(.5, 2.8); cbox('stone', p + V3(0, t / 2, 0), (.24, t / 2, .24), None, shade(CON[q.integers(3)], q), .05, .06, 0, q); [tube('metal', [p + V3(a, t - .1, b), p + V3(a * 1.6 + q.normal() * .15, t + q.uniform(.4, 1.0), b + q.normal() * .15)], .02, C_['rust'], 4) for a in (-.14, .14) for b in (-.14, .14)]
            continue
        for i in range(nx + 1):
            for j in range(nz + 1): cbox('stone', V3(-W / 2 + i * B, y + H / 2, -D / 2 + j * B), (.24, H / 2, .24), None, shade(CON[1], q, .06), .03)
        cbox('plain', V3(0, y + H / 2, -D * .05), (W / 2 - 1.1, H / 2 - .02, D / 2 - 1.1), None, lin('0c1413'))
        if f == n - 1: 
            tubs = [bay(4, B - .5, H - .34, q)] if False else None
        for (m, half, yaw) in ((nx, D / 2, 0), (nz, W / 2, 90), (nz, W / 2, -90)):
            for i in range(m):
                k = int(q.choice([0, 1, 2, 2, 3, 4, 4, 5])) if f < n - 1 else int(q.choice([4, 4, 6, 1])); a = -m * B / 2 + (i + .5) * B
                if k == 6 or (f == 0 and q.random() < .5): continue
                c, s = np.cos(np.radians(yaw)), np.sin(np.radians(yaw)); put(lambda: bay(k, B - .48, H - .34, q), a * c + half * s, y, -a * s + half * c, yaw)
        if f and q.random() < .55:                            # a boom with a load on a rope
            s = q.choice([-1, 1]); x = s * W * q.uniform(.1, .4); bm(V3(x, y + H - .5, D / 2 - 1), V3(x, y + H - .3, D / 2 + 2.2), .16, .2, q); t = q.uniform(1.5, 5); rope(V3(x, y + H - .3, D / 2 + 2.1), V3(x, max(y + H - .3 - t, 1), D / 2 + 2.1), 0, .025); cbox('wood', V3(x, max(y + H - .3 - t, 1) - .35, D / 2 + 2.1), (.4, .35, .35), axes(q.uniform(0, 90)), wood(q), .03)
    for _ in range(2): x, z = q.uniform(-W * .4, -W * .05), q.uniform(-D * .3, 0); lathe('metal', V3(x, n * H + .5, z), [(0, 0), (.95, 0), (.95, 1.9), (.7, 2.1), (0, 2.2)], shade(PAL[q.integers(7)], q), None, 16); [bm(V3(x + a, n * H, z + b), V3(x + a, n * H + .5, z + b), .1, .1, q) for a in (-.6, .6) for b in (-.6, .6)]
    pipe([(-W / 2 - .5, .5, D / 2 + .1), (-W / 2 - .5, n * H - 1, D / 2 + .1)], .12, q, C_['rust'], 9, 2.4); tube('metal', [V3(W / 2 + .4, H * 2, 0), V3(W / 2 + .9, H * 2.1, 0), V3(W / 2 + .9, H * 3.6, 0)], .14, C_['iron'], 8)
TW = [(-14.5, -31, 14, 3, 3, 7, 0, 2.5), (14.5, -36, -16, 4, 3, 9, 0, -1.5), (-3.0, -55, 4, 3, 3, 6, 0, -5), (32, -58, -20, 4, 3, 11, 0, 1), (-35, -52, 22, 4, 3, 10, 0, 0), (12, -84, 0, 5, 3, 13, 0, 3), (-20, -90, 8, 4, 3, 9, 0, -3)]
for i, (x, z, yaw, nx, nz, n, tip, roll) in enumerate(TW): put(lambda: tower(nx, nz, n, i), x, G_(x, z) - .5, z, yaw, tip, roll); heap(x + 5, G_(x + 5, z + 7), z + 6.5, 2.2, 12, r, .5, up=.3)
hang((-9.4, 12.6, -30), (8.0, 12.4, -34), 1.0, r, .7); hang((-9.5, 6.2, -33), (-6.8, 6.0, -50), .8, r); hang((20, 18.4, -40), (27, 18.6, -53), .6, r); pipe([(-9.6, 9.2, -32), (8.2, 9.0, -36)], .22, r, C_['rust'], 10, 3); hang((2.6, 15.0, -54), (9.4, 15.4, -40), .6, r)
# ---- goods lift: an old lift cage on ropes
def cage(): [cbox('metal', V3(a, 1.1, b), (.04, 1.1, .04), None, C_['rust'], .01) for a in (-.9, .9) for b in (-.8, .8)]; [cbox('metal', V3(0, y, 0), (.95, .06, .85), None, shade(C_['iron'], r), .01) for y in (0, 2.2)]; [cbox('metal', V3(a, 1.1, .8), (.012, 1.1, .012), None, C_['iron'], .003) for a in np.linspace(-.8, .8, 9)]; barrel(-.3, .06, 0, r, 1.); barrel(.4, .06, -.2, r, .9)
put(cage, -10.0, 8.2, -24.6, 14); [rope(V3(-10.0 + a, 10.4, -24.6), V3(-10.0 + a, 22.6, -24.9), 0, .025) for a in (-.6, .6)]; bm(V3(-11.4, 22.6, -28.5), V3(-9.7, 22.9, -23.8), .25, .28, r); bm(V3(-9.2, 22.4, -28.8), V3(-9.7, 22.9, -23.8), .2, .22, r)
# ---- the yard: heaps, sorted; the pit; an open workshop with wheels and belts
def gear(R_, t=.12, n=16, col=None): c = C_['rust'] if col is None else col; tube('metal', [V3(np.cos(a) * R_, np.sin(a) * R_, 0) for a in np.linspace(0, 6.283, 25)[:-1]], t, c, 6, True, (0, 0, 1)); [cbox('metal', V3(np.cos(a) * (R_ + t), np.sin(a) * (R_ + t), 0), (t * .7, t * .6, t * .8), axes(0, 0, np.degrees(a)), c, .02) for a in np.linspace(0, 6.283, n + 1)[:-1]]; [bm(V3(0, 0, 0), V3(np.cos(a) * R_, np.sin(a) * R_, 0), t * 1.1, t * 1.1, r, c, up=(0, 0, 1), mat='metal') for a in np.linspace(0, 6.283, 7)[:-1]]; ball('metal', V3(0, 0, 0), t * 2, c, 1, 0, (8, 6))
for x, z, k in ((-9.5, -13, 0), (-7, -23.5, 1), (4.0, -26.5, 2), (9.5, -23.5, 0), (0, -36, 1)):
    y = G_(x, z)
    for i in range(46):
        a, d = r.uniform(0, 6.28), 2.0 * r.random() ** .7; p = V3(x + np.cos(a) * d, y + (2.0 - d) * .62 * r.uniform(.6, 1) + .1, z + np.sin(a) * d); B = axes(r.uniform(0, 360), r.uniform(-45, 45), r.uniform(-40, 40))
        if k == 0: put(lambda: gear(r.uniform(.2, .55), .06, 10, shade([C_['rust'], C_['iron']][r.integers(2)], r)), *p, r.uniform(0, 360), r.uniform(20, 90))
        elif k == 1: s = r.uniform(.5, 1.5); tube('metal', [p - B[:, 0] * s, p + B[:, 0] * s], r.uniform(.04, .12), shade([C_['rust'], C_['iron'], PAL[0]][r.integers(3)], r), 8)
        else: cbox('metal', p, (r.uniform(.4, .8), .025, r.uniform(.3, .6)), B, shade(PAL[r.integers(7)], r), .01, .05, 0, r)
def digger():
    c = lin('6b6248'); cbox('metal', V3(0, .9, 0), (1.5, .8, 1.1), None, c, .12); cbox('metal', V3(-.6, 2.0, .3), (.7, .6, .6), None, c * .9, .08); cbox('metal', V3(-.6, 2.1, .91), (.5, .35, .01), None, lin('16201f')); beam('metal', V3(1.0, 1.4, 0), V3(3.0, 3.6, 0), .35, .45, c * .9, .05); beam('metal', V3(3.0, 3.6, 0), V3(4.4, 2.2, 0), .28, .35, c * .8, .05); cbox('metal', V3(4.5, 1.8, 0), (.45, .4, .5), axes(0, 0, 30), C_['iron'], .08); tube('metal', [V3(1.2, 2.2, .2), V3(2.6, 3.4, .2)], .07, C_['iron'], 8)
put(digger, -2.6, -1.9, -19.2, 24, 6, 16); [bm(V3(-1.5 + a, G_(-1.5 + a, -19 + b) - .1, -19 + b), V3(-1.5, 5.6, -19), .16, .16, r) for a, b in ((-3.6, 2.0), (3.6, 1.6), (0, -4.2))]; rope(V3(-1.5, 5.5, -19), V3(-.6, 1.6, -19.1), 0, .04); [cbox('wood', V3(-1.5 + a, G_(-1.5 + a, -14.0) + .05, -14.4 + .12 * a), (.2, .04, 1.9), axes(r.normal() * 4), wood(r), .01) for a in (-1.2, -.7, -.25)]
y0 = G_(10.5, -15)
for z in (-20.5, -16.5, -12.5, -8.5): bm(V3(8.2, y0 - .4, z), V3(8.2, 3.4, z), .2, .2, r); bm(V3(13.5, y0 - .4, z), V3(13.5, 4.6, z), .2, .2, r); bm(V3(7.7, 3.3, z), V3(14, 4.75, z), .16, .22, r)
[cbox('metal', V3(8.6 + 1.05 * j, 3.62 + .238 * j + r.random() * .04, -21 + 1.35 * i), (.56, .02, .72), axes(0, 0, 12.8 + r.normal() * 1.2), shade(PAL[r.integers(7)], r), .01) for i in range(10) for j in range(6) if r.random() > .05]
tube('metal', [V3(9.4, 2.9, -20.5), V3(9.4, 2.9, -8)], .07, C_['iron'], 9); [put(lambda: gear(q, .07, 1, wood(r)), 9.4, 2.9, z, 90 * 0) for z, q in ((-19, .5), (-15.4, .7), (-11.2, .5))]; put(lambda: gear(1.35, .12, 1, wood(r)), 9.8, 1.7, -17.4, 0); [loft('cloth', [[V3(9.4 + s * .5 + a * (.4), 2.9 - 1.6 * b, -19 + c) for a, b in ((0, 0), (1, 1))] for c in (-.1, .1)], lin('3a322b')) for s in (-1, 1)]
[(cbox('wood', V3(10.8, y0 + .85, z), (1.1, .06, .5), None, wood(r), .02), barrel(12.6, y0, z + .8, r)) for z in (-18, -14, -10)]
for x, z, yaw, c in ((-4.8, -15.8, 60, '5d6a6b'), (1.6, -16.6, 230, '6b5a45'), (8.9, -13.4, 300, '4f5a4c'), (9.0, -18.0, 280, '6a4a3f'), (4.9, -11.5, 185, '5a5148'), (5.6, -22, 10, '565f66'), (-6.5, -20.6, 200, '6b6248'), (2.2, -30, 0, '4f4a44'), (-10.6, -16.2, 40, '5a5148')): person(x, G_(x, z), z, yaw, c, r, pack=r.random() < .3)
p = V3(-1.2, 11.7, -31.6); person(p[0], p[1], p[2], 5, '5d6a6b', r, pack=True)
def cartload(): [put(lambda: wheel(.45, r), 0, .45, s * .62, 0) for s in (-1, 1)]; cbox('wood', V3(.1, .62, 0), (1.1, .05, .5), None, wood(r), .02); [bm(V3(1.1, .62, s * .45), V3(2.3, .85, s * .4), .06, .06, r) for s in (-1, 1)]; put(lambda: gear(.5, .08, 12), -.2, 1.1, 0, 20, 20)
put(cartload, 3.4, G_(3.4, -11.6), -11.8, -20)
# ---- where we stand: under the roof of a workshop
fl = .35
for i in range(16): cbox('wood', V3(-4.0 + .52 * i, fl, -.6), (.25, .05, 2.6), None, wood(r) * .8, .015, .006, 0, r)
cbox('wood', V3(2.35, 1.22, -1.75), (1.35, .06, .5), None, wood(r), .02, .01, 0, r); [bm(V3(2.35 + a, fl, -1.75 + b), V3(2.35 + a, 1.2, -1.75 + b), .13, .13, r) for a in (-1.2, 1.2) for b in (-.4, .4)]
def engine():
    c = lin('3b4745'); cbox('metal', V3(0, .2, 0), (.44, .2, .22), None, c, .05); cbox('metal', V3(0, .43, 0), (.40, .035, .2), None, c * 1.35, .02); [cbox('metal', V3(-.36 + .09 * i, .2, .225), (.012, .15, .03), None, c * 1.2, .006) for i in range(9)]; [ball('metal', V3(a, .47, b), .022, C_['iron'], 1, 0, (6, 4)) for a in np.linspace(-.36, .36, 6) for b in (-.17, .17)]; [lathe('metal', V3(-.27 + .27 * i, .46, 0), [(.11, 0), (.11, .05), (.09, .06), (.09, .1), (.115, .11), (.115, .15), (.09, .16), (.09, .2), (0, .22)], shade(C_['iron'] * 1.3, r), None, 13) for i in (0, 2)]; lathe('plain', V3(0, .47, 0), [(0, .005), (.085, .01)], lin('0a0d0d'), None, 12); [tube('metal', [V3(-.27 + .27 * i, .4, .24), V3(-.27 + .27 * i, .42, .36), V3(-.2 + .27 * i, .2, .4), V3(.5, .16, .36)], .03, C_['rust'], 8) for i in range(3)]; put(lambda: gear(.17, .03, 14), .5, .26, 0, 90); put(lambda: gear(.09, .025, 9, C_['iron']), .5, .49, .08, 90); cbox('glow', V3(-.3, .43, .205), (.03, .014, .008), None, V3(1, 1, 1), .004)
put(engine, 2.05, 1.28, -1.75, -14); lathe('metal', V3(2.9, 1.28, -1.55), [(.09, 0), (.09, .1), (.115, .11), (.115, .15), (.09, .16), (.09, .2), (0, .22)], C_['iron'] * 1.3, axes(20, 88, 0), 13); [tube('metal', [V3(3.0 + .09 * i, 1.29, -1.95), V3(3.04 + .09 * i, 1.29, -1.6)], .014, C_['iron'], 6) for i in range(5)]; [cbox('metal', V3(1.25 + .1 * i, 1.29, -1.45), (.012, .01, .13), axes(r.normal() * 14), C_['rust'], .004) for i in range(3)]; lathe('metal', V3(1.3, 1.28, -2.0), [(.1, 0), (.12, .16), (.1, .16), (0, .03)], C_['rust'], None, 12)
for _ in range(210):
    x, z = r.uniform(-74, 74), r.uniform(-114, -8)
    if abs(x) < 21 + .1 * -z * .5 and z > -72 or any(np.hypot(x - t[0], z - t[1]) < 11 for t in TW): continue
    pine(x, G_(x, z), z, r.uniform(9, 19), r)
for _ in range(26): x, z = r.uniform(-20, 20), r.uniform(-60, -8); tuft(x, G_(x, z), z, .5, r)
for x, z, w, hi in ((-70, -160, 50, 46), (20, -210, 80, 70), (90, -170, 50, 52)): crag((x, -20, z), w, w * .7, hi, r, 4, .6)
LA = [(-8.6, 5.6, -24.6), (8.3, 3.0, -8.4)]; [lamp(V3(*p), r) for p in LA]
scene('amon', eye=(-.1, 2.25, 1.2), at=(.2, 6.6, -20), fov=60, water=.02, tide=.05, sun=(-30, 232, 0), energy=1.7, colour='f0ddc0', haze=(.62, .66, .58, .25), shadows=110, shade_energy=.62, shade='6d8a90',
      glows=dict(glowwin=('cfc692', .55), glow=('7ff0c4', 3.0)), lamps=[(*p, 4.5, 11, 'a8f0d4', 2.6) for p in LA] + [(.6, 2.6, .4, .35, 4.0, '9fb8b4')], air=dict(AIR, fog_shape=(12, .013, 105, .95), mist_shape=(1.4, .3, 18, 0), fog_near_col='22383a', fog_far_col='7d9a8f', sky_top_col='2a4a50'))
