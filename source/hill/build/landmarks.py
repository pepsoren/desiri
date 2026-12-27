"""What stands on the bare hill: stairs, bridges, gates, the landmarks, the trees, the rocks under the edge. What a body can come near is touched just as it is drawn."""
from layout import *; import shapely
from walls import over_steps, C_, shade, W3, crag, NEAR, REACH, blocks, Run, on, tri2
from houses import Loc, Face, bm, wood, window, low_arch, voussoirs, lamp, rope, SP, roof, stones, crown, levels
from places import Y, gh, chain, rivets, _boxpts, tread, casts, hoop, ivy, frond
def box_body(c, h, R=np.eye(3), off=.025): bag.hull(_boxpts(np.asarray(c, float), V3(*h) - off, R))
def post(a, b, w, d, r, up=(0, 1, 0), mat='wood', col=None, solid=True): beam(mat, a, b, w, d, wood(r) if col is None else col, .025, 0., up, solid=solid, r=r)
def round_body(x, y, z0, z1, rad, n=16, rad1=None): a = np.arange(n) * 2 * np.pi / n; bag.hull([V3(x + np.cos(q) * w, Y(z), y + np.sin(q) * w) for q in a for z, w in ((z0, rad), (z1, rad1 or rad))])
# ---- ways
def stairs(r):
    """steps on the slope one walks: never more than a hand's breadth above or below it"""
    for i_, (a2, b2, d, n_, L_, f, w, cr) in enumerate(STEPS):
        pal = [C_['pale'], C_['bone'], C_['pale']] if i_ == 4 else SP; z0, z1 = float(f(a2[None])[0]), float(f(b2[None])[0]); n = int(np.ceil((z1 - z0) / .155)); B = frame((d[0], 0, d[1])); s = V3(B[0, 2], B[2, 2])
        for k in range(n):
            m = a2 + d * L_ * (k + .5) / n; z = float(f(m[None])[0]); xs = [-w / 2]
            while xs[-1] < w / 2 - .9: xs.append(xs[-1] + r.uniform(.9, 1.7))
            xs[0], xs[-1] = -w / 2 - .06, w / 2 + .06
            for x0, x1 in zip(xs, xs[1:]): c = m + s * (x0 + x1) / 2; z = float(f(c[None])[0]); sum(over_steps((c + d * L_ / n * u + s * (x1 - x0) * v)[None]) for u in (-.45, 0, .45) for v in (-.45, 0, .45)) >= 5 or cbox('stone', V3(c[0], Y(z) - .2, c[1]) + (k == 0) * .021 * V3(d[0], 0, d[1]), (L_ / n / 2 + .02, .2, (x1 - x0) / 2 - .006), B, shade(pal[r.integers(len(pal))], r, .09), .022, 0, 0, r)
def bridges(r):
    for p, q, f, w in BRIDGES:
        L_ = np.hypot(*(q - p)); d = 0; m = V3(-f.d[1], f.d[0]); at = lambda t: float(f((p + f.d * t)[None])[0])
        while d < L_ - .05:
            pw = min(r.uniform(.2, .3), L_ - d); a, b = W3(p + f.d * (d + .008), at(d)), W3(p + f.d * (d + pw - .008), at(d + pw)); c = (a + b) / 2; cbox('wood', c + V3(0, .022 - .03 + r.uniform(0, .008), 0), (np.linalg.norm(b - a) / 2, .03, w / 2 - .01), frame(b - a), wood(r), .012, 0, 0, r); d += pw
        for o in (-w * .34, w * .34):                         # beams underneath, struts down to the rock
            t = np.linspace(.3, L_ - .3, 12); deep = lambda a: .1 + .26 * abs(2 * a / L_ - 1) ** 1.6; [post(W3(p + f.d * a + m * o, at(a) - .29 - deep((a + b) / 2) / 2), W3(p + f.d * b + m * o, at(b) - .29 - deep((a + b) / 2) / 2), .2, deep((a + b) / 2), r) for a, b in zip(t, t[1:])]      # deep at the banks, shallow over the cart and who rides on it
            for t0, e in ((.35, 1), (L_ - .35, -1)):
                if any((P.height(*(p + f.d * (t0 + e * s) + m * o), at(t0) - 1) or -9) > at(t0) - 4 for s in (.3, .8, 1.3)): continue      # something stands under it already
                if any(q.distance(G.Point(p + f.d * (t0 + e * .4) + m * o)) < 1.1 for q, *_ in BUTT): continue      # a buttress holds the bank up here
                foot_ = next((s for s in np.arange(-.6, 1.2, .1) if all(P.within(*(p + f.d * (t0 - e * s) + m * o), at(t0) - 1.925 - .34 * s + z) for z in (-.15, .15))), .3) + .25; post(W3(p + f.d * (t0 + e * 1.3) + m * o, at(t0 + e * 1.3) - .5), W3(p + f.d * (t0 - e * foot_) + m * o, at(t0) - 1.925 - .34 * foot_), .2, .2, r)      # till it is well in the wall
        for sg in (-1, 1):                                    # posts and three rails: one sees the cart below; no gap a body fits through
            o = m * sg * (w / 2 + .08); fr = frame((f.d[0], 0, f.d[1])); t = np.linspace(0, L_, 13)
            for u in np.linspace(.12, L_ - .12, 9): cbox('wood', W3(p + f.d * u + o, at(u)) + V3(0, .40, 0), (.07, .70, .07), fr, wood(r), .02, 0, 0, r, solid=True)
            for a, b in zip(t, t[1:]):
                P_, Q_ = p + f.d * a + o, p + f.d * b + o; k = wood(r); [beam('wood', W3(P_, at(a) + z), W3(Q_, at(b) + z), .10, h_, wood(r), .02, 0, solid=True, r=r) for z, h_ in ((.12, .22), (.60, .15))]; beam('wood', W3(P_ - f.d * .02, at(a) + RAIL - .035), W3(Q_ + f.d * .02, at(b) + RAIL - .035), .24, .08, wood(r), .02, 0, solid=True, r=r)
                [beam('wood', W3(P_ - o * .0, at(a) - .15), W3(Q_ - o * .0, at(b) - .15), .10, .3, wood(r), .02, 0, solid=True, r=r)]      # the deck's edge
# ---- the old town
def towngates(r):
    for i, (x, y, g, span, h, b) in enumerate(GATES2):
        L = Loc((x, y), rot(g)); z = b + h
        for s in (-1, 1):
            u = s * span / 2; cbox('stone', L(u, 0, z + (.95 if i else .72)), (1.05, .16, 1.25), L.ax(), C_['stone'], .06, .01, 0, r); i == 0 and s == -1 and cbox('stone', L(u - .35, .35, z + .70), (1.4, .16, 1.6), L.ax(), C_['stone'], .06, .01, 0, r, solid=True); cbox('stone', L(u, 0, z + 1.4), (.92, .32, 1.12), L.ax(), shade(SP[1], r), .08, .02, .2, r, solid=True) if i else None; post(L(s * (span / 2 - .9), 0, z - 3), L(s * (span / 2 - 2.4), 0, z - 1.4), .3, .34, r)
            round_top = [L(u + a, c, q) for a in (-1., 1.) for c in (-1.2, 1.2) for q in ((z + .8, z + 1.1) if i else (z + .57, z + .87))]; bag.hull(round_top)
        for u in (-1.6, 1.9): [cbox('metal', L(u, v, z - .75), (.3, .8, .04), L.ax(), C_['rust'], .02) for v in (-.86, .86)]; cbox('metal', L(u, 0, z - 1.52), (.3, .04, .9), L.ax(), C_['rust'], .02); rivets([L(u + a, -.9, z - .75 + c) for a in (-.2, .2) for c in (-.6, 0, .6)], -L.V, .05)
        chain(L(-3.0, -.9, z - .2), L(-.4, -.9, z - .4), 1.0, .12); ivy(L(span / 2 - 1.6, -.84, z + .1), -L.V, 2.4, 1.8, r); ivy(L(-span / 2 + 1.8, .84, z + .1), L.V, 2.0, 1.4, r)
def well(r):
    x, y = YARD
    for u in (-1, 1): p = V3(x + u * 2.08, Y(3 + RAIL), y); post(p - V3(0, .1, 0), p + V3(0, 2.4, 0), .22, .22, r)
    post(V3(x - 2.5, Y(6.55), y), V3(x + 2.5, Y(6.55), y), .22, .26, r); tube('wood', [V3(x - .6, Y(6.25), y), V3(x + .6, Y(6.25), y)], .15, C_['rope'], 8); bag.hull([V3(x + u, Y(6.25) + .15 * np.sin(q), y + .15 * np.cos(q)) for u in (-.6, .6) for q in np.arange(8) * np.pi / 4]); L = Loc((x, y), np.eye(2)); tl = [C_['slate'], C_['roof3'], C_['slate']]; roof(L, 4.6, 2.6, 6.75, .9, r, tl, 0, .35, walls=False); rope(V3(x, Y(6.2), y), V3(x, Y(5.75), y), 0, .03); lathe('wood', V3(x, Y(5.35), y), [(0, 0), (.17, 0), (.22, .38), (.19, .38), (0, .3)], C_['timber2'], None, 9); round_body(x, y, 5.35, 5.73, .2, 9)
# ---- the terrace
def observatory(r):
    arc = lambda a, q: V3(q * np.cos(np.radians(a)), 0, q * np.sin(np.radians(a))); rad = 13.6
    for a0, a1, wins in DRUM:
        a = a0 + 1.                                           # the top is broken: courses missing towards the ends
        while a < a1 - 1:
            s = min(r.uniform(3.6, 6), a1 - a); m = a + s / 2; k = int(round(2.1 * np.clip(1.1 + np.sin(m * .31) + .4 * np.sin(m * 1.1), 0, 2))) if min(m - a0, a1 - m) > 4 else 0; R = np.stack([arc(m + 90, 1), V3(0, 1, 0), -arc(m, 1)], 1)
            for j in range(k): cbox('stone', arc(m, rad) + V3(0, Y(15.6 + .35 + .7 * j), 0), (np.radians(s) * rad / 2 - .012, .34, .74), R, shade(SP[r.integers(4)], r), .07, .02, 0, r)
            if k: box_body(arc(m, rad) + V3(0, Y(15.6 + .35 * k), 0), (np.radians(s) * rad / 2, .35 * k, .74), R)
            a += s
        for w in wins:
            for sg in (-1, 1): cbox('stone', arc(w, rad + sg * .72) + V3(0, Y(14.5), 0), (1.25, .24, .12), np.stack([arc(w + 90, 1), V3(0, 1, 0), -arc(w, 1)], 1), C_['stone'], .05, .01, 0, r)
            Fw = Face(arc(w, rad), arc(w + 90, 1), arc(w, 1))
            if w in (196, 273): [bm(Fw.p(-.8, 13.1 + q, .1), Fw.p(.8, 13.1 + q + g_, .1), .07, .24, r) for q, g_ in ((.15, .1), (.7, .2))]
        for a in np.arange(a0 + 3, a1 - 2, 5.): r.random() < .5 and ivy(arc(a, rad + .76) + V3(0, Y(15.65), 0), arc(a, 1), 1.8, 1.8, r)
    p1 = hoop(0, 0, 12.4, 32, 14.5, 22, .9, .62, r, (8, 322)); p2 = hoop(0, 0, 10.6, -40, 21, 15, .78, .55, r, (-20, 262), 'bronze2')
    for t, a in ((205, 185), (240, 262)): q = p1(np.radians(t)); w = V3(13.6 * np.cos(np.radians(a)), Y(15.2), 13.6 * np.sin(np.radians(a))); m = (q + w) / 2 + V3(0, .8, 0); [beam('metal', x, y_, .34, .5, C_['rust'], .05, solid=True) for x, y_ in ((w - V3(0, 1.4, 0), m), (m, q))]; rivets([m + V3(0, .3, 0)], V3(0, 1, 0), .12)
    q = p1(np.radians(140)); c = V3(q[0], 0, q[2]); u = unit(c); s = V3(-u[2], 0, u[0])                       # timbers hold one end up
    for o in (s * 2.0 + u * .8, s * -2.0 + u * .8): a = c + o; h = P.height(a[0], a[2], 12); post(V3(a[0], Y(h) - .3, a[2]), q - V3(0, .5, 0) + o * .06, .34, .34, r)
    for z in (.42, .7): a, b = [(c + e * s * 2.0 + u * .8) * [1, 0, 1] for e in (-1, 1)]; h = Y(P.height(a[0], a[2], 12)); T = q - V3(0, .5, 0); post(V3(a[0], h, a[2]) + (T - V3(a[0], h, a[2])) * z, V3(b[0], h, b[2]) + (T - V3(b[0], h, b[2])) * z, .22, .2, r)
    q2 = p2(np.radians(100)); chain(q2, q2 - V3(0, 2.6, 0), 0, .13); cbox('metal', q2 - V3(0, 2.8, 0), (.2, .24, .1), None, C_['rust'], .05)
SCOPE = (V3(-23.6, TOP + 2.2, -2.6), V3(-15.0, TOP + RAIL + 1.5, -9.2))      # so high that nobody gets on it
def stack(foot, half, tall, R, r, course=.55):
    """a pier of dressed stones, one or two to a course"""
    n = max(1, int(round(tall / course))); a, b = half
    for k in range(n):
        y = foot + V3(0, tall * (k + .5) / n, 0); g = .02 * (k % 2); bits = [(0, 0, a - g, b - g)] if k % 3 == 1 else [(0, e * b / 2, a - g, b / 2 - .006 - g / 2) for e in (-1, 1)] if (k + (a > b)) % 2 == 0 else [(e * a / 2, 0, a / 2 - .006 - g / 2, b - g) for e in (-1, 1)]
        [cbox('stone', y + R @ V3(u, 0, v), (c, tall / n / 2 - .005, d_), R, shade(SP[r.integers(4)], r), .035, .004, 0, r) for u, v, c, d_ in bits]
    cbox('wood', foot + V3(0, tall / 2, 0), (a - .05, tall / 2 - .02, b - .05), R, C_['black'], .01); box_body(foot + V3(0, tall / 2, 0), (a, tall / 2, b), R)
@casts
def telescope(r):
    """it fell across the terrace and lies with its thin end on the wall beside the road"""
    a, b = [V3(q[0], Y(q[1]), q[2]) for q in SCOPE]; d = unit(b - a); R0 = frame(d); R = np.stack([R0[:, 1], R0[:, 0], -R0[:, 2]], 1); L_ = np.linalg.norm(b - a) + .9
    seg = [(1.36, .12, 'iron'), (1.36, 2.9, 'brass'), (1.08, 3.0, 'iron'), (1.08, 5.7, 'brass'), (.82, 5.8, 'iron'), (.82, 8.4, 'brass'), (.60, 8.5, 'iron'), (.60, L_, 'iron')]
    for (r0, h0, k), (r1, h1, _) in zip(seg, seg[1:]): lathe('metal', a, [(r0, h0), (r1, h1)], C_[k] * (.8 if k == 'iron' else 1), R, 26)
    lathe('metal', a, [(.60, L_), (.44, L_), (.44, L_ - .04), (0, L_ - .04)], C_['iron'], R, 26); [lathe('metal', a, [(r0, h - .16), (r0 + .04, h - .10), (r0 + .04, h + .10), (r0, h + .16)], C_['brass'], R, 26) for r0, h in ((1.36, 2.72), (1.08, 5.52), (.82, 8.22))]
    lathe('metal', a, [(1.18, .10), (1.18, -.10), (1.23, -.16), (1.38, -.16), (1.42, -.10), (1.42, .24), (1.36, .30)], C_['brass'], R, 26); lathe('metal', a, [(0, -.10), (1.19, -.06)], C_['glass'] * .5, R, 26)        # the great lens, whole, with cracks in it
    e1, e2 = R[:, 0], R[:, 2]; o = a - d * .0
    for q in (.5, 1.7, 2.9, 3.7, 5.2): t = [.0, .45, .8, 1.17]; w = [q, q + .12, q - .08, q + .06]; pts = [o + d * (-.118 + .034 * k) + (e1 * np.cos(v) + e2 * np.sin(v)) * k for k, v in zip(t, w)]; tube('plain', pts, [.02, .016, .014, .006], C_['black'], 4)
    for r0, h0, h1 in ((1.40, -.13, 2.9), (1.10, 2.9, 5.7), (.84, 5.7, 8.4), (.61, 8.4, L_)): bag.hull([a + R @ V3(np.cos(w) * r0, h, np.sin(w) * r0) for w in np.arange(18) * np.pi / 9 for h in (h0, h1)])
    e_ = b + d * .1; h = Y(TOP + RAIL); rr = .6; top = e_[1] - rr / np.hypot(d[0], d[2]) + .10; B_ = axes(np.degrees(np.arctan2(d[2], d[0]))); stack(V3(e_[0], h - .02, e_[2]), (.5, .5), top - h + .02, B_, r)      # a pier on the wall under its thin end
    for t in (1.2, 4.3, 7.4):                                 # three piers it came to rest on
        m = a + d * t; rr = 1.36 if t < 2.9 else 1.08 if t < 5.7 else .82; top = m[1] - rr / d[[0, 2]].dot(d[[0, 2]]) ** .5 + .12; h = Y(TOP); stack(V3(m[0], h - .05, m[2]), (.55, .75), top - h + .05, B_, r)
def temple(r):
    for (x, y), H_ in zip(PILLARS, PILLAR_H):
        z = Y(TOP); lathe('stone', V3(x, z, y), [(0, -.06), (.64, -.06), (.64, .24), (.62, .3), (.58, .36)], shade(C_['stone'], r), None, 18); q = .36
        lathe('stone', V3(x, z, y), [(.55, .2), (.55, H_ - .05)], C_['seam'], None, 18)      # a dark core: no light through the hair between two staves
        while q < H_ - .01: l = r.uniform(.6, .95); l = H_ - q if H_ - q - l < .3 else l; lathe('stone', V3(x, z, y), [(.57, q), (.60, q + .03), (.60, q + l - .03), (.57, q + l)], shade(SP[r.integers(4)], r), None, 18); q += l
        if H_ > 4: lathe('stone', V3(x, z, y), [(.57, q), (.75, q + .15), (.88, q + .28), (.88, q + .5), (0, q + .5)], shade(C_['stone'], r), None, 18); round_body(x, y, TOP + q + .28, TOP + q + .5, .88)
        else: lathe('stone', V3(x, z, y), [(.57, q), (.40, q + .03), (0, q + .03)], shade(C_['stone2'], r), None, 18)
DOME = (-19.6, 1.1)
def dome(r):
    """a small dome of iron and glass, some panes gone, over a round stone base"""
    x, y = DOME; h = TOP; lathe('stone', V3(x, Y(h), y), [(2.066, 0), (2.066, 1.5), (2.106, 1.5), (2.106, 1.87), (1.6, 1.87)], C_['seam'], None, 28); lathe('metal', V3(x, Y(h) + 1.88, y), [(1.6 * np.cos(e), 1.6 * np.sin(e)) for e in np.linspace(0, 1.57, 7)], C_['black'], None, 18); round_body(x, y, h, h + 1.9, 2.10, 24); pt = lambda w, e, q=1.96: V3(x + np.cos(w) * q * np.cos(e), Y(h) + 1.88 + q * np.sin(e), y + np.sin(w) * q * np.cos(e)); lv = (0, .5, .95, 1.36)
    for k in range(4):                                        # its foot is built of curved stones, a coping over them
        z0, z1 = (0, .52, 1.02, 1.5, 1.9)[k:k + 2]; q = r.uniform(0, 1); n = 9 + k % 2; top_ = k == 3
        for j in range(n): a0, a1 = [360 * (j + e + q) / n + s_ for e, s_ in ((0, .22), (1, -.22))]; R1 = 2.12 if top_ else 2.08; lathe('stone', V3(x, Y(h), y), [(R1 - .2, z0 + .005), (R1 - .03, z0 + .008), (R1, z0 + .035), (R1, z1 - .035), (R1 - .03, z1 - .008), (1.7 if top_ else R1 - .2, z1 - .005)], shade(SP[r.integers(4)], r), None, 5, a0, a1)
    bag.hull([pt(w * np.pi / 6, e, 1.94) for w in range(12) for e in lv + (1.5,)]); [tube('metal', [pt(k * np.pi / 6, e) for e in lv + (1.5,)], .05, C_['bronze2'], 5) for k in range(12)]; [tube('metal', [pt(w * np.pi / 6, e) for w in range(12)], .045, C_['bronze2'], 5, closed=True) for e in lv]
    for k in range(12):
        for e0, e1 in zip(lv, lv[1:] + (1.56,)):
            V = np.array([pt(w, e, 1.93) for w, e in ((k * np.pi / 6, e0), ((k + 1) * np.pi / 6, e0), ((k + 1) * np.pi / 6, e1), (k * np.pi / 6, e1))]); n = unit(V.mean(0) - V3(x, Y(h) + 1.88, y)); F = np.array([(0, 1, 2), (0, 2, 3)]); gone = r.random() < .3; bag.add('metal', V, np.tile(n, (4, 1)), C_['black'] * 1.2 if gone else C_['glass'] * r.uniform(.45, .7), F, False)
# ---- quarry and yard
@casts
def crane(r):
    """a braced timber tower on a boarded foot, a jib, a block hanging"""
    x, y = -58.4, 11.7; g = 12; L = Loc((x, y), rot(g)); b = 3.2; H_ = 14.2; S0 = 5.5; A_ = L.ax(); w = 1.7
    for z in np.arange(b + .13, b + S0, .26):                 # closed with boards from the ground to its platform
        for u, v, a, c in ((0, -1, 1, 0), (0, 1, 1, 0), (-1, 0, 0, 1), (1, 0, 0, 1)): cbox('wood', L(u * w, v * w, z), (w if a else .04, .125, .04 if a else w), A_, wood(r), .012, 0, 0, r)
    box_body(L(0, 0, b + S0 / 2), (w + .08, S0 / 2, w + .08), A_); [cbox('wood', L(u * 1.62, v * 1.62, b + S0 / 2), (.16, S0 / 2, .16), A_, wood(r), .02, 0, 0, r) for u in (-1, 1) for v in (-1, 1)]
    for u, v in ((0, -1), (0, 1), (-1, 0), (1, 0)):           # a frame laid on the boards
        N_ = L.U * u + L.V * v; T_ = L.U * abs(v) + L.V * abs(u); q = L(u * (w + .045), v * (w + .045), 0)
        for z in (.14, 2.75, S0 - .14): bm(q + V3(0, b + z, 0) - T_ * 1.5, q + V3(0, b + z, 0) + T_ * 1.5, .06, .24, r, up=V3(0, 1, 0))
        for z0, z1 in ((.3, 2.6), (2.9, S0 - .3)): bm(q + V3(0, b + z0, 0) - T_ * 1.42, q + V3(0, b + z1, 0) + T_ * 1.42, .05, .2, r, up=np.cross(N_, T_))
    z = b + S0 + .06; box_body(L(0, 0, z), (2.3, .06, 2.3), A_); cbox('wood', L(0, 0, z - .02), (2.26, .03, 2.26), A_, C_['timber3'], .01); [cbox('wood', L(-2.3 + (k_ + .5) * .3067, 0, z + .01), (.15, .05, 2.3), A_, wood(r), .015, 0, 0, r) for k_ in range(15)]
    for u, v in ((-2.2, -2.2), (2.2, -2.2), (2.2, 2.2), (-2.2, 2.2), (0, -2.2), (0, 2.2), (2.2, 0), (-2.2, 0)): bm(L(u, v, z), L(u, v, z + 1.12), .12, .12, r); bm(L(u, v, z - .1), L(u * .76, v * .76, z - 1.2), .16, .16, r)
    for a, c in (((-2.2, -2.2), (2.2, -2.2)), ((2.2, 2.2), (-2.2, 2.2)), ((-2.2, 2.2), (-2.2, -2.2)), ((2.2, -2.2), (2.2, 2.2))): [bm(L(*a, z + q), L(*c, z + q), .07, .14, r) for q in (.3, .68, 1.06)]; cbox('wood', L(*((np.array(a) + c) / 2), z + .55), (2.2 if a[0] != c[0] else .025, .5, .025 if a[0] != c[0] else 2.2), A_, C_['timber3'] * 1.15, .01); m_ = (np.array(a) + c) / 2; box_body(L(*m_, z + .56), (2.26 if a[0] != c[0] else .07, .56, .07 if a[0] != c[0] else 2.26), A_)
    k = lambda q: 1.3 - .06 * q                               # the mast stands on it
    for u in (-1, 1):
        for v in (-1, 1): post(L(u * k(0), v * k(0), z), L(u * k(8.0), v * k(8.0), b + H_ - .5), .3, .3, r)
    lv = (2.45, 5.0, 7.6)
    for q0, q1 in zip(lv, lv[1:] + (None,)):
        for a, c in (((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))):
            P_ = lambda e, q: L(e[0] * k(q), e[1] * k(q), z + q); bm(P_(a, q0), P_(c, q0), .2, .24, r)
            if q1: bm(P_(a, q0), P_(c, q1), .13, .2, r); bm(P_(c, q0), P_(a, q1), .13, .2, r)
    z = b + H_ - .6; bm(L(-5.2, -.45, z), L(13.4, -.32, z + 1.2), .26, .42, r); bm(L(-5.2, .45, z), L(13.4, .32, z + 1.2), .26, .42, r); bm(L(0, 0, z - 1), L(0, 0, z + 3.2), .34, .34, r)
    for u in np.arange(-4.4, 13, 1.5): bm(L(u, -.45, z + .06 * u + .2), L(u, .45, z + .06 * u + .2), .16, .18, r)
    for u, zz in ((12.6, 1.2), (7, .6), (-4.8, 0)): rope(L(0, 0, z + 3.1), L(u, 0, z + zz + .2), .12, .04)
    c = L(-4.4, 0, z - 1.6); cbox('wood', c, (1.0, .95, 1.0), L.ax(), C_['timber3'] * 1.1, .04); [cbox('wood', c + L.ax() @ V3(0, q, s * 1.02), (1.05, .1, .05), L.ax(), wood(r), .02) for q in (-.6, 0, .6) for s in (-1, 1)]; rope(L(-4.4, 0, z), L(-4.4, 0, z - .7), 0, .05)
    e = L(12.6, 0, z + 1.1); f = V3(e[0], Y(8.6), e[2]); lathe('metal', e - V3(0, .5, 0), [(0, -.08), (.3, -.08), (.34, 0), (.3, .08), (0, .08)], C_['iron'], axes(g) @ axes(0, 0, 90), 14); round_body(e[0], e[2], f[1] + 2 + OFF, e[1] - .6 + OFF, .06, 6); chain(e - V3(0, .6, 0), f + V3(0, 2.0, 0), 0, .14); [bag.hull([m + o_ * .05 for m in (f + V3(0, 2.0, 0), f + L.ax() @ axes(9, 3) @ V3(s, .8, q * .8)) for o_ in np.r_[np.eye(3), -np.eye(3)]]) for s in (-1, 1) for q in (-1, 1)]; BB = L.ax() @ axes(9, 3); cbox('stone', f, (1.0, .9, .85), BB, C_['pale'], .06, 0, 0, r); [chain(f + V3(0, 2.0, 0), f + BB @ V3(s * 1.0, .8, q * .8), .02, .1) for s in (-1, 1) for q in (-1, 1)]; box_body(f, (1, .9, .85), BB)
def yard(r):
    """the crew's yard: teeth on the round wall, timber gates, three sheds"""
    c = V3(*BASE); arc = lambda a, q: V3(c[0] + q * np.cos(np.radians(a)), 0, c[1] + q * np.sin(np.radians(a)))
    for a0, a1 in ((-91 + hg, -8 - hg), (-8 + hg, 269 - hg)):
        for a in np.arange(a0 + 2.5, a1 - 1, 6.2):
            if r.random() < .15: continue
            R = np.stack([arc(a + 90, 1) - arc(a + 90, 0), V3(0, 1, 0), -(arc(a, 1) - arc(a, 0))], 1); h_ = r.uniform(.32, .42); cbox('stone', arc(a, 11) + V3(0, Y(5 + h_), 0), (.62, h_, .6), R, shade(SP[r.integers(4)], r), .06, .01, 0, r); box_body(arc(a, 11) + V3(0, Y(5 + h_), 0), (.62, h_, .6), R)
        for a in np.arange(a0 + 5, a1, 11): r.random() < .4 and ivy(arc(a, 10.28) + V3(0, Y(5.05), 0), -(arc(a, 1) - arc(a, 0)), 1.8, 1.8, r)
    for a, n in ((60, 0), (118, 1), (195, 2)):
        t = np.radians(a); L = Loc(c + 8.5 * np.array([np.cos(t), np.sin(t)]), rot(a - 90)); w = 4.6
        for u in (-w/2, w/2): post(L(u, -1.6, -.1), L(u, -1.6, 2.7), .22, .22, r, up=L.V); bm(L(u, -1.6, 2.25), L(u * .72, -1.6, 2.7), .12, .12, r)
        for u in (-w/2, 0, w/2): bm(L(u, -1.9, 2.65), L(u, 1.8, 3.5), .16, .2, r)
        bm(L(-w/2 - .2, -1.6, 2.7), L(w/2 + .2, -1.6, 2.7), .2, .22, r); bm(L(-w/2 - .2, 1.7, 3.35), L(w/2 + .2, 1.7, 3.35), .2, .22, r)
        for k in range(17): u = -w/2 - .25 + k * (w + .5) / 16; tube('metal', [L(u, -2.1, 2.74 + .02 * (k % 2)), L(u, 1.8, 3.62 + .02 * (k % 2))], .16, [C_['rust'], C_['iron'], C_['rust'] * .8][(k // 5 + n) % 3], 6) if n != 1 else cbox('wood', L(u, -.15, 3.2), (.155, .035, 2.05), np.stack([L.U, *(lambda d: (np.cross(d, L.U), d))(unit(L(0, 1.9, 3.6) - L(0, -2.1, 2.74)))], 1), wood(r), .015, .012, 0, r)
        bag.hull([L(u, v, z) for u in (-w/2 - .36, w/2 + .36) for k in (.045 if n == 1 else .12,) for v, z in ((-2.1, 2.74 - k), (-2.1, 2.76 + k), (1.8, 3.62 - k), (1.8, 3.64 + k))])
        lamp(L(.9, 1.2, 2.55), r)
    for a in GATES:
        t = np.radians(a); L = Loc(c + 11 * np.array([np.cos(t), np.sin(t)]), rot(a + 90))
        for s in (-1, 1): post(L(s * 4.35, 0, -.2), L(s * 4.35, 0, 5.9), .5, .5, r, up=L.V); [cbox('metal', L(s * 4.35, 0, q), (.28, .09, .28), L.ax(), C_['rust'], .02) for q in (.5, 2.6, 4.7)]; bm(L(s * 4.3, 0, 3.9), L(s * 2.9, 0, 5.35), .26, .3, r)
        post(L(-5.2, 0, 5.6), L(5.2, 0, 5.6), .46, .5, r); post(L(-4.9, .1, 6.25), L(4.9, .1, 6.1), .3, .3, r); chain(L(-2.2, 0, 5.4), L(2.2, 0, 5.4), .7, .14); [cbox('wood', L(q, -.3, 5.55), (.35, .42 + .1 * (k % 2), .05), L.ax() @ axes(0, r.normal() * 4), wood(r), .02, .02, 0, r) for k, q in enumerate((-.75, 0, .75))]
def tower(r):
    x, y, rad = TOWER; t = 10; c = V3(x, 0, y); lathe('stone', c + V3(0, Y(t), 0), [(rad * .97, -.1), (rad + .28, .12), (rad + .28, .4), (rad, .46)], C_['stone'], None, 24); n = 9
    for k_ in ('roof', 'plain', 'metal'): SIDE[k_] = k_ + '@w'      # the west's tower has its roof, the east's lost it
    for j in range(n):                                        # a cone of tiles
        q0, q1 = (rad + .55) * (1 - j / n), (rad + .55) * (1 - (j + 1) / n); z0, z1 = .3 + 3.0 * j / n, .3 + 3.0 * (j + 1) / n; m = max(6, int(2 * np.pi * q0 / .42))
        for k in range(m):
            if r.random() < .03 or (1 < j < 5 and 3 < k * 30 / m < 8): continue
            a = 2 * np.pi * (k + .5 * (j % 2)) / m; d = V3(np.cos(a), 0, np.sin(a)); w = np.pi * q0 / m; p0, p1 = c + d * (q0 + .05) + V3(0, Y(t + z0), 0), c + d * max(q1 - .1, 0) + V3(0, Y(t + z1) + .02, 0); cbox('roof', (p0 + p1) / 2, (np.linalg.norm(p1 - p0) / 2, .05, w * .97), frame(p1 - p0), shade(C_[['roof2', 'roof3', 'roof'][r.integers(3)]], r), .03, .01, 0, r)
    lathe('plain', c + V3(0, Y(t), 0), [(rad + .53, .27), (0, 3.28)], C_['black'] * 1.3, None, 20); lathe('plain', c + V3(0, Y(t), 0), [(rad * .9, .27), (rad + .53, .27)], C_['black'], None, 20); lathe('metal', c + V3(0, Y(t + 3.2), 0), [(.16, -.1), (.12, .1), (.04, .2), (.03, 1.3), (0, 1.35)], C_['iron'], None, 8); bag.hull([c + V3(np.cos(a) * q, Y(t + z), np.sin(a) * q) for a in np.arange(20) * .3142 for q, z in ((rad + .52, .3), (rad + .5, .26))] + [c + V3(0, Y(t + 3.33), 0)]); round_body(x, y, t + .1, t + .4, rad + .27, 24); round_body(x, y, t + .5 + 2.6, t + 4.5, .12, 8, .03)
    SIDE.clear()
    for k_ in ('stone', 'plain'): SIDE[k_] = k_ + '@e'
    lathe('plain', c + V3(0, Y(t), 0), [(rad + .02, .47), (0, .5)], C_['black'], None, 24); m = 17
    for k in range(m):                                        # what is left of its top ring: high on one side, gone on the other
        a = 2 * np.pi * k / m; up = [3, 3, 2, 2, 1, 0, 0, 1, 0, 0, 0, 1, 1, 2, 3, 2, 3][k]; e = V3(np.cos(a), 0, np.sin(a)); s_ = V3(-e[2], 0, e[0])
        for h in range(up): o = r.normal() * .02; cbox('stone', c + e * (rad + o) + V3(0, Y(t + .46 + .24 + .49 * h), 0), (np.pi * rad / m * (.97 if h < up - 1 or k % 2 else .6), .235, .24), np.stack([s_, V3(0, 1, 0), e], 1) @ axes(r.normal() * 2), shade(SP[r.integers(4)], r), .04, .006, 0, r)
    SIDE.clear()
    for a in (20, 75, -50):
        d = V3(np.cos(np.radians(a)), 0, np.sin(np.radians(a))); F = Face(c + d * (rad + .06), V3(-d[2], 0, d[0]), d)
        for q in (3.2, 7): F.panel('plain', G.box(-.26, q, .26, q + 1.4), C_['black'], .0, .05); [bm(F.p(*a_, -.06), F.p(*b_, -.06), .16, .3, r, C_['stone'], up=F.N, mat='stone') for a_, b_ in (((-.45, q - .06), (.45, q - .06)), ((-.45, q + 1.46), (.45, q + 1.46)), ((-.32, q), (-.32, q + 1.4)), ((.32, q), (.32, q + 1.4)))]
# ---- stone things
def ruin(r):
    h = RUIN; L = Loc(h.c, h.R); W, D = 2 * RW_, 2 * RD_; k = 0; high = shapely.unary_union([G.box(a - .1, c - .1, b + .1, e + .1) for a, b, c, e in RUIN_HIGH])
    for g_ in RW.geoms:                                       # the top is broken
        p = np.array(g_.minimum_rotated_rectangle.exterior.coords); u0, v0, u1, v1 = g_.bounds
        for u in np.arange(u0 + .45, u1, .9):
            for v in np.arange(v0 + .35, v1, .9 if v1 - v0 > 1.2 else 9):
                if not g_.contains(G.Point(u, v)): continue
                n = int(r.choice([0, 0, 1, 1, 2]))
                if n and not high.intersects(G.box(u - .44, v - .33, u + .44, v + .33)): cbox('stone', L(u, v, 5.6 + .28 * n), (.44, .28 * n, .33), L.ax(), shade(SP[r.integers(4)], r), .06, .02, 0, r); box_body(L(u, v, 5.6 + .28 * n), (.44, .28 * n, .33), L.ax())
    for u in (-2.6, -1.1, .4): post(L(u, -D/2 + .3, 5.44), L(u, D/2 - .3, 5.44), .24, .28, r)      # let into the walls, flush with their tops
def tomb(r):
    x, y, W, D, g, b, h = TOMB; L = Loc((x, y), rot(g)); F = dict(f=(Face(L(-W/2, -D/2, OFF), L.U, -L.V), W), b=(Face(L(W/2, D/2, OFF), -L.U, L.V), W), l=(Face(L(-W/2, D/2, OFF), -L.V, -L.U), D), r=(Face(L(W/2, -D/2, OFF), L.V, L.U), D))
    for n, (f, w) in F.items():
        if n in 'fr': sheet('plain', low_arch(1.7, 2.3, .45, w / 2, 0), lambda p, f=f: np.array([f.p(a, c, .004) for a, c in p]), f.N, C_['black']); ys = levels(-.3, h - .07, r, .5); taken = voussoirs(f, w / 2, 0, 1.7, 2.3, .45, r, SP, ys=ys); stones(f, .6, w - .6, -.3, h - .07, crown(w / 2, 0, 1.7, 2.3, .45, ys=ys).union(G.box(w / 2 - .85, -1, w / 2 + .85, .1)), r, SP, ys=ys, taken=taken); [bm(f.p(w / 2 - .6 + k * .3, 0, .035), f.p(w / 2 - .6 + k * .3, 2.6, .035), .05, .03, r, C_['iron'], mat='metal', up=f.N) for k in range(5)]
        [cbox('stone', f.p(u, h / 2, NEAR - .16 + .003), (.32 + (.023 if n in 'fb' else 0), h / 2, .16), frame(f.A), C_['stone'], .03) for u in ((.297, w - .297) if n in 'fb' else (.32, w - .32))]
    cbox('stone', L(0, 0, h + .12), (W/2 + .3, .2, D/2 + .3), L.ax(), C_['stone'], .07); box_body(L(0, 0, h + .12), (W/2 + .3, .2, D/2 + .3), L.ax()); n = 7
    for k in range(n): a = np.pi * (k + .5) / n; o = L.V * np.cos(a) * D * .5 + V3(0, 1, 0) * np.sin(a) * D * .36; t = unit(-L.V * np.sin(a) * D * .5 + V3(0, 1, 0) * np.cos(a) * D * .36); [cbox('stone', L(u * W/3, 0, h + .3) + o * .95, (W/6 - .01, .16, D * .5 * np.pi / n * .52), np.stack([L.U, np.cross(t, L.U), t], 1), shade(SP[r.integers(4)], r), .04, .01, 0, r, solid=True) for u in (-1, 0, 1)]
    v_ = np.array([L(u, D * .475 * np.cos(a), h + .3 + np.sin(a) * D * .342) for a in np.linspace(0, np.pi, 13) for u in (-W/2 + .07, W/2 - .07)]); n_ = np.repeat([L.V * np.cos(a) + V3(0, 1, 0) * np.sin(a) for a in np.linspace(0, np.pi, 13)], 2, 0); k_ = np.arange(12) * 2; bag.add('stone', v_, n_, C_['dark'], np.r_[np.c_[k_, k_ + 1, k_ + 3], np.c_[k_, k_ + 3, k_ + 2]])      # under the vault's stones
    for e in (-1, 1): sheet('stone', G.Polygon([(np.cos(a) * D * .48, np.sin(a) * D * .35) for a in np.linspace(0, np.pi, 12)]), lambda p, e=e: np.array([L(e * (W / 2 - .06), a, h + .28 + c) for a, c in p]), L.U * e, C_['stone2'])
    bag.hull([L(u, D * .5 * np.cos(a), h + .3 + np.sin(a) * D * .34) for u in (-W/2, W/2) for a in np.linspace(0, np.pi, 8)])
def bracket(p, out, r):
    """a lamp on an iron arm on a wall: p on the wall's face, out away from it. The lamp hangs under the arm"""
    s = V3(-out[2], 0, out[0]); cbox('metal', p + V3(0, .62, 0) + out * .05, (.09, .16, .025), np.stack([s, V3(0, 1, 0), out], 1), C_['iron'], .015); post(p + V3(0, .68, 0), p + V3(0, .68, 0) + out * .42, .05, .06, r, mat='metal', col=C_['iron']); bm(p + V3(0, .5, 0) + out * .05, p + V3(0, .66, 0) + out * .3, .035, .035, r, col=C_['iron'], mat='metal'); lamp(p + out * .34 + V3(0, .05, 0), r)
def rooms(r):
    """the gates into the hill, beams along the ways in, ribs and pillars in the Undercroft, the lamps"""
    for d in DOORS:
        o, dd, w = d['o'], d['d'], d['w']; s = V3(-dd[1], dd[0]); L_ = d['deep']; L = Loc(o, np.stack([s, dd], 1)); fl = lambda v: float(d['f'](np.array([o + dd * v]))[0]); up = d['up']
        if not d['porch']: continue
        F = Face(L(-w/2 - 1.1, 0, OFF), L.U, -L.V); top_ = d['z0'] + (3.6 if d['name'] == 'gorge' else 3.9) - .24; lo_ = min(P.height(*(o + s * q - dd * .1), d['z0'] + 1.5) or d['z0'] for q in np.linspace(-w / 2 - 1.05, w / 2 + 1.05, 9)) - .4; ys = levels(lo_, top_, r, .52); taken = voussoirs(F, w / 2 + 1.1, d['z0'], w, d['spring'], d['rise'], r, SP, .34, ys=ys); stones(F, -.03, w + 2.23, lo_, top_, crown(w / 2 + 1.1, d['z0'], w, d['spring'], d['rise'], .34, ys=ys).union(G.box(1.1, lo_ - 1, w + 1.1, d['z0'] + .1)), r, SP, ys=ys, taken=taken); cbox('stone', L(0, .1, d['z0'] + (3.6 if d['name'] == 'gorge' else 3.9) - .115), (w / 2 + 1.25, .13, .3), L.ax(), C_['stone'], .04, .01, 0, r, solid=True)
    f, c = UNDER['floor'], UNDER['floor'] + UNDER['h']; ym = 24.4
    for x in (-32.2, -28.4):
        lathe('stone', V3(x, Y(f), ym), [(.48, 0), (.48, .3), (.45, .36), (.45, 2.35), (.56, 2.5), (.56, c - f)], C_['stone2'], None, 16); round_body(x, ym, f, f + 2.4, .45); round_body(x, ym, f + 2.4, c, .55)
        for e in (-1, 1): t = np.linspace(0, np.pi, 8); p = [V3(x, Y(c - .55 + .42 * np.sin(q)), ym + e * (1.55 - 1.45 * np.cos(q))) for q in t]; [beam('stone', a, b, .34, .3, shade(C_['stone2'], r), .05, .01, r=r, solid=True) for a, b in zip(p, p[1:])]
    for p in ((-30.3, 22.8, f), (-30.3, 26.0, f)): lamp(V3(p[0], Y(p[2] + 2.55), p[1]), r)
    for d in DOORS:
        if d['porch']: v = 2.2 if d['deep'] < 7 else 5.4; p = d['o'] + d['d'] * v; lamp(V3(p[0], Y(float(d['f'](p[None])[0]) + 2.5), p[1]), r)
    bracket(V3(-36.5, Y(5.2), -16.2), V3(0, 0, -1), r)            # on the wall across from the cellar's garden door
    a2, b2, d, n, L_, f, w, cr = STEPS[4]; q = b2 - d * .25 - n * (w / 2 + .2); z = max(float(f(q[None])[0]), P.height(*(q - n * .5)) or 0) + RAIL; T = V3(q[0], Y(6.5) + 3.15, q[1]); I_ = V3(n[0], 0, n[1])      # and on a post on the wall at the head of its stairs
    post(V3(q[0], Y(z) - .15, q[1]), T, .16, .16, r); post(T - V3(0, .12, 0) - I_ * .1, T - V3(0, .12, 0) + I_ * .75, .12, .12, r); post(T - V3(0, .6, 0) + I_ * .06, T - V3(0, .16, 0) + I_ * .5, .08, .1, r); lamp(T + I_ * .62 - V3(0, .5, 0), r)
    for u, v in ((-1.9, -.9), (2.4, 1.2)): q = C7.w([[u, v]])[0]; lamp(V3(q[0], Y(3 + 2.46), q[1]), r)
# ---- green, and the rock the hill stands on
def under_crown(x, y, rad):
    """the highest floor one can stand on within `rad` metres"""
    q = [P.bare(x + np.cos(a) * d, y + np.sin(a) * d) for d in np.arange(0, rad + .01, .4) for a in np.linspace(0, 2 * np.pi, max(1, int(d * 9)), endpoint=False)]; return max(v for v in q if v is not None)
def tree(x, y, s, r, col='leaf'):
    if col == 'red':                                          # one of the trees that tell the halves apart: grey here, its colour comes from look.gd
        with dyed('leaf', 'crewleaf', 'red'): return tree_(x, y, s, r, col)
    return tree_(x, y, s, r, col)
def tree_(x, y, s, r, col):
    """a straight clear trunk to over head height, then a big soft crown with strands hanging from it, none lower than 2.5 m"""
    h = P.height(x, y); b = V3(x, Y(h), y); a = r.uniform(0, 6.28); lean = V3(np.cos(a), 0, np.sin(a)); side = V3(-lean[2], 0, lean[0]); rt = .20 + .045 * s; fl = under_crown(x, y, 1.05 * s * 1.3 + .3); low_ = max(b[1], Y(fl)) + 2.65; H_ = max(3.7, 1.75 * s + 1.5, low_ - b[1] + 1.05 * s * .5 + .25); T = b + lean * .35 * s + V3(0, H_, 0)
    lathe('wood', b, [(rt + .16, -.6), (rt + .07, .04), (rt + .01, .4), (rt, 1.2), (rt * .92, 2.3), (0, 2.3)], C_['timber3'] * .9, None, 12); a_ = np.arange(12) * np.pi / 6; bag.hull([b + V3(np.cos(q) * (rt + .01), z, np.sin(q) * (rt + .01)) for q in a_ for z in (-.1, 2.25)])
    t = np.linspace(0, 1, 5)[:, None]; p = (b + V3(0, 2.2, 0)) + (T - b - V3(0, 2.2, 0)) * t + side * np.sin(t * 3.1) * .12 * s; tube('wood', p, np.interp(t[:, 0], [0, 1], [rt * .93, .13]), C_['timber3'] * .9, 10); w_ = np.interp(t[:, 0], [0, 1], [rt * .93, .13]); [bag.hull([m + V3(np.cos(q) * k, 0, np.sin(q) * k) for m, k in ((p[i], w_[i]), (p[i + 1], w_[i + 1])) for q in a_]) for i in range(4)]; R_ = 1.05 * s; cs = [T + V3(0, .35 * s, 0)] + [T + V3(np.cos(q) * R_ * .66, r.uniform(0, .3) * s, np.sin(q) * R_ * .66) for q in np.arange(5) * 1.256 + a]
    for i, c in enumerate(cs):
        e = R_ * (.70 if i == 0 else r.uniform(.46, .58)); d_ = unit(c - (T - V3(0, .3 * s, 0))); x_ = unit(np.cross(d_, V3(.3, .1, 1))); y_ = np.cross(d_, x_); O_ = [x_ * np.cos(v_) + y_ * np.sin(v_) for v_ in np.arange(8) * np.pi / 4]; q_ = [(T - V3(0, .3 * s, 0), .12 * s ** .5), ((T + c) / 2, .08), (c, .05)]; [bag.hull([m + o_ * w * .95 for m, w in ab for o_ in O_]) for ab in zip(q_, q_[1:])]; tube('wood', [T - V3(0, .3 * s, 0), (T + c) / 2, c], [.12 * s ** .5, .08, .05], C_['timber3'], 5); bag.on = True; ball('leaf', c, e * 1.0, C_[col] * .8, int(r.integers(1e6)), .06, (12, 7), (1, .66, 1)); bag.on = False
        for el, m, l in ((1.25, 9, .45), (.95, 15, .5), (.6, 20, .6), (.25, 24, .8), (-.1, 24, 1.0), (-.35, 16, .8)):
            for k in range(m):
                q = 6.283 * (k + r.uniform(-.45, .45)) / m; o = V3(np.cos(q), 0, np.sin(q)); p = c + o * e * np.cos(el) * r.uniform(.94, 1.04) + V3(0, e * .66 * np.sin(el) + .03, 0); l_ = min(e * l * r.uniform(.6, 1.3) * (.8 if el < .1 else 1), max(p[1] - low_, .15)); frond(p, unit(o * max(np.sin(el), .04) * 1.1 - V3(0, 1, 0) * (np.cos(el) if el > 0 else 1)), o, l_, e * r.uniform(.075, .125), shade(C_[col], r, .17), unit(o * np.cos(el) + V3(0, np.sin(el) + .25, 0)), r)
TREES = [(-44.6, 1.6, 2.2, 'red'), (-20.1, 24.7, 2.0, 'red'), (-33.6, 26.6, 1.8, 'leaf'), (-37.6, 2.6, 2.2, 'leaf2'), (-22.6, -14.4, 1.9, 'red'), (-1.6, -32.2, 2.3, 'leaf'), (-21.4, -37.6, 2.0, 'leaf2'), (-24.5, 36.4, 2.6, 'leaf'), (-12.6, 35.6, 2.4, 'red'), (-46.5, 38.6, 2.8, 'red'), (-59.4, 41.6, 2.4, 'leaf2'), (-80.2, 3.4, 2.3, 'leaf'), (-79.4, -6.4, 2.0, 'red'), (-7, 24.8, 2.0, 'leaf')]
def green(r):
    for x, y, s, c in TREES: tree(x, y, s, r, c)
def rocks(r):
    """crags standing in the water round the hill's foot, clear of the wall on its edge"""
    for x, y, q, h in [(-80, -24, 5, 12), (-69, -38, 5, 13), (-25.5, -50, 4, 10), (-90, 13, 5, 9), (-88, 38, 5, 8), (-64, 50, 5, 7), (-28, 46, 4, 6), (-10, -44, 4, 11), (-47, 48.5, 4, 6)]:
        for k in range(3):
            a = k * 2.1 + r.uniform(-.4, .4); d = q * (.12 if k == 0 else .5); t = h * (1 if k == 0 else r.uniform(.45, .75)); e = q * (.62 if k == 0 else r.uniform(.36, .46)); p = V3(x + np.cos(a) * d, y + np.sin(a) * d); n = np.array(shapely.ops.nearest_points(LAND, G.Point(p))[0].coords[0]); gap = np.hypot(*(p - n)); o = unit(p - n) if not LAND.contains(G.Point(p)) else unit(n - p); p = n + o * max(gap if not LAND.contains(G.Point(p)) else 0, e * 1.3 + .3); crag(V3(p[0], Y(-14), p[1]), e, e * r.uniform(.8, 1), t + 14, r, 4 if k == 0 else 3, .42, foot=.5, n=36, m=32)
def soft_box(h, rad, n=5):
    """a box with round edges and corners, half sizes h: points, normals, triangles"""
    e = np.linspace(-np.pi / 2, np.pi / 2, 2 * n + 2); a = np.concatenate([np.linspace(k * np.pi / 2, (k + 1) * np.pi / 2, n + 1) for k in range(4)]); s_ = np.concatenate([np.full((n + 1, 2), q) for q in ((1, 1), (-1, 1), (-1, -1), (1, -1))]); N = np.stack([np.outer(np.cos(e), np.cos(a)), np.outer(np.sin(e), np.ones_like(a)), np.outer(np.cos(e), np.sin(a))], -1); c = np.stack([np.tile(s_[:, 0], (len(e), 1)), np.repeat(np.where(np.arange(len(e)) <= n, -1, 1)[:, None], len(a), 1), np.tile(s_[:, 1], (len(e), 1))], -1)
    V = c * (np.asarray(h) - rad) + N * rad; w = len(a); i, j = np.mgrid[:len(e) - 1, :w]; j2 = (j + 1) % w; F = np.concatenate([np.stack([i * w + j, (i + 1) * w + j, (i + 1) * w + j2], -1).reshape(-1, 3), np.stack([i * w + j, (i + 1) * w + j2, i * w + j2], -1).reshape(-1, 3)]); t = np.arange(1, w - 1); top = (len(e) - 1) * w; F = np.r_[F, np.c_[np.full(w - 2, top), top + t, top + t + 1]]; V, N = V.reshape(-1, 3), N.reshape(-1, 3); g = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); k = np.linalg.norm(g, axis=1) > 1e-9; F, g = F[k], g[k]; f = (g * N[F].sum(1)).sum(1) < 0; F[f] = F[f][:, ::-1]; return V, N, F
def finer(V, N, F, l):
    """the same surface in triangles no longer than l, with no open seam between big and small ones"""
    V, N, F = list(V), list(N), [tuple(f) for f in F]
    while True:
        mid = {}; key = lambda a, b: tuple(sorted((tuple(np.round(V[a], 4)), tuple(np.round(V[b], 4)))))
        def half(a, b):
            if np.linalg.norm(V[a] - V[b]) <= l: return None
            k = key(a, b)
            if k not in mid: mid[k] = len(V); V.append((V[a] + V[b]) / 2); N.append(unit(N[a] + N[b]))
            return mid[k]
        out = []
        for a, b, c in F:
            m = [half(a, b), half(b, c), half(c, a)]; k = sum(q is not None for q in m)
            if k == 0: out.append((a, b, c)); continue
            if k == 3: out += [(a, m[0], m[2]), (m[0], b, m[1]), (m[2], m[1], c), (m[0], m[1], m[2])]; continue
            while m[0] is None or (k == 2 and m[1] is None): a, b, c, m = b, c, a, m[1:] + m[:1]
            out += [(a, m[0], c), (m[0], b, c)] if k == 1 else [(m[0], b, m[1]), (a, m[0], m[1]), (a, m[1], c)]
        if not mid: return np.array(V), np.array(N), np.array(F)
        F = out
def lumpy(V, N, F, seed, deep=.045):
    """soft swellings and hollows over a face, as leaves grow: points, normals and how far out each point is, 0 to 1"""
    r = np.random.default_rng(seed); k = r.normal(0, 1, (9, 3)); k = k / np.linalg.norm(k, axis=1)[:, None] * r.uniform(5.5, 11, (9, 1)); q = np.sin(V @ k.T + r.uniform(0, 6.3, 9)).sum(1) / 3.6; q = np.clip(q * .5 + .5, 0, 1); W = V - N * (deep * (1 - q))[:, None]
    g = np.cross(W[F[:, 1]] - W[F[:, 0]], W[F[:, 2]] - W[F[:, 0]]); u, i = np.unique(np.round(V, 4), axis=0, return_inverse=True); i = i.ravel(); m = np.zeros((len(u), 3)); [np.add.at(m, i[F[:, j]], g) for j in range(3)]; m = m[i]; m *= np.sign((m * N).sum(1))[:, None]; return W, m / np.maximum(np.linalg.norm(m, axis=1), 1e-9)[:, None], q
def hedges(r):
    """clipped straight, flat on top and round at every edge; it leans with the ground it stands in. A kerb of short stones let into the ground"""
    for x, y, W, D, g, h in HEDGE:
        R2 = rot(g); q = np.array([(x, y) + R2 @ [u, v] for u in np.linspace(-W / 2, W / 2, 13) for v in np.linspace(-D / 2, D / 2, 3)]); z = np.array([P.bare(*k) for k in q]); fit = np.linalg.lstsq(np.c_[q - [x, y], np.ones(len(q))], z, rcond=None)[0]; lie = lambda V: V + np.outer((V[:, [0, 2]] - [x, y]) @ fit[:2], [0, 1, 0]); deep = .35 + np.ptp(z - np.c_[q - [x, y], np.ones(len(q))] @ fit); R = np.stack([V3(R2[0, 0], 0, R2[1, 0]), V3(0, 1, 0), V3(R2[0, 1], 0, R2[1, 1])], 1); c = V3(x, Y(fit[2]) + (h - deep) / 2, y); half = V3(W / 2, (h + deep) / 2, D / 2)
        V, N, F = soft_box(half, .26); bag.hull(lie(V @ R.T + c)); V2, N2, F2 = finer(V, N, F, .26); W2, N2, q2 = lumpy(V2, N2, F2, int(abs(x) * 100)); bag.add('hedge', lie(W2 @ R.T + c), N2 @ R.T, C_['leaf'] * (.5 + .85 * q2)[:, None], F2)
        t = V[F]; ar = np.linalg.norm(np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]), axis=1) / 2; # small leaves all over it, down to the ground it really has there
        for k in r.choice(len(F), int(ar.sum() * 10), p=ar / ar.sum()):      # in clumps, with calm green between them
            a, b = np.sort(r.uniform(0, 1, 2)); n = unit(N[F[k]].T @ [a, b - a, 1 - b]); o = V[F[k]].T @ [a, b - a, 1 - b]; at_ = lie((R @ o + c)[None])[0]
            if at_[1] < Y(P.bare(at_[0], at_[2]) or 0) + .24: continue
            clump(at_, R @ n, r, r.uniform(.9, 1.35), 7)
        k_ = .215; hw, hd = W / 2 - .2, D / 2 - .2; line = []      # round its foot: whole stones along the sides, two short ones round each corner
        for q, (sx, sy) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
            line += [np.array([sx * hw, sy * hd]) + k_ * np.array([np.cos(a), np.sin(a)]) for a in np.pi / 2 * (q + np.array([0, .5, 1]))]; b = np.array([(-1, 1), (-1, -1), (1, -1), (1, 1)][q]) * [hw, hd] + k_ * np.array([np.cos(np.pi / 2 * (q + 1)), np.sin(np.pi / 2 * (q + 1))]); m = max(1, round(np.hypot(*(b - line[-1])) / .55)); a_ = line[-1]; line += [a_ + (b - a_) * t for t in np.arange(1, m) / m]
        for a, b in zip(line, line[1:] + line[:1]):            # each lies on the ground under its own two ends
            a, b = [(x, y) + R2 @ q_ for q_ in (a, b)]; za, zb = [P.bare(*q_) or fit[2] for q_ in (a, b)]; A3, B3 = W3(a, za - .06), W3(b, zb - .06); cbox('stone', (A3 + B3) / 2, (np.linalg.norm(B3 - A3) / 2 + .004, .17, .04), frame(B3 - A3), shade(SP[r.integers(4)], r), .03, .003, 0, r)
def clump(p, n, r, s=1., m=8, tone=1.25):
    """a tuft of leaves on a clipped face: they lie over one another like tiles, light above and dark below"""
    dn = V3(0, -1, 0) - n * -n[1] if abs(n[1]) < .8 else V3(np.cos(p[0] * 9), 0, np.sin(p[0] * 9)); dn = unit(dn - n * (dn @ n)); sd = np.cross(n, dn)
    for k in range(m):
        q = k / (m - 1); u, v = (r.uniform(-1, 1) * .17 * np.sin(np.pi * min(.95, q + .2)) * s, (.5 - q) * .30 * s); a = u * 3.2 / s + r.normal() * .25; d = dn * np.cos(a) + sd * np.sin(a); w = np.cross(n, d); l = r.uniform(.12, .17) * s; o = p + sd * u + dn * v + n * (.012 + .022 * q); c = shade(C_['leaf2' if q > .35 else 'leaf'], r, .13) * tone * (.85 + .5 * q)
        bag.add('leaf', np.array([o, o + d * l * .45 - w * l * .30 + n * .02, o + d * l + n * .012, o + d * l * .45 + w * l * .30 + n * .02]), np.tile(unit(n + V3(0, .35, 0)), (4, 1)), np.array([c * .6, c, c * 1.3, c]), np.array([(0, 1, 2), (0, 2, 3), (2, 1, 0), (3, 2, 0)]), False)
def _leaf(r, c): q = r.uniform(0, 6.28); s = r.uniform(.05, .11); e, g = V3(np.cos(q), 0, np.sin(q)), V3(-np.sin(q), 0, np.cos(q)); k = shade(C_['leaf2' if r.random() < .5 else 'leaf'], r, .2) * 1.4; bag.add('leaf', np.array([c - e * s, c + g * s * .5, c + e * s, c - g * s * .5]), np.tile([0, 1., 0], (4, 1)), np.array([k * .7, k, k * 1.3, k]), np.array([(0, 1, 2), (0, 2, 3), (2, 1, 0), (3, 2, 0)]), False)
def buttresses(r):
    """a slanting timber from each of the gorge's buttresses to a plate on the wall over it: clear of the bridges' struts"""
    struts = [G.LineString([p + f.d * (t0 + e * 1.4) + V3(-f.d[1], f.d[0]) * o, p + f.d * (t0 - e * 1.3) + V3(-f.d[1], f.d[0]) * o]) for p, q, f, w in BRIDGES for o in (-w * .34, w * .34) for t0, e in ((.35, 1), (np.hypot(*(q - p)) - .35, -1))]
    for q, c, d, l in BUTT:
        m = V3(-d[1], d[0]); fl = float(LOW((c - d * l / 2)[None])[0]); face = next(t for t in np.arange(0, 6, .02) if P.within(*(c + d * t), fl + 3.4)); o = max((-.36, 0, .36), key=lambda o: min(1.2, *(s.distance(G.LineString([c + m * o, c + d * face + m * o])) for s in struts)) - .02 * (o != 0))
        w_ = c + m * o + d * face; top_ = next((z for z in np.arange(fl + 6, fl + 2.6, -.05) if P.within(*(w_ + d * .1), z)), fl + 3.4); zb = min(fl + 4.3, top_ - .75); a = c + m * o - d * (l / 2 - .75); a = w_ - d * min((w_ - a) @ d, (zb - float(LOW(a[None])[0]) - 1.25) / 1.3); za = float(LOW(a[None])[0]) + 1.25; D_ = V3(d[0], 0, d[1]); M_ = V3(m[0], 0, m[1])
        A3, B3 = W3(a, za), W3(w_, zb); e = unit(B3 - A3); post(A3 - e * .12, B3 + e * .02, .26, .28, r); cbox('wood', W3(w_, zb + .02), (.036, .52, .17), np.stack([D_, V3(0, 1, 0), M_], 1), wood(r), .02, 0, 0, r); bag.hull([W3(w_, zb + .02) + D_ * u_ + M_ * v_ + V3(0, h_, 0) for v_ in (-.17, .17) for u_, h_ in ((-.036, -.52), (-.036, .42), (.06, .52), (.06, -.52))]);      # its top is no ledge to stand on
        cbox('wood', A3 - D_ * .12 + V3(0, -.07, 0), (.15, .09, .21), np.stack([D_, V3(0, 1, 0), M_], 1), wood(r), .015, 0, 0, r)
        for z in (-.36, .40): rivets([W3(w_, zb + z) - D_ * .045], -D_, .02)
def rimwalls(r):
    """the last stones on the broken yard walls: a steep saddle of them, so that nobody stands up there"""
    w_ = .6
    for a, b in RIMW:
        up = 1.36 if P.bare(a[0] + .9, a[1] + .2) is not None and P.bare(a[0] + .9, a[1] + .2) > 2. else .76; f = G.Polygon([(-w_ - .035, 0), (w_ + .035, 0), (w_ + .035, .07), (.09, up - .02), (0, up), (-.09, up - .02), (-w_ - .035, .07)])      # where it runs out from under a terrace it rises well over that, or a foot is caught between the two
        l = LAND.intersection(G.LineString([(a[0], a[1]), (a[0], b[1])])); z, u = l.bounds[1] - .035, l.bounds[3] + .035; n = int(round((u - z) / .72)); t = np.linspace(z, u, n + 1); t[1:-1] += r.uniform(-.12, .12, n - 1); y = Y(2.3) - .005
        for p, q in zip(t, t[1:]):
            k = shade(SP[r.integers(4)], r); e = .03; g = [np.array(f.buffer(-o, join_style='mitre').exterior.coords)[:-1] for o in (0, e)]; ring_ = lambda c, z_: np.c_[a[0] + c[:, 0], y + c[:, 1], np.full(len(c), z_)]; L_ = [ring_(g[1], p + .008), ring_(g[0], p + .008 + e), ring_(g[0], q - .008 - e), ring_(g[1], q - .008)]; m = len(g[0])
            for A4, B4 in zip(L_, L_[1:]):
                for i in range(m): V = np.array([A4[i], A4[(i + 1) % m], B4[(i + 1) % m], B4[i]]); n_ = unit(np.cross(V[1] - V[0], V[3] - V[0])); n_ = n_ if n_ @ (V.mean(0) - [a[0], y + .3, (p + q) / 2]) > 0 else -n_; bag.add('stone', V, np.tile(n_, (4, 1)), k, np.array([(0, 1, 2), (0, 2, 3)]))
            for c, s_ in ((L_[0], -1), (L_[-1], 1)): T = tri2(G.Polygon(g[1])).reshape(-1, 2); bag.add('stone', ring_(T, c[0, 2]), np.tile([0, 0, s_], (len(T), 1)), k * .95, np.arange(len(T)).reshape(-1, 3))
        cbox('wood', V3(a[0], y + .1, (z + u) / 2), (.4, .12, (u - z) / 2 - .05), None, C_['black'], .01); bag.hull([V3(a[0] + x, y + h, q) for x, h in ((-w_, .0), (w_, .0), (0, up - .01), (-w_, -.2), (w_, -.2)) for q in (z + .012, u - .012)])
def saddle(pts, w_, top, r, up=None):
    """the same steep row of stones along any wall: pts its middle line, w_ half its width, top its height in the plan"""
    up = up or w_ * 1.34; pts = np.asarray(pts, float); l = G.LineString([pts[0] - unit(pts[1] - pts[0]) * .035, *pts, pts[-1] + unit(pts[-1] - pts[-2]) * .035]); n = int(round(l.length / .72)); t = np.linspace(0, l.length, n + 1); t[1:-1] += r.uniform(-.1, .1, n - 1); y = Y(top) - .005
    f = G.Polygon([(-w_ - .035, 0), (w_ + .035, 0), (w_ + .035, .07), (.09, up - .02), (0, up), (-.09, up - .02), (-w_ - .035, .07)]); e = .03; g = [np.array(f.buffer(-o, join_style='mitre').exterior.coords)[:-1] for o in (0, e)]; at = lambda d: np.array(l.interpolate(np.clip(d, 0, l.length)).coords[0]); m = len(g[0])
    def sec(c, d): p = at(d); u = unit(at(d + .1) - at(d - .1)); v = V3(-u[1], u[0]); return np.c_[p[0] + v[0] * c[:, 0], y + c[:, 1], p[1] + v[1] * c[:, 0]]
    for p, q in zip(t, t[1:]):
        k = shade(SP[r.integers(4)], r); mid = at((p + q) / 2); mid = V3(mid[0], y + .3, mid[1]); L_ = [sec(g[1], p + .008), sec(g[0], p + .008 + e), sec(g[0], q - .008 - e), sec(g[1], q - .008)]
        for A4, B4 in zip(L_, L_[1:]):
            for i in range(m): V = np.array([A4[i], A4[(i + 1) % m], B4[(i + 1) % m], B4[i]]); n_ = unit(np.cross(V[1] - V[0], V[3] - V[0])); n_ = n_ if n_ @ (V.mean(0) - mid) > 0 else -n_; bag.add('stone', V, np.tile(n_, (4, 1)), k, np.array([(0, 1, 2), (0, 2, 3)]))
        for d in (p + .008, q - .008): T = tri2(G.Polygon(g[1])).reshape(-1, 2); S_3 = sec(T, d); o = S_3.mean(0) - mid; n_ = unit(np.cross(S_3[1] - S_3[0], S_3[2] - S_3[0])); n_ = n_ if n_ @ o > 0 else -n_; bag.add('stone', S_3, np.tile(n_, (len(T), 1)), k * .95, np.arange(len(T)).reshape(-1, 3))
        B = np.array([(-w_, 0), (w_, 0), (0, up - .01), (-w_, -.2), (w_, -.2)]); bag.hull(np.r_[sec(B, p + (.012 if p == t[0] else 0)), sec(B, q - (.012 if q == t[-1] else 0))])
        if p != t[0]:                                         # the dark in the joint
            D_ = np.array([(-w_ + .06, .0), (0, up - .1), (w_ - .06, .0)]); S_0, S_1 = sec(D_, p - .012), sec(D_, p + .012)
            for i in (0, 1): V = np.array([S_0[i], S_0[i + 1], S_1[i + 1], S_1[i]]); n_ = unit(np.cross(V[1] - V[0], V[3] - V[0])); bag.add('stone', V, np.tile(n_ * np.sign(n_[1]), (4, 1)), C_['black'], np.array([(0, 1, 2), (0, 2, 3)]))
def gardenwall(r):
    """the wall between the garden's foot and the tomb: nobody gets over it onto the tomb's roof"""
    q, b, t = WALLS[1]; saddle(smooth(q), .42, t, r)
def yardwall(r):
    """the crew's cloth on the wall the spawns are behind, on the side the yard sees"""
    x0, z0, x1, z1 = YWALL.bounds; m = (z0 + z1) / 2
    for z in (m - 2.7, m, m + 2.7): crewcloth(V3(x1, Y(3.45), z), V3(1, 0, 0), 1.6, 2.5, r)
def gatecloths(r):
    """F8: one cloth in its half's colour on a pier of each gate of the observatory, on the side one comes from"""
    for a in (174.2, 201.8): n = V3(np.cos(np.radians(a)), 0, np.sin(np.radians(a))); crewcloth(n * 14.36 + V3(0, Y(15.5), 0), n, 1.0, 3.05, r)
def crewcloth(p, n, w, l, r):
    """a cloth in its half's colour, hanging flat on a wall from an iron rod: p the middle of its upper edge on the wall's face"""
    s = V3(-n[2], 0, n[0]); bag.hull([p + n * o + s * w / 2 * e - V3(0, l * v, 0) for o in (0, .05) for e in (-1, 1) for v in (0, 1 + .1)]); post(p + n * .085 - s * (w / 2 + .1), p + n * .085 + s * (w / 2 + .1), .035, .035, r, mat='metal', col=C_['iron']); m, k = 9, 9; g = np.array([[p + n * (.072 + .007 * np.sin(i * 1.9 + j * .35)) + s * w * (i / (m - 1) - .5) * (1 - .02 * j / (k - 1)) - V3(0, 1, 0) * (l * j / (k - 1) - (.24 * (1 - abs(2 * i / (m - 1) - 1)) if j == k - 1 else 0) * -1) for j in range(k)] for i in range(m)])
    i, j = np.mgrid[:m - 1, :k - 1]; q = (i * k + j).ravel(); F_ = np.r_[np.c_[q, q + 1, q + k + 1], np.c_[q, q + k + 1, q + k]]; V = g.reshape(-1, 3); F_ = F_ if np.cross(V[F_[0][1]] - V[F_[0][0]], V[F_[0][2]] - V[F_[0][0]]) @ n > 0 else F_[:, ::-1]; c_ = V[F_].mean(1); k_ = np.where(np.isin(np.tile(q // k, 2), (0, m - 2)) | np.tile(q % k == k - 3, 2), .62, 1.); X = V[F_].reshape(-1, 3); [bag.add('crew', X - n * e, np.tile(n * (1 if e == 0 else -1), (len(X), 1)), np.ones(3) * np.repeat(k_, 3)[:, None] * (1 if e == 0 else .5), np.arange(len(X)).reshape(-1, 3)[:, ::1 if e == 0 else -1], False) for e in (0, .003)]      # hard edged bands; a back too
def woodpile(r):
    """squared beams stacked to the yard's height behind the last house, boards over them; the front row goes on as high as a low wall"""
    x0, y0, x1, y1 = STACK.bounds; l = STACK.intersection(G.LineString([(x0 - 1, y1 - .02), (x1 + 1, y1 - .02)])); a, b = l.bounds[0] - .03, l.bounds[2] + .03; hs = STACK_T; n = int(round(hs / .37)); c = hs / n; zb = STACK_R.bounds[1]
    cbox('wood', V3((a + b) / 2, Y(hs / 2), (zb + y1) / 2), ((b - a) / 2 - .03, hs / 2 - .04, (y1 - zb) / 2 - .05), None, C_['black'], .01)
    lo = float(STACK_H(np.array([[(a + b) / 2, zb]]))[0])
    for face, s_, k0 in ((y1, 1, 0), (zb, -1, max(0, int((lo - .5) / c)))):      # to the lane, and what looks out over the boards
        for k in range(k0, n):
            top_ = k == n - 1; v = Y(c * (k + .5))
            if k % 3 == 2 and not top_: [cbox('wood', V3(x, v, face - s_ * .08), (.15, c / 2 - .006, .10), None, wood(r), .02, .004, 0, r) for x in np.linspace(a + .2, b - .2, max(4, int((b - a) / .55)))]
            else: j = a + (b - a) * r.uniform(.35, .65); [cbox('wood', V3((p_ + q_) / 2, v, face - s_ * .08 + s_ * r.uniform(0, .02)), ((q_ - p_) / 2 - .006, c / 2 - .006, .10), None, wood(r), .025, .004, 0, r) for p_, q_ in ((a, j), (j, b))]
    j = a + (b - a) * .4; [cbox('wood', V3((p_ + q_) / 2, Y(hs) - .02, (zb + y1) / 2), ((q_ - p_) / 2 - .006, .04, (y1 - zb) / 2 + .035), None, wood(r), .02, 0, 0, r) for p_, q_ in ((a, j), (j, b))]      # a plank along the top
    x = x0
    while x < x1 - .02:
        w = min(r.uniform(.2, .3), x1 - x); g = STACK.intersection(G.box(x + .006, -9, x + w - .006, zb))
        for q in shapely.get_parts(g):
            if q.geom_type == 'Polygon' and q.area > .02: k = wood(r); T = tri2(q).reshape(-1, 2); V = np.c_[T[:, 0], STACK_H(T) - OFF + .008, T[:, 1]]; bag.add('wood', V, np.tile([0, 1., 0], (len(V), 1)), k, np.arange(len(V)).reshape(-1, 3), False); cbox('wood', V3((q.bounds[0] + q.bounds[2]) / 2, Y(float(STACK_H(np.array([[x + w / 2, zb]]))[0])) - .03, zb - .012), ((q.bounds[2] - q.bounds[0]) / 2, .036, .02), None, k * .85, .008)
        x += w
ALL = (buttresses, rimwalls, gardenwall, yardwall, gatecloths, woodpile, stairs, bridges, towngates, well, observatory, telescope, temple, dome, crane, yard, tower, ruin, tomb, rooms, green, rocks, hedges)
def dress():
    for f in ALL: f(rng(f.__name__))
if __name__ == '__main__':
    import time; P.build()
    for f in ALL: t = time.time(); f(rng(f.__name__)); print(f.__name__, round(time.time() - t, 1), sum(len(x) for v in bag.b.values() for x in v[3]))
