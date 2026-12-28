"""Theria: the biggest colony, grown in and under a collapsed motorway junction; seen from halfway up a tenement stair."""
from kit2 import *
r = rng('theria'); CON = [lin('74766f'), lin('686b67'), lin('7e7f75')]; BR = [lin(q) for q in ('6f5a50', '64524a', '7a6555', '6b5d52', '83735f')]; PALE = [lin(q) for q in ('b3a88f', 'a89c86', 'bdb297', 'a39a8a')]; ROOF = [lin(q) for q in ('5c4a45', '534743', '654f48')]; SH = [lin(q) for q in ('4a5f62', '5e5a48', '6a4640', '56604f')]
SQ = smooth([(5, 6), (4, -6), (3.4, -14), (-2.4, -20), (-4.6, -27), (-3.0, -36), (-2.5, -48), (1.5, -62), (6, -80), (12, -100)], n=14); ST = G.LineString(np.array(SQ)[:, :2]); SP_ = np.array([ST.interpolate(k * .8).coords[0] for k in range(int(ST.length / .8) + 1)])
base = lambda z: .05 * np.maximum(-np.asarray(z, float), 0)
def g(x, z):
    x, z = np.asarray(x, float), np.asarray(z, float); d = np.hypot(x[..., None] - SP_[:, 0], z[..., None] - SP_[:, 1]).min(-1); return base(z) + (.35 * noise(x * .14, z * .14, 4) + .25) * ss(3, 7, d) + 15 * ss(18, 66, np.abs(x + 2)) + 5 * ss(-60, -110, z)
G_ = lambda x, z: float(g(x, z))
def gcol(x, y, z, up): n = noise(x * .4, z * .4, 7); return mixc(mixc(lin('57503f') * np.ones(3), lin('665d4b'), .5 + n), lin('465038'), ss(.05, .6, noise(x * .16, z * .16, 9)))
land(g, -80, 80, -125, 8, 1.0, 'rock', gcol, .1)
# ---- the paved road, bending round what fell on it
s_ = .4
while s_ < ST.length - 1:
    p, q = ST.interpolate(s_), ST.interpolate(s_ + .4); d = unit(V3(q.x - p.x, 0, q.y - p.y)); B = along(d); far = s_ > 60; st = 1.6 if far else .82
    u = -2.5
    while u < 2.4: a = r.uniform(.7, 1.15) * (1.6 if far else 1); a = min(a, 2.6 - u); c = V3(p.x, 0, p.y) + B[:, 2] * (u + a / 2); c[1] = float(base(c[2])) + .06; cbox('stone', c, (st / 2 - .02, .09, a / 2 - .02), B @ axes(0, r.normal() * .7, r.normal() * .7), shade(CON[r.integers(3)] * 1.08, r, .09), .03, .02, 0, r); u += a
    for e in (-2.75, 2.75): c = V3(p.x, float(base(p.y)) + .14, p.y) + B[:, 2] * e; cbox('stone', c, (st / 2 - .02, .16, .16), B, shade(CON[2], r, .08), .04, .03, 0, r)
    s_ += st
# ---- the ramps
def ramp(P, w=4.7, end0=False, end1=False, gaps=(), step=3.0, piers=15., name=0):
    q = rng('ramp', name); P = np.array(P, float); t = np.linspace(0, 1, len(P)); n_ = 12 * len(P); C = np.stack([np.interp(np.linspace(0, 1, n_), t, P[:, k]) for k in range(3)], 1)
    for _ in range(9): C[1:-1] = (C[:-2] + C[1:-1] * 2 + C[2:]) / 4
    S = np.r_[0, np.cumsum(np.linalg.norm(np.diff(C, axis=0), axis=1))]; at = lambda s: np.array([np.interp(s, S, C[:, k]) for k in range(3)]); L_ = S[-1]; dr = lambda s: unit(at(min(s + .5, L_)) - at(max(s - .5, 0))); s = 0.
    while s < L_ - .1:
        m = s + step / 2; s += step
        if any(a < m < b for a, b in gaps): continue
        p, B = at(min(m, L_)), along(dr(min(m, L_))); c = shade(CON[int(m / 12) % 3], q, .05); hl = step / 2 + .14
        cbox('stone', p - V3(0, .32, 0), (hl, .32, w), B, c, .03); cbox('stone', p - V3(0, 1.05, 0), (hl, .55, w * .62), B, c * .86, .10); cbox('stone', p + V3(0, .03, 0), (hl, .03, w - .5), B, lin('45484a'), .01)
        for e in (-1, 1): q.random() > .07 and cbox('stone', p + B[:, 2] * e * (w - .16) + V3(0, .42, 0), (hl - .16, .44, .16), B @ axes(0, 0, q.normal() * .4), shade(c, q, .06), .04, .03, 0, q)
    for s in np.arange(piers * .5, L_, piers):
        if any(a - 1 < s < b + 1 for a, b in gaps): continue
        p, B = at(s), along(dr(s)); y = G_(p[0], p[2]) - 1; cbox('stone', p - V3(0, 2.1, 0), (.8, .55, w * .72), B, shade(CON[1], q, .05), .12, 0, .1); cbox('stone', V3(p[0], (y + p[1] - 2.4) / 2, p[2]), (.8, (p[1] - 2.4 - y) / 2, 1.35), B, shade(CON[0], q, .05), .28)
    for s, e in [(0, -1)] * end0 + [(L_, 1)] * end1 + [(a, 1) for a, b in gaps] + [(b, -1) for a, b in gaps]:
        p, B = at(np.clip(s, 0, L_)), along(dr(np.clip(s, .1, L_ - .1)))
        for _ in range(26): k = p + B[:, 2] * q.uniform(-w, w) + V3(0, -q.uniform(.1, 1.2), 0); tube('metal', [k, k + B[:, 0] * e * .7 + q.normal(0, .15, 3), k + B[:, 0] * e * q.uniform(.9, 1.9) - V3(0, q.uniform(.1, 1.3), 0)], .028, C_['rust'], 4)
        for _ in range(7): cbox('stone', p + B[:, 0] * e * q.uniform(0, .9) + B[:, 2] * q.uniform(-w, w) * .9 - V3(0, q.uniform(.2, .8), 0), (q.uniform(.3, .9), .3, q.uniform(.5, 1.1)), B @ axes(q.normal() * 14, q.normal() * 5, q.normal() * 6), shade(CON[q.integers(3)], q), .06, .12, 0, q)
    return at, dr, L_
R1 = ramp([(-34, 15.6, 10), (-25, 15.8, -8), (-19, 16.2, -24), (-9, 16.8, -39), (8, 17.6, -49), (28, 18.4, -52), (60, 19, -46)], name=1)
R2 = ramp([(50, 10.2, -8), (34, 10.6, -13), (22, 11.2, -23), (17, 11.8, -36), (19, 12.4, -56), (30, 13, -76)], w=4.2, name=2, piers=13.)
R3 = ramp([(-70, 24, -58), (-42, 25, -72), (-14, 26, -80), (6, 26.6, -82)], end1=True, name=3, piers=18.); R4 = ramp([(24, 27.4, -84), (52, 27, -80), (90, 26, -64)], end0=True, name=4, piers=18.)
R5 = ramp([(-15.5, 21.5, -20), (-3, 21.0, -26), (9, 20.4, -30)], w=3.6, end0=True, end1=True, name=5, piers=30.) if False else None
# ---- houses
def tene(W, D, H_, seed, yaw, x, z, y0, rich=False, near=False, far=False):
    q = rng('tene', seed); n = max(1, int(round(H_ / 2.75))); fh = H_ / n; L = Loc((x, z), rot(yaw)); c = shade((PALE if rich else BR)[q.integers(4)], q, .07)
    for nm, (F, w) in faces(types.SimpleNamespace(W=W, D=D), L).items():
        hol, wn = [], []
        for f in range(n):
            m = max(1, int(w / 1.75))
            for i in range(m):
                if q.random() < .2: continue
                a, b = q.uniform(.62, .85), q.uniform(1.0, 1.35); u = (i + .5) * w / m + q.normal() * .1; y = Y0 + y0 + f * fh + .85 + q.normal() * .06
                if f == 0 and q.random() < .3: b += .8; y -= .8; a = .95
                hol.append(G.box(u - a / 2, y, u + a / 2, y + b)); wn.append((u, y, a, b, f))
        ho = shapely.unary_union(hol) if hol else G.Polygon(); wall = G.box(0, Y0 + y0 - 2, w, Y0 + y0 + H_).difference(ho)
        if rich or near or q.random() < .45: F.panel('plaster', wall, c, 0, .28)
        else:
            F.panel('stone', wall, c * .92, 0, .28)
            for _ in range(int(w * H_ / 9)): u, y = q.uniform(.3, w - .3), Y0 + y0 + q.uniform(.2, H_ - .2); k = q.uniform(.12, .3); (not ho.intersects(G.box(u - .7, y - .12, u + .7, y + .12))) and [cbox('stone', F.p(u + j * .27, y + (j % 2) * .02, .012), (.125, .055, .02), frame(F.A), shade(c, q, .2), .012) for j in (-1, 0, 1)]
        for u, y, a, b, f in wn:
            lit = q.random() < .06; F.panel('glowwin' if lit else 'plain', G.box(u - a / 2, y, u + a / 2, y + b), V3(1, 1, 1) if lit else C_['black'] * .8, -.2, .02); cbox('stone', F.p(u, y - .05, .05), (a / 2 + .1, .05, .1), frame(F.A), shade(CON[2], q), .015); cbox('wood', F.p(u, y + b + .05, -.02), (a / 2 + .09, .06, .08), frame(F.A), wood(q), .01)
            if q.random() < .5: sc = shade(SH[q.integers(4)], q, .08); [cbox('wood', F.p(u + e * (a * .75), y + b / 2, .04), (a * .24, b / 2, .02), frame(F.A) @ axes(e * q.uniform(0, 14)), sc, .01) for e in (-1, 1)]
        if nm in ('front', 'left', 'right') and not rich and not far:
            for f in range(1, n):
                yy = Y0 + y0 + f * fh; k = q.random()
                if k < .34: a = q.uniform(1.1, min(2.4, w / 2)); u = q.uniform(a, w - a); cbox('wood', F.p(u, yy, .5), (a, .06, .5), frame(F.A), wood(q), .02); [bm(F.p(u + e, yy, .95), F.p(u + e, yy + .95, .95), .06, .06, q) for e in np.linspace(-a + .05, a - .05, 5)]; bm(F.p(u - a, yy + .95, .95), F.p(u + a, yy + .95, .95), .06, .06, q); [bm(F.p(u + e * a * .8, yy - .9, 0), F.p(u + e * a * .8, yy - .05, .8), .09, .09, q) for e in (-1, 1)]; q.random() < .5 and (lambda p: barrel(p[0], p[1], p[2], q, .8))(F.p(u + a * .5, yy + .06, .45))
                elif k < .58: washing(F.p(.2, yy + 1.9, .35), F.p(w - .2, yy + 1.9, .35), q, int(w * 1.3), .06)
            if nm == 'front' and n > 2:                       # an outside stair, floor by floor
                e = q.choice([-1, 1]); f = 0
                for f in range(min(n - 1, 4)):
                    u0, u1 = (w * .12, w * .8)[::e]; e = -e; a, b = F.p(u0, Y0 + y0 + f * fh, .75), F.p(u1, Y0 + y0 + (f + 1) * fh, .75); [bm(a + V3(0, k, 0) + F.p(0, 0, o) - F.p(0, 0, 0), b + V3(0, k, 0) + F.p(0, 0, o) - F.p(0, 0, 0), .07, w_, q) for k, o, w_ in ((0, -.4, .22), (0, .4, .22), (.95, .4, .07))]; [cbox('wood', a + (b - a) * t + V3(0, .08, 0), (.15, .025, .42), frame(F.A), wood(q), .01) for t in np.linspace(.03, .97, 12)]; cbox('wood', b + V3(0, -.02, 0), (.55, .05, .5), frame(F.A), wood(q), .01)
    return L
def filling(R, w, a0, a1, seed, skip=4.6):
    at, dr, L_ = R; s = a0; k = 0
    while s < a1:
        W = r.uniform(5.2, 7.4); m = s + W / 2; s += W + r.choice([0, .1, .9]); p = at(m); d = dr(m); y0 = G_(p[0], p[2]) + .1; H_ = p[1] - 1.7 - y0; k += 1
        if ST.distance(G.Point(p[0], p[2])) < skip + 1.2 or r.random() < .08 or H_ < 2.4: continue
        off = r.uniform(-1.2, 1.6); yaw = np.degrees(np.arctan2(-d[2], d[0])); n = along(d)[:, 2]; full = r.random() < .72; tene(W, r.uniform(7.0, 9.4), H_ if full else H_ * r.uniform(.55, .8), seed + k, yaw + r.normal() * 3 + (180 if seed == 300 else 0), p[0] + n[0] * off, p[2] + n[2] * off, y0)
        if not full: bm(V3(p[0], y0 + 2, p[2]), V3(p[0], p[1] - 1.5, p[2]), .4, .4, r)
filling(R1, 4.7, 12, 120, 100); filling(R2, 4.2, 6, 88, 300); filling(R3, 4.7, 10, 74, 500); filling(R4, 4.7, 6, 60, 600)
def porch(R, s, W, side, seed):                              # the good houses, up in the light
    q = rng('porch', seed); at, dr, _ = R; p, d = at(s), dr(s); n = along(d)[:, 2] * side; yaw = np.degrees(np.arctan2(n[0], n[2])); H_ = q.uniform(3.3, 5.6); y = p[1] + .05; L = tene(W, 4.6, H_, seed, yaw, p[0] - n[0] * 1.6, p[2] - n[2] * 1.6, y, rich=True)
    roof_ = [ROOF[q.integers(3)]]; 
    for sg in (-1, 1): loft('roof', [[L(u * (W / 2 + .35), sg * v, Y0 + y + H_ + 1.15 - .42 * abs(v)) for u in np.linspace(-1, 1, 9)] for v in np.linspace(0, 2.8, 6)], shade(roof_[0], q)); 
    [slab('plaster', G.Polygon([(-2.3, 0), (2.3, 0), (0, .95)]), L(e * W / 2, 0, Y0 + y + H_), L.ax()[:, 2], (0, 1, 0), L.ax()[:, 0] * e, .1, PALE[0]) for e in (-1, 1)]
    m = int(W / 1.25); ph = min(H_, 2.9)
    for i in range(m + 1): u = -W / 2 + .25 + i * (W - .5) / m; k = L(u, 4.0, Y0 + y); lathe('plaster', k, [(.2, 0), (.2, .12), (.14, .16), (.125, ph - .3), (.2, ph - .18), (.2, ph)], shade(PALE[2], q, .05), None, 10)
    cbox('plaster', L(0, 3.95, Y0 + y + ph + .14), (W / 2 + .1, .15, .24), L.ax(), PALE[1], .03); loft('roof', [[L(u * (W / 2 + .2), 2.3 + 2.1 * v, Y0 + y + ph + .85 - .52 * v) for u in np.linspace(-1, 1, 9)] for v in (0, .5, 1)], shade(roof_[0], q))
    if q.random() < .7: k = L(W / 2 + 1.1, 2.4, Y0 + y); tube('wood', [k, k + V3(.1, .9, 0), k + V3(-.1, 1.7, .1)], [.13, .1, .07], C_['timber2'], 7); [ball('leaf', k + V3(q.normal() * .6, 2.1 + q.normal() * .35, q.normal() * .6), 1, shade(lin('52663f'), q, .2), q.integers(99), .28, (9, 7), (.55, .36, .5)) for _ in range(12)]
s = 6.
for i in range(16): W = r.uniform(5.0, 7.5); s += W / 2; s < R1[2] - 3 and porch(R1, s, W, 1 if i % 7 else 1, 700 + i); s += W / 2 + r.uniform(1.8, 4.2)
s = 22.
for i in range(7): W = r.uniform(4.8, 6.5); s += W / 2; s < R2[2] - 3 and porch(R2, s, W, -1, 760 + i); s += W / 2 + r.uniform(2, 5)
for i, s in enumerate(np.arange(12, 74, 11.)): porch(R3, s, 7, 1, 800 + i); s < 56 and porch(R4, s, 7, 1, 820 + i)
# ---- the arch that is not finished
def arch():
    c = lin('b0a68e'); R_, w, d = 3.3, 1.5, 1.35
    for sg in (-1, 1):
        for k in range(10): cbox('stone', V3(sg * (R_ + w / 2 + .05), .32 + .62 * k, 0), (w / 2 + .1 * (k in (0, 9)), .30, d + .1 * (k in (0, 9))), axes(r.normal() * .6), shade(c, r, .06), .03, .02, 0, r)
    for i in range(15):
        a = np.pi * (i + .5) / 15
        if a < 1.75: continue
        cbox('stone', V3(np.cos(a) * (R_ + .55), 6.4 + np.sin(a) * (R_ + .55), 0), (.55, .36, d), axes(0, 0, np.degrees(a)), shade(c, r, .06), .03, .02, 0, r)
    for k in range(5): [cbox('stone', V3(-(R_ + w / 2 + .1) + (j - .5) * .95 + .2 * (k % 2), 6.7 + .62 * k, 0), (.46, .3, d), None, shade(c, r, .06), .03, .02, 0, r) for j in range(2 - (k > 3))]
    X = np.linspace(-5.4, 5.4, 6)
    for z in (-1.75, 1.75):
        for i, x in enumerate(X): bm(V3(x, 0, z), V3(x + r.normal() * .05, 10.4 + r.uniform(-.8, 1.1), z), .13, .13, r)
        for y in (2.4, 4.8, 7.2, 9.4): bm(V3(-5.7, y, z), V3(5.7, y + r.normal() * .06, z), .1, .1, r)
        for i in range(0, 5, 2): bm(V3(X[i], 2.4, z), V3(X[i + 1], 4.8, z), .08, .08, r); bm(V3(X[i + 1], 4.8, z), V3(X[i], 7.2, z), .08, .08, r)
    for y in (4.8, 7.2, 9.4):
        for z in (-1.5, 1.5): cbox('wood', V3(r.normal() * .5, y + .09, z), (5.0, .03, .3), None, wood(r), .01)
    a = np.linspace(0, np.pi, 13); [tube('wood', [V3(np.cos(k) * (R_ - .1), 6.4 + np.sin(k) * (R_ - .1), z) for k in a], .09, C_['timber2'], 6) for z in (-1, 0, 1)]; [bm(V3(0, 6.4, z), V3(np.cos(k) * R_, 6.4 + np.sin(k) * R_, z), .1, .1, r) for z in (-1, 1) for k in a[1::3]]; bm(V3(-R_, 6.4, 1), V3(R_, 6.4, 1), .14, .14, r); bm(V3(-R_, 6.4, -1), V3(R_, 6.4, -1), .14, .14, r)
    ladder(V3(4.6, 0, 2.6), V3(4.5, 5.2, 1.9), r); bm(V3(3.3, 9.4, 1.7), V3(2.4, 13.0, 2.6), .18, .18, r); rope(V3(2.4, 12.9, 2.6), V3(2.4, 5.6, 2.6), 0, .03); cbox('stone', V3(2.4, 5.2, 2.6), (.5, .34, .45), axes(20), shade(c, r), .03)
    person(-2.0, 7.3, 1.5, 100, '5f5848', r); person(3.0, 9.5, 1.5, 250, '6b4a3f', r)
ax, az = -4.4, -28.5; put(arch, ax, float(base(az)), az, 14)
for _ in range(14): x, z = ax + 7.6 + r.normal() * 1.1, az + 2 + r.normal() * 1.2; cbox('stone', V3(x, G_(x, z) + .3 * r.choice([1, 1, 3]), z), (.5, .3, .42), axes(r.uniform(0, 40)), shade(lin('b0a68e'), r, .07), .03, .02, 0, r)
# ---- what the road goes round
def fallen(): cbox('stone', V3(0, 1.3, 0), (4.6, .42, 2.9), axes(0, 0, 15), CON[0], .08, .12, 0, r); cbox('stone', V3(-.4, 2.0, -2.8), (4.2, .5, .17), axes(0, 3, 15), CON[2], .05, .08, 0, r); [tube('metal', [V3(4.4, 2.4, a), V3(5.2, 2.7 + r.normal() * .2, a + r.normal() * .2), V3(5.9, 2.3 + r.normal() * .4, a)], .03, C_['rust'], 5) for a in np.linspace(-2.6, 2.6, 13)]; [tuft(r.uniform(-4, 4), 1.75 + .0, r.uniform(-2, 2), .5, r) for _ in range(5)]
put(fallen, 4.2, G_(4.2, -22.5) - .2, -22.8, 62); heap(6.2, G_(6.2, -18.5), -19.0, 1.7, 16, r, .5)
# ---- water: the old pipe on piers, and the trough
W0, W1 = V3(-15.5, 7.0, -36), V3(-7.6, 5.0, -17.4)
pipe([(-22, 8.2, -50), W0, W1], .42, r, lin('5a463c'), 14, 3.2)
for t in np.linspace(.04, .97, 6): p = W0 + (W1 - W0) * t; y = G_(p[0], p[2]) - .4; [cbox('stone', V3(p[0], y + .27 + .54 * k, p[2]), (.52 + .012 * (12 - k), .26, .62), along(W1 - W0) @ axes(r.normal() * 1.5), shade(CON[r.integers(3)] * 1.05, r, .08), .05, .04, 0, r) for k in range(int((p[1] - .45 - y) / .54) + 1)]
tube('metal', [W1, W1 + V3(.25, -.3, .55), W1 + V3(.3, -1.6, .65), W1 + V3(.3, -3.1, .65)], .16, C_['rust'], 10); tx, tz = W1[0] + .4, W1[2] + 1.5; ty = G_(tx, tz); tube('water', [V3(W1[0] + .3, W1[1] - 3.1, W1[2] + .65), V3(W1[0] + .3, ty + .7, W1[2] + .8)], .07, lin('9fc0bb'), 7)
for a, b, hx, hz in ((0, -1.0, 1.9, .16), (0, 1.0, 1.9, .16), (-1.8, 0, .16, 1.0), (1.8, 0, .16, 1.0)): cbox('stone', V3(tx + a, ty + .4, tz + b), (hx, .5, hz), None, shade(lin('a39b86'), r, .05), .04, .03, 0, r)
cbox('plain', V3(tx, ty + .72, tz), (1.7, .01, .9), None, lin('2f5557'))
for i, (x, z, yaw, c) in enumerate(((-4.7, -15.0, 190, '6b5a4c'), (-3.7, -14.5, 200, '5d6660'), (-2.7, -14.2, 190, '7a6a55'), (-1.6, -14.3, 215, '5a4a44'), (-.7, -14.8, 200, '66705f'), (.2, -15.6, 220, '6e5347'))): person(x, G_(x, z), z, yaw, c, r, r.choice([1.45, 1.7, 1.78])); jar(x + .38, G_(x, z), z + .25, r, .72)
for x, z, yaw, c in ((4.4, -15.5, 300, '5a5f66'), (5.3, -15.9, 230, '6b4f42'), (-3.0, -22, 250, '5d5a4a'), (-3.6, -33, 280, '6a5e50'), (-1.8, -35, 270, '505a5c'), (-2.6, -46, 265, '5f5044')): person(x, float(base(z)) + .1, z, yaw, c, r, pack=r.random() < .4)
def cart(): [put(lambda: wheel(.55, r), 0, .55, e * .75, 0) for e in (-1, 1)]; cbox('wood', V3(0, .8, 0), (1.2, .06, .62), None, wood(r), .02); [barrel(a, .85, 0, r, .8) for a in (-.6, .1)]; [bm(V3(1.2, .8, e * .5), V3(2.4, .9, e * .45), .07, .07, r) for e in (-1, 1)]
put(cart, -1.0, float(base(-19)) + .15, -18.4, 140)
# ---- the house on the right, whose stair we stand on, and one across on the left
ey = 6.4
tene(8.5, 9, 14.5, 41, -74, 14.5, -10.5, .0, near=True); tene(7, 8, 9.5, 42, 82, -15.5, -10.5, G_(-13, -8), near=True)
FAR = []
for _ in range(900):                                          # and the city goes on, up both sides of the valley
    x, z = r.uniform(-62, 66), r.uniform(-118, -30); W, D = r.uniform(6, 10), r.uniform(6, 9); b = G.Point(x, z).buffer(max(W, D) * .62)
    if ST.distance(b) < 2.6 or any(b.intersects(o) for o in FAR) or len(FAR) > 85 or any(np.hypot(*(R[0](s) - [x, 0, z])[[0, 2]]) < 9.5 for R in (R1, R2, R3, R4) for s in np.arange(0, R[2], 5)) or np.hypot(x - ax, z - az) < 10: continue
    FAR.append(b); tene(W, D, r.uniform(5.5, 13), 900 + len(FAR), r.uniform(-25, 25), x, z, G_(x, z + D / 2) + .1, rich=len(FAR) % 6 == 0, far=True)
print(len(FAR), 'far')
# ---- round the valley
for x, z, w, hi in ((-95, -110, 40, 62), (-40, -170, 60, 74), (45, -180, 70, 66), (105, -110, 45, 70), (0, -230, 90, 96)): crag((x, -12, z), w, w * .7, hi, r, 4, .6)
for _ in range(60): x, z = r.choice([-1, 1]) * r.uniform(34, 76), r.uniform(-120, -14); pine(x, G_(x, z), z, r.uniform(5, 11), r, '3a4a38')
for _ in range(40): x, z = r.uniform(-24, 24), r.uniform(-70, -8); ST.distance(G.Point(x, z)) > 3.6 and tuft(x, G_(x, z), z, .6, r)
scene('theria', eye=(.2, ey + 1.75, .9), at=(-.4, 9.4, -24), fov=62, sun=(-36, 306, 0), energy=2.0, colour='f8e2c4', haze=(.78, .72, .60, .28), shadows=130,
      glows=dict(glowwin=('cfc692', .5)), paints=dict(plaster=dict(under='4f463c')), air=dict(AIR, fog_shape=(16, .0105, 125, .93), mist_shape=(3., .12, 30, 0), fog_near_col='2a444a', fog_far_col='8cab9f', sky_top_col='2f5f6a'))
