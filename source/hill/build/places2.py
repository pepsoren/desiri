"""The rest: stairs, gates over the street, the well, gardens, ruin, graves, trees, cover, and the rooms under the hill."""
from places import *; from places import _boxpts; from walls import crag
def stairs(r):
    for (a, b, w) in STAIRS:
        B, a2, d, L_ = flight(a, b, w, r); n = V3(-d[1], 0, d[0])
        for s in (-1, 1):                                     # low side stones, one side a rope rail on posts
            for t in np.arange(.02, 1, .85 / L_): p = tread(a, b, t) + n * s * (w / 2 + .18); cbox('stone', p + V3(0, .02, 0), (.44, .32, .2), frame(tread(a, b, 1) - tread(a, b, 0)), shade(SP[r.integers(4)], r), .06, .02, 0, r)
        s = 1; ps = [tread(a, b, t) + n * s * (w / 2 + .15) for t in np.linspace(.04, .96, max(3, int(L_ / 2.6)))]
        for p in ps: bm(p, p + V3(0, 1.35, 0), .16, .16, r); bag.hull(_boxpts(p + V3(0, .6, 0), V3(.08, .7, .08), np.eye(3)))
        for p, q in zip(ps, ps[1:]): rope(p + V3(0, 1.2, 0), q + V3(0, 1.2, 0), .25, .035)
        for t in r.uniform(.12, .85, max(2, int(L_ / 3))):    # mended with planks
            for k in range(3): p = tread(a, b, t + k * .33 / L_) + n * r.uniform(-.5, .5); cbox('wood', p + V3(0, .10 + .02 * k, 0), (.15, .035, r.uniform(.6, 1.1)), B @ axes(r.normal() * 5), wood(r), .015, .012, 0, r)
def towngates(r):
    for i, (x, y, g, span, h, b) in enumerate(GATES2):
        L = Loc((x, y), rot(g)); 
        for s in (-1, 1):
            u = s * span / 2; z0 = min(gh(*(L.c + L.R @ [u + .1, v]) , b) for v in (-1.6, 1.6)) - .4; z = z0; top = b + h + (.5 if s * (1 - 2 * i) < 0 else 2.6)
            while z < top: ch = r.uniform(.6, .85); k = 1.12 - .16 * (z - z0) / (top - z0); w = 1.05 * k; [cbox('stone', L(u + e * w * .5, 0, z + ch / 2), (w * (.5 if e else 1) - .01, ch / 2 - .01, 1.25 * k), L.ax(), shade(SP[r.integers(4)], r), .07, .03, 0, r) for e in ((-1, 1) if r.random() < .6 else (0,))] if True else 0; z += ch
            cbox('stone', L(u, 0, top + .1), (1.15, .16, 1.35), L.ax(), C_['stone'], .06, .03, 0, r); bm(L(s * (span / 2 - .9), 0, b + h - 3), L(s * (span / 2 - 2.4), 0, b + h - 1.4), .3, .34, r)
        n = 7; [cbox('stone', L(-span / 2 + span * (k + .5) / n, 0, b + h - .75 + .05 * np.sin(k)), (span / n / 2 - .01, .72, .82), L.ax() @ axes(0, r.normal() * .8), shade(SP[r.integers(4)], r), .07, .03, 0, r) for k in range(n)]
        for u in (-1.6, 1.9): [cbox('metal', L(u, v, b + h - .75), (.3, .8, .04), L.ax(), C_['rust'], .02) for v in (-.86, .86)]; cbox('metal', L(u, 0, b + h - 1.5), (.3, .04, .9), L.ax(), C_['rust'], .02); rivets([L(u + a, -.9, b + h - .75 + c) for a in (-.2, .2) for c in (-.6, 0, .6)], -L.V, .05)
        chain(L(-3.4, -.9, b + h - .2), L(-.4, -.9, b + h - .4), 1.3, .12); chain(L(2.0, .9, b + h - .3), L(2.0, .9, b + h - 2.6), 0, .12); chain(L(-1.5, .3, b + h - 1.5), L(-1.5, .3, b + h - 2.7), 0, .11); ivy(L(span / 2 - 1.2, -.9, b + h + .1), -L.V, 2.4, 1.8, r); ivy(L(-span / 2 + 1.4, .9, b + h + .1), L.V, 2.0, 1.4, r)
def wellyard(r):
    x, y = YARD; h = 3.0
    for k in range(11): a = k * .5712; d = V3(np.cos(a), 0, np.sin(a)); s = V3(-d[2], 0, d[0]); [cbox('stone', V3(x, Y(h + .22 + .4 * j), y) + d * 2.1, (.62, .195, .24), np.stack([s, V3(0, 1, 0), -d], 1), shade(SP[r.integers(4)], r), .05, .02, 0, r) for j in range(2)]; cbox('stone', V3(x, Y(h + .88), y) + d * 2.1, (.66, .08, .34), np.stack([s, V3(0, 1, 0), -d], 1), shade(C_['stone'], r), .04, .01, 0, r)
    lathe('metal', V3(x, Y(3.71), y), [(0, .04), (1.9, .04)], C_['water'], None, 20); lathe('stone', V3(x, Y(3.4), y), [(.5, 0), (.42, .5), (.3, .9), (.3, 1.5), (.95, 1.75), (1.05, 1.95), (.9, 1.95), (0, 1.8)], C_['stone'], None, 14)
    for k in range(5): a = k * 1.256; bag.hull([V3(x + np.cos(q) * w, Y(3) + z, y + np.sin(q) * w) for q in (a - .63, a + .63) for w in (1.8, 2.35) for z in (0, .95)])
    for u in (-1, 1): p = V3(x + u * 2.1, Y(3.8), y); bm(p, p + V3(0, 2.6, 0), .2, .2, r)
    bm(V3(x - 2.4, Y(6.3), y), V3(x + 2.4, Y(6.35), y), .2, .24, r); tube('wood', [V3(x - .5, Y(6.0), y), V3(x + .5, Y(6.0), y)], .14, C_['rope'], 8); rope(V3(x, Y(6.0), y), V3(x, Y(4.9), y), 0, .03); lathe('wood', V3(x, Y(4.5), y), [(0, 0), (.17, 0), (.22, .38), (.19, .38), (0, .3)], C_['timber2'], None, 9)
    for q in ((-51.6, -11.2), (-45.2, -10.6), (-52.6, -5.6)): crate(*q, gh(*q), r.uniform(.8, 1.0), r, r.uniform(0, 90)); barrel(q[0] + 1, q[1] + .3, gh(*q), r); r.random() < .7 and barrel(q[0] + .3, q[1] + 1.0, gh(*q), r, .85)
def gardens(r):
    for x, y, W, D, g, h in HEDGE:                            # walled beds gone wild
        if x > 0: continue
        z = gh(x, y) - h; L = Loc((x, y), rot(g)); u = -W / 2
        while u < W / 2 - .1: w = min(r.uniform(.7, 1.3), W / 2 - u); [cbox('stone', L(u + w / 2, 0, z + .28 + .52 * j), (w / 2 - .01, .25, D / 2 - .02), L.ax(), shade(SP[r.integers(4)], r), .07, .03, 0, r) for j in range(1 if r.random() < .15 else 2)]; u += w
        for u in np.arange(-W / 2 + .4, W / 2, .55): r.random() < .85 and ball('leaf', L(u, r.normal() * .1, z + h - .05), r.uniform(.32, .55), shade(C_[['leaf', 'leaf2'][r.integers(2)]], r, .15), int(r.integers(1e6)), .22, (9, 6), (1, .75, .8)); r.random() < .6 and tuft(*(L.c + L.R @ [u, D * .5 * (1 if r.random() < .5 else -1)]), z, r, .5)
    for x, y, q, z in ((-6, -35, 4, 1.8), (-53, 37, 4.4, 2)):
        h = gh(x, y); ball('soft', V3(x, Y(h) - .2, y), 1.0, C_['moss'], 5, .08, (18, 10), (q * 1.3, z, q), True); [tuft(x + r.normal() * q * .5, y + r.normal() * q * .4, h + z * .6, r, .5) for _ in range(12)]
        for k in range(5): a = r.uniform(0, 6.28); s = r.uniform(.4, .9); cbox('rock', V3(x + np.cos(a) * q * 1.1, Y(h) + s * .4, y + np.sin(a) * q * .9), (s, s * .8, s * .7), axes(r.uniform(0, 180), r.normal() * 12), shade(C_['rock2'], r), .15, .08, 0, r)
def ruin(r):
    h = RUIN; L = Loc(h.c, h.R); W, D = 8, 6; top = lambda u, v: 3 + max(1.0, 4.4 * (.62 + .30 * np.sin(1.9 * u + v) + .16 * np.sin(4.3 * v + 1)))
    q = RW; ring_ = lambda a, b: [(a + (b - a) * t) for t in np.linspace(0, 1, 2)]
    for A0, A1, nrm in ((V3(-W/2, -D/2), V3(W/2, -D/2), 0), (V3(-W/2, D/2 - .7), V3(W/2, D/2 - .7), 0), (V3(-W/2, -D/2), V3(-W/2, D/2), 1), (V3(W/2 - .7, -D/2), V3(W/2 - .7, D/2), 1)):
        z = 2.7
        while z < 7.8:
            ch = r.uniform(.5, .66); d = -r.uniform(0, .5); L_ = np.hypot(*(A1 - A0)); t = (A1 - A0) / L_
            while d < L_:
                w = r.uniform(.8, 1.5); a, b = max(d, 0), min(d + w, L_); d += w; m = A0 + t * (a + b) / 2 + (V3(0, .35) if nrm == 0 else V3(.35, 0))
                if b - a > .2 and q.contains(G.Point(m)) and z + ch / 2 < top(*m): cbox('stone', L(m[0], m[1], z + ch / 2), ((b - a) / 2 - .01, ch / 2 - .01, .36) if nrm == 0 else (.36, ch / 2 - .01, (b - a) / 2 - .01), L.ax(), shade(SP[r.integers(4)], r), .06, .025, 0, r)
            z += ch
    for u in (-3.2, -1.6, 0): bm(L(u, -D/2 + .2, 6.6), L(u + r.normal() * .2, D/2 - .4, 6.2 + r.normal() * .3), .24, .28, r)
    for k in range(9): cbox('wood', L(-3.4 + k * .3, -1.2 + r.normal() * .2, 6.75), (.13, .03, 1.5 + r.normal() * .3), L.ax() @ axes(0, 0, -3), wood(r), .015, .012, 0, r)
    crate(*h.w([[2.2, -1.6]])[0], 3, .9, r, 15); barrel(*h.w([[1.2, -1.9]])[0], 3, r); rubble(*h.w([[-1.4, .6]])[0], 2, 16, r); ivy(L(2, -D/2 - .02, 6.4), -L.V, 2.5, 2, r)
def tomb(r):
    x, y, W, D, g, b, h = TOMB; L = Loc((x, y), rot(g)); F = dict(f=(Face(L(-W/2, -D/2, OFF), L.U, -L.V), W), b=(Face(L(W/2, D/2, OFF), -L.U, L.V), W), l=(Face(L(-W/2, D/2, OFF), -L.V, -L.U), D), r=(Face(L(W/2, -D/2, OFF), L.V, L.U), D))
    for n, (f, w) in F.items():
        ho = arch2(1.7, 2.9, 8, w / 2, 0) if n in 'fr' else None; f.panel('stone', G.box(0, -.3, w, h).difference(ho) if ho else G.box(0, -.3, w, h), C_['dark'], 0, .3); stones(f, 0, w, -.2, h - .1, ho.buffer(.2) if ho else None, r, SP, .6, (.8, 1.6))
        if ho: voussoirs(f, w / 2, 0, 1.7, 2.9, r, SP); f.panel('plain', arch2(1.7, 2.9, 8, w / 2, 0), C_['black'], -.5, .02); [bm(f.p(w / 2 - .6 + k * .3, 0, -.3), f.p(w / 2 - .6 + k * .3, 2.6, -.3), .05, .05, r, C_['iron'], mat='metal') for k in range(5)]
        [cbox('stone', f.p(u, h / 2, .1), (.3, h / 2, .16), frame(f.A), C_['stone'], .06) for u in (.35, w - .35)]
    cbox('stone', L(0, 0, h + .12), (W/2 + .3, .2, D/2 + .3), L.ax(), C_['stone'], .07); n = 7                         # a barrel roof of long stones
    for k in range(n):
        a = np.pi * (k + .5) / n; o = L.V * np.cos(a) * D * .5 + V3(0, 1, 0) * np.sin(a) * D * .36; t = unit(-L.V * np.sin(a) * D * .5 + V3(0, 1, 0) * np.cos(a) * D * .36); [cbox('stone', L(u * W/3, 0, h + .3) + o * .95, (W/6 - .01, .16, D * .5 * np.pi / n * .52), np.stack([L.U, np.cross(t, L.U), t], 1), shade(SP[r.integers(4)], r), .06, .015, 0, r) for u in (-1, 0, 1)]
    bag.hull([L(u, D * .48 * np.cos(a), h + .3 + np.sin(a) * D * .36) for u in (-W/2, W/2) for a in np.linspace(0, np.pi, 6)])
def graves_(r):
    for i, (x, y, g, k) in enumerate(GRAVES):
        h = gh(x, y); L = Loc((x, y), rot(g)); t = axes(0, 0, r.normal() * 7) if r.random() < .7 else axes(0, r.normal() * 12, r.normal() * 12); c = shade(SP[r.integers(4)], r)
        [cbox('stone', L(0, s * .55 + .1, h + .06), (.48, .12, .5), L.ax() @ axes(0, r.normal() * 3), c * .9, .05, .03, 0, r) for s in (-1, 1)]; B = L.ax() @ t; b = L(0, -1.0, h)
        if k == 0: cbox('stone', b + V3(0, .55, 0), (.5, .75, .14), B, c, .08, .05, .3, r)
        elif k == 1: cbox('stone', b + V3(0, .4, 0), (.45, .6, .14), B, c, .06, .03, 0, r); lathe('stone', b + B @ V3(0, .98, -.14), [(0, 0), (.45, 0), (.45, .28), (0, .28)], c, np.stack([B[:, 0], B[:, 2], B[:, 1]], 1) * [1, 1, 1], 14)
        elif k == 2: cbox('stone', b + V3(0, .75, 0), (.13, .95, .11), B, c, .05, .02, 0, r); cbox('stone', b + B @ V3(0, 1.15, 0), (.42, .13, .10), B, c, .05, .02, 0, r); cbox('stone', b + V3(0, .1, 0), (.4, .2, .3), B, c, .06, .02, 0, r)
        else: cbox('stone', b + V3(0, .35, 0), (.5, .5, .16), B, c, .1, .10, 0, r); cbox('stone', b + V3(r.normal() * .3, .1, .8), (.35, .12, .22), axes(r.uniform(0, 90), 10), c, .06, .05, 0, r)
        bag.hull(_boxpts(b + V3(0, .5, 0), V3(.45, .55, .16), L.ax())); [tuft(x + r.normal() * .6, y + r.normal() * .9, h, r, .4) for _ in range(3)]
        if i % 6 == 2: p = L(.6, -.9, h); lathe('metal', p, [(0, 0), (.1, 0), (.1, .03), (.07, .05), (.07, .22), (.1, .24), (.02, .34), (0, .34)], C_['iron'], None, 7)
    # an old fence, half down
    q = smooth([(-13.5, 40), (-20, 41.4), (-27, 41.2), (-34, 40.4)]); 
    for a, b in zip(q[::3], q[3::3]):
        ha, hb = gh(*a), gh(*b); t = r.normal() * .12; bm(W3(a, ha - .1), W3(a, ha + 1.5) + V3(t, 0, t), .16, .16, r, C_['iron'], mat='metal'); 
        if r.random() < .75: [bm(W3(a, ha + z), W3(b, hb + z), .05, .06, r, C_['iron'], mat='metal') for z in (.35, 1.2)]; [bm(W3(a + (b - a) * s, ha + .1), W3(a + (b - a) * s, ha + r.uniform(1.2, 1.55)), .04, .04, r, C_['iron'], mat='metal') for s in np.linspace(.1, .9, 7)]
def rooms(r):
    """Cellar and Undercroft, and the ways to them"""
    for d in DOORS:
        o, dd, w = d['o'], d['d'], d['w']; s = V3(-dd[1], dd[0]); L_ = np.hypot(*(d['i'] - o)); L = Loc(o, np.stack([s, dd], 1)); fl = lambda v: float(d['f'](np.array([o + dd * v]))[0]); up = d['up']
        if d['porch']:                                        # a stone gate standing out of the rock
            F = Face(L(-w/2 - 1.1, .2, OFF), L.U, -L.V); z0 = d['z0']; W = w + 2.2; ho = arch2(w, up + .05, 10, W / 2, z0 - .05); F.panel('stone', G.box(0, z0 - .8, W, z0 + 3.9).difference(ho), C_['dark'], 0, .6); stones(F, 0, W, z0 - .6, z0 + 3.8, ho.buffer(.28), r, SP, .6, (.6, 1.2), (.03, .12)); voussoirs(F, W / 2, z0 - .05, w, up + .05, r, SP, .42, .2)
            for e in (-1, 1): z = z0 - .5; Fs = Face(L(e * W / 2, .2 if e > 0 else d['deep'], OFF), L.V * e, L.U * e); Fs.panel('stone', G.box(0, z, d['deep'] - .2, z0 + 3.9), C_['dark'], 0, .05); stones(Fs, 0, d['deep'] - .2, z, z0 + 3.8, None, r, SP, .6, (.6, 1.2), (.03, .12)); [cbox('stone', L(e * (W / 2 - .1), .05, z0 - .3 + .62 * k), (.42 - .03 * (k % 2) * 4, .3, .42), L.ax(), shade(SP[r.integers(4)], r), .07, .02, 0, r) for k in range(7)]
            u = -W/2 - .15
            while u < W/2: w_ = min(r.uniform(.8, 1.4), W/2 + .15 - u); cbox('stone', L(u + w_ / 2, d['deep'] / 2 + .05, z0 + 4.0), (w_ / 2 - .01, .2, d['deep'] / 2 + .05), L.ax(), shade(C_['stone'], r), .07, .02, 0, r); u += w_
            ivy(L(-W/2 + .8, .1, z0 + 4.1), -L.V, 2, 2.2, r); ivy(L(W/2 - .4, .1, z0 + 4.1), -L.V, 1.2, 1.4, r); [cbox('metal', L(e * (w / 2 + .62), -.02, z0 + 2.0), (.12, .3, .05), L.ax(), C_['iron'], .02) for e in (-1, 1)]; chain(L(-w/2 - .6, -.08, z0 + 2.2), L(-w/2 - .6, -.08, z0 + .9), 0, .09)
        n0 = .9 if d['porch'] else .8                         # timber sets down the passage
        for v in np.arange(n0, L_ + .1, 1.7 if d['porch'] else 9):
            z = fl(v); [bm(L(e * (w / 2 - .1), v, z - .1), L(e * (w / 2 - .14), v, z + up - .1), .2, .22, r) for e in (-1, 1)]; bm(L(-w/2, v, z + up - .14), L(w/2, v, z + up - .14), .24, .26, r)
            if d['porch'] and v < L_ - 1.6: [cbox('wood', L(-w/2 + .2 + k * (w - .4) / 5, v + .85, fl(v + .85) + up - .03), (.17, .025, .86), L.ax() @ axes(r.normal()), wood(r) * .7, .012, .01, 0, r) for k in range(6)]
        if d['porch'] and L_ > 5: [tube('metal', [L(w/2 - .12, v, fl(v) + 2.1) for v in np.linspace(.4, L_, 9)], .09, C_['rust'], 7), rope(L(-w/2 + .2, .5, fl(.5) + up - .3), L(-w/2 + .2, L_, fl(L_) + up - .3), .3, .02)]
    # Undercroft: ribs, pillars, stores of the dead, a pump
    x0, x1, y0, y1 = -35, -26, 20.5, 27.5; f, c = UNDER['floor'], UNDER['floor'] + UNDER['h']
    for x in (-32.4, -28.6): 
        lathe('stone', V3(x, Y(f), 24.6), [(.62, 0), (.62, .25), (.44, .4), (.43, 1.3), (.42, 2.3), (.62, 2.6), (.62, 2.8)], C_['stone2'], None, 12, solid=False); bag.hull([V3(x + .42 * np.cos(a), Y(z), 24.6 + .42 * np.sin(a)) for a in np.arange(8) * .785 for z in (f, c)])
        for e in (-1, 1):
            t = np.linspace(0, np.pi, 8); p = [V3(x, Y(c - .55 + .42 * np.sin(q)), 24.6 + e * (1.55 - 1.45 * np.cos(q))) for q in t]; [beam('stone', a, b, .34, .3, shade(C_['stone2'], r), .05, .01, r=r) for a, b in zip(p, p[1:])]
    for x in (-34.7, -26.3): [beam('stone', a, b, .34, .3, shade(C_['stone2'], r), .05, .01, r=r) for a, b in zip(*(lambda p: (p, p[1:]))([V3(x, Y(f + .2 + 2.6 * np.sin(q) ** .6), 24 - 3.2 * np.cos(q)) for q in np.linspace(.05, np.pi - .05, 9)]))]
    for i, (x, y, g) in enumerate(((-34.1, 22.0, 90), (-34.1, 26.4, 90), (-27.0, 22.0, 90))):    # stone chests
        L = Loc((x, y), rot(g)); cbox('stone', L(0, 0, f + .38), (1.0, .4, .45), L.ax(), shade(C_['stone'], r), .06, .01, 0, r); cbox('stone', L(.12 * (i - 1), .1 * (i % 2), f + .86), (1.08, .1, .52), L.ax() @ axes(6 * (i - 1)), shade(C_['stone'], r), .05, .02, 0, r); bag.hull(_boxpts(L(0, 0, f + .45), V3(1, .5, .45), L.ax()))
    barrel(-26.7, 26.9, f, r); barrel(-27.6, 27.0, f, r, .85); crate(-26.7, 25.8, f, .8, r, 8); crate(-26.7, 25.8, f + .8, .5, r, 30)
    c_ = V3(-28.0, Y(f), 21.1); lathe('metal', c_, [(.45, 0), (.45, .1), (.3, .14), (.3, .9), (.38, .95), (.38, 1.1), (.2, 1.2), (0, 1.2)], C_['bronze'], None, 12); tube('metal', [c_ + V3(0, 1.1, 0), c_ + V3(0, 2.2, -.2), c_ + V3(.3, 2.5, -.4), c_ + V3(1.7, 2.5, -.4)], .09, C_['rust'], 8); bag.hull([c_ + V3(.4 * np.cos(a), z, .4 * np.sin(a)) for a in np.arange(6) for z in (0, 1.1)]); lathe('metal', c_ + V3(0, 1.0, .42), [(.22, -.03), (.28, -.03), (.28, .03), (.22, .03), (.22, -.03)], C_['rust'], axes(0, 0, 90), 12)
    rubble(-31, 26.6, 0, 0, r); [cbox('stone', V3(-33 + r.normal() * 1.4, Y(f + .08), 26.8 + r.normal() * .3), (r.uniform(.1, .3), .1, r.uniform(.1, .25)), axes(r.uniform(0, 90), 10), shade(SP[r.integers(4)], r), .05, .03, 0, r) for _ in range(12)]
    for p in ((-32.4, 23.7), (-28.6, 25.5), (-34.2, 21.4), (-41, 23.55), (-29.9, 19.2), (-29.0, 30.2)): lamp(V3(p[0], Y(f + 2.1) if p[0] > -34 and 20.5 < p[1] < 27.5 else Y(3.0 if p[0] < -36 else 3.9 if p[1] < 20 else 3.0), p[1]), r)
    # Cellar: shelves with bottles, casks on a rack, hanging things
    L = Loc((-38, -22.8), rot(-8)); f = 3.0
    for k in range(3): barrel(*(L.c + L.R @ [2.6, -1.3 + k * 1.15]), f + .15, r, 1.0, lying=0 - 8); 
    barrel(*(L.c + L.R @ [2.6, -.75]), f + .85, r, 1.0, lying=-8); [bm(L(2.2 + .75 * q, -2, f + .08), L(2.2 + .75 * q, 1.6, f + .08), .14, .14, r) for q in (0, 1)]; bag.hull(_boxpts(L(2.65, 0, f + .6), V3(.55, .65, 1.6), L.ax()))
    for z in (.5, 1.1, 1.7): cbox('wood', L(-1.9, -2.75, f + z), (1.0, .03, .2), L.ax(), wood(r), .012, .008, 0, r); [lathe('metal', L(-2.8 + k * .26, -2.72, f + z + .03), [(0, 0), (.06, 0), (.065, .14), (.025, .2), (.025, .27), (0, .27)], C_[['glass', 'rust', 'bronze'][r.integers(3)]] * .5, None, 6) for k in range(7) if r.random() < .75]
    [bm(L(-1.9 + e, -2.75, f), L(-1.9 + e, -2.75, f + 2), .08, .36, r) for e in (-1, 1)]; crate(*(L.c + L.R @ [-2.7, 1.9]), f, .85, r, 0); crate(*(L.c + L.R @ [.4, 2.0]), f, .7, r, 20); lamp(L(.2, -.2, f + 2.2), r); lamp(L(-2.6, .6, f + 2.1), r)
def cover(r):
    for i, (x, y, g) in enumerate(COVER):                     # each a different leftover, all the same size
        h = P.height(x, y) - 1.25; L = Loc((x, y), rot(g)); k = i % 4
        if k == 0: [cbox('stone', L(u, 0, h + z), (w, .3, .47), L.ax() @ axes(r.normal() * 2), shade(SP[r.integers(4)], r), .08, .04, 0, r) for u, z, w in ((-.66, .3, .62), (.62, .3, .66), (-.2, .93, .95))]; cbox('stone', L(1.0, .1, h + .75), (.26, .18, .34), L.ax() @ axes(12, 8), SP[2], .06, .04, 0, r)
        elif k == 1: crate(*(L.c + L.R @ [-.75, 0]), h, 1.0, r, g + 3); crate(*(L.c + L.R @ [.35, 0]), h, .95, r, g - 5); barrel(*(L.c + L.R @ [1.15, .05]), h, r); [cbox('wood', L(q, 0, h + 1.08 + .05 * j), (1.1, .035, .16), L.ax() @ axes(4 * j + r.normal() * 3), wood(r), .015, .01, 0, r) for j, q in enumerate((-.3, .1))]; crate(*(L.c + L.R @ [-.5, .1]), h + 1.0, .3, r, 10)
        elif k == 2: [bm(L(u, -.35, h - .1), L(u, .1, h + 1.3), .16, .16, r) for u in (-1.2, 0, 1.2)]; [bm(L(u, .5, h), L(u, .05, h + 1.0), .13, .13, r) for u in (-1.2, 1.2)]; [cbox('wood', L(r.normal() * .05, -.3 + .28 * j, h + .2 + .3 * j), (1.32, .14, .04), L.ax() @ axes(0, r.normal() * 1.2, -18), wood(r), .02, .012, 0, r) for j in range(4)]; cbox('metal', L(.5, -.12, h + .75), (.42, .4, .03), L.ax() @ axes(0, 4, -18), C_['rust'], .02); [cbox('cloth', L(-1.0 + q * .5, .4, h + .14), (.27, .15, .2), L.ax() @ axes(r.normal() * 9), C_['canvas'] * .7, .1, .02, 0, r) for q in range(5)]
        else: cbox('stone', L(-.3, 0, h + .62), (.98, .62, .46), L.ax() @ axes(0, 2), shade(SP[r.integers(4)], r), .14, .06, 0, r); cbox('stone', L(.98, 0, h + .36), (.36, .38, .42), L.ax() @ axes(8, -5), shade(SP[1], r), .1, .05, 0, r); [tube('metal', [L(q, .0, h + 1.2), L(q + .1, .05, h + 1.55), L(q + .3 * e, .1, h + 1.8)], .022, C_['rust'], 5) for q, e in ((-.8, -1), (-.3, 1), (.2, 1))]
        [tuft(x + r.normal() * 1.2, y + r.normal() * .8, h, r, .35) for _ in range(4)]
def green(r):
    for x, y, s in [(-22.5, -31, 2), (-52, -13, 1.8), (-43, -9.5, 2.2), (-67.5, -29.5, 2.4), (-62.6, -4.6, 1.7)]: weep(x, y, s * .95, r, 'red' if s in (1.7, 2.2) else 'leaf2', .6)
    for x, y, s in [(-32, 39, 2.4), (-14, 37.5, 2.6), (-45, 39, 2.8), (-59, 42, 2.4), (-34, -8, 2.0), (-24.6, -16.4, 1.9), (-31.5, 28.0, 1.8), (-18, 23, 2), (-9, -29.5, 2.2), (-13, -35.5 + 4.6, 1.8)]: weep(x, y, s, r)
    for x, y, q, h in [(-79, -22, 5, 12), (-68, -37, 5, 13), (-25.5, -48.5, 4, 10), (-87, 12, 5, 9), (-85, 38, 5, 8), (-64, 48, 5, 7), (-28, 45, 4, 6), (-10, -41, 4, 11), (-47, 46, 4, 6)]:    # crags round the rim
        n0 = 3
        for k in range(n0): a = k * 2.1 + r.uniform(-.4, .4); d = q * (.12 if k == 0 else .5); t = h * (1 if k == 0 else r.uniform(.45, .75)); e = q * (.62 if k == 0 else r.uniform(.36, .46)); c = V3(x + np.cos(a) * d, Y(-14), y + np.sin(a) * d); crag(c, e, e * r.uniform(.8, 1), t + 14, r, 4 if k == 0 else 3, .42, foot=.5, n=36, m=32, solid=True)
        [tuft(x + r.normal() * q * .5, y + r.normal() * q * .5, P.bare(x, y) or 0, r, .5) for _ in range(5) if P.bare(x, y) is not None]
    e = G.Polygon(OUT0); inner = e.buffer(-1.0)
    grass(inner.intersection(G.box(-90, 27, 0, 50)), 340, r, .5); grass(inner.intersection(G.box(-90, -50, 0, -30)), 160, r, .5); grass(inner.intersection(G.box(-90, -30, -62, 24)), 110, r, .5); grass(G.box(-46, -20, -14, 30), 240, r, .4)
    for x, y, q, n in [(-14, -4, 2.5, 10), (-40, 19, 3, 14), (-26, -26.2, 1.6, 9), (-44.5, -30.6, 1.6, 9), (-61, -16.5, 1.4, 9), (-66, -7, 1.3, 9), (-72.5, 6, 2, 9), (-63, 4, 2, 10), (-20, -14, 2, 10), (-36, 4, 2.2, 10), (-9, 11.5, 2, 10), (-48, 2, 2, 8), (-56, 34, 2, 9), (-20, 27.5, 2, 10), (-3, 33, 2, 9)]: rubble(x, y, q, n, r)
def edge(r):
    """a low wall where the hill ends, broken, roped off where it has gone"""
    e = G.Polygon(OUT0).buffer(-1.1).exterior; L_ = e.length; at = lambda d: np.array(e.interpolate(d % L_).coords[0]); d = 0; crag = [(-79, -22), (-68, -37), (-25.5, -48.5), (-87, 12), (-85, 38), (-64, 48), (-28, 45), (-10, -41), (-47, 46)]
    while d < L_:
        run = r.uniform(3, 9); gap = r.uniform(2, 4.5); z0 = None
        for k in np.arange(0, run, 1.15):
            p = at(d + k + .55)
            if p[0] > -.6 or min(np.hypot(*(p - V3(*c))) for c in crag) < 3.4 or P.bare(*p) is None or np.hypot(*(p - BASE)) < 12.4: continue
            t = unit(at(d + k + .9) - at(d + k + .2)); h = gh(*p); n = 2 if .6 < k < run - 1.4 else 1; B = frame((t[0], 0, t[1]))
            for j in range(n): cbox('stone', W3(p, h + .24 + .48 * j), (.56, .235, .34), B @ axes(r.normal() * 1.5), shade(SP[r.integers(4)], r), .07, .03, 0, r)
            if n == 2: r.random() < .8 and cbox('stone', W3(p, h + 1.03), (.58, .09, .42), B, shade(C_['stone'], r), .05, .02, 0, r)
            bag.hull(_boxpts(W3(p, h + .3 * n), V3(.57, .3 * n + .1, .34), B)); r.random() < .3 and ivy(W3(p, h + .5 * n) + B[:, 2] * .3, B[:, 2], 1.2, .8, r)
        ps = [at(d + run + q) for q in np.arange(.3, gap, 1.9)]; ps = [p for p in ps if p[0] < -.6 and P.bare(*p) is not None and np.hypot(*(p - BASE)) > 12.4 and min(np.hypot(*(p - V3(*c))) for c in crag) > 3]
        for p in ps: bm(W3(p, gh(*p) - .2), W3(p, gh(*p) + 1.15) + V3(r.normal() * .06, 0, r.normal() * .06), .15, .15, r)
        for p, q in zip(ps, ps[1:]): [rope(W3(p, gh(*p) + z), W3(q, gh(*q) + z), .16, .03) for z in (.6, 1.02)]
        d += run + gap
def bush(x, y, s, r, col='leaf2'):
    h = P.bare(x, y)
    if h is None: return
    for k in range(3): q = k * 2.1 + r.uniform(0, 1); c = V3(x + np.cos(q) * s * .4, Y(h) + s * .3, y + np.sin(q) * s * .4); e = s * r.uniform(.45, .65); ball('leaf', c, e * .68, C_[col] * .5, int(r.integers(1e6)), .1, (8, 5), (1, .8, 1))
    n = int(70 + 60 * s)
    for k in range(n):
        q, el = k * 2.39996 + r.normal() * .1, np.arcsin(np.clip(-.12 + 1.1 * (k + .5) / n, -1, 1)); o = V3(np.cos(q) * np.cos(el), np.sin(el) * .8, np.sin(q) * np.cos(el)); p = V3(x, Y(h) + s * .24, y) + o * s * (.66 + .07 * np.sin(q * 3 + el * 5) + r.normal() * .03); w = unit(np.cross(o, (0, 1, 0.1))) * s * .085; up = unit(o * .5 + V3(0, .75, 0) + w * r.normal() * 4); l = s * r.uniform(.16, .24); kk = shade(C_[col], r, .16) * (.75 + .4 * max(o[1], 0))
        for e in (-1, 0, 1): d = unit(up + w / np.linalg.norm(w) * e * .8 + o * (.25 if e else .05)); b_ = unit(np.cross(d, o)) * s * .05; V = np.array([p, p + d * l * .5 - b_ + o * .02, p + d * l * .5 + b_ + o * .02, p + d * l]); F = np.array([(0, 2, 1), (1, 2, 3)]); bag.add('leaf', V, np.tile(unit(o + V3(0, .4, 0)), (4, 1)), np.array([kk * .6, kk, kk, kk * 1.35]), np.r_[F, F[:, ::-1]], False)
def wreck(x, y, g, r):
    """a farm cart with a wheel off"""
    h = gh(x, y); B = axes(g) @ axes(0, 9, 5); c = V3(x, Y(h) + .72, y); [cbox('wood', c + B @ V3(0, 0, -.62 + k * .25), (1.5, .035, .115), B, wood(r), .015, .01, 0, r) for k in range(6) if k != 3]; [cbox('wood', c + B @ V3(0, .2 + .24 * j, s * .78), (1.5, .1, .03), B, wood(r), .015, .01, 0, r) for j in range(2) for s in (-1, 1) if (j, s) != (1, 1)]; [bm(c + B @ V3(1.4, -.05, s * .5), c + B @ V3(3.1, -.42, s * .42), .09, .09, r) for s in (-1, 1)]
    for p, R in ((c + B @ V3(-.4, -.18, .98), B @ axes(0, 0, 90)), (c + V3(1.0, -.55, -2.0), axes(40, 6))):
        lathe('wood', p, [(.5, -.05), (.62, -.05), (.62, .05), (.5, .05), (.5, -.05)], C_['timber'], R, 16); lathe('wood', p, [(0, -.11), (.11, -.11), (.11, .11), (0, .11)], C_['timber2'], R, 8); [beam('wood', p, p + R @ V3(np.cos(a) * .55, 0, np.sin(a) * .55), .05, .06, C_['timber2'], .01) for a in np.arange(8) * .785]
    bag.hull(_boxpts(c, V3(1.5, .5, .8), B))
def lawns(r):
    for q in [(-79, -4), (-81, 4), (-76, 14), (-72, -21), (-60, -36), (-49, -42), (-30, -43.5), (-20, -41), (-79, 8), (-75.5, 0), (-60, 38), (-41, 40), (-23, 40), (-10, 36), (-35, 32), (-67, -24), (-55, 40), (-24, -31.5), (-43, -13), (-36, -18), (-39, 9), (-43, 2), (-22, 19), (-28, 27), (-19, 26), (-12, -24), (-6, -26), (-6, 22), (-76, 43), (-70, 43.6)]: bush(q[0] + r.normal() * .4, q[1] + r.normal() * .4, r.uniform(.8, 1.4), r, ['leaf2', 'leaf'][r.integers(2)])
    wreck(-76.5, 5.5, 60, r); wreck(-42, -41.5, 170, r)
    for x, y, q, n in ((-77.5, -9, 2, 9), (-80, 10, 2.4, 10), (-72, -27, 2, 9), (-57, -37, 2, 8), (-26, 43 - 4, 2, 8), (-8, -34, 2, 9)): rubble(x, y, q, n, r, 1.3)
    # a watching place over the valley: a bench, a dead spyglass, a mended rail
    x, y = -78.5, .5; h = gh(x, y); L = Loc((x, y), rot(98)); [cbox('stone', L(u, 0, h + .22), (.16, .22, .26), L.ax(), C_['stone'], .05, .02, 0, r) for u in (-.8, .8)]; [cbox('wood', L(0, v, h + .49), (1.15, .045, .13), L.ax(), wood(r), .02, .01, 0, r) for v in (-.15, .15)]; p = L(2.0, -.6, h); lathe('metal', p, [(.2, 0), (.06, .12), (.05, 1.15), (.1, 1.2)], C_['iron'], None, 8); [beam('metal', p + V3(0, 1.3, 0) - L.V * -.35, p + V3(0, 1.42, 0) - L.V * .5, .16, .16, C_['bronze'], .05)]
def clutter(r):
    """beside the doors of the old town"""
    for i, h in enumerate(H):
        L = Loc(h.c, h.R); us = {0: (-3.4, 3.3), 1: (.0,), 2: (3.2,)}[h.mode]
        for u in us:
            q = h.w([[u, -h.D / 2 - .5]])[0]; z = gh(*q); k = r.integers(4)
            if RA.at(q)[1][0] < 3.2: continue
            if k == 0: barrel(*q, z, r); barrel(*(q + L.R @ [.8, 0]), z, r, .85)
            elif k == 1: crate(*q, z, .85, r, h.g); crate(*q, z + .85, .5, r, h.g + 15)
            elif k == 2: [bm(L(u + a, -h.D / 2 - .7, z), L(u + a + .1, -h.D / 2 - .05, z + 2.8), .1, .1, r) for a in (-.25, .25)]; [bm(L(u - .25 + .035 * j, -h.D / 2 - .68 + .068 * j, z + .3 * j), L(u + .25 + .035 * j, -h.D / 2 - .68 + .068 * j, z + .3 * j), .06, .06, r) for j in range(1, 9)]
            else: [cbox('cloth', W3(q, z + .16 + .27 * (j // 2)) + L.U * (.5 * (j % 2) - .2), (.3, .16, .22), L.ax() @ axes(r.normal() * 9), C_['canvas'] * .75, .12, .03, 0, r) for j in range(4)]
        for u in (-h.W / 2 + .5, h.W / 2 - .4): q = h.w([[u, h.D / 2 + .6]])[0]; z = P.height(*q); z is not None and (r.random() < .5 and (crate(*q, z, .8, r, h.g + r.normal() * 8) or 1) or barrel(*q, z, r, r.uniform(.8, 1)))
        if i in (0, 2, 5, 8): p = L(h.W * .2, -h.D / 2 - .4, h.mid + .1); bm(p + L.V * .3, p - L.V * .9, .1, .1, r); [rope(p - L.V * q, p - L.V * q - V3(0, .35, 0), 0, .015) for q in (.2, .8)]; cbox('wood', p - L.V * .5 - V3(0, .68, 0), (.03, .34, .46), L.ax() @ axes(0, 0, r.normal() * 4), wood(r), .02, .01, 0, r)
def inside(r):
    """who lived in the houses you can walk through: a kitchen, a joiner's, a place to sleep"""
    for i, h in enumerate(H):
        if h.mode != 1: continue
        L = Loc(h.c, h.R); W, D = h.W, h.D; fl = lambda u, v: float(h.fl(h.w([[u, v]]))[0]); e = -1 if h.back > 0 else 1; kind = (i + (i > 5)) % 3      # e: the side away from the back door
        at = lambda u, v, z=0.: L(u, v, fl(u, v) + z); xy = lambda u, v: h.w([[u, v]])[0]; box_ = lambda u, v, z, a, b, c, m='wood', col=None, g=0: cbox(m, at(u, v, z), (a, c, b), L.ax() @ axes(g), wood(r) if col is None else col, .02 if m == 'wood' else .05, .012, 0, r); solid = lambda u, v, a, b, z: bag.hull(_boxpts(at(u, v, z / 2), V3(a, z / 2, b), L.ax()))
        ub, vb = e * (W / 2 - 1.15), D / 2 - .85               # the quiet corner
        if kind == 0:                                         # hearth, with a hood going up
            for j in range(3): [box_(ub + s * .78, vb + .02, .22 + .44 * j, .2, .36, .215, 'stone', shade(SP[r.integers(4)], r)) for s in (-1, 1)]
            box_(ub, vb, 1.42, 1.1, .46, .13, 'stone', C_['stone']); box_(ub, vb + .02, .06, .62, .36, .07, 'stone', C_['dark']); [box_(ub, vb + .08 + .0 * j, 1.75 + .42 * j, .8 - .14 * j, .34 - .03 * j, .22, 'stone', shade(SP[r.integers(4)], r)) for j in range(3)]; solid(ub, vb, 1.05, .45, 1.6)
            [bm(at(ub + a, vb - .1, .16), at(ub + b, vb + .15, .3), .1, .1, r, C_['black']) for a, b in ((-.3, .3), (.3, -.25), (0, .1))]; lathe('metal', at(ub, vb - .02, .62), [(0, -.2), (.2, -.16), (.26, 0), (.22, .14), (.25, .17), (.2, .17), (.18, 0)], C_['iron'], None, 12); tube('metal', [at(ub, vb - .02, .78), at(ub, vb - .02, 1.3)], .015, C_['iron'], 4)
        elif kind == 1:                                       # bench, tools over it
            box_(ub, vb, .92, 1.0, .36, .05); [box_(ub + s * .82, vb + q, .45, .06, .06, .45) for s in (-1, 1) for q in (-.26, .26)]; box_(ub, vb, .3, .86, .3, .025); solid(ub, vb, 1.0, .38, 1.0); box_(ub - .5, vb, 1.05, .12, .1, .09, 'metal', C_['iron']); box_(ub + .35, vb + .05, 1.0, .4, .1, .035, g=12)
            [(bm(at(ub + q, vb + .36, 1.5), at(ub + q + .03, vb + .36, 1.95), .045, .045, r), box_(ub + q, vb + .34, 1.98, .11, .03, .06, 'metal', C_['rust'])) for q in (-.7, -.35, .05, .45, .8)]; box_(ub, vb + .38, 1.75, 1.05, .02, .05)
        else:                                                 # two bunks, one bed of straw
            for z in (.42, 1.45): box_(ub, vb - .02, z, 1.0, .42, .035); box_(ub + .05, vb - .02, z + .1, .9, .36, .07, 'cloth', C_['canvas'] * r.uniform(.6, .9)); box_(ub - .68, vb, z + .2, .2, .28, .06, 'cloth', C_['bone'] * .7)
            [box_(ub + s * .98, vb + q, 1.0, .05, .05, 1.0) for s in (-1, 1) for q in (-.4, .4)]; solid(ub, vb, 1.0, .45, 1.6)
        us = -e * (W / 2 - .72)                               # shelves on the other side wall
        for z in (.75, 1.3, 1.85):
            z += r.normal() * .02; cbox('wood', at(us + e * -.02, -.2, z), (.2, .025, 1.15), L.ax() @ axes(0, r.normal() * 1.2), wood(r), .012, .008, 0, r)
            for q in np.arange(-.95, .95, .27):
                if r.random() < .7: g = r.integers(3); p = at(us, -.2 + q, z + .025); lathe('metal' if g else 'stone', p, [[(0, 0), (.09, 0), (.12, .1), (.07, .2), (.08, .23), (0, .23)], [(0, 0), (.055, 0), (.06, .16), (.025, .22), (.025, .28), (0, .28)], [(0, 0), (.1, 0), (.1, .16), (0, .16)]][g], C_[['warm', 'glass', 'rust'][g]] * r.uniform(.45, .8), None, 8)
        [box_(us, -.2 + q, 1.0, .19, .035, 1.0) for q in (-1.15, 1.15)]
        q = xy(us + e * .05, 1.75); barrel(*q, fl(us, 1.75), r, .95); r.random() < .6 and crate(*xy(us + e * .1, D / 2 - .95), fl(us, D / 2 - .95), .7, r, h.g + 6)
        # a table in the middle of the room's quiet side, a stool knocked over
        ut, vt = e * (W * .20), .25; box_(ut, vt, .8, .42, .72, .04, g=5); [box_(ut + a * .33, vt + b * .6, .4, .045, .045, .4) for a in (-1, 1) for b in (-1, 1)]; solid(ut, vt, .42, .72, .84); lathe('metal', at(ut + .1, vt - .3, .84), [(0, 0), (.13, .0), (.17, .07), (.15, .07), (0, .02)], C_['brass'] * .8, None, 10); lathe('stone', at(ut - .1, vt + .25, .84), [(0, 0), (.08, 0), (.1, .1), (.05, .2), (.06, .24), (0, .24)], C_['bone'] * .8, None, 9)
        c = at(ut - e * .75, vt + .7, .17); B = L.ax() @ axes(30, 88); lathe('wood', c, [(0, 0), (.17, 0), (.17, .05), (0, .05)], C_['timber2'], B, 10); [bm(c + B @ V3(np.cos(a) * .1, .04, np.sin(a) * .1), c + B @ V3(np.cos(a) * .16, .42, np.sin(a) * .16), .04, .04, r) for a in (0, 2.1, 4.2)]
        # hung from the beams: bundles, a pan, a coil of rope; on the wall a torn cloth
        for k in range(6):
            u, v = r.uniform(-W / 2 + 1, W / 2 - 1), -D / 2 + .9 + 1.15 * r.integers(1, 5); p = L(u, v, h.mid - .46); l = r.uniform(.25, .45); rope(p, p - V3(0, l, 0), 0, .012)
            if k % 3 == 0: [bag.add('leaf', np.array([p - V3(0, l, 0), p - V3(0, l + .3, 0) + s_ * .05, p - V3(0, l + .42, 0) + s_ * .16]), np.tile(unit(V3(0, .5, 0) + s_), (3, 1)), np.array([C_['leaf2'] * .6] * 3), np.array([(0, 1, 2), (0, 2, 1)]), False) for s_ in [V3(np.cos(a), 0, np.sin(a)) + V3(0, .1, 0) for a in np.arange(9) * .7]]; ball('leaf', p - V3(0, l + .2, 0), .09, C_['leaf2'] * .55, k, .1, (6, 5), (1, 2, 1))
            elif k % 3 == 1: lathe('metal', p - V3(0, l + .1, 0), [(0, -.02), (.17, -.02), (.2, .05), (.17, .05), (0, .0)], C_['bronze'], axes(r.uniform(0, 180), 90), 12)
            else: tube('wood', [p - V3(0, l + .16, 0) + V3(np.cos(a) * .15, np.sin(a) * .17, .01) for a in np.arange(10) * .628], .035, C_['rope'], 5, closed=True)
        F = Face(at(e * (W / 2 - .47), 0) * [1, 0, 1], L.V, -L.U * e); z = fl(e * W / 2, 0) + 2.35; g = np.array([[F.p(-1.0 + 2.0 * a / 6, z - 1.25 * b / 3 - .08 * np.sin(a / 6 * np.pi) - (.25 * abs(np.sin(a * 2.3)) if b == 3 else 0), .05 + .03 * np.sin(a * 2.1)) for b in range(4)] for a in range(7)]); I, J = np.mgrid[:6, :3]; q = (I * 4 + J).ravel(); f = np.r_[np.c_[q, q + 1, q + 5], np.c_[q, q + 5, q + 4]]; V = g.reshape(-1, 3); N = F.N; f = f if np.cross(V[f[0][1]] - V[f[0][0]], V[f[0][2]] - V[f[0][0]]) @ N > 0 else f[:, ::-1]; bag.add('cloth', V, np.tile(N, (len(V), 1)), C_[['canvas2', 'blue', 'canvas'][kind]] * (.7 if kind != 1 else .0) + (C_['red'] * .5 if kind == 1 else 0), f, False); bm(F.p(-1.15, z + .04, .06), F.p(1.15, z + .04, .06), .05, .05, r)
        for _ in range(9): u, v = r.uniform(-W / 2 + .8, W / 2 - .8), r.uniform(-D / 2 + .7, D / 2 - .7); s = r.uniform(.05, .16); cbox('stone' if r.random() < .6 else 'wood', at(u, v, s * .5), (s * 1.4, s * .6, s), axes(r.uniform(0, 180), 8), shade(SP[r.integers(4)], r) if r.random() < .6 else wood(r), .02, .02, 0, r)
def lanterns(r):
    """lamps on brackets and posts out of doors: pools of light on the ways"""
    for i, h in enumerate(H):
        if i % 2: continue
        L = Loc(h.c, h.R); u = h.W * (.46 if i % 4 else -.46); p = L(u, -h.D / 2 - .85, h.mid - .75); bm(L(u, -h.D / 2 + .1, h.mid - .02), L(u, -h.D / 2 - 1.0, h.mid - .02), .08, .08, r, C_['iron']); lamp(p, r)
    for x, y in ((-46.5, 13.2), (-22.5, 9.2), (-37.5, 31.5), (-20.5, 33.5), (-26.2, 1.6), (-9.6, -12.2), (-66.0, 11.5), (-56.5, 14.5), (-50.5, 25.5), (-27.2, -13.6), (-16.5, -27.5), (-12.4, 14.6)):
        h = P.bare(x, y)
        if h is None: continue
        a = r.uniform(0, 6.28); d = V3(np.cos(a), 0, np.sin(a)); q = V3(x, Y(h), y); bm(q - V3(0, .3, 0), q + V3(0, 2.75, 0) + d * .1, .15, .15, r); bm(q + V3(0, 2.6, 0) - d * .15, q + V3(0, 2.68, 0) + d * .75, .09, .1, r); bm(q + V3(0, 2.0, 0) + d * .08, q + V3(0, 2.6, 0) + d * .5, .07, .07, r); lamp(q + V3(0, 1.88, 0) + d * .62, r); cbox('stone', q + V3(0, .1, 0), (.3, .16, .3), axes(np.degrees(a)), shade(C_['stone'], r), .07, .04, 0, r)
def dress():
    for f in (stairs, towngates, wellyard, gardens, ruin, tomb, graves_, rooms, cover, green, edge, lawns, clutter, inside, lanterns): f(rng(f.__name__))
    for (q, b, t) in WALLS:                                   # loose garden walls
        r = rng('lw', b, t); p = smooth(q); D = np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]; at = lambda d: np.array([np.interp(d, D, p[:, 0]), np.interp(d, D, p[:, 1])]); z = b - .8
        while z < t:
            ch = r.uniform(.45, .6); d = -r.uniform(0, .5)
            while d < D[-1]: w = r.uniform(.7, 1.3); a0, a1 = max(d, 0), min(d + w, D[-1]); d += w; m = (a0 + a1) / 2; t_ = unit(at(min(m + .2, D[-1])) - at(max(m - .2, 0))); (a1 - a0 > .15 and z + ch < t + .5 * np.sin(m * 1.7) and cbox('stone', W3(at(m), z + ch / 2), ((a1 - a0) / 2 - .01, ch / 2 - .01, .43), frame((t_[0], 0, t_[1])), shade(SP[r.integers(4)], r), .06, .025, 0, r))
            z += ch
