"""Sunday's town (A7): a fishing town after the sea came in and stayed. The bell is gone from the tower, and its frame is torn open."""
from kit2 import *
C_.update({k: lin(v) for k, v in dict(roof='5f4038', roof2='4e3733', roof3='4a4744', slate='3f4d54').items()})      # wet, and nowhere near the cart's amber
r = rng('sundays town')
# ---- the tower, on the end of an old concrete pier
TX, TZ, TW, TH, BF_ = 6.5, -47., 6.6, 25., 16.6              # middle, width, top of the walls, floor of the belfry
def tower():
    L = Loc((TX, TZ), rot(180 - 16)); h = types.SimpleNamespace(W=TW, D=TW); ys = levels(Y0 - 3, Y0 + TH, r, .62); pal = [C_['stone'], C_['stone2'], C_['warm'], C_['pale2'], C_['stone']]
    for n, (F, w) in faces(h, L).items():
        o = arch2(2.7, 5.2, 10, w / 2, Y0 + BF_ + 1.1); hol = [o, arch2(.7, 2., 6, w / 2 + .4, Y0 + 9.6), arch2(.6, 1.7, 6, w / 2 - .5, Y0 + 3.4)]
        if n == 'front':                                      # where the bell went out: sill, one side and the corner of the wall went with it
            hol.append(G.Polygon([(w * .28, Y0 + BF_ + 1.6), (w * .36, Y0 + BF_ - .6), (w * .5, Y0 + BF_ - 1.9), (w * .70, Y0 + BF_ - 1.5), (w * .86, Y0 + BF_ - .9), (w + .3, Y0 + BF_ - .2), (w + .3, Y0 + BF_ + 5.4), (w * .84, Y0 + BF_ + 6.2), (w * .6, Y0 + BF_ + 6.9), (w * .4, Y0 + BF_ + 5.9)]))
        if n == 'right': hol.append(G.Polygon([(-.3, Y0 + BF_ - .2), (w * .10, Y0 + BF_ - .7), (w * .19, Y0 + BF_ + .5), (w * .31, Y0 + BF_ + 1.0), (w * .33, Y0 + BF_ + 3.), (w * .2, Y0 + BF_ + 3.9), (w * .12, Y0 + BF_ + 5.), (-.3, Y0 + BF_ + 5.4)]))
        ho = shapely.unary_union(hol); wall = G.box(0, Y0 - 3, w, Y0 + TH); F.panel('stone', wall.difference(ho), C_['seam'], 0, .95); stones(F, 0, w, Y0 - 3, Y0 + TH, ho, r, pal, .62, (.7, 1.5), out=(.03, .10), ys=ys)
        for y, d in ((BF_ - .1, .22), (TH - .25, .3), (.9, .2)):      # string courses
            for g in shapely.get_parts(G.box(-.15, Y0 + y, w + .15, Y0 + y + .4).difference(ho.buffer(.1))): a, b, c, e = g.bounds; c - a > .3 and cbox('stone', F.p((a + c) / 2, (b + e) / 2, d - .25), ((c - a) / 2, (e - b) / 2, .28), frame(F.A), shade(C_['pale2'], r), .06, .02, 0, r)
        for s, wdt in ((.0, 1.1), (w, 1.1)):                  # buttresses at the foot
            for k in range(8): cbox('stone', F.p(s, Y0 - 2.6 + k * .9, .55 - .06 * k), (wdt / 2 - .02 * k, .44, .7 - .05 * k), frame(F.A), shade(pal[r.integers(5)], r), .06, .02, 0, r)
        if n in ('left', 'right'): boards(F, w, Y0 + TH, Y0 + TH + .05, G.Polygon(), r, GREY, 3.2)
    cbox('wood', V3(TX, BF_, TZ), (TW / 2 - .5, .12, TW / 2 - .5), L.ax(), C_['timber3'], .02)
    roof(L, TW, TW, Y0 + TH, 3.2, r, [C_['slate'], C_['roof3'], C_['slate']], 4, .5)
    # the frame the bell hung in: heavy timber, bent outwards and split
    for u in (-1, 1):
        for v in (-1, 1): bm(L(u * 2.0, v * 1.9, Y0 + BF_), L(u * 1.5, v * .25, Y0 + BF_ + 5.2), .34, .34, r, C_['timber'])
        bm(L(u * 2.0, -2.2, Y0 + BF_ + .3), L(u * 2.0, 2.2, Y0 + BF_ + .3), .34, .34, r, C_['timber'])
    bm(L(-1.9, .1, Y0 + BF_ + 5.3), L(.2, -1.2, Y0 + BF_ + 4.7), .4, .42, r, C_['timber2']); bm(L(1.2, 0, Y0 + BF_ + 5.4), L(3.9, -4.9, Y0 + BF_ + 2.2), .4, .42, r, C_['timber2'] * 1.2); bm(L(.4, -2.5, Y0 + BF_ + .2), L(.9, -5.4, Y0 + BF_ - 1.6), .34, .34, r, C_['timber2']); bm(L(2.2, -1.5, Y0 + BF_ + .2), L(5.0, -3.4, Y0 + BF_ - .7), .32, .34, r, C_['timber2'])
    for u, l in ((.8, 5.5), (3.6, 9.4)): p = L(u, -4.4 if u > 1 else -4.8, Y0 + BF_ + (2.6 if u > 1 else -1.2)); rope(p, p + V3(.3, -l, .2), .0, .045)
    for a, b, s in ((3.4, -4.6, .9), (1.2, -5.6, .7), (-1.8, -5.2, .6), (4.6, -3.4, .55), (.2, -4.5, .5)): cbox('stone', L(a, b, Y0 + .05), (s, s * .55, s * .7), axes(r.uniform(0, 90), r.normal() * 12, r.normal() * 12), shade(C_['stone'], r), .08, .05, 0, r)
def pier():
    c = [lin('6f7472'), lin('7b7d76'), lin('626a6a')]; a, b = V3(TX + 1, 1.5, TZ - 2), V3(TX + 62, 1.9, TZ - 34); d = unit(b - a); B = frame(d); n = B[:, 2]; k = 0.
    while k < 66:
        if not 30 < k < 38: cbox('stone', a + d * (k + 3.1), (3.05, .42, 3.6), B @ axes(0, r.normal() * .7, r.normal() * .8), shade(c[r.integers(3)], r, .07), .07, .03, 0, r); [cbox('stone', a + d * (k + 3) + n * s * 3.4 + V3(0, .75, 0), (2.9, .32, .16), B, shade(c[r.integers(3)], r, .07), .04, .02, 0, r) for s in (-1, 1) if r.random() < .8]
        for s in (-1, 1): p = a + d * (k + .4) + n * s * 2.3; lathe('stone', p - V3(0, 6, 0), [(.55, 0), (.55, 5.6), (.8, 5.9)], shade(c[0], r) * .9, None, 12)
        k += 6.2
    for k in np.arange(6): p = a + d * 30.6 + n * (k - 2.5) * 1.1; tube('metal', [p, p + d * .6, p + d * 1.3 + V3(0, -.5 - .4 * r.random(), 0)], .035, C_['rust'], 5)
def near_roof():
    """the flat roof beside us: here somebody carried up what they could"""
    L = Loc((-6.6, -8.6), rot(8)); F = faces(types.SimpleNamespace(W=6.6, D=6.0), L); pal = [C_['stone'], C_['warm'], C_['stone2']]
    for n, (f, w) in F.items(): f.panel('stone', G.box(0, Y0 - 2, w, Y0 + .72), C_['seam'], 0, .3); stones(f, 0, w, Y0 - 2, Y0 + .72, None, r, pal, .45)
    x = -3.3
    while x < 3.2: b = r.uniform(.24, .34); cbox('wood', L(x + b / 2, 0, Y0 + .74), (b / 2 - .01, .035, 3.0), L.ax(), shade(GREY[r.integers(4)], r), .012, .006, 0, r); x += b
    for u0, v0, u1, v1 in ((-3.3, 3, 3.3, 3), (-3.3, -3, -3.3, 3), (-3.3, -3, .4, -3)): bm(L(u0, v0, Y0 + .9), L(u1, v1, Y0 + .9), .3, .26, r, GREY[0])
    T = lambda u, v, y: L(u, v, Y0 + .78 + y)
    def table():
        [cbox('wood', V3(0, .74, (k - 1.5) * .21), (.75, .025, .1), None, shade(C_['timber2'], r) * 1.15, .01, .003, 0, r) for k in range(4)]; [bm(V3(a, 0, b), V3(a * .95, .72, b), .07, .07, r, C_['timber']) for a in (-.65, .65) for b in (-.33, .33)]; lathe('metal', V3(.25, .77, .05), [(.0, 0), (.1, 0), (.14, .16), (.13, .16)], C_['pale'], None, 10); lathe('metal', V3(-.3, .77, -.1), [(0, 0), (.05, 0), (.055, .1), (.045, .1)], C_['pale'], None, 9)
    def cradle():
        for s in (-1, 1):
            cbox('wood', V3(0, .36, s * .24), (.48, .17, .02), axes(0, 0, s * 10), C_['timber2'] * 1.25, .01); cbox('wood', V3(s * .48, .42, 0), (.02, .26 if s < 0 else .19, .26), None, C_['timber2'] * 1.1, .02)
            tube('wood', [V3(s * .36, .07 + .14 * (q / .42) ** 2, q) for q in np.linspace(-.42, .42, 7)], .028, C_['timber'], 6)
        cbox('wood', V3(0, .2, 0), (.47, .02, .22), None, C_['timber'], .01); ball('soft', V3(.03, .38, 0), 1, C_['canvas'] * 1.35, 3, .05, squash=(.42, .1, .2)); ball('soft', V3(-.3, .46, 0), 1, C_['pale'] * 1.3, 4, .05, squash=(.13, .07, .16))
    def chair(): [bm(V3(a, 0, b), V3(a, .45 if b > 0 else .95, b), .05, .05, r, C_['timber']) for a in (-.2, .2) for b in (-.2, .2)]; cbox('wood', V3(0, .46, 0), (.24, .02, .24), None, C_['timber2'], .01); [cbox('wood', V3(0, y, -.2), (.2, .05, .015), None, C_['timber2'], .01) for y in (.68, .88)]
    p = T(1.5, -1.1, 0); put(table, *p, 14); p = T(2.45, .55, 0); put(cradle, *p, -28, 0, 5); p = T(.55, -.2, 0); put(chair, *p, 25); p = T(1.1, .75, .24); put(chair, *p, 70, 0, 90)
    bm(T(-.1, -2.75, -.4), T(-.25, -2.8, 3.3), .17, .17, r, C_['timber']); bm(T(-1.9, -2.7, 0), T(-.3, -2.8, 2.5), .11, .11, r, C_['timber']); return T(-.2, -2.8, 3.15)
def catwalk(a, b, sag, r, w=.5):
    """planks laid over two ropes: the way people climbed out"""
    t = np.linspace(0, 1, 24)[:, None]; P = a + (b - a) * t - V3(0, 4 * sag, 0) * t * (1 - t); s = unit(np.cross(b - a, V3(0, 1, 0))) * w / 2
    for q in (-1, 1): tube('wood', P + s * q, .035, C_['rope'], 6); tube('wood', P + s * q * 1.2 + V3(0, .95, 0) - V3(0, .25, 0) * np.sin(np.pi * t), .025, C_['rope'], 5)
    n = int(np.linalg.norm(b - a) / .42)
    for k in range(1, n):
        if r.random() < .16: continue
        u = k / n; p = a + (b - a) * u - V3(0, 4 * sag * u * (1 - u), 0); hang = False; cbox('wood', p + V3(0, .04, 0) - (V3(0, .3, 0) if hang else 0), (.14, .022, w / 2 + .12), frame(b - a + V3(0, -4 * sag * (1 - 2 * u), 0)) @ axes(r.normal() * 4, 0, 60 if hang else r.normal() * 3), shade(GREY[r.integers(4)], r), .01, .004, 0, r)
def birds():
    for x, y, z in ((1, 27, -44), (-1.5, 25.4, -42), (3, 30.5, -50), (-5, 28, -55), (12.5, 27.5, -46), (-3.2, 22.5, -40)):
        a = r.uniform(0, 6.28); d, s = V3(np.cos(a), .1, np.sin(a)), V3(-np.sin(a), 0, np.cos(a)); c = V3(x, y, z)
        for q in (-1, 1): loft('cloth', np.stack([np.stack([c + d * .12, c - d * .12]), np.stack([c + s * q * .4 + d * .08 + V3(0, .16, 0), c + s * q * .4 - d * .1 + V3(0, .16, 0)]), np.stack([c + s * q * .85 - d * .06 + V3(0, .02, 0), c + s * q * .85 - d * .1 + V3(0, .02, 0)])]), lin('b9beb8'))
        tube('cloth', [c - d * .28, c, c + d * .24], [.03, .07, .02], lin('b9beb8'), 6)
def far():
    for x, z, w, d, h, t in ((-70, -170, 9, 7, 26, 3), (-52, -190, 7, 7, 38, -4), (-100, -150, 12, 8, 17, 0), (60, -210, 9, 8, 30, 5), (95, -190, 12, 9, 20, -2), (-20, -230, 8, 8, 33, 2), (30, -250, 11, 8, 44, -3)):      # what stood here before
        with part((x, 0, z), t, r.normal() * 3):
            for k in range(int(h / 3.4)): m = 1 - .5 * (r.random() if k > h / 3.4 - 3 else 0); cbox('stone', V3(x - w * (1 - m) / 2, k * 3.4, z), (w * m / 2, .3, d / 2), None, C_['stone'], .05); [cbox('stone', V3(x + a * w * .42 * m, k * 3.4 + 1.7, z + b * d * .42), (.35, 1.7, .35), None, C_['stone2'], .04) for a in (-1, 0, 1) for b in (-1, 1) if r.random() < .9]; r.random() < .6 and cbox('stone', V3(x, k * 3.4 + 1.6, z), (w * .4, 1.5, d * .3), None, C_['dark'], .04)
#               x     z     W    D   yaw seed deep  up   tip roll down
old_house(-13.5, -23.5, 9.0, 7.4, 100, 3, 3.0, 2.8, 4.0, -4.0)
old_house(13.8, -21.0, 8.4, 7.0, 262, 7, 3.3, 2.6, -4.5, 3.5)
old_house(-15.5, -41.0, 9.4, 7.6, 172, 6, 2.6, 2.7, 0, 2.5)
old_house(20.5, -34.5, 8.6, 7.2, 200, 10, 3.0, 2.6, 3, 0)
old_house(-1.5, -33.0, 7.6, 6.4, 152, 9, 3.2, 2.4, 9, 7, 2.3)                     # gone over: only its roof is left
old_house(-6.5, -58.0, 8.2, 7.0, 190, 4, 2.8, 2.6, -2, 0)
old_house(-28.0, -56.0, 9.0, 7.0, 150, 5, 3.0, 2.6, 2, 0); old_house(22.0, -66.0, 9.0, 7.0, 215, 12, 3.0, 2.6, 0, 3); old_house(-17.0, -76.0, 8.6, 7.0, 170, 13, 3.4, 2.6, 4, 0); old_house(4.0, -84.0, 9.0, 7.0, 200, 14, 2.6, 2.6); old_house(-40.0, -84.0, 9.0, 7.6, 160, 15, 3.0, 2.6)
shack(9.4, -10.6, 5.4, 4.6, 80, 1, -2, 1.5, 1.5, TAR, True, ((2, .5, .15, .8, .9), (1, .4, .1, .8, .9)), 3, 4)
shack(-9.0, -31.5, 4.4, 4.0, 95, 2, -2, 3.6, 1.5, TAR, False, ((2, .5, 1.6, .9, 1.1), (3, .5, 1.6, .9, 1.1), (0, .5, 1.5, .9, 1.1)), -4, 2)
shack(14.6, -29.0, 4.2, 4.0, 190, 3, -2, 5.0, 1.6, GREY, True, ((0, .5, 2.4, .9, 1.2), (3, .5, 2.2, .8, 1.), (2, .5, 2.4, .8, 1.)), 3, -2)
shack(-19.5, -32.0, 5.0, 4.4, 170, 4, -2, 4.8, 1.7, GREY, True, ((0, .5, 2.6, .9, 1.2), (3, .5, 2.6, .8, 1.)), 0, -3)
shack(27.0, -47.0, 6.0, 4.6, 200, 5, -2, 2.6, 1.7, TAR, False, ((0, .5, .8, .9, 1.1),), -5, 3); shack(-3.0, -70.0, 5.0, 4.4, 175, 6, -2, 4.2, 1.7, TAR, True, ((0, .5, 2.2, .9, 1.2),), 3, -2)
tower(); pier(); post_ = near_roof(); birds(); far()
catwalk(post_ - V3(0, 1.2, 0), V3(7.9, 3.3, -12.6), 1.0, r)
catwalk(V3(-9.2, 4.2, -26.0), V3(-7.6, 4.3, -29.6), .2, r); catwalk(V3(12.6, 4.6, -24.4), V3(13.6, 4.8, -27.2), .15, r)
put(lambda: boat(0, 0, 0, 1), 4.3, -.14, -15.2, 158, 0, 3); rope(V3(6.4, .75, -14.6), V3(8.2, 3.4, -11.2), .35, .022)
put(lambda: boat(0, 0, 0, 2, 5.4, 1.8), -5.4, -.1, -26.4, 40, 0, -4); put(lambda: boat(0, 0, 0, 3, oars=False), 1.6, -.42, -41.0, 200, -4, 24)
put(lambda: boat(0, 0, 0, 4, 5.2, 1.7, .66, oars=False), .15, -.12, -1.0, -88, 0, 0)
scene('sundays-town', eye=(0, 1.55, 1), at=(2.3, 8.6, -40), fov=47, water=0, tide=1.5, sun=(-24, 232, 0), energy=2.5, colour='ffdcb0', haze=(.86, .72, .52, .5),
      air=AIR, shafts=[(-4, 0, -30, 4), (9, 0, -38, 5), (0, 0, -46, 4)])
