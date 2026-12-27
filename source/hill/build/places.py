"""The landmarks: observatory, terrace, gorge, quarry, graves, well yard, crew yard, the ways under the hill."""
from layout import *; from walls import C_, shade, Run, W3 as _w, columns, blocks, W3, flags, crazy_cells; from houses import Loc, Face, bm, wood, stones, voussoirs, window, door, lamp, rope, awning, SP, tiles, roof, bag
Y = lambda h: h - OFF
def gh(x, y, d=0.): h = P.bare(x, y); h = P.height(x, y) if h is None else h; return d if h is None else h
def chain(a, b, sag=.5, size=.09, col='chain'):
    """links hanging between two points"""
    a, b = np.asarray(a, float), np.asarray(b, float); t = np.linspace(0, 1, 40)[:, None]; p = a + (b - a) * t - V3(0, 1, 0) * (4 * sag * t * (1 - t)); L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]; n = max(2, int(L[-1] / (size * 1.55))); q = np.stack([np.interp(np.linspace(0, L[-1], n), L, p[:, k]) for k in range(3)], 1)
    for i in range(n - 1): m = (q[i] + q[i+1]) / 2; R = frame(q[i+1] - q[i]) @ axes(0, 0, 90 * (i % 2)); w = [m + R @ V3(np.cos(u) * size * .95, np.sin(u) * size * .55, 0) for u in np.linspace(0, 2 * np.pi, 7)[:-1]]; tube('metal', w, size * .2, C_[col], 4, closed=True, up=R[:, 2])
def rivets(pts, n, r=.05, col='rust'):
    for p in pts: R = frame(n) ; lathe('metal', p, [(0, 0), (r, 0), (r * .8, r * .6), (0, r * .8)], C_[col] * 1.2, np.stack([R[:, 1], R[:, 0], -R[:, 2]], 1), 6)
def crate(x, y, h, s, r, turn=0): c = V3(x, Y(h) + s / 2, y); B = axes(turn); cbox('wood', c, (s/2 - .03,) * 3, B, C_['timber3'], .02); [cbox('wood', c + B @ V3(*[(q if a == i else (s/2 - .05) * e if a == (i + 1) % 3 else 0) * 1. for a in range(3)]), [.035 if a == i else .07 if a == (i + 1) % 3 else s/2 for a in range(3)], B, wood(r), .015, .005, 0, r) for i in (0, 2) for q in (-s/2, s/2) for e in (-1, 1)]; [cbox('wood', c + B @ V3((k - 1) * s / 3, s/2, 0), (s/6 - .01, .03, s/2), B, wood(r), .015, 0) for k in range(3)]; bag.hull([c + B @ (V3(a, b, d) * s / 2) for a in (-1, 1) for b in (-1, 1) for d in (-1, 1)])
def barrel(x, y, h, r, s=1., lying=None):
    R = np.eye(3) if lying is None else axes(lying, 90); c = V3(x, Y(h) + (0 if lying is None else .36 * s), y) - (0 if lying is None else R @ V3(0, .5 * s, 0)); lathe('wood', c, [(0, 0), (.30, 0), (.37, .25), (.39, .5), (.37, .75), (.30, 1.0), (.27, 1.0), (.27, .93), (0, .93)] * V3(s, s)[None] if False else np.array([(0, 0), (.30, 0), (.37, .25), (.39, .5), (.37, .75), (.30, 1.0), (.27, 1.0), (.27, .93), (0, .93)]) * s, wood(r), R, 12)
    for z in (.18, .5, .82): lathe('metal', c, np.array([(.36 + .035 * (z == .5), z - .035), (.375 + .035 * (z == .5), z), (.36 + .035 * (z == .5), z + .035)]) * s, C_['rust'], R, 12)
    if lying is None: a = np.linspace(0, 2 * np.pi, 7)[:-1]; bag.hull(np.r_[[c + V3(.37 * s * np.cos(q), z, .37 * s * np.sin(q)) for q in a for z in (0, 1. * s)]])
def rubble(x, y, rad, n, r, big=.9, pal=None):
    for _ in range(n):
        a, d, s = r.uniform(0, 6.28), rad * np.sqrt(r.random()), big * r.uniform(.15, .6) ** 1.3 + .08; p = (x + np.cos(a) * d, y + np.sin(a) * d)
        if min(RA.at(p)[1][0], RB.at(p)[1][0]) < 2.9 and s > .22: continue
        h = P.bare(*p); 
        if h is None: continue
        c = V3(p[0], Y(h) + s * .45, p[1]); R = axes(r.uniform(0, 180), r.normal() * 14, r.normal() * 14); hf = V3(s * r.uniform(.7, 1.3), s * .6, s * r.uniform(.6, 1)); cbox('stone', c, hf, R, shade((pal or SP)[r.integers(len(pal or SP))], r), .08 * min(1, s * 2), s * .12, 0, r)
        if s > .45: bag.hull(_boxpts(c, hf * .95, R))
def _boxpts(c, h, R): return np.array([c + R @ (V3(a, b, d) * h) for a in (-1, 1) for b in (-1, 1) for d in (-1, 1)])
def tuft(x, y, h, r, s=.45, col='moss2', n=6):
    for k in range(n): a = r.uniform(0, 6.28); l = s * r.uniform(.6, 1.2); b = V3(x + r.normal() * .1, Y(h) - .03, y + r.normal() * .1); o = V3(np.cos(a), 0, np.sin(a)); w = V3(-o[2], 0, o[0]) * .035; V = np.array([b - w, b + w, b + o * l * .3 + V3(0, l * .6, 0) + w * .6, b + o * l * .3 + V3(0, l * .6, 0) - w * .6, b + o * l * .65 + V3(0, l * .9, 0)]); F = np.array([(0, 1, 2), (0, 2, 3), (3, 2, 4)]); N = np.tile(unit(V3(0, 1, 0) - o * .2), (5, 1)); c = shade(C_[col], r, .15); C = np.array([c * .55, c * .55, c, c, c * 1.35]); bag.add('leaf', V, N, C, np.r_[F, F[:, ::-1]], False)
def grass(poly, n, r, s=.45, col='moss2', edge=False):
    x0, y0, x1, y1 = poly.bounds; k = 0
    while k < n:
        x, y = r.uniform(x0, x1), r.uniform(y0, y1); k += .2
        if not poly.contains(G.Point(x, y)) or x > 0: continue
        h = P.bare(x, y)
        if h is None or RA.at((x, y))[1][0] < 3.6 or RB.at((x, y))[1][0] < 2.4: continue
        k += .8; [tuft(x + r.normal() * .25, y + r.normal() * .25, h, r, s * r.uniform(.6, 1.2), col) for _ in range(2)]
def frond(p, dn, o, L_, w, c, n_, r):
    """a hanging twig full of small leaves: a strip with a saw's edge"""
    s = V3(-o[2], 0, o[0]); m = max(3, min(7, int(L_ / (w * 1.5)) + 1)); V, C, F = [], [], []
    for k in range(m):
        t0 = k / m; t1 = (k + 1.45) / m; q = p + dn * L_ * t0 - V3(0, L_ * .10 * t0 ** 2, 0) + n_ * (.02 + .02 * (k % 2)); ww = w * (1.15 - .75 * t0) * r.uniform(.85, 1.15); z = q + dn * L_ * (t1 - t0); b_ = len(V); V += [q, q - s * ww + dn * L_ / m * .55 + n_ * .02, q + s * ww + dn * L_ / m * .55 + n_ * .02, z - s * ww * .30, z + s * ww * .34]; g = .72 + .5 * t0; C += [c * g * .8, c * g, c * g, c * g * 1.3, c * g * 1.3]; F += [(b_, b_ + 1, b_ + 3), (b_, b_ + 3, b_ + 4), (b_, b_ + 4, b_ + 2)]
    F = np.array(F); bag.add('leaf', np.array(V), np.tile(n_, (len(V), 1)), np.array(C), np.r_[F, F[:, ::-1]], False)
def weep(x, y, s, r, col='leaf', hang=1., h=None, red=False):
    """a dark tree: twisted trunk, a big soft crown, strands hanging from it"""
    h = gh(x, y) if h is None else h; b = V3(x, Y(h) - .2, y); a = r.uniform(0, 6.28); lean = V3(np.cos(a), 0, np.sin(a)); H_ = 1.75 * s + 1.2; T = b + lean * .5 * s + V3(0, H_, 0); t = np.linspace(0, 1, 7)[:, None]; side = V3(-lean[2], 0, lean[0]); p = b + (T - b) * t + side * np.sin(t * 5) * .22 * s; tube('wood', p, np.interp(t[:, 0], [0, .12, 1], [.42, .26, .13]) * (.55 + s * .28), C_['timber3'] * .9, 8)
    for k in range(5): q = k * 1.256 + a; o = V3(np.cos(q), 0, np.sin(q)); tube('wood', [b + o * .75 * (.4 + s * .25) + V3(0, .12, 0), b + o * .35 + V3(0, .3, 0), b + V3(0, .8, 0)], [.05, .12, .16], C_['timber3'] * .9, 6)
    R_ = 1.05 * s; cs = [T + V3(0, .35 * s, 0)] + [T + V3(np.cos(q) * R_ * .66, r.uniform(-.05, .3) * s, np.sin(q) * R_ * .66) for q in np.arange(5) * 1.256 + a]
    for i, c in enumerate(cs):
        e = R_ * (.70 if i == 0 else r.uniform(.46, .58)); tube('wood', [T - V3(0, .3 * s, 0), (T + c) / 2, c], [.12 * s ** .5, .08, .05], C_['timber3'], 5); bag.on = True; ball('leaf', c, e * 1.0, C_[col] * .8, int(r.integers(1e6)), .06, (12, 7), (1, .66, 1)); bag.on = False
        for el, m, l in ((1.25, 9, .45), (.95, 15, .5), (.6, 20, .6), (.25, 24, .8), (-.1, 24, 1.1), (-.35, 16, .9)):
            for k in range(m):
                q = 6.283 * (k + r.uniform(-.45, .45)) / m; o = V3(np.cos(q), 0, np.sin(q)); p = c + o * e * np.cos(el) * r.uniform(.94, 1.04) + V3(0, e * .66 * np.sin(el) + .03, 0); L_ = e * l * r.uniform(.6, 1.3) * (hang if el < .1 else 1); frond(p, unit(o * max(np.sin(el), .04) * 1.1 - V3(0, 1, 0) * (np.cos(el) if el > 0 else 1)), o, L_, e * r.uniform(.075, .125), shade(C_[col], r, .17), unit(o * np.cos(el) + V3(0, np.sin(el) + .25, 0)), r)
    bag.hull(np.array([b + V3(np.cos(q) * .3, z, np.sin(q) * .3) for q in np.arange(6) for z in (0, 2.6)]))
def ivy(p, n_, w, l, r, col='leaf2'):
    """leaves hanging over an edge: p a point on it, n_ outward"""
    A_x = unit(np.cross(n_, (0, 1, 0)))
    for k in range(int(w * 6)):
        x = r.uniform(-w/2, w/2); e = l * r.uniform(.25, 1) * (1 - (x / w * 1.6) ** 2 * .6); c = p + A_x * x + n_ * r.uniform(.05, .14) + V3(0, .1, 0); m = max(3, int(e / .16)); kk = shade(C_[col], r, .14)
        for j in range(m): z = r.uniform(.12, .2) * (1.15 - .5 * j / m); q = c - V3(0, e * j / m, 0) + A_x * (.09 * (1 if j % 2 else -1) + r.normal() * .03) + n_ * r.uniform(0, .07); w_ = A_x * z * .75; V = np.array([q + V3(0, z * .5, 0) - n_ * .02, q - w_ + n_ * .04, q + w_ + n_ * .04, q - V3(0, z * 1.1, 0) + n_ * .02]); F = np.array([(0, 1, 2), (1, 3, 2)]); bag.add('leaf', V, np.tile(unit(n_ + V3(0, .6, 0)), (4, 1)), np.array([kk * .6, kk, kk, kk * 1.4]) * r.uniform(.8, 1.15), np.r_[F, F[:, ::-1]], False)
def flight(a, b, w, r, broken=True):
    """real steps on the slope you walk"""
    a2, b2 = V3(*a[:2]), V3(*b[:2]); d = b2 - a2; L_ = np.hypot(*d); d /= L_; n = max(2, int(round(abs(b[2] - a[2]) / .27))); B = frame((d[0], 0, d[1])); c0 = min(a[2], b[2]) - .5
    for k in range(n):
        t0, t1 = k / n, (k + 1) / n; z = a[2] + (b[2] - a[2]) * (k + .55) / n; m = a2 + d * L_ * (t0 + t1) / 2; xs = [-w/2]; 
        while xs[-1] < w/2 - .7: xs.append(xs[-1] + r.uniform(.8, 1.6))
        xs[-1] = w / 2
        for x0, x1 in zip(xs, xs[1:]):
            if broken and r.random() < .05: continue
            hh = (z - c0) / 2 if k == 0 else .45; cbox('stone', V3(m[0], Y(z) - hh, m[1]) + B[:, 2] * (x0 + x1) / 2 + V3(0, r.normal() * .012, 0), (L_ / n / 2 + .05, hh, (x1 - x0) / 2 - .012), B, shade(SP[r.integers(4)], r), .05, .015, 0, r)
    return B, a2, d, L_
def tread(a, b, t): return V3(a[0] + (b[0] - a[0]) * t, Y(a[2] + (b[2] - a[2]) * t), a[1] + (b[1] - a[1]) * t)
def casts(f):
    def g(*a, **k): bag.on = True; q = f(*a, **k); bag.on = False; return q
    return g
@casts
def hoop(cx, cy, rad, deg, z0, z1, w, th, r, gap=None, col='bronze', mirror=False):
    """a giant ring of an old star machine, leaning: a trough of bronze with ribs, red joint plates"""
    a0, a1 = gap if gap else (0, 360); n = int((a1 - a0) / 6); a = np.radians(np.linspace(a0, a1, n + 1)); B = rot(deg); c = V3(cx, Y((z0 + z1) / 2), cy); e1 = V3(B[0, 0], 0, B[1, 0]) * rad; e2 = V3(B[0, 1] * rad, (z1 - z0) / 2, B[1, 1] * rad); nn = unit(np.cross(e1, e2)); nn = nn if nn[1] > 0 else -nn; prof = [(-w/2, -th/2), (w/2, -th/2), (w/2, th/2), (w/2 - .13, th/2), (w/2 - .13, th/2 - .16), (-w/2 + .13, th/2 - .16), (-w/2 + .13, th/2), (-w/2, th/2)]
    pt = lambda t: c + e1 * np.cos(t) + e2 * np.sin(t); lo, up, rim = -th/2, th/2 - .16, w/2 - .13
    for i in range(n):
        p, q = pt(a[i]), pt(a[i+1]); o0, o1 = unit(p - c), unit(q - c); 
        for u0, u1, v0, v1 in ((-w/2, w/2, lo, up), (-w/2, -rim, up - .02, th/2), (rim, w/2, up - .02, th/2)): bag.hull([m + o * u + nn * v for m, o in ((p, o0), (q, o1)) for u in (u0, u1) for v in (v0, v1)])
        for (u0, v0), (u1, v1) in zip(prof, prof[1:] + prof[:1]):
            V = np.array([p + o0 * u0 + nn * v0, p + o0 * u1 + nn * v1, q + o1 * u1 + nn * v1, q + o1 * u0 + nn * v0]); m = V3(v1 - v0, u0 - u1); N = [unit(o0 * m[0] + nn * m[1])] * 2 + [unit(o1 * m[0] + nn * m[1])] * 2; F = np.array([(0, 1, 2), (0, 2, 3)]); F = F if np.cross(V[1] - V[0], V[2] - V[0]) @ N[0] > 0 else F[:, ::-1]; bag.add('metal', V, np.array(N), C_[col] * (1.25 if abs(abs(u0) - abs(u1)) < .2 and abs(u1 - u0) > .05 and v0 > 0 else .8), F, False)
        if gap and i in (0, n - 1):                           # shut at its ends
            m, o, s_ = (p, o0, -1) if i == 0 else (q, o1, 1); t_ = unit(q - p) * s_
            for u0, u1, v0, v1 in ((-w/2, w/2, lo, up), (-w/2, -rim, up, th/2), (rim, w/2, up, th/2)): bag.add('metal', np.array([m + o * u + nn * v for u, v in ((u0, v0), (u1, v0), (u1, v1), (u0, v1))]), np.tile(t_, (4, 1)), C_[col] * .8, np.array([(0, 1, 2), (0, 2, 3)]), False)
        if i % 3 == 0: m = pt((a[i] + a[i+1]) / 2); o = unit(m - c); cbox('metal', m, (w/2 + .04, th/2 + .03, .07), np.stack([o, nn, np.cross(o, nn)], 1), C_['bronze2'], .02, solid=True)
        if i % 10 == 4 or (gap and i in (0, n - 1)): m = pt((a[i] + a[i+1]) / 2); o = unit(m - c); R = np.stack([o, nn, np.cross(o, nn)], 1); cbox('metal', m, (w/2 + .09, th/2 + .08, .55), R, C_['rust'], .03, solid=True); rivets([m + R @ V3(w/2 + .09, y_, z_) for y_ in (-.2, .2) for z_ in (-.4, 0, .4)], o); rivets([m + R @ V3(x_, th/2 + .08, z_) for x_ in (-.35, .35) for z_ in (-.4, .4)], nn)
    return pt
def column(x, y, h, H_, rad, r, whole=True):
    z = Y(h); lathe('stone', V3(x, z, y), [(0, 0), (rad * 1.55, 0), (rad * 1.55, .22), (rad * 1.4, .26), (rad * 1.4, .4), (rad * 1.15, .5), (rad, .6)], shade(C_['stone'], r), None, 16); q = .6
    while q < H_ - .3: l = min(r.uniform(.6, .95), H_ - q); lathe('stone', V3(x + r.normal() * .015, z, y), [(rad * .94, q), (rad * 1.0, q + .035), (rad * .985, q + l - .035), (rad * .93, q + l)], shade(SP[r.integers(4)], r), None, 16); q += l
    if whole: lathe('stone', V3(x, z, y), [(rad * .95, q), (rad * 1.25, q + .15), (rad * 1.5, q + .28), (rad * 1.5, q + .5), (0, q + .5)], shade(C_['stone'], r), None, 16)
    else: [cbox('stone', V3(x + np.cos(a) * rad * .45, z + q + .05, y + np.sin(a) * rad * .45), (rad * .4, r.uniform(.1, .35), rad * .4), axes(np.degrees(a), r.normal() * 8), shade(SP[r.integers(4)], r), .08, .05, 0, r) for a in np.arange(4) * 1.57]
def frameA(a, b, top, r, w=.26):
    """a timber prop: two feet, a head, cross pieces, a strut leaning back"""
    a, b, top = map(np.asarray, (a, b, top)); d = unit((b - a) * [1, 0, 1]); bm(a, top - d * .12, w, w, r); bm(b, top + d * .12, w, w, r)
    for t in (.3, .62): bm(a + (top - a) * t - d * .25, b + (top - b) * t + d * .25, w * .75, w * .7, r)
    n = unit(np.cross(d, (0, 1, 0)))
    return n
# ------------------------------------------------------------------ the places
def observatory(r):
    rad = 13.6
    for a0, a1, wins in DRUM:
        arc = lambda a, q: V3(q * np.cos(np.radians(a)), 0, q * np.sin(np.radians(a))); top = lambda a: 15.6 + 1.0 * np.sin(a * .31) + .5 * np.sin(a * 1.1) - (1.6 if (a - a0 < 4 or a1 - a < 4) else 0)
        z = 9.4
        while z < 17:
            ch = r.uniform(.62, .82); a = a0 - r.uniform(0, 3)
            while a < a1:
                s = r.uniform(3.6, 6.4); b0, b1 = max(a, a0), min(a + s, a1); a += s
                if b1 - b0 < .8: continue
                m = (b0 + b1) / 2
                if z + ch / 2 > top(m): continue
                cut = [w for w in wins if b1 > w - 3.6 and b0 < w + 3.6 and z + ch > 10.95 and z < 14.2]
                if cut:
                    w = cut[0]; segs = [(b0, min(b1, w - 3.6)), (max(b0, w + 3.6), b1)]
                else: segs = [(b0, b1)]
                for s0, s1 in segs:
                    if s1 - s0 < .7: continue
                    m = (s0 + s1) / 2; R = np.stack([arc(m + 90, 1), V3(0, 1, 0), -arc(m, 1)], 1); hf = np.radians(s1 - s0) * rad / 2; o = r.uniform(-.05, .07); cbox('stone', arc(m, rad + o) + V3(0, Y(z + ch / 2), 0), (hf - .012, ch / 2 - .01, .80), R, shade(SP[r.integers(4)], r), .07, .025, 0, r)
            z += ch
        for w in wins:
            for sg in (-1, 1): F = Face(arc(w, rad + sg * .72) + V3(0, 0, 0), arc(w + 90 * sg, 1) * 1., arc(w, sg)); F.O[1] = 0; voussoirs(F, 0, 11.0, 1.62, 3.2, r, SP, .36, .14)
            c = arc(w, rad); Fw = Face(c, arc(w + 90, 1), arc(w, 1)); cbox('stone', c + V3(0, Y(10.93), 0), (1.05, .12, .95), np.stack([arc(w + 90, 1), V3(0, 1, 0), -arc(w, 1)], 1), C_['stone'], .05)
            if w in (196, 273): [bm(Fw.p(-.8, 11.2 + q, .1), Fw.p(.8, 11.2 + q + g_, .1), .07, .24, r) for q, g_ in ((.2, .1), (.9, .7), (1.9, -.3))]
            else: bm(Fw.p(-.78, 11.4, 0), Fw.p(.78, 13.4, 0), .16, .16, r)
        for a in np.arange(a0 + 2, a1, 5.): 
            if r.random() < .5: ivy(arc(a, rad + .8) + V3(0, Y(min(top(a), 15.4)), 0), arc(a, 1), 1.8, 1.8, r)
    # the rings, on iron arms from the wall
    p1 = hoop(0, 0, 12.4, 32, 14.5, 22, .9, .62, r, (8, 322)); p2 = hoop(0, 0, 10.6, -40, 21, 15, .78, .55, r, (-20, 262), 'bronze2')
    for t, a in ((205, 185), (240, 262)): q = p1(np.radians(t)); w = V3(13.6 * np.cos(np.radians(a)), Y(15.2), 13.6 * np.sin(np.radians(a))); m = (q + w) / 2 + V3(0, .8, 0); [beam('metal', x, y_, .34, .5, C_['rust'], .05) for x, y_ in ((w - V3(0, 1.4, 0), m), (m, q))]; rivets([m + V3(0, .3, 0)], V3(0, 1, 0), .12)
    # timbers holding one end up, a chain with a hook, a sail over the west side
    q = p1(np.radians(140)); f = lambda x, y: V3(x, Y(gh(x, y)), y); c = V3(q[0], 0, q[2]); u = unit(c); s = V3(-u[2], 0, u[0]); a, b = c + s * 2.0 + u * .6, c - s * 2.0 + u * .6; a, b = f(a[0], a[2]), f(b[0], b[2]); frameA(a, b, q - V3(0, .4, 0), r, .3); o = c - u * 0 + u * 3.0; o = f(o[0], o[2]); bm(o, q - V3(0, 1.0, 0), .26, .26, r)
    for e in (a, b): cbox('stone', e + V3(0, .1, 0), (.42, .2, .42), axes(r.uniform(0, 90)), C_['stone'], .08, .04, 0, r); bag.hull(_boxpts(e + V3(0, 1, 0), V3(.2, 1.2, .2), np.eye(3)))
    q2 = p2(np.radians(100)); chain(q2, q2 - V3(0, 2.6, 0), 0, .13); cbox('metal', q2 - V3(0, 2.8, 0), (.2, .24, .1), None, C_['rust'], .05)
    for x, y in ((-4, -7.2), (-7.4, 3.2)): h = gh(x, y); cbox('stone', V3(x, Y(h) + .06, y), (.1, .1, .1), None, C_['stone'], .02)
def terrace(r):
    # the fallen telescope
    a, b = V3(-23.4, Y(10.55), -3.4), V3(-14.8, Y(12.6), -9.4); d = unit(b - a); R0 = frame(d); R = np.stack([R0[:, 1], R0[:, 0], -R0[:, 2]], 1); L_ = np.linalg.norm(b - a)
    seg = [(1.42, 0, 'rust'), (1.42, .3, 'brass'), (1.30, .3, 'iron'), (1.30, 2.6, 'brass'), (1.36, 2.6, 'brass'), (1.36, 2.9, 'iron'), (1.06, 2.95, 'iron'), (1.06, 5.4, 'brass'), (1.12, 5.4, 'brass'), (1.12, 5.7, 'iron'), (.80, 5.75, 'iron'), (.80, 8.2, 'brass'), (.88, 8.2, 'brass'), (.88, 8.5, 'iron'), (.58, 8.55, 'iron'), (.58, L_, 'iron')]
    for (r0, h0, k), (r1, h1, _) in zip(seg, seg[1:]): lathe('metal', a, [(r0, h0), (r1, h1)], C_[k] * (.8 if k == 'iron' else 1), R, 22)
    for r0, h in ((1.42, .15), (1.36, 2.75), (1.12, 5.55), (.88, 8.35)): lathe('metal', a, [(r0, h - .16), (r0 + .07, h - .10), (r0 + .07, h + .10), (r0, h + .16)], C_['brass'], R, 22); rivets([a + R @ V3(np.cos(q) * (r0 + .06), h, np.sin(q) * (r0 + .06)) for q in np.arange(12) * .5236], d, .045, 'brass')
    lathe('metal', a, [(1.42, 0), (1.2, -.05), (1.18, .12)], C_['brass'], R, 22); lathe('plain', a, [(0, .10), (1.2, .16)], C_['glass'] * .35, R, 18)
    hole = [(np.cos(q) * w, np.sin(q) * w) for q, w in zip(np.linspace(0, 2 * np.pi, 14)[:-1], np.tile([.34, .72, .42, .85, .3], 3))]; gl = G.Point(0, 0).buffer(1.18, quad_segs=6).difference(A.translate(G.Polygon(hole), .15, .1)); gl = gl.difference(shapely.unary_union([G.LineString([(.15, .1), (1.3 * np.cos(q), 1.3 * np.sin(q)), ]).buffer(.012) for q in (.6, 1.9, 3.0, 4.3, 5.4)])); sheet('metal', gl, lambda p: a + p[:, :1] * R[:, 0] + p[:, 1:] * R[:, 2] + d * .05, -d, C_['glass'] * .75)
    for t in np.linspace(.0, L_ - 1, 4): q = 1.3 if t < 3 else 1.05 if t < 6 else .7; bag.hull([a + R @ V3(np.cos(w) * q, t + s, np.sin(w) * q) for w in np.arange(8) * .785 for s in (0, (L_ - 1) / 3 + .1)])
    for k in range(16): w = r.uniform(0, 6.28); x, y = a[0] + np.cos(w) * r.uniform(1, 1.9), a[2] + np.sin(w) * r.uniform(.8, 1.7); cbox('stone', V3(x, Y(gh(x, y)) + .06, y), (r.uniform(.2, .5), .07, r.uniform(.2, .4)), axes(r.uniform(0, 180), r.normal() * 16, r.normal() * 16), shade(SP[r.integers(4)], r), .03, .06, 0, r)
    m = a + d * 7.; [bm(V3(m[0] + s * .8, Y(gh(m[0], m[2])), m[2] + s * .9), m + V3(-s * .3, .3, -s * .3), .2, .2, r) for s in (-1, 1)]
    # what is left of the little temple
    for i, (x, y) in enumerate(PILLARS): column(x, y, gh(x, y) - 3, [2.6, 3.4, 4.6, 2.2, 3.7][i], .68, r, i in (2,))
    x, y = -30.2, -7.6; lathe('stone', V3(x, Y(gh(x, y)) + .66, y), [(0, -.3), (.68, -.3), (.72, -.24), (.72, .24), (.68, .3), (.14, .3), (.14, .2)], C_['stone'], axes(30, 78), 18); rubble(-28, -4.5, 3.4, 26, r)
    # glass dome, half gone
    x, y = -17.5, 3.6; h = gh(x, y); lathe('stone', V3(x, Y(h), y), [(2.1, 0), (2.1, .5), (1.9, .56), (1.8, .56)], C_['stone'], None, 20); bag.hull([V3(x + np.cos(w) * 2, Y(h) + z, y + np.sin(w) * 2) for w in np.arange(10) * .628 for z in (0, 1.6)])
    for k in range(12): w = k * .5236; tube('metal', [V3(x + np.cos(w) * 1.95 * np.cos(e), Y(h) + .55 + 1.9 * np.sin(e), y + np.sin(w) * 1.95 * np.cos(e)) for e in np.linspace(0, 1.45, 7)], .05, C_['bronze2'], 5)
    for e in (.5, .95): tube('metal', [V3(x + np.cos(w) * 1.95 * np.cos(e), Y(h) + .55 + 1.9 * np.sin(e), y + np.sin(w) * 1.95 * np.cos(e)) for w in np.arange(24) * .2618], .045, C_['bronze2'], 5, closed=True)
    for k in range(12):
        for e0, e1 in ((0, .5), (.5, .95), (.95, 1.4)):
            if r.random() < .45: continue
            w0, w1 = k * .5236, (k + 1) * .5236; V = np.array([V3(x + np.cos(w) * 1.9 * np.cos(e), Y(h) + .55 + 1.86 * np.sin(e), y + np.sin(w) * 1.9 * np.cos(e)) for w, e in ((w0, e0), (w1, e0), (w1, e1), (w0, e1))]); n = unit(V.mean(0) - V3(x, Y(h), y)); F = np.array([(0, 1, 2), (0, 2, 3)]); F = F if np.cross(V[1] - V[0], V[2] - V[0]) @ n > 0 else F[:, ::-1]; bag.add('metal', V, np.tile(n, (4, 1)), C_['glass'] * .6, F, False)
    camp(-24.4, -8.2, r)
def camp(x, y, r):
    """someone lives here: a sheet on poles, boxes"""
    h = gh(x, y); L = Loc((x, y), rot(25)); F = Face(L(-1.4, 0, OFF), L.U, -L.V); 
    for u in (-1.4, 1.4): bm(L(u, .1, h), L(u, .1, h + 2.5), .12, .12, r)
    awning(L, 0, 2.8, h + 2.45, 2.0, r, F); crate(*(L.c + L.R @ [-.9, -.5]), h, .7, r, 20); crate(*(L.c + L.R @ [-.8, -.45]), h + .7, .5, r, 5); barrel(*(L.c + L.R @ [.4, -.4]), h, r); barrel(*(L.c + L.R @ [1.1, -.7]), h, r, .8)
def plankbridge(f, w, r, name):
    L_ = f.cum[-1]; d = 0
    while d < L_ - .1:
        pw = r.uniform(.2, .3); c, t = f.side(d + pw / 2, 0); z = float(np.interp(d, f.cum, f.h)); sl = (np.interp(min(d + .5, L_), f.cum, f.h) - np.interp(max(d - .5, 0), f.cum, f.h)) / min(1, L_)
        if r.random() > .06: cbox('wood', V3(c[0], Y(z) - .05 + r.normal() * .012, c[1]), (pw / 2 - .015, .045, w / 2 + r.uniform(-.08, .2)), frame((t[0], sl, t[1])) @ axes(r.normal() * 2.5), wood(r), .015, .01, 0, r)
        d += pw + .02
    for o in (-w * .32, w * .32):
        ds = np.linspace(0, L_, 7); [bm(W3(f.side(p, o)[0], np.interp(p, f.cum, f.h) - .24), W3(f.side(q, o)[0], np.interp(q, f.cum, f.h) - .24), .18, .26, r) for p, q in zip(ds, ds[1:])]
    for sg in (-1, 1):
        ds = np.linspace(.3, L_ - .3, max(4, int(L_ / 2.6))); pts = [W3(f.side(p, sg * (w / 2 + .05))[0], np.interp(p, f.cum, f.h)) for p in ds]
        for i, p in enumerate(pts): bm(p - V3(0, .5, 0), p + V3(r.normal() * .05, 1.1, r.normal() * .05), .15, .15, r); lathe('wood', p + V3(0, .82, 0), [(.11, 0), (.125, .06), (.11, .12)], C_['rope'], None, 7)
        for p, q in zip(pts, pts[1:]): rope(p + V3(0, .9, 0), q + V3(0, .9, 0), .22, .03); r.random() < .5 and rope(p + V3(0, .5, 0), q + V3(0, .5, 0), .25, .022)
    for t in (.12, .88):                                     # struts down to the rock
        c, d_ = f.side(L_ * t, 0); z = np.interp(L_ * t, f.cum, f.h); e = 1 if t < .5 else -1
        for o in (-.8, .8): p = W3(f.side(L_ * t + e * 2.4, o)[0], np.interp(L_ * t + e * 2.4, f.cum, f.h) - .35); q = W3(f.side(L_ * t - e * .3, o)[0], z - 2.4); bm(p, q, .2, .2, r)
    m = f.side(L_ * .5, 0)[0]; chain(W3(m, np.interp(L_ * .5, f.cum, f.h) - .2), W3(m, np.interp(L_ * .5, f.cum, f.h) - 1.5), 0, .1); a, b = [W3(f.side(L_ * t, w / 2)[0], np.interp(L_ * t, f.cum, f.h) - .3) for t in (.3, .62)]; chain(a, b, .8, .09)
def gorge(r):
    for f, (_, w), n in zip(BR, BRIDGES, 'ab'): plankbridge(f, w, r, n)
    d = 14.                                                  # sleepers and planks sunk in the mud
    while d < RB.cum[-1] - 14:
        for _ in range(r.integers(1, 4)): o = r.uniform(-2.4, 2.4); c, t = RB.side(d + r.uniform(-.4, .4), o); l = r.uniform(1.1, 2.3); z = float(RB([c])[0]) + .05; sl = (float(np.interp(d + 1, RB.cum, RB.h)) - float(np.interp(d - 1, RB.cum, RB.h))) / 2; T_ = V3(t[0], sl, t[1]); cbox('wood', W3(c, z + .035), (.12, .05, l / 2), frame(T_) @ axes(r.normal() * 7), wood(r) * .9, .02, .012, 0, r)
        d += r.uniform(1.0, 2.6)
    for o in (-.9, .9):                                      # ruts
        ds = np.arange(12, RB.cum[-1] - 12, 1.); p = np.array([W3(RB.side(q, o + .06 * np.sin(q))[0], np.interp(q, RB.cum, RB.h) + .045) for q in ds]); tube('plain', p, .11, C_['mud'] * .6, 5, flat=.12, caps=False)
    for off in (5.2, -5.4):
        for q in np.arange(9, RB.cum[-1] - 12, 1.1): c = RB.side(q + r.normal() * .3, off + r.normal() * .5)[0]; rubble(*c, .8, 2, r, 1.0, [C_['rock'], C_['rock2']]); r.random() < .5 and tuft(*c, gh(*c), r, .5)
    ds = np.arange(13, RB.cum[-1] - 33, .8); L1, L2 = [np.array([W3(RB.side(q, 4.3 + .35 * np.sin(q * .7) + e * (.45 + .15 * np.sin(q * 1.9)))[0], float(np.interp(q, RB.cum, RB.h)) + .06) for q in ds]) for e in (-1, 1)]
    V = np.concatenate([L1, L2]); n = len(ds); j = np.arange(n - 1); F = np.r_[np.c_[j, j + 1, j + n + 1], np.c_[j, j + n + 1, j + n]]; t = V[F[0]]; F = F if np.cross(t[1] - t[0], t[2] - t[0])[1] > 0 else F[:, ::-1]; bag.add('metal', V, np.tile([0, 1., 0], (2 * n, 1)), C_['water'] * .8, F)
    for q in ds[::1]:
        for e in (-1, 1): c = RB.side(q + r.normal() * .2, 4.3 + .35 * np.sin(q * .7) + e * .75)[0]; s = r.uniform(.1, .3); cbox('rock', W3(c, float(np.interp(q, RB.cum, RB.h)) + s * .3), (s, s * .6, s * .8), axes(r.uniform(0, 180), r.normal() * 10), shade(C_['rock2'], r), .07, .03, 0, r)
    for rim in RIM[:]:                                       # roots, hanging green, bushes on the edge
        for q in np.arange(1, rim.cum[-1], 2.3):
            c, t = rim.side(q, 0); e = RB.at(c)[1][0]; i = np.linalg.norm(RB.p - c, axis=1).argmin(); n_ = unit(RB.p[i] - c); p = c + n_ * 1.25; z = float(rim([c])[0]); N3 = V3(n_[0], 0, n_[1])
            if abs((P.bare(*c) or -9) - z) > .3 or abs((P.bare(*(c + n_ * .9)) or -9) - z) > .3: continue
            if r.random() < .55: ivy(W3(p, z + .05), N3, r.uniform(1.2, 2.4), r.uniform(1., 2.6), r)
            elif r.random() < .6:
                for k in range(4): x = r.normal(0, .5, 3); b = W3(p, z + .1) + V3(-n_[1], 0, n_[0]) * x[0]; tube('wood', [b - N3 * .8, b + N3 * .1, b + N3 * .32 + V3(x[1] * .3, -.9, x[2] * .3), b + N3 * .3 + V3(x[1] * .7, -r.uniform(1.6, 2.8), x[2] * .7)], [.12, .11, .07, .03], C_['timber3'], 6)
            if r.random() < .6: tuft(*(c + r.normal(0, .5, 2)), z, r, .6, 'moss2', 9)
def quarry(r):
    for q in [o['tag'] for o in P.ops if isinstance(o['tag'], tuple) and o['p'].centroid.x < 0]:
        _, x, y, g, W, D, h = q; g_ = .3; cbox('stone', V3(x, Y(g_ + h / 2), y), (W/2, h/2, D/2), axes(g), shade(C_['pale'], r, .06), .12, .06, .06, r); [tube('stone', [V3(x, Y(g_ + h - .05), y) + axes(g) @ V3(u, 0, -D/2 - .01), V3(x, Y(g_ + h * .4), y) + axes(g) @ V3(u, 0, -D/2 - .01)], .05, C_['pale2'] * .5, 6) for u in np.arange(-W/2 + .4, W/2, .6)]
    bag.on = True
    # the crane: a braced timber tower with a lookout, a jib, a block hanging
    x, y = -60.2, 10.6; g = 40; L = Loc((x, y), rot(g)); b = 3.1; H_ = 14.2; w = 1.35
    for u in (-1, 1):
        for v in (-1, 1): bm(L(u * w * 1.25, v * w * 1.25, b - .3), L(u * w * .72, v * w * .72, b + H_ - 1.4), .32, .32, r); bag.hull([L(u * w * 1.25 + a, v * w * 1.25 + c, z) for a in (-.16, .16) for c in (-.16, .16) for z in (b - .3, b + 5)])
    lv = np.linspace(0, H_ - 1.6, 6)
    for z0, z1 in zip(lv, lv[1:]):
        k = lambda z: w * (1.25 - .53 * z / (H_ - 1.4))
        for a, c in (((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))):
            A0, A1, B0, B1 = L(a[0] * k(z0), a[1] * k(z0), b + z0), L(a[0] * k(z1), a[1] * k(z1), b + z1), L(c[0] * k(z0), c[1] * k(z0), b + z0), L(c[0] * k(z1), c[1] * k(z1), b + z1); bm(A1, B1, .2, .24, r); bm(A0, B1, .14, .2, r); bm(B0, A1, .14, .2, r)
    z = b + 5.6; [cbox('wood', L(-2.3 + (k + .5) * .3, 0, z), (.14, .05, 2.3), L.ax(), wood(r), .015, .01, 0, r) for k in range(15)]
    for u, v in ((-2.2, -2.2), (2.2, -2.2), (2.2, 2.2), (-2.2, 2.2), (0, -2.2), (0, 2.2)): bm(L(u, v, z), L(u, v, z + 1.1), .12, .12, r); bm(L(u, v, z - .1), L(u * .5, v * .5, z - 1.6), .16, .16, r)
    for a, c in (((-2.2, -2.2), (2.2, -2.2)), ((2.2, 2.2), (-2.2, 2.2)), ((-2.2, 2.2), (-2.2, -2.2))): [bm(L(*a, z + q), L(*c, z + q), .08, .12, r) for q in (.5, 1.05)]
    for q in np.arange(b + .3, z, .4): bm(L(-w * 1.3 - .2, -.3, q), L(-w * 1.3 - .2, .3, q), .06, .06, r)      # a ladder
    [bm(L(-w * 1.3 - .2, s, b), L(-w * 1.3 - .2, s, z + .9), .09, .09, r) for s in (-.32, .32)]
    z = b + H_ - .6; bm(L(-5.2, -.45, z), L(13.4, -.32, z + 1.2), .26, .42, r); bm(L(-5.2, .45, z), L(13.4, .32, z + 1.2), .26, .42, r); bm(L(0, 0, z - 1), L(0, 0, z + 3.2), .34, .34, r)
    for u in np.arange(-4.4, 13, 1.5): bm(L(u, -.45, z + .06 * u + .2), L(u, .45, z + .06 * u + .2), .16, .18, r)
    for u, zz in ((12.6, 1.2), (7, .6), (-4.8, 0)): rope(L(0, 0, z + 3.1), L(u, 0, z + zz + .2), .12, .04)
    c = L(-4.4, 0, z - 1.6); cbox('wood', c, (1.0, .95, 1.0), L.ax(), C_['timber3'] * 1.1, .04); [cbox('wood', c + L.ax() @ V3(0, q, s * 1.02), (1.05, .1, .05), L.ax(), wood(r), .02) for q in (-.6, 0, .6) for s in (-1, 1)]; rope(L(-4.4, 0, z), L(-4.4, 0, z - .7), 0, .05)
    e = L(12.6, 0, z + 1.1); f = V3(e[0], Y(8.2), e[2]); lathe('metal', e - V3(0, .5, 0), [(0, -.08), (.3, -.08), (.34, 0), (.3, .08), (0, .08)], C_['iron'], axes(g) @ axes(0, 0, 90), 14); chain(e - V3(0, .6, 0), f + V3(0, 2.0, 0), 0, .14); BB = L.ax() @ axes(9, 3); cbox('stone', f, (1.0, .9, .85), BB, C_['pale'], .16, .08, 0, r); [chain(f + V3(0, 2.0, 0), f + BB @ V3(s * 1.0, .8, q * .8), .02, .1) for s in (-1, 1) for q in (-1, 1)]; [chain(f + BB @ V3(s * .7, .92, -.87), f + BB @ V3(s * .7, -.92, -.87), 0, .1) for s in (-1, 1)]
    bag.hull(_boxpts(f, V3(1, .9, .85), BB))
    bag.on = False
    # rails, a wagon on its side
    q = smooth([(-49, 31), (-56, 22.5), (-60, 16)]); D = np.r_[0, np.cumsum(np.hypot(*np.diff(q, axis=0).T))]; at = lambda d: np.array([np.interp(d, D, q[:, 0]), np.interp(d, D, q[:, 1])])
    for d in np.arange(.4, D[-1] - .3, .8): p, p2 = at(d), at(min(d + .2, D[-1])); t = unit(p2 - p); cbox('wood', W3(p, gh(*p) + .03), (.13, .06, 1.05 + r.uniform(-.1, .1)), frame((t[0], 0, t[1])) @ axes(r.normal() * 3), wood(r), .02, .015, 0, r)
    for o in (-.6, .6): pts = [at(d) + o * np.array([-t[1], t[0]]) for d in np.arange(.2, D[-1], .7) for t in [unit(at(min(d + .2, D[-1])) - at(max(d - .2, 0)))]]; [beam('metal', W3(a, gh(*a) + .15), W3(c, gh(*c) + .15), .07, .12, C_['rust'], .02) for a, c in zip(pts, pts[1:])]
    c = V3(-56.6, Y(.3) + .95, 23.4); B = axes(-38) @ axes(0, 0, 62); wall = lambda p, h_: cbox('metal', c + B @ V3(*p), h_, B, C_['rust'], .03, .01, 0, r); wall((0, -.75, 0), (1.5, .06, .75)); [wall((0, 0, s * .85), (1.6, .8, .05)) for s in (-1, 1)]; [wall((s * 1.55, 0, 0), (.05, .8, .85)) for s in (-1, 1)]
    [beam('metal', c + B @ V3(a, .8, s * .9), c + B @ V3(b_, .8, t * .9), .12, .12, C_['iron'], .03) for a, b_, s, t in ((-1.6, 1.6, 1, 1), (-1.6, 1.6, -1, -1), (-1.6, -1.6, -1, 1), (1.6, 1.6, -1, 1))]; [lathe('metal', c + B @ V3(a, -.95, s * .7), [(0, -.07), (.34, -.07), (.38, -.03), (.32, .03), (.32, .07), (0, .07)], C_['iron'], B @ axes(0, 0, 90), 14) for a in (-.9, .9) for s in (-1, 1)]; [rivets([c + B @ V3(a, q, s * .91) for a in np.linspace(-1.4, 1.4, 6) for q in (-.6, .6)], B @ V3(0, 0, s), .035) for s in (-1, 1)]; bag.hull(_boxpts(c, V3(1.55, .85, .9), B))
    for x_, y_ in ((-52, 25.6), (-61.2, 17.2), (-50, 14.4)): rubble(x_, y_, 2.2, 14, r, .9, [C_['pale'], C_['pale2']])
    for k in range(9): x_, y_ = -57.4 + r.normal() * 1.2, 26 + r.normal() * .8; s = r.uniform(.12, .35); cbox('rock', V3(x_, Y(.3) + s * .4, y_), (s, s * .7, s), axes(r.uniform(0, 90), 12), shade(C_['rust'], r), .06, .04, 0, r)
def yard(r):
    """the crew's own yard: a round wall with a walk along the top, gates, a mess of stores"""
    c = V3(*BASE); hg_ = np.degrees(4.6 / 11)
    for a0, a1 in ((-91 + hg_, -8 - hg_), (-8 + hg_, 269 - hg_)):
        arc = lambda a, q: V3(c[0] + q * np.cos(np.radians(a)), 0, c[1] + q * np.sin(np.radians(a))); z = 0
        while z < 5:
            ch = r.uniform(.55, .72); ch = 5 - z if 5 - z - ch < .3 else ch; a = a0 - r.uniform(0, 3)
            while a < a1:
                s = r.uniform(5, 9); b0, b1 = max(a, a0), min(a + s, a1); a += s
                if b1 - b0 < 1: continue
                m = (b0 + b1) / 2; R = np.stack([arc(m + 90, 1) - arc(m + 90, 0), V3(0, 1, 0), -(arc(m, 1) - arc(m, 0))], 1); cbox('stone', arc(m, 11 + r.uniform(-.04, .05)) + V3(0, Y(z + ch / 2), 0), (np.radians(b1 - b0) * 11 / 2 - .012, ch / 2 - .01, .74), R, shade(SP[r.integers(4)], r), .07, .02, 0, r)
            z += ch
        for a in np.arange(a0 + 2.5, a1 - 1, 6.2):            # teeth on top, some knocked off
            if r.random() < .2: continue
            R = np.stack([arc(a + 90, 1) - arc(a + 90, 0), V3(0, 1, 0), -(arc(a, 1) - arc(a, 0))], 1); h_ = r.uniform(.3, .5); cbox('stone', arc(a, 11) + V3(0, Y(5 + h_), 0), (.42, h_, .5), R, shade(SP[r.integers(4)], r), .07, .04, 0, r)
        for a in np.arange(a0 + 8, a1 - 4, 24.):              # buttresses inside with old iron lamps that no longer burn
            R = np.stack([arc(a + 90, 1) - arc(a + 90, 0), V3(0, 1, 0), -(arc(a, 1) - arc(a, 0))], 1)
            for k in range(6): cbox('stone', arc(a, 10.1 + k * .05) + V3(0, Y(.35 + k * .68), 0), (.45 - .02 * k, .33, .42 - .05 * k), R, shade(SP[r.integers(4)], r), .06, .02, 0, r)
            bag.hull(_boxpts(arc(a, 10.2) + V3(0, Y(2), 0), V3(.42, 2, .4), R)); p = arc(a, 9.7) + V3(0, Y(3.6), 0); beam('metal', arc(a, 10.3) + V3(0, Y(3.9), 0), p + V3(0, .3, 0), .06, .06, C_['iron']); lathe('metal', p - V3(0, .3, 0), [(0, 0), (.14, 0), (.16, .06), (.12, .08)], C_['iron'], None, 8); lathe('metal', p - V3(0, .3, 0), [(.12, .42), (.17, .44), (.03, .6), (0, .6)], C_['iron'], None, 8); lathe('plain', p - V3(0, .3, 0), [(.11, .08), (.11, .42)], C_['glass'] * .35, None, 8)
        for a in np.arange(a0 + 5, a1, 11): r.random() < .45 and ivy(arc(a, 10.25) + V3(0, Y(5.05), 0), -(arc(a, 1) - arc(a, 0)), 1.8, 2.2, r)
    # the crew's sheds against the wall, away from where people wake up
    for a, n in ((60, 0), (118, 1), (195, 2)):
        t = np.radians(a); L = Loc(c + 8.1 * np.array([np.cos(t), np.sin(t)]), rot(a - 90)); w = 4.2
        for u in (-w/2, 0, w/2): bm(L(u, -1.6, 0), L(u, -1.6, 2.6), .2, .2, r); bm(L(u, -1.9, 2.55), L(u, 1.9, 3.4), .16, .2, r); bag.hull(_boxpts(L(u, -1.6, 1.3), V3(.1, 1.3, .1), np.eye(3))); bm(L(u, -1.6, 1.9), L(u + (.6 if u <= 0 else -.6), -1.6, 2.55), .12, .12, r)
        bm(L(-w/2 - .2, -1.6, 2.6), L(w/2 + .2, -1.6, 2.6), .2, .22, r)
        for k in range(15): u = -w/2 - .25 + k * (w + .5) / 14; (r.random() < .07) or (tube('metal', [L(u, -2.1, 2.62 + .02 * (k % 2)), L(u, 1.9, 3.5 + .02 * (k % 2))], .16, [C_['rust'], C_['iron'], C_['rust'] * .8][(k // 5 + n) % 3], 6) if n != 1 else cbox('wood', L(u, -.1, 3.1), (.155, .035, 2.05), np.stack([L.U, *(lambda d: (np.cross(d, L.U), d))(unit(L(0, 1.9, 3.5) - L(0, -2.1, 2.62)))], 1), wood(r), .015, .012, 0, r))
        if n == 0: [barrel(*(L.c + L.R @ [q, .7]), 0, r) for q in (-1.5, -.7)]; barrel(*(L.c + L.R @ [-1.1, .75]), 1.0, r, .9); crate(*(L.c + L.R @ [1.0, .7]), 0, .95, r, a + 8); crate(*(L.c + L.R @ [1.05, .6]), .95, .6, r, a - 12)
        if n == 1:                                            # a workbench: vice, wheel, tools
            [bm(L(u, v, 0), L(u, v, .9), .12, .12, r) for u in (-1.5, 1.5) for v in (.1, .9)]; [cbox('wood', L(0, .1 + k * .27, .93), (1.75, .045, .125), L.ax(), wood(r), .015, .01, 0, r) for k in range(4)]; bag.hull(_boxpts(L(0, .5, .48), V3(1.7, .48, .5), L.ax())); lathe('metal', L(-.9, .6, 1.42), [(.26, -.05), (.42, -.06), (.42, .06), (.26, .05), (.26, -.05)], C_['bronze2'], L.ax() @ axes(0, 0, 80), 16); [bm(L(-.9, .6, 1.42) - q * .3, L(-.9, .6, 1.42) + q * .3, .05, .05, r, C_['bronze2'], mat='metal') for q in (L.U, V3(0, 1, 0))]; cbox('metal', L(.7, .3, 1.1), (.16, .13, .1), L.ax(), C_['iron'], .03); cbox('metal', L(1.1, .7, 1.02), (.3, .06, .2), L.ax() @ axes(20), C_['rust'], .02)
        if n == 2:                                            # bunks
            for z in (.45, 1.5): [cbox('wood', L(0, .2 + k * .3, z), (1.6, .035, .14), L.ax(), wood(r), .015, .01, 0, r) for k in range(4)]; cbox('cloth', L(.05, .65, z + .11), (1.45, .09, .5), L.ax(), C_['canvas2' if z < 1 else 'canvas'] * .8, .07, .02, 0, r); cbox('cloth', L(-1.2, .65, z + .23), (.26, .09, .36), L.ax(), C_['bone'] * .8, .07, .02, 0, r)
            [bm(L(u, v, 0), L(u, v, 2.1), .13, .13, r) for u in (-1.65, 1.65) for v in (.05, 1.2)]; bag.hull(_boxpts(L(0, .65, .8), V3(1.65, .8, .6), L.ax()))
        lamp(L(.9, -.9, 2.15), r)
    # heaps of finds, ropes with rags from wall to wall
    for a, q in ((20, 8.4), (152, 8.6), (232, 8.8)):
        p = c + q * np.array([np.cos(np.radians(a)), np.sin(np.radians(a))]); crate(p[0], p[1], 0, r.uniform(.8, 1.1), r, r.uniform(0, 90)); barrel(p[0] + .9, p[1] + .5, 0, r, lying=r.uniform(0, 180)); lathe('metal', V3(p[0] - .9, Y(.42), p[1] + .4), [(.3, -.06), (.5, -.07), (.5, .07), (.3, .06), (.3, -.06)], C_['bronze'], axes(r.uniform(0, 180), 70), 16); [cbox('metal', V3(p[0] + r.normal() * .7, Y(.1), p[1] + r.normal() * .7), (r.uniform(.2, .5), .05, .12), axes(r.uniform(0, 180), r.normal() * 14), C_[['rust', 'iron', 'bronze'][k % 3]], .02) for k in range(6)]
    for a, b_ in ((40, 200), (100, 260)):
        p, q = [V3(c[0] + 10.4 * np.cos(np.radians(k)), Y(5.5), c[1] + 10.4 * np.sin(np.radians(k))) for k in (a, b_)]; rope(p, q, 1.0, .035, n=15)
        for t in np.linspace(.12, .88, 11):
            m = p + (q - p) * t - V3(0, 4 * 1.0 * t * (1 - t), 0); d = unit(q - p); k = r.uniform(.3, .5); V = np.array([m - d * .16, m + d * .16, m - V3(0, k, 0)]); n_ = unit(np.cross(d, (0, 1, 0))); bag.add('cloth', V, np.tile(n_, (3, 1)), C_[['canvas', 'bone', 'canvas2'][r.integers(3)]] * .75, np.array([[0, 1, 2], [2, 1, 0]]), False)
    ring_ = [V3(c[0] + 1.0 * np.cos(q), Y(.12), c[1] + 1.0 * np.sin(q)) for q in np.arange(9) * .698]; [cbox('stone', p, (.27, .17, .2), axes(-np.degrees(i * .698) + 90), shade(C_['warm'], r), .06, .03, 0, r) for i, p in enumerate(ring_)]; [bm(V3(c[0], Y(.1), c[1]) + V3(np.cos(q) * .6, 0, np.sin(q) * .6), V3(c[0], Y(.5), c[1]), .11, .11, r, C_['black'] * 1.6) for q in np.arange(5) * 1.26]   # a cold fire
    # the two gates: heavy timber posts and a beam
    for a in GATES:
        t = np.radians(a); o = np.array([np.cos(t), np.sin(t)]); L = Loc(c + 11 * o, rot(a + 90))
        for s in (-1, 1): bm(L(s * 4.35, 0, -.2), L(s * 4.35, 0, 5.9), .5, .5, r, bevel=.05); [cbox('metal', L(s * 4.35, 0, q), (.29, .09, .29), L.ax(), C_['rust'], .02) for q in (.5, 2.6, 4.7)]; bm(L(s * 4.3, 0, 3.9), L(s * 2.9, 0, 5.35), .26, .3, r)
        bm(L(-5.2, 0, 5.6), L(5.2, 0, 5.6), .46, .5, r, bevel=.05); bm(L(-4.9, .1, 6.25), L(4.9, .1, 6.1), .3, .3, r); chain(L(-2.2, 0, 5.4), L(2.2, 0, 5.4), .7, .14); [cbox('wood', L(q, -.3, 5.55), (.35, .42 + .1 * (k % 2), .05), L.ax() @ axes(0, r.normal() * 4), wood(r), .02, .02, 0, r) for k, q in enumerate((-.75, 0, .75))]
    drumtower(-81, 20, 4, 0, 10, r)
def drumtower(x, y, rad, b, t, r):
    c = V3(x, 0, y); z = b
    while z < t:
        ch = r.uniform(.6, .8); q = rad * (1.03 - .03 * (z - b) / (t - b)); n = 14; o = r.uniform(0, 1)
        for k in range(n): a = (k + o) * 360 / n; d = V3(np.cos(np.radians(a)), 0, np.sin(np.radians(a))); s = V3(-d[2], 0, d[0]); cbox('stone', c + d * (q - .25 + r.uniform(-.03, .04)) + V3(0, Y(z + ch / 2), 0), (np.pi * q / n - .015, ch / 2 - .01, .28), np.stack([s, V3(0, 1, 0), -d], 1), shade(SP[r.integers(4)], r), .07, .02, 0, r)
        z += ch
    lathe('stone', c + V3(0, Y(t), 0), [(rad * .97, -.1), (rad + .28, .12), (rad + .28, .4), (rad, .46)], C_['stone'], None, 24)
    N = 30; n = 9
    for j in range(n):                                        # a cone of tiles
        q0, q1 = (rad + .55) * (1 - j / n), (rad + .55) * (1 - (j + 1) / n); z0, z1 = .3 + 3.0 * j / n, .3 + 3.0 * (j + 1) / n; m = max(6, int(2 * np.pi * q0 / .42))
        for k in range(m):
            if r.random() < .03 or (1 < j < 5 and 3 < k * 30 / m < 8): continue
            a = 2 * np.pi * (k + .5 * (j % 2)) / m; d = V3(np.cos(a), 0, np.sin(a)); w = np.pi * q0 / m; p0, p1 = c + d * (q0 + .05) + V3(0, Y(t + z0), 0), c + d * max(q1 - .1, 0) + V3(0, Y(t + z1) + .02, 0); cbox('roof', (p0 + p1) / 2, (np.linalg.norm(p1 - p0) / 2, .05, w * .97), frame(p1 - p0), shade(C_[['roof2', 'roof3', 'roof'][r.integers(3)]], r), .03, .01, 0, r)
    lathe('plain', c + V3(0, Y(t), 0), [(rad + .3, .25), (0, 3.1)], C_['black'] * 1.3, None, 20); lathe('metal', c + V3(0, Y(t + 3.2), 0), [(.16, -.1), (.12, .1), (.04, .2), (.03, 1.3), (0, 1.35)], C_['iron'], None, 8); bag.hull([c + V3(np.cos(a) * rad, Y(t), np.sin(a) * rad) for a in np.arange(10) * .628] + [c + V3(0, Y(t + 3.2), 0)])
    for a in (20, 75, -50): d = V3(np.cos(np.radians(a)), 0, np.sin(np.radians(a))); F = Face(c + d * (rad + .02), V3(-d[2], 0, d[0]), d); [F.panel('plain', arch2(.55, 1.5, 6, 0, q), C_['black'], .03, .02) or voussoirs(F, 0, q, .55, 1.5, r, SP, .2, .12) for q in (3.2, 7)]
def dress():
    r = rng('places'); observatory(r); terrace(rng('terrace')); gorge(rng('gorge')); quarry(rng('quarry')); yard(rng('yard'))
    import places2; places2.dress()
if __name__ == '__main__': P.build(); dress(); print({k: sum(map(len, v[3])) for k, v in bag.b.items()})
