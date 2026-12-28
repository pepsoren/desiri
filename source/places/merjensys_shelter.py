"""Merjensy's shelter: kept ready for two hundred years for people who never came. Seen from the back, towards the shut door."""
from kit2 import *
r = rng('shelter'); W, H, L_ = 6.6, 5.6, 34.; CON = [lin('5e6464'), lin('565c5e'), lin('666a66')]
P_ = lambda a: V3(W * np.sign(np.cos(a)) * abs(np.cos(a)) ** .55, 1.7 + (H - 1.7) * np.sin(a) ** .85, 0)
path = lambda t: np.array([.35 + 2.35 * np.cos(t) * (1 + .1 * np.sin(3 * t)), -17 + 13.2 * np.sin(t)])
way = np.array([path(t) for t in np.linspace(0, 6.283, 160)])
sag = lambda x, z: -.34 * ss(1.2, .0, np.abs(z + 15 + .55 * x)) * ss(-6.6, 0, x) - .16 * ss(.0, 5, -(z + 15 + .55 * x)) + .10 * noise(x * .3, z * .3, 2)
def fcol(x, y, z, up):
    n = noise(x * .8, z * .8, 7); c = mixc(CON[0] * np.ones(3), CON[2] * .85, .5 + n); j = np.minimum(abs((x + 50) % 2.2 - 1.1), abs((z + 60) % 2.2 - 1.1)); c = c * (.35 + .65 * ss(.02, .06, j))[..., None]; c = c * (1 - .72 * ss(.12, .02, np.abs(z + 15 + .55 * x + .25 * n)))[..., None]
    d = np.min(np.hypot(x[..., None] - way[:, 0], z[..., None] - way[:, 1]), -1); return mixc(c, lin('a29a86'), .8 * ss(.42, .22, d + .08 * n))
land(sag, -W, W, -L_, 3, .16, 'soft', fcol)
A_ = np.linspace(0, np.pi, 21)
for k in range(9):                                            # the shell, in rings, some panels fallen
    z0, z1 = 3 - k * 4.2, 3 - (k + 1) * 4.2
    for i in range(20):
        if k == 3 and 6 < i < 9: continue
        S = [[P_(a) + V3(0, 0, z) for a in (A_[i], (A_[i] + A_[i + 1]) / 2, A_[i + 1])] for z in (z0, z1)]; loft('stone', S, shade(CON[(i // 4 + k) % 3], r, .05))
    for p, q in zip(A_, A_[1:]): a, b = P_(p) * .985 + V3(0, 0, z0), P_(q) * .985 + V3(0, 0, z0); bm(a, b, .42, .34, r, shade(CON[1], r, .05) * .8, up=(0, 0, 1), mat='stone')
    for s in (-1, 1): cbox('stone', V3(s * W * .985, .85, z0), (.18, .95, .22), None, CON[1] * .8, .04); cbox('stone', V3(s * W, .85, (z0 + z1) / 2), (.07, .95, 2.1), None, shade(CON[0], r, .06), .02)
    if k < 8: [tube('metal', [V3(s * (W - .55), 2.4 + .3 * j, z0), V3(s * (W - .55), 2.4 + .3 * j, z1)], .085, [C_['iron'], C_['rust']][j], 8) for s in (-1, 1) for j in (0, 1)]
heap(-1.4, sag(-1.4, -13.), -12.6, 1.3, 14, r, .34, up=.3)
def root(p, l, rad, k=0):
    P = [p]; d = V3(r.normal() * .3, -1, r.normal() * .3)
    for _ in range(9): d = unit(d + r.normal(0, .35, 3) * [1, .3, 1]); P.append(P[-1] + d * l / 9)
    tube('wood', P, np.linspace(rad, rad * .25, 10), C_['timber3'] * 1.5, 6); k < 1 and [root(P[int(r.integers(2, 7))], l * .5, rad * .5, 1) for _ in range(3)]; return P
for _ in range(9): root(V3(-1.9 + r.normal() * .7, 5.6, -11.5 + r.normal() * 1.2), r.uniform(1.0, 2.6), r.uniform(.05, .12))
P = root(V3(2.6, 5.2, -7.5), 2.6, .09); [tube('wood', [P[5] + V3(np.cos(a) * .1, 0, np.sin(a) * .1) for a in np.linspace(0, 6.28, 9)], .015, lin('a89a78'), 5), tube('wood', [P[5], V3(5.2, 3.4, -7.5)], .012, lin('a89a78'), 4)]      # tied back with string
# ---- the door
def door():
    lathe('metal', V3(0, 0, 0), [(3.05, -.5), (3.05, .16), (2.55, .16), (2.55, -.1)], C_['iron'] * 1.1, axes(0) @ np.array([[1, 0, 0], [0, 0, -1], [0, 1, 0.]]), 40); T_ = np.array([[1, 0, 0], [0, 0, -1], [0, 1, 0.]])
    lathe('metal', V3(0, 0, 0), [(2.52, -.05), (2.5, .06), (2.1, .10), (2.05, .02), (1.2, .06), (1.15, .16), (.5, .2), (.45, .34), (0, .36)], lin('4d5a58'), T_, 40)
    for a in np.arange(20) * np.pi / 10: lathe('metal', V3(np.cos(a) * 2.8, np.sin(a) * 2.8, .16), [(.09, 0), (.08, .07), (0, .08)], C_['iron'] * 1.4, T_, 8)
    for a in np.arange(8) * np.pi / 4 + .2: bm(V3(np.cos(a) * .5, np.sin(a) * .5, .2), V3(np.cos(a) * 2.35, np.sin(a) * 2.35, .14), .18, .14, r, C_['iron'] * 1.2, up=(0, 0, 1), mat='metal')
    tube('metal', [V3(np.cos(a) * .75, np.sin(a) * .75, .5) for a in np.linspace(0, 6.283, 25)[:-1]], .05, C_['rust'] * 1.4, 8, True, (0, 0, 1)); [bm(V3(0, 0, .48), V3(np.cos(a) * .75, np.sin(a) * .75, .5), .07, .06, r, C_['rust'] * 1.4, up=(0, 0, 1), mat='metal') for a in (.4, 2.5, 4.6)]
DZ = -L_ + .3
slab('stone', G.Polygon([(P_(a)[0], P_(a)[1]) for a in A_] + [(-W, -1), (W, -1)]).difference(G.Point(0, 2.75).buffer(3.0)), V3(0, 0, DZ), (1, 0, 0), (0, 1, 0), (0, 0, 1), .6, CON[1]); put(door, 0, 2.75 + sag(0., DZ + .5), DZ + .1)
for k in range(3): cbox('stone', V3(0, sag(0., DZ + 1.) + .04 - .0 * k, DZ + .5 + .3 * k), (1.8 + .2 * k, .10 - .03 * k, .2), None, CON[2], .03)
# ---- beds, all made, none in line any more
BL = [lin('6d6250'), lin('55605c'), lin('6e4f45'), lin('4f5a50'), lin('7a705c')]
def bed(seed):
    q = rng('bed', seed)
    for a in (-.45, .45):
        for b in (-1., 1.): tube('metal', [V3(a, 0, b), V3(a, 1.85, b)], .03, C_['iron'], 6)
    for y in (.45, 1.42):
        [tube('metal', [V3(a, y, -1), V3(a, y, 1)], .028, C_['iron'], 6) for a in (-.45, .45)]; [tube('metal', [V3(-.45, y + e, b), V3(.45, y + e, b)], .025, C_['iron'], 6) for b in (-1, 1) for e in (0, .3)]
        c = BL[q.integers(5)]; cbox('soft', V3(0, y + .08, 0), (.44, .08, .98), None, lin('8a8370'), .05); cbox('soft', V3(0, y + .15, .16), (.47, .05, .80), None, c, .045); cbox('soft', V3(0, y + .19, -.42), (.475, .025, .13), None, lin('a9a28e'), .02); cbox('soft', V3(0, y + .21, -.76), (.3, .06, .17), None, lin('b4ad99'), .055)
        for s in (-1, 1): cbox('soft', V3(s * .47, y + .06, .16), (.014, .13, .78), None, c * .85, .01)
        for _ in range(int(q.integers(2, 6))): e = q.uniform(.06, .13); cbox('soft', V3(q.uniform(-.32, .32), y + .203, q.uniform(-.2, .85)), (e, .006, e * q.uniform(.7, 1.2)), axes(q.uniform(0, 90)), BL[q.integers(5)] * 1.25, .003)
i = 0
for s in (-1, 1):
    for u in (5.55, 4.1):
        for z in np.arange(-1.2, -30.5, -2.75):
            if s < 0 and u < 5 and -16 < z < -9 or (s > 0 and u < 5 and -30 > z): i += 1; continue
            i += 1; x = s * (u + r.normal() * .1); zz = z + r.normal() * .18; g = sag(x, zz); t = (sag(x + .4, zz) - sag(x - .4, zz)) / .8; k = (sag(x, zz + .9) - sag(x, zz - .9)) / 1.8; put(lambda: bed(i), x, g, zz, r.normal() * (3 if z > -13 else 7), np.degrees(np.arctan(t)) * 1.5 + r.normal() * .8, np.degrees(-np.arctan(k)) * 1.5 + r.normal() * .8)
# ---- the long table, a cup for each
def table():
    for k in range(4): cbox('wood', V3((k - 1.5) * .23, .78, 0), (.11, .03, 2.9), None, wood(r) * 1.1, .01, .003, 0, r)
    for z in (-2.5, 0, 2.5): bm(V3(-.36, 0, z), V3(.3, .76, z), .1, .1, r); bm(V3(.36, 0, z), V3(-.3, .76, z), .1, .1, r)
    for s in (-1, 1): cbox('wood', V3(s * .85, .45, 0), (.15, .03, 2.8), None, wood(r), .01); [bm(V3(s * .85, 0, z), V3(s * .85, .43, z), .24, .08, r) for z in (-2.3, 2.3)]
    for s in (-1, 1):
        for k in range(9):
            z = -2.55 + k * .63 + r.normal() * .02; c = [lin('a9a493'), lin('7f8c88'), lin('8f7c62'), lin('b6b0a0')][r.integers(4)]; p = V3(s * .27, .81, z); lathe('metal', p, [(0, 0), (.055, 0), (.065, .12), (.055, .12), (.045, .03), (0, .03)], c, None, 11); tube('metal', [p + V3(s * .06, .1, 0), p + V3(s * .11, .08, 0), p + V3(s * .1, .04, 0), p + V3(s * .055, .03, 0)], .010, c, 5); k % 3 == 1 and tube('metal', [p + V3(np.cos(a) * .066, .05 + .03 * np.sin(a), np.sin(a) * .066) for a in np.linspace(0, 6.28, 10)], .006, C_['rust'] * 1.5, 4)
put(table, -.75, sag(-.7, -5.5) + .02, -5.6, 3)
for x, z in ((-2.2, -9.6), (1.0, -11.4), (-3.3, -14.6), (3.1, -5.2)): g = sag(x, z); lathe('metal', V3(x, g, z), [(0, .01), (.14, .01), (.19, .33), (.175, .33), (.17, .24), (0, .24)], C_['iron'] * 1.5, None, 14); tube('metal', [V3(x + .18 * np.cos(a), g + .33 + .12 * np.sin(a), z) for a in np.linspace(0, 3.14, 9)], .008, C_['iron'], 4); lathe('plain', V3(x, g, z), [(.17, .25), (0, .25)], lin('1d3c40'), None, 14)
# ---- the lamp, and the chair before the door
lx, lz = 2.55, DZ + 1.5; g = sag(lx, lz); tube('metal', [V3(lx, g, lz), V3(lx, g + 1.75, lz), V3(lx - .08, g + 1.95, lz + .1), V3(lx - .3, g + 1.98, lz + .3)], .035, C_['iron'], 7); lathe('metal', V3(lx, g, lz), [(.26, 0), (.22, .07), (.05, .1)], C_['iron'], None, 12); lamp(V3(lx - .3, g + 1.45, lz + .3), r)
def chair(): [bm(V3(a, 0, b), V3(a, .46 if b < 0 else 1.0, b), .055, .055, r, C_['timber2']) for a in (-.22, .22) for b in (-.2, .2)]; cbox('wood', V3(0, .47, 0), (.26, .025, .25), None, C_['timber2'] * 1.1, .01); [cbox('wood', V3(0, y, .2), (.21, .055, .015), None, C_['timber2'] * 1.1, .01) for y in (.7, .9)]
put(chair, .5, sag(.5, DZ + 3.2), DZ + 3.4, -6)
scene('merjensys-shelter', eye=(1.5, 2.15, 2.0), at=(.15, 1.75, -20), fov=50, sun=(-62, 158, 0), energy=2.6, colour='cfe0da', haze=(.3, .5, .48, .10), behind='05090b', shade_energy=.30, shade='5f7f8c', shadows=60, contrast=1.08,
      shafts=[(-2.4, 0, -12.6, 2.2)], lamps=[(lx - .3, g + 1.45, lz + .5, 7.5, 17, 'a8f0d4', 3.6), (-1.6, 4.6, -11.5, 2.4, 9, 'b9d4d0'), (.5, 4., -1, .9, 8, '7fa3ac'), (0, 3.5, -22, .7, 11, '6fae9e')],
      air=dict(AIR, fog_shape=(5, .022, 34, .8), mist_shape=(.6, .0, 24, 0), fog_near_col='10201f', fog_far_col='2f5a52', sky_top_col='0c1a1c'))
