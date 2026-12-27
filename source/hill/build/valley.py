"""What you see from the hill: a broken dam, drowned roofs and towers, a dead machine, cliffs. Its own file, one copy of each. Own light shadow, no collision."""
from kit import *; import kit, sys, finish; from walls import C_, shade, noise, crag; from houses import Loc, tiles
DYED.clear()                                                  # the towns out there keep their own colours
SEA = -22.6
def rock(c, h, r, k='rock', yaw=None): cbox('rock', c, h, axes(r.uniform(0, 180) if yaw is None else yaw, r.normal() * 3, r.normal() * 3), shade(C_[k], r, .08), min(h) * .35, min(h) * .22, .25, r)
def cliff(path, H, D, r, seed):
    """a wall of rock along a path, in terraces with green tops; the valley is on its left"""
    p = np.array(path, float); l = np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]; n = int(l[-1] / 5); d = np.linspace(0, l[-1], n); c = np.c_[np.interp(d, l, p[:, 0]), np.interp(d, l, p[:, 1])]
    for _ in range(9): c[1:-1] = (c[:-2] + 2 * c[1:-1] + c[2:]) / 4
    t = np.gradient(c, axis=0); t /= np.linalg.norm(t, axis=1, keepdims=True); o = np.c_[-t[:, 1], t[:, 0]]; m = 46; v = np.linspace(0, 1, m); tops = np.array([.36, .68, 1.0]); X, Yy, Z, K = [np.zeros((n, m)) for _ in range(4)]
    for i in range(n):
        hs = H * (tops + .10 * noise(d[i] / 38, np.array([0., 9, 17]), seed)) * (1 + .22 * noise(d[i] / 70, 3., seed + 1)); outs = D * (np.array([0, .75, 1.5]) + .30 * noise(d[i] / 26, np.array([2., 7, 13]), seed + 2)); y0, x0 = -4., -D * .15; ys, xs, ks = [], [], []
        for a, b in zip(hs, outs):                             # up the face, then back along the ledge
            q = np.linspace(0, 1, 11); ys += list(y0 + (a - y0) * np.sin(q * np.pi / 2) ** .9); xs += list(max(b, x0) + (a - y0) * .10 * q + (1 - np.cos(q * np.pi / 2)) ** 3 * D * .22); ks += [0] * 9 + [1] * 2; y0, x0 = a, xs[-1]
            e = np.linspace(0, 1, 5)[1:]; ys += list(a + e * 1.5); xs += list(x0 + e * D * .42); ks += [1] * 4; y0, x0 = ys[-1], xs[-1]
        ys, xs, ks = map(np.array, (ys, xs, ks)); k = np.linspace(0, len(ys) - 1, m); ys, xs, ks = [np.interp(k, np.arange(len(ys)), q) for q in (ys, xs, ks)]
        xs = xs + (2.6 * noise(d[i] / 7.5, ys / 40, seed + 3, 3) + 2.2 * np.abs(noise(d[i] / 13, 1., seed + 4, 2))) * (1 - ks * .7); X[i], Yy[i], Z[i], K[i] = c[i, 0] + o[i, 0] * xs, SEA + ys, c[i, 1] + o[i, 1] * xs, ks
    V = np.stack([X, Yy, Z], 2); du, dv = np.gradient(V, axis=0), np.gradient(V, axis=1); N = np.cross(du, dv); N /= np.linalg.norm(N, axis=2, keepdims=True).clip(1e-9); s = np.sign((N[:, :, 0] * -o[:, :1] + N[:, :, 2] * -o[:, 1:] + N[:, :, 1]).sum()); N *= s
    col = np.where((N[:, :, 1:2] > .62), C_['moss'] * .9, C_['rock'] * (1 + .10 * noise(V[:, :, 1:2] / 9, V[:, :, :1] / 30, seed + 5))); I, J = np.mgrid[:n - 1, :m - 1]; q = (I * m + J).ravel(); F = np.r_[np.c_[q, q + 1, q + m + 1], np.c_[q, q + m + 1, q + m]]; V = V.reshape(-1, 3); N = N.reshape(-1, 3); w = np.einsum('ij,ij->', np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]), N[F[:, 0]]); bag.add('rock', V, N, col.reshape(-1, 3), F if w > 0 else F[:, ::-1], False)
def dam(r):
    """across the head of the valley, broken in the middle"""
    R0 = 330.; C = V3(0, 0, 95.); H = 88.; top = SEA + H; N = 34
    for i in range(N):
        t = -.62 + 1.24 * (i + .5) / N; a0, a1 = [-.62 + 1.24 * (i + q) / N for q in (0, 1)]; g = abs(t + .02) ; m = lambda a: C + V3(np.sin(a), 0, -np.cos(a)) * R0
        cut = g < .075; h = H * (1 if g > .13 else .92 if g > .1 else .74) + (r.normal() * 3 if g < .14 else 0); h = (18 + 60 * (g / .075) ** 1.6 + r.normal() * 4) if cut else h
        c = (m(a0) + m(a1)) / 2; s = m(a1) - m(a0); B = frame(s); w = np.linalg.norm(s) / 2
        if not cut:
            cbox('stone', c + V3(0, SEA + h / 2, 0), (w - .25, h / 2, 6), B, shade(C_['stone2'], r, .06), .6, .2 if g > .14 else 1.6, 0, r)
            for z in (.28, .55, .8): h * z < h - 6 and cbox('stone', c + B[:, 2] * 6.3 * np.sign(B[:, 2] @ (C - c)) + V3(0, SEA + H * z, 0), (w, .9, .8), B, C_['stone'] * .9, .3)
            if g > .14: cbox('stone', c + V3(0, top + 1.2, 0), (w, 1.4, 7.4), B, shade(C_['stone'], r, .05), .4)
        else: [rock(c + V3(r.normal() * 5, SEA + h * q, r.normal() * 5 + 4), (w * .8, h * .22, 6), r, 'rock2') for q in (.15, .5, .8)]
        if i % 3 == 0 and g > .12:                            # buttress towers
            q = c + unit(C - c) * 8; [cbox('stone', q + V3(0, SEA + H * (.5 + .02 * k) * 1.0, 0), (5.2 - k * .8, H * .52, 5 - k * 1.2), B, shade(C_['stone2'], r, .05), .6, .1, .12, r) for k in range(2)]; cbox('stone', q + V3(0, top + 5, 0), (4.4, 3.4, 4), B, shade(C_['stone'], r, .05), .5); cbox('stone', q + V3(0, top + 9, 0), (5.2, .8, 4.8), B, C_['stone'], .3)
        if g < .16 and not cut:                               # iron bars out of the break
            for k in range(7): p = c + V3(r.normal() * 3, SEA + h * r.uniform(.4, 1.0), r.normal() * 2); s_ = np.sign(-(t + .02)); d = s * s_ / np.linalg.norm(s); tube('metal', [p + d * w * .7, p + d * (w + r.uniform(4, 9)) + V3(0, r.uniform(-3, 1), 0), p + d * (w + r.uniform(8, 14)) - V3(0, r.uniform(2, 7), 0)], .32, C_['iron'] * .8, 5)
    c = C + V3(-.02, 0, -1) * R0                               # the water that still comes through
    for x, w in ((-7, 1.5), (-1.5, 2.6), (5, 1.1), (8, .7)): tube('water', [c + V3(x, SEA + 34 + abs(x) * 1.6, 2), c + V3(x, SEA + 31 + abs(x) * 1.5, 8), c + V3(x * 1.05, SEA + 15, 12), c + V3(x * 1.1, SEA - 1, 14)], np.array([1, 1.1, 1.4, 2.2]) * w, V3(.20, .34, .33), 7, flat=.25, caps=False)
    for k in range(26): s = r.uniform(2, 7); rock(c + V3(r.normal() * 26, SEA + s * .2, 14 + abs(r.normal()) * 26), (s, s * .7, s * .8), r, 'rock2')
def drowned(x, z, r, w=8, d=6.5, up=2.5, yaw=0, tilt=0, storeys=0):
    """a house still above the water: stained walls, a roof fallen in"""
    B = axes(yaw, tilt, tilt * .6); c = V3(x, SEA + up, z); H_ = up + 3; rise = d * .52; pc = shade(C_[['stone', 'plaster3', 'stone2', 'warm'][r.integers(4)]] * .8, r, .08); wet = (C_['moss'] + pc) * .28; q = lambda u, v, h=0.: c + B @ V3(u, h, v)
    for F_, l in (((q(-w/2, -d/2), B[:, 0], -B[:, 2]), w), ((q(w/2, d/2), -B[:, 0], B[:, 2]), w), ((q(-w/2, d/2), -B[:, 2], -B[:, 0]), d), ((q(w/2, -d/2), B[:, 2], B[:, 0]), d)):
        O, U, N = F_; holes = [G.box(l * k - .5, y, l * k + .5, y + 1.3) for k in ((.25, .75) if l == w else (.5,)) for y in np.arange(-1.9, -H_, -2.9)]; side = G.box(0, -H_, l, 0); side = side if l == w else shapely.unary_union([side, G.Polygon([(0, 0), (l, 0), (l / 2, rise)])])
        if r.random() < .4: side = side.difference(A.translate(G.Point(0, 0).buffer(r.uniform(1.2, 2.2), quad_segs=2), l * r.choice([.1, .9]), .3))
        slab('stone', side.difference(shapely.unary_union(holes)), O - N * .35, U, B[:, 1], N, .35, pc, back=True); slab('stone', G.box(-.06, -up - .5, l + .06, -up + r.uniform(.5, .9)), O - N * .3, U, B[:, 1], N, .37, wet)
        for h_ in (0, -2.9): h_ > -H_ and beam('wood', O + U * -.1 + B[:, 1] * h_, O + U * (l + .1) + B[:, 1] * h_, .3, .34, C_['timber'] * .7, .04, up=B[:, 1])
    gone = r.uniform(-w * .4, w * .4), r.uniform(.8, 2.4); rc = C_[['roof', 'roof2', 'roof3', 'slate'][r.integers(4)]] * .85
    for s in (-1, 1):
        t, e = q(0, 0, rise + .1), q(0, s * (d / 2 + .55), -.45); dn = unit(e - t); L = np.linalg.norm(e - t); n = unit(np.cross(dn, B[:, 0])); n = n if n[1] > 0 else -n; m = int(w / .95) + 1; rows = 4
        for i in range(0, m, 2): u = -w/2 + w * (i + .5) / m; beam('wood', t + B[:, 0] * u, e + B[:, 0] * u, .13, .15, C_['timber3'], .02, up=n)
        for j in range(rows):
            for i in range(m):
                u = -w/2 - .3 + (w + .6) * (i + .5) / m; f = (j + .5) / rows
                if np.hypot(u - gone[0], (f - .45) * 4) < gone[1] * (1 if s > 0 else .6) + r.normal() * .3 or r.random() < .05: continue
                cbox('roof', t + B[:, 0] * u + dn * L * f + n * (.16 + .03 * r.normal()), ((w + .6) / m / 2 - .02, .06, L / rows / 2 + .09), np.stack([B[:, 0], n, np.cross(B[:, 0], n)], 1) @ axes(r.normal() * 2, 0, 0), shade(rc, r, .13), .05, .02, 0, r)
    beam('roof', q(-w/2 - .3, 0, rise + .25), q(gone[0] - gone[1], 0, rise + .25), .3, .22, rc * .8, .06) if gone[0] - gone[1] > -w/2 else None
def bank(x, z, rx, rz, h, r, houses=(), trees=2):
    """a piece of the old town's ground still above the water, with what stands on it"""
    crag(V3(x, SEA, z), rx, rz, h, r, 2, .30, 1., 3., 44, 22, .7)
    for (u, v, w, st, g) in houses: drowned(x + u, z + v, r, w, w * .78, h + 2.6 + 2.8 * st, g, r.normal() * 1.5, st)
    for k in range(trees): a = r.uniform(0, 6.28); q = V3(x + np.cos(a) * rx * .5, SEA + h * .9, z + np.sin(a) * rz * .5); s = r.uniform(1.6, 2.8); tube('wood', [q, q + V3(.3, s * .8, 0), q + V3(0, s * 1.5, .3)], [.35, .25, .15], C_['timber3'], 6); [ball('leaf', q + V3(r.normal() * s * .45, s * 1.6 + r.normal() * .3, r.normal() * s * .45), s * r.uniform(.6, .85), C_['leaf'] * r.uniform(.8, 1.2), int(r.integers(1e6)), .2, (9, 6), (1, .75, 1)) for _ in range(5)]
    for k in range(14): a = r.uniform(0, 6.28); s = r.uniform(.5, 1.7); rock(V3(x + np.cos(a) * rx * r.uniform(.85, 1.25), SEA + s * .2, z + np.sin(a) * rz * r.uniform(.85, 1.25)), (s, s * .8, s * .7), r, 'rock2')
    for k in range(3): a = r.uniform(0, 6.28); p = V3(x + np.cos(a) * rx * .6, SEA + h, z + np.sin(a) * rz * .6); B = axes(np.degrees(a)); [cbox('stone', p + B[:, 0] * (j * 1.25) + V3(0, .4 + .75 * i, 0), (.62, .37, .4), B, shade(C_['stone2'], r), .1, .05, 0, r) for j in range(5) for i in range(r.integers(1, 4))]
def belltower(x, z, H, r, tilt=0, spire=True, w=3.4):
    B = axes(r.uniform(0, 40), tilt); o = V3(x, SEA, z); n = int(H / 3.2)
    for k in range(-1, n): cbox('stone', o + B @ V3(0, (k + .5) * H / n, 0), (w - .05 * k, H / n / 2 - .04, w - .05 * k), B, shade(C_['stone' if k % 2 else 'stone2'] * .9, r, .06), .22, .08, 0, r); cbox('stone', o + B @ V3(0, (k + 1) * H / n, 0), (w + .2 - .05 * k, .22, w + .2 - .05 * k), B, C_['stone'], .1)
    for s in range(4): D = B @ axes(90 * s); F = 1; [slab('plain', arch2(1.5, 3.4, 8), o + B @ V3(0, H - 4.2 - (k * H * .33), 0) + D[:, 2] * (w - .05 * (n - 1) + .12), D[:, 0], B[:, 1], D[:, 2], .1, C_['black']) for k in range(2)]
    if spire: lathe('roof', o + B @ V3(0, H + .3, 0), [(w * 1.5, 0), (w * .9, 2.4), (w * .3, 7.5), (0, 9.5)], C_['slate'], B @ axes(45), 4)
    else: [cbox('stone', o + B @ V3(sx * w * .7, H + r.uniform(.2, 1.4), sz * w * .7), (w * .28, r.uniform(.6, 1.6), w * .28), B, C_['stone'], .1, .1, 0, r) for sx in (-1, 1) for sz in (-1, 1)]
def arches(x0, z0, x1, z1, H, r, n=5, gone=(3,)):
    a, b = V3(x0, SEA, z0), V3(x1, SEA, z1); d = (b - a) / n; B = frame(d); w = np.linalg.norm(d)
    for k in range(n + 1): cbox('stone', a + d * k + V3(0, H / 2 - 2, 0), (w * .13, H / 2 + 2, 2.0), B, shade(C_['stone2'], r, .06), .2, .1, .05, r); cbox('stone', a + d * k + V3(0, H * .66, 0), (w * .17, .35, 2.3), B, C_['stone'], .12)
    for k in range(n):
        if k in gone: continue
        o = a + d * k; p = G.box(0, H * .55, w, H).difference(arch2(w * .74, H * .92, 10, w / 2, 0)); N = B[:, 2]; slab('stone', p, o + N * 1.8, unit(d), (0, 1, 0), N, 3.6, shade(C_['stone2'], r, .05), back=True); cbox('stone', o + d / 2 + V3(0, H + .3, 0), (w / 2, .45, 2.4), B, shade(C_['stone'], r, .05), .15)
def machine(r):
    """a dead thing the size of a hill: ribs, a bent arm with a claw, a plated back"""
    o = V3(-172, SEA, -52); D = axes(28); f = lambda *p: o + D @ V3(*p); Cc = C_['iron'] * 1.0
    for k in range(9): x = -26 + k * 6.6; q = 15 * np.sin(np.pi * (k + 1.2) / 10.5) + 3; t = np.linspace(-.12, np.pi + .12, 13) if k not in (3, 6) else np.linspace(-.12, 1.9, 9); p = [f(x + .5 * np.sin(a * 2), q * np.sin(a) * 1.25 - 1, q * np.cos(a)) for a in t]; tube('metal', p, .95 if k % 2 else 1.2, Cc * (1.1 if k % 2 else .9), 7, up=D[:, 0]); [cbox('metal', p[j], (1.5, 1.5, 1.1), frame(p[j + 1] - p[j]), C_['rust'], .25) for j in (3, len(p) - 4)]
    tube('metal', [f(-29, 6, 0), f(-14, 17, 0), f(4, 20.5, 0), f(20, 15, 0), f(31, 4, 0)], [1.4, 2.1, 2.3, 2, 1.3], Cc, 8)
    for k in range(16): a, x = r.uniform(.25, 1.35) * (1 if k % 3 else 1.6), r.uniform(-24, 22); q = 15 * np.sin(np.pi * ((x + 26) / 6.6 + 1.2) / 10.5) + 4; c = f(x, q * np.sin(a) * 1.25 - 1, q * np.cos(a)); n = unit(D @ V3(0, np.sin(a), np.cos(a))); cbox('metal', c, (r.uniform(2, 3.6), .35, r.uniform(2, 4)), np.stack([D[:, 0], n, np.cross(D[:, 0], n)], 1) @ axes(r.normal() * 6), shade(C_[['bronze', 'iron', 'rust', 'bronze2'][r.integers(4)]], r, .1), .15, .2, 0, r)
    arm = [f(24, 6, 6), f(33, 27, 11), f(42, 44, 15), f(60, 37, 19), f(70, 14, 22)]
    for a, b, w in zip(arm[:-1], arm[1:], (3.4, 3.0, 2.6, 2.2)): [beam('metal', a + D[:, 2] * s * w * .45, b + D[:, 2] * s * w * .4, w * .35, w * .9, Cc, .3) for s in (-1, 1)]; m = unit(b - a); L = np.linalg.norm(b - a); [beam('metal', a + m * L * q + D[:, 2] * w * .45, a + m * L * (q + .16) - D[:, 2] * w * .45, .5, .5, C_['rust'], .1) for q in (.1, .35, .6, .8)]
    for p, q in zip(arm[1:4], (3.6, 4.2, 3.2)): lathe('metal', p - D[:, 2] * 2.6, [(0, 0), (q * .8, 0), (q, .5), (q, 4.7), (q * .8, 5.2), (0, 5.2)], C_['bronze'], np.stack([D[:, 0], D[:, 2], -D[:, 1]], 1), 16)
    for a in (-.7, 0, .7): tube('metal', [arm[4], arm[4] + D @ V3(4 + 3 * a, -6, 7 * a), arm[4] + D @ V3(1 + 2 * a, -15, 6 * a)], [1.5, 1.1, .3], Cc, 7)
    lathe('metal', f(-34, 3, 0), [(0, -4), (6, -3.4), (7.4, 0), (6, 3.6), (0, 4.4)], C_['bronze'], axes(28) @ axes(0, 78), 16); [lathe('plain', f(-38.6, 4.5 + e * .6, e * 3.2), [(0, 0), (1.5, 0), (1.5, .5), (0, .5)], C_['black'], axes(28) @ axes(0, 80), 12) for e in (-1, 1)]
def build():
    r = rng('valley'); dam(r)
    cliff([(-232, -215), (-190, -150), (-205, -60), (-215, 30), (-190, 110), (-135, 175), (-60, 205), (0, 200), (70, 212), (140, 170), (195, 105), (222, 20), (212, -70), (196, -150), (238, -215)], 74, 26, r, 5)
    cliff([(-330, -240), (-262, -150), (-285, -20), (-262, 120), (-170, 235), (-20, 270), (130, 262), (240, 160), (290, 20), (275, -130), (330, -240)], 128, 34, r, 11); machine(r)
    for q in [(-96, -8, 0, 3, 20, 7, 0), (-138, -4, 1, 4, -15, 4, 0), (-92, 34, 0, 1.6, 5, 9, 0), (-84, 66, 0, 2.2, 70, 6, 0), (-28, 74, 0, 2.6, -20, 8, 0), (22, 78, 1, 3, 0, -6, 0), (-18, -78, 0, 2.6, -30, -7, 0), (-72, -76, 0, 2.4, 55, 6, 0), (52, -84, 1, 3, 10, 6, 0), (98, 4, 0, 2.6, 30, 7, 0), (94, 62, 0, 2.8, -40, -6, 0), (124, -52, 1, 3.6, 70, 5, 0), (-140, 48, 1, 3.4, 40, -5, 0)]:
        drowned(q[0], q[1], r, 8 + 2 * q[2], 6.5 + q[2], q[3] * .3, q[4], q[5] * 2.2, q[6])       # nearly under, leaning
        for k in range(5): an = r.uniform(0, 6.28); sz = r.uniform(.6, 1.7); rock(V3(q[0] + np.cos(an) * r.uniform(5, 8), SEA + sz * .05, q[1] + np.sin(an) * r.uniform(4.5, 7)), (sz * 1.3, sz * .7, sz), r, ['rock', 'rock2', 'stone'][k % 3])
    bank(-112, -24, 15, 10, 1.6, r, ((-5, -2, 8, 1, 12), (4, 1, 7, 0, -20), (-1, 5, 6, 0, 70)), 3); bank(-126, 22, 17, 12, 2.0, r, ((-6, 2, 9, 1, 30), (4, -4, 7, 0, 5), (6, 5, 7.5, 1, 80)), 3); bank(-104, 52, 12, 9, 1.2, r, ((-3, 0, 7, 0, 40), (4, 2, 6.5, 1, -10)), 2); bank(-54, 84, 18, 11, 1.8, r, ((-8, 0, 8, 1, 10), (1, -3, 7, 0, 60), (8, 2, 8.5, 1, -25)), 3); bank(-6, 92, 13, 9, 1.4, r, ((-3, 0, 8, 0, 20), (5, 1, 7, 1, -40)), 2); bank(-42, -92, 16, 10, 1.8, r, ((-6, 0, 8, 1, 0), (3, 2, 7, 0, 35), (8, -3, 7, 1, 80)), 3)
    bank(20, -96, 12, 9, 1.4, r, ((-3, 1, 8, 1, 15), (4, -1, 7, 0, -30)), 2); bank(112, 34, 16, 11, 1.8, r, ((-5, -2, 8, 1, 60), (4, 2, 7, 0, 10), (0, 6, 6, 0, -40)), 3); bank(116, -22, 14, 10, 1.6, r, ((-4, 0, 8, 0, 25), (5, 1, 7.5, 1, -15)), 2); bank(74, 88, 15, 10, 1.6, r, ((-5, 0, 7.5, 1, -10), (5, 0, 8, 0, 45)), 2); bank(86, -78, 13, 9, 1.4, r, ((-3, 0, 8, 1, 30), (5, 2, 6.5, 0, -5)), 2); bank(-160, -86, 24, 16, 5, r, ((-7, 0, 9, 1, 20), (8, 3, 8, 0, 60)), 4); bank(-168, 70, 26, 18, 6, r, ((-7, 2, 9, 1, 0), (8, -3, 8, 1, 40)), 4); bank(158, 66, 24, 16, 5, r, ((0, 0, 9, 1, 30),), 4)
    belltower(-116, 24, 25, r, 3); belltower(-97, -52, 17, r, -6, False); belltower(-34, 104, 26, r, 2); belltower(112, 8, 24, r, -3); belltower(46, -104, 28, r, 2); belltower(86, 94, 18, r, 7, False)
    arches(-100, 78, -150, 60, 17, r, 5, (2,)); arches(60, 76, 110, 58, 15, r, 5, (1, 2)); arches(-100, -72, -70, -104, 16, r, 4, (3,)); arches(70, -70, 118, -84, 17, r, 5, (3,))
    for k in range(24): a = r.uniform(0, 6.28); d = r.uniform(104, 180); s = r.uniform(2.5, 6.5); crag(V3(np.cos(a) * d, SEA, np.sin(a) * d * .85), s, s * .8, s * r.uniform(.5, 1.6), r, 2, .5, .7, 2., 24, 16)
    for k in range(40): a = r.uniform(0, 6.28); d = r.uniform(94, 170); s = r.uniform(.8, 2.2); rock(V3(np.cos(a) * d, SEA + s * .1, np.sin(a) * d * .85), (s, s * .8, s * .7), r, ['rock', 'rock2'][k % 2])
if __name__ == '__main__':
    import os; build(); os.environ.setdefault('RAYS', '24'); finish.finish_far(os.path.dirname(os.path.abspath(__file__)) + '/../out/valley.glb')
