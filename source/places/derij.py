"""Derij: packed along a broken mountain road on a steep ridge; the roof of one house is the yard of the next. Seen from one of the flat roofs."""
from kit2 import *
r = rng('derij'); UP = np.array([.80, -.60]); CO = np.array([.60, .80])       # uphill, and along the hill
RP = smooth([(-34, -10), (-16, -15), (2, -17.5), (14, -17), (19.5, -21), (16, -26.5), (4, -29.5), (-8, -33), (-15, -38.5), (-10, -44), (4, -45), (22, -47), (33, -50)], n=14); ROAD = G.LineString(np.array(RP)[:, :2])
def h0(x, z): u = x * UP[0] + z * UP[1]; v = x * CO[0] + z * CO[1]; t = u + 1.6 * noise(v * .06, u * .05, 3, 2); return -9.2 + .60 * t + 12 * ss(34, 58, t) - 14 * ss(-6, -34, t) + .5 * noise(x * .1, z * .1, 5)
RQ = np.array([ROAD.interpolate(k * .8).coords[0] for k in range(int(ROAD.length / .8) + 1)]); RH = np.convolve(np.pad(h0(RQ[:, 0], RQ[:, 1]), 7, 'edge'), np.ones(15) / 15, 'valid')
def h(x, z):                                                  # the road is cut into the slope
    x, z = np.asarray(x, float), np.asarray(z, float); d = np.hypot(x[..., None] - RQ[:, 0], z[..., None] - RQ[:, 1]); i = d.argmin(-1); w = 1 - ss(3.0, 4.6, d.min(-1)); return h0(x, z) * (1 - w) + RH[i] * w
hy = lambda x, z: float(h(x, z))
def col(x, y, z, up): n = noise(x * .3, z * .3, 7); return mixc(mixc(lin('5b5245') * np.ones(3), lin('6a604f'), .5 + n), lin('4c5238'), ss(.1, .6, noise(x * .15, z * .15, 9))) * (.9 + .12 * n)[..., None]
land(h, -60, 70, -110, 2, 1.1, 'rock', col, .25, True)
# ---- the road, in bends, up to the tunnel
CP = [lin('74736a'), lin('66675f'), lin('7d796c')]
def at(s_): p = ROAD.interpolate(s_); return V3(p.x, float(np.interp(s_ / .8, np.arange(len(RH)), RH)), p.y)
s_ = 1.
while s_ < ROAD.length - 1:
    p = at(s_); X = unit(at(s_ + .6) - at(s_ - .6)); Z = unit(np.cross(X, V3(0, 1, 0))); B = np.stack([X, np.cross(Z, X), Z], 1); dn = np.sign(-(Z[0] * UP[0] + Z[2] * UP[1])) or 1
    if r.random() > .04:
        for e in (-1, 1): cbox('stone', p + Z * e * 1.36 - V3(0, .1, 0), (1.12, .2, 1.33), B @ axes(r.normal() * .8, r.normal() * .9, r.normal() * .9), shade(CP[r.integers(3)], r, .08), .04, .05, 0, r)
    for k in range(3):                                        # and walled up on the low side
        for j in (-.7, 0, .7): cbox('stone', p + Z * dn * (3.05 + .1 * k + r.random() * .1) + X * (j + .3 * (k % 2)) - V3(0, .1 + .5 * k, 0), (.36, .26, .28), B @ axes(r.normal() * 4), shade(SP[r.integers(4)], r), .06, .05, 0, r)
    if r.random() < .5: cbox('stone', p + Z * dn * 3.0 + V3(0, .35, 0), (.5, .22, .22), B @ axes(r.normal() * 6), shade(SP[r.integers(4)], r), .06, .05, 0, r)
    s_ += 2.27
# ---- the houses
MUD = [lin('8d7359'), lin('9a8268'), lin('7d6450'), lin('a08c72'), lin('86705c'), lin('a39783')]; TILE = [lin('2f5f70'), lin('3b7480'), lin('264c5e'), lin('4f8387')]
LINES = []
def mud(x, z, W, D, g, y0, H_, seed, up=False, ruin=False, new=False, near=False):
    q = rng('mud', seed); L = Loc((x, z), rot(g)); c = shade(MUD[q.integers(6)], q, .06); low = y0 - 4.5
    for i, (n, (F, w)) in enumerate(faces(types.SimpleNamespace(W=W, D=D), L).items()):
        hol = []; top = Y0 + y0 + H_ + .38
        if n == 'front' and not up:
            u = w * q.uniform(.25, .75); o = low_arch(.95, 1.75, .3, u, Y0 + y0 + .05); hol.append(o); door(F, u, Y0 + y0 + .05, .95, 1.75, .3, q, int(q.integers(0, 3)))
            if q.random() < .42:                              # blue tiles, only round a door
                for k in range(24): a = q.uniform(0, 1); sd = q.choice([-1, 1]); [cbox('stone', F.p(u + sd * (.62 + .15 * j), Y0 + y0 + .1 + .15 * k, .015), (.07, .07, .02), frame(F.A), shade(TILE[q.integers(4)], q, .12), .008) for j in (0, 1) if k < 16 and q.random() > .1]
        for k in range(int(w / 2.1)):
            u = (k + .5 + q.normal() * .1) * w / int(w / 2.1); y = Y0 + y0 + q.uniform(1.35, 1.7); a, b = q.uniform(.34, .55), q.uniform(.5, .85); bx = G.box(u - a / 2, y, u + a / 2, y + b)
            if n != 'back' and all(not o.intersects(bx.buffer(.25)) for o in hol) and q.random() < .75: hol.append(bx); F.panel('plain', bx, C_['black'] * .6, -.24, .02); cbox('wood', F.p(u, y + b + .05, -.05), (a / 2 + .12, .05, .1), frame(F.A), wood(q), .01); q.random() < .3 and cbox('wood', F.p(u + a * .8, y + b / 2, .03), (a * .28, b / 2, .02), frame(F.A) @ axes(8), shade(TILE[2], q) if q.random() < .4 else wood(q), .01)
        wall = G.box(0, Y0 + low, w, top)
        if ruin: wall = wall.difference(G.Polygon([(-1, top + 1), (-1, top - q.uniform(.2, 2.4)), *[(w * t, top - q.uniform(.1, 2.6)) for t in np.linspace(.08, .92, 7)], (w + 1, top - q.uniform(.2, 2)), (w + 1, top + 1)]))
        ho = shapely.unary_union(hol) if hol else G.Polygon()
        if new and n == 'front': F.panel('stone', wall.difference(ho), C_['seam'], 0, .3); stones(F, 0, w, Y0 + y0 - 1., Y0 + y0 + H_ + .3, ho.buffer(.03) if hol else None, q, [lin('a59c89'), lin('b0a691'), lin('978f7e')], .34, (.4, .8))
        else: F.panel('plaster', wall.difference(ho), c * (.8 if ruin else 1), 0, .3)
        if not ruin: [bm(F.p(u, Y0 + y0 + H_ - .22, -.1), F.p(u, Y0 + y0 + H_ - .22, q.uniform(.22, .42)), .12, .12, q, C_['timber'], bevel=.04) for u in np.arange(.4, w - .2, .75) if n in ('front', 'left')]
    if not ruin: cbox('soft', V3(x, y0 + H_ - .05, z), (W / 2 - .1, .1, D / 2 - .1), L.ax(), c * .82, .02)
    else: heap(x, y0 + .1, z, 2, 16, q, .4, ('warm', 'pale2', 'stone'), 1.); [bm(L(-W / 2, a, Y0 + y0 + H_ - .5), L(W / 2 * q.uniform(-.2, .8), a + q.normal() * .4, Y0 + y0 + q.uniform(.4, H_)), .16, .16, q, lin('2c2522')) for a in (-1, .4, 1.6)]
    return L, y0 + H_
def windtower(L, u, v, y, q):
    c = shade(MUD[q.integers(6)], q, .05); H_ = q.uniform(2.6, 3.8); p = L(u, v, Y0 + y); cbox('plaster', p + V3(0, H_ * .3, 0), (.62, H_ * .35, .62), L.ax(), c, .05); [cbox('plaster', p + L.ax() @ V3(a * .54, 0, b * .54) + V3(0, H_ * .8, 0), (.09, H_ * .2, .09), None, c, .02) for a in (-1, 0, 1) for b in (-1, 0, 1) if a or b]; cbox('plain', p + V3(0, H_ * .8, 0), (.38, H_ * .2, .38), L.ax(), C_['black']); cbox('plaster', p + V3(0, H_ + .06, 0), (.7, .1, .7), L.ax(), c, .04)
def trellis(L, u, v, y, w, d, q):
    P = lambda a, b, e: L(u + a, v + b, Y0 + y + e); [bm(P(a, b, 0), P(a, b, 2.1), .09, .09, q) for a in (-w / 2, w / 2) for b in (-d / 2, d / 2)]; [bm(P(-w / 2 - .2, b, 2.12), P(w / 2 + .2, b, 2.12), .07, .07, q) for b in np.linspace(-d / 2, d / 2, 5)]; [ball('leaf', P(q.uniform(-w / 2, w / 2), q.uniform(-d / 2, d / 2), 2.2 + q.random() * .12), 1, shade(lin('4d6238'), q, .22), q.integers(99), .25, (8, 6), (.38, .12, .34)) for _ in range(int(9 * w * d / 4))]
DONE = []; n_ = 0
NEAR_ = lambda c: RQ[np.hypot(*(RQ - c).T).argmin()]
def spots():
    for row in range(15):
        v = -60.
        while v < 26: W = r.uniform(4.6, 7.4); v += W / 2; yield W, r.uniform(4.6, 6.0), UP * (-5 + row * 4.9 + r.normal() * .4) + CO * v; v += W / 2 + r.choice([0, 0, .1, .9])
    for _ in range(2600): yield r.uniform(3.4, 5.2), r.uniform(3.4, 4.6), UP * r.uniform(-6, 58) + CO * r.uniform(-60, 24)
if True:
    for W, D, c in spots():
        n = -UP; m = ROAD.project(G.Point(c)); p_, q_ = ROAD.interpolate(m - .5), ROAD.interpolate(m + .5)
        if W < 5.2 and ROAD.distance(G.Point(c)) < 9: n = np.array([q_.y - p_.y, p_.x - q_.x]); n = n / max(np.hypot(*n), 1e-6); n = n * (-1 if n @ UP > 0 else 1)
        g = np.degrees(np.arctan2(n[0], -n[1])) + r.normal() * 4
        bx = A.rotate(G.box(c[0] - W / 2, c[1] - D / 2, c[0] + W / 2, c[1] + D / 2), g, origin=tuple(c))
        if ROAD.distance(bx) < 3.0 or c[1] > -9 or np.hypot(*c) < 9.5 or c[0] < -40 or c[0] > 44 or c[1] < -78 or any(o.intersection(bx).area > .7 for o in DONE): continue
        DONE.append(bx); n_ += 1; f = c + n * D / 2; y0 = hy(*f) + .15; H_ = r.uniform(2.6, 3.3); low_ = c @ UP < 9 and c[0] < -4; q = rng('on', n_); ru = low_ and n_ % 5 == 2; L, y = mud(c[0], c[1], W, D, g, y0, H_, n_, ruin=ru, new=low_ and n_ % 5 in (0, 3))
        if ru: continue
        if q.random() < .4: c2 = c + UP * .5 + CO * q.uniform(-1, 1); L2, y = mud(c2[0], c2[1], W * .62, D * .72, g + q.normal() * 2, y, q.uniform(2.3, 2.8), n_ + 500, up=True)
        k = q.random()
        if k < .24: windtower(L, W * .28, D * .2, y0 + H_, q)
        elif k < .45: trellis(L, -W * .15, -.3, y0 + H_, W * .55, D * .6, q)
        for _ in range(int(q.integers(0, 4))): p = L(q.uniform(-W * .4, W * .4), -D * .38, 0); jar(p[0], y0 + H_ + .05, p[2], q, q.uniform(.8, 1.3))
        if q.random() < .28: washing(L(-W / 2, -D * .3, Y0 + y0 + H_ + 1.7), L(W / 2, -D * .25, Y0 + y0 + H_ + 1.7), q, 6, .2); [bm(L(e * W / 2, -D * .28, Y0 + y0 + H_), L(e * W / 2, -D * .28, Y0 + y0 + H_ + 1.8), .07, .07, q) for e in (-1, 1)]
        if q.random() < .3: tube('metal', [L(W * .3, D * .3, Y0 + y0 + H_), L(W * .3, D * .3, Y0 + y0 + H_ + 1.2)], .1, C_['rust'], 8)
        if q.random() < .3: P = L(W / 2 + .3, -D / 2 - .3, Y0 + y0 - .1); ladder(P, L(W / 2 - .3, -D / 2 + .1, Y0 + y0 + H_ + .6), q)
print(n_, 'houses')
for _ in range(260):                                           # terraces with beans and herbs, wherever nothing else fits
    c = UP * r.uniform(-2, 40) + CO * r.uniform(-50, 10)
    if c[1] > -12 or ROAD.distance(G.Point(c)) < 3 or any(o.distance(G.Point(c)) < 1.2 for o in DONE): continue
    y = hy(*c); m = int(r.integers(5, 10)); [cbox('stone', V3(c[0] + CO[0] * (i - m / 2) * .55, y + .05 + .3 * k, c[1] + CO[1] * (i - m / 2) * .55), (.28, .16, .2), axes(np.degrees(np.arctan2(CO[1], CO[0])), r.normal() * 3), shade(SP[r.integers(4)], r), .05, .03, 0, r) for i in range(m) for k in (0, 1)]; [ball('leaf', V3(c[0] + CO[0] * (i - m / 2) * .55 + UP[0] * .7, y + .75, c[1] + CO[1] * (i - m / 2) * .55 + UP[1] * .7), 1, shade(lin('50683c'), r, .2), i, .25, (8, 6), (.3, .28, .3)) for i in range(m)]
# ---- the tunnel, now the market
def market():
    slab('stone', G.box(-7, -2, 7, 8.4).difference(G.Polygon([(-4, -3), (-4, 2.6), *[(4 * np.cos(a), 2.6 + 3.1 * np.sin(a)) for a in np.linspace(np.pi, 0, 14)], (4, -3)])), V3(0, 0, 0), (1, 0, 0), (0, 1, 0), (0, 0, 1), 1.4, lin('6b6b64')); cbox('plain', V3(0, 2, -1.6), (4.6, 4, .1), None, lin('0b1012'))
    for i, cc in enumerate(('7a3f36', '8f8468', '3a5f68', '6f5a50')): x = -3 + i * 2; loft('cloth', [[V3(x + u, 4.3 - .25 * np.sin((u + 1) / 2 * np.pi) - .5 * v, 1.0 + 2.6 * v) for u in np.linspace(-1, 1, 7)] for v in (0, .5, 1)], lin(cc)); bm(V3(x - 1, 0, 3.6), V3(x - 1, 3.8, 3.6), .1, .1, r)
    for x in (-3.4, -1.4, 1.6, 3.4): cbox('wood', V3(x, .8, 2.2), (.8, .05, .5), None, wood(r), .02); [jar(x + a, .85, 2.2, r, .6, c) for a, c in ((-.4, '8a5a40'), (0, '9a8a60'), (.4, '6a4a40'))]
mx, mz = RP[-1]; put(market, mx + .5, hy(mx, mz) + .3, mz, -62); pass
# ---- our roof: loom, jars, vines
ry = -1.75
L, _ = mud(1.0, -1.3, 9.4, 8.6, 6, ry - 3.1, 3.1, 900)
def loom():
    [bm(V3(a, 0, 0), V3(a, 1.95, 0), .1, .12, r) for a in (-.85, .85)]; [bm(V3(-.95, y, 0), V3(.95, y, 0), .09, .09, r) for y in (.35, 1.85)]; [bm(V3(a, 0, -.45), V3(a, 1.0, 0), .08, .08, r) for a in (-.85, .85)]; [tube('cloth', [V3(-.72 + .06 * i, .38, .02), V3(-.72 + .06 * i, 1.84, .02)], .008, lin('a39a84'), 4) for i in range(25)]
    for k, cc in enumerate(('5e3f38', '857b62', '3f565c', '857b62', '5e3f38', '55503f', '7a6a4c')): loft('cloth', [[V3(-.74, .40 + .115 * (k + j), .035), V3(.74, .40 + .115 * (k + j), .035)] for j in (0, 1)], lin(cc))
put(loom, -3.0, ry, -3.7, 24); [jar(x, ry, z, r, s) for x, z, s in ((3.4, -4.4, 1.25), (4.0, -3.8, 1.0), (3.9, -4.7, .8))]; bm(V3(4.3, ry, -5.0), V3(4.3, ry + 2.9, -5.0), .12, .12, r); bm(V3(4.35, ry + 2.7, -5.2), V3(4.6, ry + 2.75, .5), .1, .1, r)
cbox('plaster', V3(-9.5, ry + 1, 1.5), (.4, 3.6, 4.6), None, MUD[0]); cbox('plaster', V3(-4, ry + 1.5, 6.4), (6, 3.6, .4), None, MUD[0])
for i in range(230): t = r.random(); ball('leaf', V3(4.35 + r.normal() * .22 - .4 * r.random(), ry + 2.65 - .9 * r.random() ** 2, -5.1 + 4.6 * t), 1, shade(lin('4d6238'), r, .22), r.integers(99), .25, (8, 6), (.11, .045, .10))
for x, z, yaw, c in ((-9, -16.6, 170, '6b4a3f'), (4, -17.6, 300, '55606a'), (10, -17.2, 230, '7a6a50'), (0, -30.6, 200, '6a5a4a'), (13, -26.6, 20, '4f5a4c')): person(x, hy(x, z) + .45, z, yaw, c, r)
def goat(): c = lin('9a9182'); ball('soft', V3(0, .55, 0), 1, c, 2, .05, (10, 7), (.36, .2, .16)); ball('soft', V3(.42, .78, 0), 1, c, 3, .04, (8, 6), (.14, .11, .08)); [tube('soft', [V3(a, .5, b), V3(a, 0, b)], .035, c * .7, 5) for a in (-.24, .24) for b in (-.09, .09)]; [tube('soft', [V3(.42, .86, b), V3(.34, 1.02, b * 1.4)], .015, lin('4a4438'), 5) for b in (-.04, .04)]
for x, z, yaw in ((-13, -15.2, 30), (-12, -16.4, 200), (6, -29.3, 120)): put(goat, x, hy(x, z) + .45, z, yaw)
for x, z, w, hi in ((-60, -120, 26, 34), (-110, -170, 40, 58), (-20, -230, 60, 88), (70, -210, 50, 90), (-170, -240, 60, 80)): crag((x, -40, z), w, w * .7, hi, r, 4, .6)
scene('derij', eye=(-.2, 0, 1.2), at=(3.2, 3.0, -22), fov=57, sun=(-26, 282, 0), energy=1.75, colour='f6e2c6', haze=(.72, .70, .60, .34), shade_energy=.42, shadows=130, paints=dict(plaster=dict(under='4f463c')),
      lamps=[(mx - 1.5, hy(mx, mz) + 4., mz + 1.2, 4, 9, 'a8f0d4', 2.6)], air=dict(AIR, fog_shape=(16, .0115, 115, .94), mist_shape=(-14., .0, 30, 0), fog_near_col='2c454a', fog_far_col='8fada3', sky_top_col='34606a'))
