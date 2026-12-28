"""The monastery of the Dandaris: the wreck of a very large ship, thrown on the rocks and broken in two; the monks built stone cells into its ribs."""
from kit2 import *
r = rng('monastery'); RUST = [lin('4a3530'), lin('3f3936'), lin('553d33'), lin('38393b'), lin('5d4a40')]; ROBE = '9b9a94'
BW, BH = 11.5, 19.                                            # half its width, its height
def rib(a, k=1.):                                             # a -1..1 round the hull from one rail over the keel to the other
    t = a * np.pi / 2; return V3(np.sign(a) * BW * k * abs(np.sin(t)) ** .62, BH * (1 - abs(np.cos(t)) ** .72), 0)
def half(L_, seed, gone, cells, deck=None):
    """half a hull, its broken end at z 0 towards us, running away along -z"""
    q = rng('hull', seed); n = int(L_ / 2.6); w = lambda k: 1 - .55 * (k / n) ** 2.4; A_ = np.linspace(-1, 1, 23)
    for k in range(n + 1):
        lo, hi = (0, 23) if k > 2 else (int(q.integers(0, 4)), 23 - int(q.integers(0, 5))); P = [rib(a, w(k)) + V3(0, 0, -k * 2.6) for a in A_[lo:hi]]
        for p, s in zip(P, P[1:]): bm(p, s, .3, .55, q, shade(RUST[1], q, .1), up=(0, 0, 1), mat='metal')
    for k in range(n):                                        # its plates, some gone, those at the break torn
        for i in range(22):
            m = abs(A_[i] + .045); p_gone = gone * (1.7 if m > .55 else .6) + (.55 if k < 2 else .25 if k < 4 else 0)
            if q.random() < p_gone: continue
            a, b = A_[i] - .004, A_[i + 1] + .004; o = 1.015 + .012 * (i % 2); bend = q.normal() * .25 if k < 3 else 0; S = [[rib(x, w(kk)) * [o, 1, 1] + V3(0, -.16, -kk * 2.6 - (.06 if kk == k else -.06)) + V3(np.sign(x) * bend, 0, 0) * (kk == k) for x in (a, (a + b) / 2, b)] for kk in (k, k + 1)]; loft('metal', S, shade(RUST[q.integers(5)], q, .16))
    for s in (-1, 1):                                         # rails
        for k in range(2, n): a, b = rib(s, w(k)) + V3(0, .2, -k * 2.6), rib(s, w(k + 1)) + V3(0, .2, -(k + 1) * 2.6); bm(a, b, .4, .3, q, RUST[1], mat='metal'); q.random() < .7 and tube('metal', [a, a + V3(0, 1.1, 0)], .04, RUST[0], 5)
    for k in range(int(n * .7)): bm(V3(-.1, .3, -k * 2.6), V3(-.1, .3, -(k + 1) * 2.6), .8, .6, q, RUST[3], mat='metal')
    for x, y, z, W, H, D, yaw, lad in cells:                  # ---- the cells
        put(lambda: hut(W, D, H, q, q.normal() * .25, (.8, 1.55), ((0, .82 if q.random() < .5 else .2, 1.0, .42, .5),), [C_['stone'], C_['pale2'], C_['stone2'], C_['warm']], .3, 'roof3' if q.random() < .5 else 'moss'), x, y, z, yaw)
        R = axes(yaw); f = lambda u, v, h=0.: V3(x, y + h, z) + R @ V3(u, 0, D / 2 + v)
        for i in range(int(W / .3) + 1): u = -W / 2 + .3 * i; cbox('wood', f(u, .5, -.06), (.13, .035, .55 + q.random() * .12), R, wood(q) * .85, .01, .004, 0, q)
        for u in (-W / 2 + .1, 0, W / 2 - .1): bm(f(u, -.1, -.2), f(u, .95, -.2), .14, .14, q); bm(f(u, .9, -.25), f(u, 0, -1.2), .1, .1, q)
        q.random() < .8 and [bm(f(-W / 2 + .1, .98, 0), f(-W / 2 + .1, .98, .95), .07, .07, q), bm(f(-W / 2 + .1, .98, .9), f(W / 2 - 1., .98, .85), .05, .05, q)]
        if q.random() < .7: tube('metal', [f(W * .3, -D * .6, H), f(W * .3, -D * .6, H + 1.3)], .1, C_['iron'], 8)
        if lad: ladder(f(W / 2 - .45, 1.35, -lad), f(W / 2 - .45, .95, .5), q)
LEFT = [(-3.6, 1.6, -1.8, 3.4, 2.3, 3, 6, 1.6), (1.6, .7, -2.6, 3.0, 2.2, 3, -4, 0), (6.2, 2.4, -3.0, 2.8, 2.3, 3, -14, 2.3), (-7.4, 5.0, -2.4, 3.0, 2.4, 3, 14, 3.4), (-3.2, 5.6, -3.8, 2.8, 2.2, 3, 0, 0), (1.2, 4.5, -4.2, 3.2, 2.4, 3, 3, 3.6), (6.6, 6.6, -3.6, 2.9, 2.3, 3, -8, 4.2), (-6.6, 9.3, -3.4, 3.4, 2.4, 3, 9, 4.2), (-1.8, 9.6, -5.4, 3.0, 2.3, 3, -3, 0), (3.2, 8.7, -5.0, 2.8, 2.3, 3, 2, 4.1), (7.4, 11.0, -4.6, 3.0, 2.3, 3, -9, 4.4), (-7.6, 13.4, -5.0, 3.0, 2.3, 3, 8, 4.1), (.8, 13.0, -6.2, 3.0, 2.3, 3, 4, 4.3)]
RIGHT = [(-4.5, 1.4, -2.0, 3.2, 2.3, 3, 8, 1.4), (.8, 2.2, -3.2, 3.0, 2.3, 3, 0, 2.2), (-5.8, 5.4, -3.2, 3.2, 2.3, 3, 10, 4.0), (-.6, 6.5, -4.4, 3.2, 2.4, 3, -4, 4.3), (4.6, 5.2, -3.8, 2.8, 2.2, 3, -8, 0), (-5.2, 9.8, -4.6, 3.0, 2.3, 3, 6, 4.4)]
put(lambda: half(40, 1, .10, LEFT), -15.5, -.7, -21, 14, 0, -5); put(lambda: half(36, 2, .16, RIGHT), 15.5, -1.2, -25, -24, 0, 11)
for a, b, s in ((V3(-8.6, 12.8, -22.8), V3(9.6, 10.2, -26.5), 1.4), (V3(-9.4, 8.2, -21.5), V3(10.2, 6.4, -25.6), 1.1)):
    t = np.linspace(0, 1, 30)[:, None]; P = a + (b - a) * t - V3(0, 4 * s, 0) * t * (1 - t); [tube('wood', P + V3(0, h, d), .035, C_['rope'], 6) for h, d in ((0, -.3), (0, .3), (1., -.4), (1., .4))]; [cbox('wood', P[0] + (b - a) * u - V3(0, 4 * s * u * (1 - u) - .04, 0), (.15, .025, .42), axes(r.normal() * 3), wood(r) * .85, .01) for u in np.arange(.02, 1, .022) if r.random() > .06]
# ---- the prayer hall between them, roofed with plates of the hull
def hall():
    hut(7.2, 13, 3.0, r, 0, (1.5, 2.2), ((2, .3, 1.2, .5, .9), (3, .3, 1.2, .5, .9), (2, .7, 1.2, .5, .9)), [C_['stone'], C_['pale2'], C_['stone2']]); L = Loc((0, 0), rot(90))
    for s in (-1, 1):
        for k in range(7):
            S = [[V3(s * 4.2 * np.sin(t), 2.9 + 2.7 * np.cos(t) + .04 * (k % 2), 6.9 - k * 2 - e) for t in np.linspace(0, np.pi / 2, 7)] for e in (0, 2.1)]; loft('metal', S, shade(RUST[r.integers(5)], r, .15))
    slab('stone', G.Polygon([(3.7 * np.cos(a), 2.4 * np.sin(a)) for a in np.linspace(0, np.pi, 14)]), V3(0, 3.0, 6.4), (1, 0, 0), (0, 1, 0), (0, 0, 1), .4, C_['stone'])
put(hall, .8, .15, -45, 4)
# ---- the garden in the lee, and the shore
def h(x, z): n = noise(x * .25, z * .25, 3); d = -z; return -.75 + 1.05 * ss(-1, 9, d) + .5 * ss(10, 30, d) + .1 * n + .8 * ss(6, 13, abs(x)) * (.6 + .5 * n) - 3.5 * ss(26, 60, abs(x)) - 5 * ss(62, 90, d)
def col(x, y, z, up): n = noise(x * .7, z * .7, 7); g = ss(.0, .5, noise(x * .18, z * .18, 9)) * ss(9, 14, -z); return mixc(mixc(lin('4a4c4c') * np.ones(3), lin('5d5a53'), .5 + n), lin('3d4a34'), g) * (.92 + .12 * n)[..., None]
land(h, -50, 50, -80, 8, .7, 'rock', col)
for _ in range(260): x, z = r.uniform(-13, 13), r.uniform(-20, 2); s = r.uniform(.06, .3) * (1 + .5 * (abs(x) > 6)); ball('stone', V3(x, h(x, z) + s * .15, z), 1, shade(C_[['stone', 'stone2', 'dark', 'warm'][r.integers(4)]], r), r.integers(99), .12, (9, 6), (s, s * .55, s * .8), R=axes(r.uniform(0, 180)))
heap(-16, 0, -18, 6, 40, r, .9, up=1.5); heap(17, -.2, -21, 7, 46, r, 1.0, up=1.4); heap(-9, .1, -14, 2, 8, r, .5)
for i in range(5):
    for j in range(8): x, z = 2.2 + j * .72 + r.normal() * .06, -17.5 - i * 1.0; y = h(x, z); r.random() < .9 and (ball('leaf', V3(x, y + .16, z), 1, shade(lin('5f7a58'), r, .15), r.integers(99), .2, (9, 6), (.24, .17, .24)), [ball('leaf', V3(x + .2 * np.cos(a), y + .1, z + .2 * np.sin(a)), 1, shade(lin('4a6650'), r, .15), r.integers(9), .1, (7, 5), (.16, .05, .14)) for a in np.arange(5) * 1.256])
for i in range(5): z = -17.0 - i * 1.0; ball('soft', V3(4.7, h(4.7, z) - .02, z), 1, C_['earth2'], i, .05, (16, 6), (3.1, .1, .3))
for a, b in (((1.2, -15.9), (8.4, -15.9)), ((1.2, -15.9), (1.2, -22.6))):      # the wall round it
    a, b = np.array(a), np.array(b); m = int(np.hypot(*(b - a)) / .5)
    for i in range(m):
        for k in range(2 + (r.random() < .4)): p = a + (b - a) * (i + .5 + .3 * (k % 2)) / m; cbox('stone', V3(p[0], h(*p) + .15 + .27 * k, p[1]), (.27, .135, .22), axes(np.degrees(np.arctan2(*(b - a)[::-1])) + r.normal() * 4, r.normal() * 3), shade(SP[r.integers(4)], r), .05, .03, 0, r)
def tree(x, z, s, lean):
    y = h(x, z); P = [V3(x, y, z), V3(x + .2 * lean, y + 1.1 * s, z), V3(x + .9 * lean, y + 1.9 * s, z + .1), V3(x + 1.8 * lean, y + 2.3 * s, z)]; tube('wood', P, [.17 * s, .13 * s, .09 * s, .05 * s], C_['timber3'] * 1.3, 7)
    for i in range(9): a = P[2] + (P[3] - P[2]) * r.uniform(-.3, 1.5) + V3(0, r.uniform(0, .5), r.normal() * .5) * s; ball('leaf', a, 1, shade(lin('46543f'), r, .2), r.integers(99), .22, (9, 6), (.75 * s, .22 * s, .5 * s))
tree(9.3, -17.2, 1.5, 1.0); tree(8.6, -23.5, 1.7, 1.1); tree(-7.8, -17.0, 1.2, 1.0)
# ---- boats, nets, fish
put(lambda: boat(0, 0, 0, 1, 5.2, 1.7, .7), 4.0, h(4., -7.) + .08, -7.2, 118, 0, 9); put(lambda: boat(0, 0, 0, 2, 4.8, 1.6, .66, oars=False), 7.4, h(7., -9.) + .1, -9.4, 104, 0, -7); put(lambda: boat(0, 0, 0, 5, 4.6, 1.5, .62, oars=False), -7.4, h(-7, -9.) + .8, -9.6, 62, 0, 172)
def rack(l, net):
    for u in (-l / 2, l / 2): bm(V3(u, 0, -.5), V3(u, 2.2, .05), .09, .09, r); bm(V3(u, 0, .5), V3(u, 2.2, -.05), .09, .09, r)
    bm(V3(-l / 2 - .3, 2.1, 0), V3(l / 2 + .3, 2.1, 0), .08, .08, r)
    if net:
        for i in range(int(l / .16)): u = -l / 2 + .16 * i; tube('cloth', [V3(u, 2.1, .03), V3(u + .1 * np.sin(i), 1.3, .12 + .08 * np.sin(i * .7)), V3(u + .05, .35 + .25 * np.sin(i * .4), .25)], .010, C_['rope'], 4)
        for k in range(8): tube('cloth', [V3(u, 2.0 - k * .2, .05 + .02 * k + .05 * np.sin(u * 5)) for u in np.linspace(-l / 2, l / 2, 12)], .009, C_['rope'], 4)
    else:
        for i in range(int(l / .22)): u = -l / 2 + .22 * i + .1; ball('metal', V3(u, 1.8 + r.normal() * .03, 0), 1, shade(lin('7f8784'), r, .15), i, .02, (7, 6), (.03, .22, .07)); tube('cloth', [V3(u, 2.1, 0), V3(u, 1.98, 0)], .008, C_['rope'], 4)
put(lambda: rack(4.2, True), -5.0, h(-5, -12.), -12.6, 14); put(lambda: rack(2.6, False), -2.2, h(-2, -14.5), -15.2, -8)
# ---- the monks
for x, z, yaw, a in ((-3.4, -11.5, 200, .38), (1.4, -13.6, 80, .15), (5.4, -19.0, 150, .45), (6.2, -5.6, 170, .3), (.2, -27, 95, .1)): person(x, h(x, z), z, yaw, ROBE, r, 1.8, True, a, 6)
[person(x, y, z, yaw, ROBE, r, 1.75, True, .15) for x, y, z, yaw in ((-10.6, 4.7, -20.2, 240), (9.9, 5.5, -25.2, 280))]
for s in (-1, 1): p = V3(1.4, h(1.4, -13.6), -13.6) + V3(.0, 0, s * .55); lathe('wood', p + V3(0, .55, 0), [(0, 0), (.15, 0), (.19, .32), (.17, .32), (0, .28)], C_['timber2'], None, 10); tube('wood', [p + V3(0, .85, 0), p + V3(0, 1.42, 0)], .012, C_['rope'], 4)
bm(V3(1.4, h(1.4, -13.6) + 1.44, -14.3), V3(1.4, h(1.4, -13.6) + 1.44, -12.9), .05, .05, r)
for x, z, w, hi in ((-34, -60, 9, 13), (36, -75, 11, 16), (-60, -120, 16, 26), (70, -150, 22, 30)): crag((x, -3, z), w, w * .8, hi, r)
scene('monastery', eye=(.2, 1.75, 2.5), at=(.9, 6.0, -28), fov=60, water=-.62, tide=.35, sun=(-27, 232, 0), energy=2.1, colour='f3e4c8', haze=(.72, .74, .68, .32), paints=dict(metal=dict(glint=.25)),
      air=dict(AIR, fog_shape=(9, .0135, 90, .95), mist_shape=(1., .2, 30, 0), fog_near_col='2a444c', fog_far_col='8aa8a3', sky_top_col='3a5f68'))
