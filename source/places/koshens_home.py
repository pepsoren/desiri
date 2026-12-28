"""Koshen's home (H4): changed and gentle people, deep under a forest, in an old pumping hall and the pipes that run into it."""
from kit2 import *
r = rng('koshen'); W, L_, H = 8.6, 44., 12.5; CON = [lin('4c5556'), lin('434c4e'), lin('565d5a')]; EARTH = [lin('5a4c3c'), lin('4c4a3e'), lin('63523f'), lin('45503f'), lin('6b5a45')]
P_ = lambda a: V3(W * np.sign(np.cos(a)) * abs(np.cos(a)) ** .42, 6.5 + (H - 6.5) * max(np.sin(a), 0) ** .8, 0)
bed_ = lambda z: .9 * np.sin(z * .16) - .3
g = lambda x, z: -.55 + 1.35 * ss(1.35, 2.7, np.abs(x - bed_(z))) + .35 * ss(4, 8, np.abs(x)) + .12 * noise(x * .5, z * .5, 4)
def gcol(x, y, z, up): n = noise(x * .6, z * .6, 7); return mixc(mixc(lin('453d33') * np.ones(3), lin('534a3b'), .5 + n), lin('3b4a33'), ss(0, .6, noise(x * .3, z * .3, 9)))
land(g, -W, W, -L_, 4, .35, 'rock', gcol)
A_ = np.linspace(0, np.pi, 15); HOLES = []
for s in (-1, 1):                                             # homes: mouths of old drains, at all heights
    for row, (y, k) in enumerate(((2.1, 6), (5.2, 7), (8.0, 5))):
        for i in range(k):
            z = -3.2 - (i + .5 * (row % 2) + r.uniform(-.22, .22)) * (L_ - 6) / k; HOLES.append((s, y + r.uniform(-.45, .45), z, r.uniform(.95, 1.35)))
def side(s):
    f = lambda q: V3(s * W, 0, 0) + np.stack([0 * q[:, 0], q[:, 1], q[:, 0]], 1); wall = G.box(-L_, -1, 4, 9.4).difference(shapely.unary_union([G.Point(z, y).buffer(q, quad_segs=6) for t, y, z, q in HOLES if t == s]))
    slab('stone', wall, V3(s * W, 0, 0), (0, 0, 1), (0, 1, 0), (-s, 0, 0), .5, CON[0])
    for z in np.arange(1.5, -L_, -5.5):
        if all(abs(z - q[2]) > q[3] + .5 for q in HOLES if q[0] == s): cbox('stone', V3(s * (W - .15), 4.2, z), (.32, 5.2, .42), None, shade(CON[1], r, .06), .06, .03, 0, r)
    for y in (3.75, 7.0): cbox('stone', V3(s * (W - .05), y, -L_ / 2 + 2), (.12, .11, L_ / 2), None, CON[2] * .9, .03)
side(-1); side(1)
for k in range(9):
    z0, z1 = 4 - k * 5.4, 4 - (k + 1) * 5.4
    for p, q in zip(A_, A_[1:]): loft('stone', [[P_(p) + V3(0, 0, z), P_(q) + V3(0, 0, z)] for z in (z0, z1)], shade(CON[k % 3], r, .06)); bm(P_(p) + V3(0, -.1, z0), P_(q) + V3(0, -.1, z0), .5, .5, r, CON[1] * .8, up=(0, 0, 1), mat='stone')
slab('stone', G.box(-W, -1, W, H).difference(shapely.unary_union([G.Point(-.6, 2.3).buffer(2.4), G.Point(4.6, 6.0).buffer(1.2), G.Point(-5.0, 6.8).buffer(1.0)])), V3(0, 0, -L_ + .2), (1, 0, 0), (0, 1, 0), (0, 0, 1), .8, CON[1]); cbox('plain', V3(0, 5, -L_ - 3.5), (W, 8, .1), None, lin('0a1414'))
JARS = []
def moss(p, s=1.):                                            # moss that glows, in a jar
    lathe('glowmoss', p, [(0, 0), (.07 * s, .0), (.085 * s, .10 * s), (.07 * s, .17 * s), (0, .19 * s)], V3(1, 1, 1), None, 9); lathe('metal', p, [(.075 * s, .17 * s), (.085 * s, .2 * s), (.05 * s, .25 * s), (0, .25 * s)], C_['iron'], None, 9); JARS.append(p + V3(0, .1, 0))
def ledge(p, n, s, w, d=1.35):
    for i in range(int(w / .3) + 1): z = p[2] - w / 2 + .3 * i; cbox('wood', V3(p[0] - s * d / 2, p[1] - .07, z), (d / 2 + r.random() * .08, .035, .135), None, wood(r) * .9, .01, .004, 0, r)
    for z in (p[2] - w / 2 + .1, p[2] + w / 2 - .1): bm(V3(p[0], p[1] - .2, z), V3(p[0] - s * d, p[1] - .16, z), .13, .15, r); bm(V3(p[0], p[1] - 1.2, z), V3(p[0] - s * (d - .15), p[1] - .2, z), .1, .11, r)
for s, y, z, q in HOLES:
    x = s * W; tube('stone', [V3(x - s * .06, y + np.sin(a) * (q + .1), z + np.cos(a) * (q + .1)) for a in np.linspace(0, 6.283, 19)[:-1]], .16, CON[2], 7, True, (1, 0, 0)); cbox('plain', V3(x + s * 2.0, y, z), (.05, 1.6, 1.6), None, lin('0b0f0f')); lathe('plain', V3(x + s * 2.0, y, z), [(q, 0), (q, 2.0)], lin('14191a'), np.array([[0, -s, 0], [1, 0, 0], [0, 0, 1.]]).T @ np.eye(3), 16)
    k = int(r.integers(0, 5)); c = shade(EARTH[r.integers(5)], r, .12); b = y - q * .86
    ledge(V3(x, b, z), 0, s, q * 2 + r.uniform(.4, 1.4))
    if k in (0, 1, 2): curtain(V3(x - s * .12, y + q * .92, z - q), V3(x - s * .12, y + q * .92, z + q), q * 1.75, r, c, 6, r.choice([0, .45, .6])); tube('wood', [V3(x - s * .12, y + q * .94, z - q - .2), V3(x - s * .12, y + q * .94, z + q + .2)], .03, C_['timber'], 6)
    elif k == 3:                                              # doors of old lockers
        for i in range(3): m = z - q * .62 + i * q * .62; cbox('metal', V3(x - s * .1, y - .1, m), (.03, q * .8, q * .29), None, shade([lin('4a6063'), lin('5d5a4c'), lin('4e4a48')][i], r), .02); [cbox('metal', V3(x - s * .14, y + q * .4 + j * .08, m), (.012, .015, q * .18), None, lin('1d2526'), .004) for j in range(4)]
    else:                                                     # woven roots
        for i in range(9): m = z - q * .85 + i * q * .21; tube('wood', [V3(x - s * (.08 + .05 * ((i + j) % 2)), y - q * .85 + j * q * .21, m + r.normal() * .02) for j in range(9)], .03, C_['timber3'] * 1.5, 5); tube('wood', [V3(x - s * (.08 + .05 * ((i + j + 1) % 2)), y - q * .85 + i * q * .21, z - q * .85 + j * q * .21) for j in range(9)], .025, C_['timber'] * 1.1, 5)
    if r.random() < .62: moss(V3(x - s * r.uniform(.5, 1.1), b, z + r.choice([-1, 1]) * q * .8), 1.3)
    if r.random() < .5: jar(x - s * .9, b - .03, z + q * r.uniform(-.7, .7), r, .8)
    if b > 2: r.random() < .55 and ladder(V3(x - s * 1.45, b - 3.0, z + r.normal() * .5), V3(x - s * 1.3, b + .1, z + .2), r)
    if r.random() < .4: washing(V3(x - s * 1.25, b + 1.7, z - q - .5), V3(x - s * 1.2, b + 1.75, z + q + .5), r, 4, .1)
def walk(a, b, sag, w=.55, net=True):                         # hanging walkways
    a, b = np.asarray(a, float), np.asarray(b, float); t = np.linspace(0, 1, 26)[:, None]; P = a + (b - a) * t - V3(0, 4 * sag, 0) * t * (1 - t); s = unit(np.cross(b - a, V3(0, 1, 0))) * w
    for q in (-1, 1): tube('wood', P + s * q, .035, C_['rope'], 6); tube('wood', P + s * q * 1.15 + V3(0, 1, 0), .03, C_['rope'], 6); [tube('cloth', [P[i] + s * q, P[min(i + 1, 25)] + s * q * 1.15 + V3(0, 1, 0)], .010, C_['rope'], 4) for i in range(26)]; [tube('cloth', [P[i] + s * q, P[max(i - 1, 0)] + s * q * 1.15 + V3(0, 1, 0)], .010, C_['rope'], 4) for i in range(26)]
    for u in np.arange(.01, 1, .30 / np.linalg.norm(b - a)): r.random() > .05 and cbox('wood', a + (b - a) * u - V3(0, 4 * sag * u * (1 - u) - .04, 0), (.13, .025, w + .06), frame((b - a) * [1, 0, 1]) @ axes(r.normal() * 3), wood(r) * .9, .01, .003, 0, r)
    return lambda u: a + (b - a) * u - V3(0, 4 * sag * u * (1 - u) - .06, 0)
w1 = walk((-W + 1.2, 4.7, -13.5), (W - 1.2, 4.9, -16.5), .7); w2 = walk((-W + 1.2, 7.3, -25), (W - 1.2, 7.0, -21), .8); w3 = walk((-W + 1.2, 4.4, -33), (W - 1.2, 4.6, -31), .6)
# ---- pipes, one of them warm: there they sit, cook and dry things
RU = [lin('5c4438'), lin('4c5453'), lin('66503f')]
pipe([(-W + 1.0, 3.0, 3), (-W + 1.0, 3.0, -L_)], .42, r, RU[1], 14, 3.4); pipe([(W - .9, 6.4, 3), (W - .9, 6.4, -20), (W - .9, 9.8, -21.4), (W - .9, 9.8, -L_)], .36, r, RU[0], 13, 3.4)
wy = 1.55; pipe([(W - 2.4, wy, 2), (W - 2.4, wy, -L_)], .55, r, RU[0], 16, 4.2); pipe([(-W, 9.6, -9), (W, 9.4, -9.6)], .5, r, RU[2], 14, 3.2); pipe([(-W, 10.3, -29), (W, 10.4, -29)], .7, r, RU[1], 14, 4)
for z in np.arange(0, -L_, -4.2): cbox('stone', V3(W - 2.4, .55, z - 2), (.6, .55, .22), None, shade(CON[2], r), .05, .03, 0, r)
def pump():
    lathe('metal', V3(0, 0, 0), [(1.5, 0), (1.5, .3), (1.1, .4), (1.1, 2.7), (1.35, 2.8), (1.35, 3.1), (.8, 3.7), (.3, 3.9), (.3, 4.5), (0, 4.5)], RU[1], None, 20); [lathe('metal', V3(np.cos(a) * 1.36, .3, np.sin(a) * 1.36), [(.08, 0), (.08, .12), (0, .14)], C_['iron'], None, 7) for a in np.arange(12) * np.pi / 6]; tube('metal', [V3(0, 1.8, 1.3 + .02 * 0) + V3(np.cos(a) * .5, np.sin(a) * .5, 0) for a in np.linspace(0, 6.28, 19)[:-1]], .05, C_['rust'], 7, True, (0, 0, 1)); bm(V3(-.5, 1.8, 1.3), V3(.5, 1.8, 1.3), .06, .06, r, C_['rust'], mat='metal'); bm(V3(0, 1.3, 1.3), V3(0, 2.3, 1.3), .06, .06, r, C_['rust'], mat='metal')
for x, z in ((-5.0, -20), (-5.3, -27), (4.0, -35), (-4.6, -37)): put(pump, x, float(g(np.array(x), np.array(z))) - .1, z, r.uniform(-20, 20)); pipe([(x, 4.3, z), (x, 6.2, z), (x * 1.5, 8.6, z - .6)], .28, r, RU[0], 11, 2)
# ---- the stream: fish traps, beds of pale fungus
gy = lambda x, z: float(g(np.array(x, float), np.array(z, float)))
for z0, s in ((-6, -1), (-11, 1), (-15.5, -1), (-20, 1)):
    x0 = bed_(z0) + s * 3.3; y = gy(x0, z0); [bm(V3(x0 + a, y + .1, z0 + b), V3(x0 + c, y + .1, z0 + d), .1, .26, r) for a, b, c, d in ((-.8, -1.7, .8, -1.7), (-.8, 1.7, .8, 1.7), (-.8, -1.7, -.8, 1.7), (.8, -1.7, .8, 1.7))]; cbox('soft', V3(x0, y + .1, z0), (.75, .1, 1.65), None, lin('2f2922'), .02)
    for i in range(34): a, b = r.uniform(-.66, .66), r.uniform(-1.5, 1.5); h = r.uniform(.12, .3); lathe('soft', V3(x0 + a, y + .18, z0 + b), [(.02, 0), (.018, h)], lin('b9b19c'), None, 6); lathe('soft', V3(x0 + a, y + .18 + h, z0 + b), [(0, .05), (.06, .035), (.10, 0), (.02, -.02)], shade(lin('b5ab93'), r, .1), axes(0, r.normal() * 8, r.normal() * 8), 9)
def trap(): [tube('wood', [V3(k * .22, .3 + np.sin(a) * .27 * (1 - k * .05), np.cos(a) * .27 * (1 - k * .05)) for a in np.linspace(0, 6.28, 13)[:-1]], .014, C_['timber2'], 4, True, (1, 0, 0)) for k in range(6)]; [tube('wood', [V3(0, .3 + np.sin(a) * .27, np.cos(a) * .27), V3(1.1, .3 + np.sin(a) * .2, np.cos(a) * .2)], .012, C_['timber2'], 4) for a in np.arange(12) * .5236]
for z in (-8.2, -13.4, -18.6): x = bed_(z); put(trap, x - .5, -.05, z, 80, 0, 0); bm(V3(x - 1.4, -.4, z), V3(x - 1.35, 1.0, z), .07, .07, r); rope(V3(x - 1.35, .9, z), V3(x - .4, .3, z), .1, .015)
bm(V3(bed_(-10) - 2.6, .95, -9.9), V3(bed_(-10) + 2.6, 1.0, -10.3), .34, .12, r); bm(V3(bed_(-10) - 2.6, .95, -9.55), V3(bed_(-10) + 2.6, 1.0, -9.95), .34, .12, r)
# ---- them
SK = '6d7472'
def big(x, y, z, yaw, c, h=2.25, arms=.3, lean=12, **k): person(x, y, z, yaw, EARTH[c], r, h, arms=arms, lean=lean, skin=SK, **k)
big(W - 4.0, gy(W - 4., -7.4), -7.4, 300, 1, arms=.5); big(-3.6, gy(-3.6, -9.4), -9.4, 285, 2, lean=20, arms=.5); big(3.3, gy(3.3, -14.4), -14.4, 250, 3); p = w1(.42); big(*p, 5, 0, 2.2); p = V3(-2.7, gy(-2.7, -16.8), -16.8); big(*p, 265, 4, 2.35, lean=4); person(p[0], p[1] + 1.72, p[2] - .12, 265, EARTH[0], r, 1.05, skin=SK, arms=.3); big(1.9, gy(1.9, -23), -23, 200, 1)
for z, c in ((-10.4, 0), (-11.3, 3)): x = W - 2.45; ball('soft', V3(x, wy + .9, z), 1, EARTH[c], 3, .05, (10, 8), (.28, .45, .33)); ball('soft', V3(x - .12, wy + 1.5, z), 1, lin(SK), 4, .04, (9, 7), (.17, .19, .16)); [tube('soft', [V3(x - .1, wy + .6, z + q * .14), V3(x - .62, wy + .55, z + q * .16), V3(x - .66, wy + .05, z + q * .16)], .1, lin('38342e'), 7) for q in (-1, 1)]
lathe('metal', V3(W - 2.4, wy + .52, -13), [(0, 0), (.3, .02), (.34, .3), (.31, .3), (0, .22)], C_['iron'], None, 14); washing((W - 3.6, 3.3, -14.5), (W - 3.4, 3.3, -20), r, 7, .25); [bm(V3(W - 3.5, gy(W - 3.5, z), z), V3(W - 3.5, 3.4, z), .1, .1, r) for z in (-14.5, -20)]
LA = [(-W + 1.6, 6.2, -10.5), (W - 1.8, 5.4, -25), (-.6, 5.4, -39)]; [lamp(V3(*p), r) for p in LA]
def root(p, l, q, k=0):
    P = [p]; d = V3(0, -1, 0)
    for _ in range(9): d = unit(d + r.normal(0, .25, 3) * [1, .2, 1]); P.append(P[-1] + d * l / 9)
    tube('wood', P, np.linspace(q, q * .2, 10), C_['timber3'] * 1.3, 6); k < 1 and [root(P[int(r.integers(2, 7))], l * .5, q * .5, 1) for _ in range(3)]
for _ in range(22): x = r.uniform(-7, 7); root(V3(x, P_(np.arccos(np.clip(x / W, -1, 1)))[1] + .1, r.uniform(-34, -4)), r.uniform(1.0, 3.2), r.uniform(.04, .12))
import math
scene('koshens-home', eye=(.3, 6.6, .2), at=(-.1, 3.2, -17), fov=60, water=.02, tide=.25, sun=(-60, 170, 0), energy=0., colour='ffffff', haze=(.2, .4, .36, .05), behind='060b0c', shade_energy=.72, shade='66838a', contrast=1.1, deep='07191b', sheen='2a5450',
      glows=dict(glowmoss=('c3dc9c', 1.7), glow=('7ff0c4', 3.2)), lamps=[(*p, 5.5, 13, 'a8f0d4', 3.0) for p in LA] + [(*p, 1.5, 4.6, 'd6e6a8', .9) for p in JARS[:22]] + [(0, 7.5, -5, 2.4, 15, '7fa6a8'), (0, 7, -20, 2.0, 16, '7fb3a6'), (0, 4.5, -36, 2.2, 14, '86c9b4')],
      air=dict(AIR, fog_shape=(8, .020, 44, .82), mist_shape=(.9, .3, 12, 0), fog_near_col='12211f', fog_far_col='325c50', sky_top_col='0e1c1c', mist_col='28483f'))
