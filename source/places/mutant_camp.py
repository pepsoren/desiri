"""The camp (Q7): what is left of it after Korda's work was done and the ground burst. Anka was sent to clear it out."""
from kit2 import *
r = rng('camp'); CX, CZ = .8, -19.
def h(x, z): d = np.hypot(x - CX, (z - CZ) * 1.05); n = noise(x * .2, z * .2, 3); return 1.25 * ss(1.5, 7, 9.5 - d) * .9 + .22 * n + 2.2 * ss(17, 27, d) + .05 * noise(x, z, 5) - .15
def col(x, y, z, up):
    n = noise(x * .5, z * .5, 7); d = np.hypot(x - CX, z - CZ); c = mixc(lin('4f463c') * np.ones(3), lin('63594a'), .5 + n); c = mixc(c, lin('2b2a2c'), ss(10, 4, d + 2 * n)); c = mixc(c, lin('6b6862'), .6 * ss(.35, .7, noise(x * .9 + 3, z * .9, 9)))
    for px, pz, q in STAIN: e = np.hypot(x - px, (z - pz) * 1.3) + .5 * noise(x * 1.1, z * 1.1, 13); c = mixc(c, lin('4b3557'), .85 * ss(q, q * .55, e)); c = mixc(c, lin('6c4a78'), .7 * ss(q * .5, q * .3, e))
    return c * (.92 + .12 * n)[..., None]
STAIN = ((-4.6, -9.5, 2.0), (5.4, -12.6, 2.3), (1.2, -8.2, 1.1)); land(h, -34, 34, -58, 7, .5, 'rock', col)
rock = lambda x, y, z, up: mixc(mixc(lin('4a4844') * np.ones(3), lin('5d574d'), .5 + noise(x * .2, z * .2 + y * .3, 7)), lin('57563f'), ss(.6, .9, up))
def at(u): a = u / 27.; return CX + np.sin(a) * 27, CZ - np.cos(a) * 24 + 2, np.sin(a), -np.cos(a)
bluff(lambda u, y: np.floor(y / 3.2 + .4 * noise(u * .12, y * .08, 5, 3)) * 1.6 + 1.6 * noise(u * .10, y * .12, 6, 3) + 1.2, -72, 72, 0, 15, 1.5, 1.3, at, rock)
# ---- the ground, burst open and frozen as a splash
def spike(a, q, l, w, out, c=None):
    b = V3(CX + np.cos(a) * q, h(CX + np.cos(a) * q, CZ + np.sin(a) * q) - .6, CZ + np.sin(a) * q); d = unit(V3(np.cos(a) * out, 1, np.sin(a) * out)); s = unit(np.cross(d, V3(0, 1, .01))); t = np.cross(s, d); n = 5; e = r.uniform(.75, 1.25, n); ph = r.uniform(0, 6.28); ring = lambda p, k: np.array([p + (s * np.cos(ph + i * 6.283 / n) + t * np.sin(ph + i * 6.283 / n)) * k * e[i] for i in range(n)]); R = [ring(b, w), ring(b + d * l * .45, w * .82), ring(b + d * l * .82, w * .42), ring(b + d * l, w * .05)]; col_ = shade(lin('2b2d33') if c is None else c, r, .16)
    for A0, A1 in zip(R, R[1:]):
        for i in range(n):
            q4 = [A0[i], A0[(i + 1) % n], A1[(i + 1) % n], A1[i]]; m = np.cross(q4[1] - q4[0], q4[3] - q4[0]); m = unit(m) * np.sign(m @ (q4[0] - (b + d * ((q4[0] - b) @ d))) or 1); bag.add('rock', np.array(q4), np.tile(m, (4, 1)), col_ * r.uniform(.8, 1.25), np.array([(0, 1, 2), (0, 2, 3)]))
    return b + d * l, d
TOPS = []
for i in range(44): a = i / 44 * 6.283 * 3 + r.normal() * .1; k = i // 15; q = (1.0, 3.0, 5.2)[min(k, 2)] * r.uniform(.8, 1.2); TOPS.append((k, *spike(a, q, (11.5, 7.6, 4.0)[min(k, 2)] * r.uniform(.55, 1.12), (1.15, .85, .6)[min(k, 2)] * r.uniform(.7, 1.2), (.22, .7, 1.25)[min(k, 2)])))
for i in range(60): a, q = r.uniform(0, 6.28), r.uniform(5.5, 12); x, z = CX + np.cos(a) * q, CZ + np.sin(a) * q; s = r.uniform(.12, .55); cbox('rock', V3(x, h(x, z) + s * .2, z), (s, s * .5, s * .7), axes(r.uniform(0, 360), r.normal() * 25, r.normal() * 25), shade(lin('33343a'), r, .15), .05, s * .25, .3, r)
for i in range(16): a = i / 16 * 6.283; P = [V3(CX + np.cos(a + .06 * k * r.normal()) * q, h(CX + np.cos(a) * q, CZ + np.sin(a) * q) + .03, CZ + np.sin(a + .05 * k * r.normal()) * q) for k, q in enumerate((6, 8, 10, 12.5))]; tube('plain', P, [.22, .15, .10, .02], lin('121317'), 5, flat=.25)
# ---- shelters like nests: bent pipes, hides, car roofs, branches
HIDE = [lin('6a5745'), lin('55483c'), lin('77664f'), lin('4a4540'), lin('5f4a3f')]
def nest(R_, H_, seed, gone=.12, crushed=0.):
    q = rng('nest', seed); m = 11; a_ = np.linspace(.42, 2 * np.pi - .42, m) - np.pi / 2 + np.pi; top = lambda a, t: V3(np.cos(a) * R_ * np.cos(t) ** .8, H_ * np.sin(t) * (1 - crushed * (.5 + .5 * np.cos(a))), np.sin(a) * R_ * np.cos(t) ** .8)
    for a in a_: tube('metal' if q.random() < .6 else 'wood', [top(a + .04 * q.normal(), t) + q.normal(0, .03, 3) for t in np.linspace(0, 1.45, 7)] + [V3(q.normal() * .1, H_ * (1.12 - .4 * crushed) + .3 * q.random(), q.normal() * .1)], .05, C_['rust'] if q.random() < .6 else C_['timber'], 6)
    for i in range(m - 1):
        for j in range(3):
            if q.random() < gone: continue
            t0, t1 = j * .48 - .02, (j + 1) * .48 + .06; o = 1.03 + .03 * ((i + j) % 2); S = [[top(a, t) * o - V3(0, .05 * np.sin((a - a_[i]) / (a_[i + 1] - a_[i]) * np.pi), 0) for a in np.linspace(a_[i] - .05, a_[i + 1] + .05, 4)] for t in np.linspace(t0, t1, 4)]; tn = q.random() < .16; loft('metal' if tn else 'cloth', S, shade(C_['rust'] if tn else HIDE[q.integers(5)], q, .14)); not tn and q.random() < .5 and tube('cloth', [p * 1.01 for p in S[-1]], .015, C_['rope'], 4)
    for _ in range(9): a = q.uniform(0, 6.28); p = top(a, q.uniform(.2, 1.1)) * 1.06; bm(p, p + V3(q.normal() * .6, q.uniform(.2, .9), q.normal() * .6), .05, .05, q, C_['timber3'] * 1.3)
    for i in range(16): a = a_[0] + (a_[-1] - a_[0]) * i / 15; ball('stone', V3(np.cos(a) * R_ * 1.08, .1, np.sin(a) * R_ * 1.08), 1, shade(C_['stone2'], q), i, .15, (8, 6), (.26, .19, .22))
def carroof(): S = [[V3(x, .16 * (1 - (x / 1.25) ** 4) + .05 * np.cos(z * 2), z) for x in np.linspace(-1.25, 1.25, 7)] for z in np.linspace(-.8, .8, 5)]; loft('metal', S, lin('5e6d6b')); [bm(V3(x * 1.2, 0, z * .78), V3(x * 1.55, -.55, z * .85), .07, .05, r, lin('4c5957'), mat='metal') for x in (-1, 1) for z in (-1, 1)]
for x, z, R_, H_, yaw, s, g_, c in ((-5.7, -3.9, 2.5, 2.5, 235, 1, .06, 0), (6.6, -5.6, 2.4, 2.4, 300, 2, .16, .15), (-9.6, -12.6, 2.6, 2.4, 215, 3, .1, 0), (9.8, -14.4, 2.5, 2.3, 320, 4, .25, .5), (-8.6, -24, 2.4, 2.3, 180, 5, .12, 0), (11.0, -26, 2.6, 2.4, 0, 6, .2, .2)): put(lambda: nest(R_, H_, s, g_, c), x, h(x, z) - .1, z, yaw)
put(carroof, 6.5, h(6.6, -5.6) + 2.45, -5.5, 25, 0, 9); put(carroof, -9.6, h(-9.6, -12.6) + 2.35, -12.5, -30, 6, -7)
big = sorted([t for t in TOPS if t[0] == 1], key=lambda t: -t[1][1]); p, d = big[0][1:]; put(lambda: nest(1.7, 1.7, 9, .35, .4), *(p - d * 1.9), 40, 24, 30); p, d = big[2][1:]; put(carroof, *(p - d * 1.2), 70, 34, 10); p = big[1][1] - big[1][2] * .8
# ---- how they lived: fire, tools too large for a hand, a toy
fx, fz = -1.5, -5.6; y = h(fx, fz)
for i in range(11): a = i / 11 * 6.283; ball('stone', V3(fx + np.cos(a) * .72, y + .07, fz + np.sin(a) * .72), 1, shade(C_['dark'], r), i, .12, (8, 6), (.2, .15, .17))
ball('soft', V3(fx, y - .02, fz), 1, lin('1b1a1b'), 3, .05, (12, 5), (.62, .1, .62)); [bm(V3(fx + np.cos(a) * .5, y + .06, fz + np.sin(a) * .5), V3(fx - np.cos(a) * .1, y + .22, fz - np.sin(a) * .1), .09, .09, r, lin('241f1d')) for a in (.3, 2.1, 4.0, 5.2)]
def rack():
    for u in (-1.5, 1.5): bm(V3(u, 0, 0), V3(u, 2.5, 0), .17, .17, r); bm(V3(u, 0, .7), V3(u, 1.5, .05), .1, .1, r)
    bm(V3(-1.8, 2.35, 0), V3(1.8, 2.35, 0), .15, .15, r)
    for u, k in ((-1.0, 0), (-.25, 1), (.45, 2), (1.05, 0)):
        bm(V3(u, 2.3, .14), V3(u + .05, .45, .2), .10, .10, r, C_['timber2'])
        if k == 0: cbox('stone', V3(u + .05, .55, .2), (.34, .2, .2), axes(0, 4), C_['stone2'], .05, .03, 0, r)
        elif k == 1: slab('metal', G.Polygon([(-.05, -.25), (.42, -.42), (.52, 0), (.42, .42), (-.05, .25)]), V3(u + .05, .62, .24), (1, 0, 0), (0, 1, 0), (0, 0, 1), .06, C_['rust'], back=True)
        else: [tube('metal', [V3(u + .05 + q * .13, .75, .2), V3(u + .05 + q * .17, .3, .2), V3(u + .05 + q * .12, .05, .22)], .035, C_['iron'], 6) for q in (-1, 0, 1)]; bm(V3(u - .15, .75, .2), V3(u + .25, .75, .2), .06, .06, r, C_['iron'], mat='metal')
put(rack, 3.7, h(3.7, -7.6), -7.8, -14)
tx, tz = 1.75, -4.2; y = h(tx, tz) + .02
def toy():                                                    # a small animal of wood, lying on its side
    c = C_['timber2'] * 1.7; ball('wood', V3(0, .16, 0), 1, c, 2, .04, (12, 8), (.17, .10, .085)); ball('wood', V3(.19, .25, 0), 1, c, 3, .04, (10, 7), (.085, .07, .06)); [tube('wood', [V3(a, .13, b), V3(a * 1.1, 0, b * 1.1)], .025, c, 6) for a in (-.11, .11) for b in (-.05, .05)]; [ball('wood', V3(.16, .32, b), 1, c * .8, 4, .0, (6, 5), (.018, .04, .02)) for b in (-.035, .035)]; tube('wood', [V3(-.16, .18, 0), V3(-.24, .24, 0)], .014, c, 5)
put(toy, tx, y - .03, tz, 205, 0, 62)
for x, z, l, yw in ((-3.4, -9.0, 80, 20), (-4.9, -10.4, 86, 70), (5.0, -11.2, 78, 130), (6.4, -12.4, 14, 0), (1.5, -7.7, 88, 100)): lathe('metal', V3(x, h(x, z) + .02 + (.1 if l > 45 else -.25), z), [(0, 0), (.3, 0), (.3, .02), (.285, .03), (.285, .3), (.3, .32), (.285, .34), (.285, .62), (.3, .64), (.285, .66), (.285, .9), (.3, .92), (.27, .92), (.27, .88), (0, .88)], shade([C_['rust'], lin('4d5a58')][r.integers(2)], r), axes(yw) @ axes(0, l), 16)
# ---- two who came to look
person(-2.9, h(-2.9, -11.6), -11.6, -62, '4a5058', r, 1.8, pack=True, arms=.12); person(-1.9, h(-1.9, -11.1), -11.1, -80, '5a4a40', r, 1.72, pack=True, arms=.2); bm(V3(-3.25, h(-3.2, -11.6), -11.5), V3(-3.2, h(-3.2, -11.6) + 2.3, -11.55), .045, .045, r)
for _ in range(60): x, z = r.uniform(-12, 12), r.uniform(-15, 1); tuft(x, h(x, z), z, r.uniform(.15, .4), r, 5, 'earth')
scene('mutant-camp', eye=(.1, 1.35, 1.7), at=(.5, 3.0, -18), fov=56, sun=(-22, 226, 0), energy=2.3, colour='f2d9b8', haze=(.78, .70, .58, .45), shafts=[(-3, .3, -13, 3.), (5, .3, -16, 3.5)],
      air=dict(AIR, fog_shape=(8, .021, 60, .95), mist_shape=(1., .0, 30, 0), fog_near_col='2c3438', fog_far_col='8a948a', sky_top_col='434f55'))
