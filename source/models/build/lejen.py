"""Lejen (working name): the gunman with three arms. Designed here, no reference picture (the designer, 31 December).
A wide straw hat, a heavy poncho of well sewn scraps thrown back over his right shoulder, long lean legs, and a third arm, pale as ash, out of its own armhole under the ribs.
x: his right, y: forward, z: up. 1.86 m without the hat."""
import sys, os; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from kit import *
for n_, h_ in dict(skin='b28366', skin_line='7d4f3d', lid_shade='6a4034', socket='94634b', socket_in='7a4c3b', lid_crease='8a5a46', eye='e4ddd2', iris='87989c', pupil='12161a', brow='241c1b', brow_nick='b98463', nose_side_r='ad7858', nose_side_l='98674d', nose_lit='c69272', nose_shade='7f503e', nostril='4a2822', nose_line='8c5b47', lip='7f4a40', lip_low='9d6450', lip_lit='b27860', mouth_line='3a1f1c', chin_shade='8f6049', chin_shade2='7c5140', ear_in='7a4a3a', ear_ridge='aa7658', ear_hol='8e5d48').items(): mat(n_, h_)
_src = open(os.path.join(HERE, 'bali.py')).read().split("if __name__ == '__main__': finish(")[0]
_src = _src.replace("LU, .0015, 26, 3, own)", "LU, .0015, 26, 3, own)").replace("    T('LipTop', mir(", "    sm_ = mir; mir = lambda L: smirk(sm_(L))\n    T('LipTop', mir(").replace("[(235.4, 297.7), (238, 289.5), (245.5, 278.5), (256.5, 268.0), (259.5, 268.6), (281, 275.2), (300, 281), (315.5, 284.2), (318.6, 285.4), (320.4, 297)]", "[(233.4, 293.7), (238, 286.0), (246.5, 279.0), (257, 274.0), (264, 273.0), (281, 275.4), (300, 280), (313.5, 284.0), (317.6, 286.4), (318.4, 293)]").replace("[(235.4, 297.7), (246, 293.6), (257, 291.4), (279, 297), (300, 302.4), (314.5, 304.6), (318.6, 303.6), (320.4, 297)]", "[(233.4, 293.7), (246, 289.0), (257, 286.6), (279, 290), (300, 295.4), (312.5, 298.6), (316.6, 298.0), (318.4, 293)]")
exec(compile(_src, 'bali', 'exec'))
def smirk(L):                                                             # one corner of his mouth goes up
    L = [(x, 435 + (y - 435) * .66) for x, y in L]
    return [(x + 5.0 * min(1, max(0, (x - 336) / 48)), y - 16.0 * min(1, max(0, (x - 338) / 48))**1.5 + 1.0 * min(1, max(0, (336 - x) / 48))) for x, y in L]
# ---------------------------------------------------------------- colours
_m = mat; mat_ = lambda n, h: _m('lj_' + n, h)
INK = mat_('poncho', '34353f'); SLATE = mat_('slate', '454b59'); PLUM = mat_('plum', '493f49'); UMBER = mat_('umber', '483b35'); CANVAS = mat_('canvas', '595447'); PALEP = mat_('pale', '857b62'); LININ = mat_('lining_dark', '4a4436'); LINING = mat_('lining', '94876a'); EDGE = mat_('edge', '352927')
JACK = mat_('jacket', '51433f'); JACK2 = mat_('jacket_dark', '3b2f2d'); JACK3 = mat_('jacket_grey', '46444a'); LEATHER = mat_('leather', '33282a'); LEATHERL = mat_('leather_light', '6a5040'); TR = mat_('trousers', '34343e'); TR2 = mat_('trousers_patch', '45434f'); BOOT = mat_('boot', '43322d'); BOOT2 = mat_('boot_dark', '2b2122'); THREAD = mat_('thread', 'bfb08a'); BUCK = mat_('buckle', '8f8d86')
STRAW = mat_('straw', 'c6b68e'); STRAWD = mat_('straw_dark', '9b8b69'); STRAWL = mat_('straw_light', 'd8cba6'); CORD = mat_('cord', '2f3140'); ASH = mat_('ash', 'b4acae'); ASHD = mat_('ash_line', '857d86'); SOOT = mat_('soot', '2b272d'); INKM = mat_('ink_mark', '35313b'); HAIRM = mat_('hair_l', '362823'); HAIRL = mat_('hair_ll', '503b31'); STUB = mat_('stubble', '9c705a')
GRIP = mat_('grip', 'c3b799')
# ---------------------------------------------------------------- joints
CHINZ = 1.622
SH, EL, WR = V3((.196, -.022, 1.492)), V3((.350, -.048, 1.252)), V3((.482, .034, 1.026)); HD, HS = V3((.235, .070, -.968)), V3((-.45, .88, .05))
S3, E3, W3 = V3((.128, -.012, 1.262)), V3((.318, -.082, 1.030)), V3((.392, .030, .722)); H3, T3 = V3((.09, .16, -.98)), V3((-.42, .90, .10))
HIP, KNEE, ANK = V3((.092, .0, .950)), V3((.120, .014, .530)), V3((.134, -.022, .110))
def ell(g, zs, W, A, B, p=2.3): return profile_body(g, zs, W, A, B, p)
ZJ = [.80, .88, .96, 1.02, 1.10, 1.20, 1.32, 1.42, 1.485, 1.53, 1.565, 1.62]
def jacketf(g):
    f = ell(g, ZJ, [.180, .174, .162, .149, .141, .151, .173, .184, .168, .120, .080, .066], [.126, .122, .114, .105, .101, .110, .120, .110, .082, .058, .050, .050], [-.136, -.130, -.121, -.110, -.101, -.114, -.130, -.130, -.115, -.096, -.084, -.076])
    return U(.05, f, g.cone((.08, -.035, 1.500), (.188, -.024, 1.480), .046, .058, True))
def dashes(name, g, f, lines, mt, side=1, L=.0145, gap=.0110, w=.0036, lift=.0014, on=None):
    """even running stitches along lines on a form, all in one piece. lines: lists of 3d points, or x/z points on its front (side 1) or back (-1)"""
    V, Q = [], []
    for ln in lines:
        P = []
        for p in ln:
            if len(p) == 3: P.append(V3(p)); continue
            y = reach(g, f, p[0], p[1], side)
            if y is not None: P.append(V3((p[0], y, p[1])))
        if len(P) < 2: continue
        d = np.r_[0, np.cumsum([np.linalg.norm(b - a) for a, b in zip(P, P[1:])])]; A = np.array(P); n = max(1, int((d[-1] + gap) / (L + gap))); st = d[-1] / n; ll = st * L / (L + gap); at = lambda t: V3([np.interp(t, d, A[:, k]) for k in range(3)])
        for i in range(n):
            a, b = hug(g, f, at(i * st + (st - ll) / 2), lift), hug(g, f, at(i * st + (st + ll) / 2), lift); m = hug(g, f, (a + b) / 2, lift * 1.3)
            if on is not None and float(sample(g, on, m[None])[0]) > -.001: continue
            no = slope(g, f, m); s = np.cross(no, b - a); s = s / max(np.linalg.norm(s), 1e-9) * w / 2; k = len(V)
            V += [tuple(a - s * .55), tuple(m - s), tuple(b - s * .55), tuple(b + s * .55), tuple(m + s), tuple(a + s * .55)]; q = [(k, k+1, k+4, k+5), (k+1, k+2, k+3, k+4)]; nn = np.cross(V3(V[k+1]) - V3(V[k]), V3(V[k+5]) - V3(V[k])); Q += q if nn @ no > 0 else [t[::-1] for t in q]
    if not V: return None
    return make(name, V, Q, mt)
def dense(pts, n=8): return [tuple(V3(a) * (1 - t) + V3(b) * t) for a, b in zip(pts, pts[1:]) for t in np.linspace(0, 1, n, endpoint=False)] + [tuple(V3(pts[-1]))]
def soften(P, k=1):
    P = [V3(p) for p in P]
    for _ in range(k): P = [q for a, b in zip(P, P[1:] + P[:1]) for q in (a * .8 + b * .2, a * .2 + b * .8)]
    return P
def inset(poly, d):
    """the same outline, d further in, corners and all"""
    P = [V3(p)[:2] for p in poly]; n = len(P); ar = sum(P[i-1][0] * P[i][1] - P[i][0] * P[i-1][1] for i in range(n)); sg = 1 if ar > 0 else -1; L = []
    for a, b in zip(P, P[1:] + P[:1]): t = (b - a) / np.linalg.norm(b - a); L.append((a + np.array((-t[1], t[0])) * sg * d, t))
    out = []
    for (p, u), (q, v) in zip(L[-1:] + L[:-1], L): c = u[0] * v[1] - u[1] * v[0]; w = q - p; t = (w[0] * v[1] - w[1] * v[0]) / c; out.append(tuple(p + u * t))
    return out
def patch(name, g, f, poly, mt, side=1, lift=.0042, st=True, tris=260, out=None, rows=0):
    """a piece of other cloth sewn on: a thin slab, stitched along its edge. poly in x/z; rows: lines of stitches right across it, for strength"""
    X, Z = g.x[:, 0, :], g.z[:, 0, :]; r = outline(X, Z, poly, 0)[:, None, :]; hs = -.004 - g.y * side; extra = [out + 0 * f] if out is not None else []
    shape(name, g, I(.0018, f - lift, -(f + .004), r + 0 * f, hs, *extra), mt, tris, (blur(f, 1), 1 + 0 * f)); on = np.maximum(out + .004, 0 * f - 1) if out is not None else None
    if st: q = inset(poly, .0085); dashes(name + 'St', g, f - lift, [dense([a, b], 5) for a, b in zip(q, q[1:] + q[:1])], THREAD, side, on=on)
    if rows:
        q = [V3(p) for p in inset(poly, .020)]; dashes(name + 'Rows', g, f - lift, [dense([q[0] * (1 - t) + q[3] * t, q[1] * (1 - t) + q[2] * t], 5) for t in np.linspace(.04, .96, rows)], THREAD, side, .0105, .0095, .0028, on=on)
LONG = .085
def longer(p): p = np.array(p, float); p[..., 2] = p[..., 2] + LONG * np.clip((p[..., 2] - .13) / (.84 - .13), 0, 1); return p
def tall_(fn):
    import functools
    @functools.wraps(fn)
    def w():
        fn(); done = set(); bpy.context.view_layer.update()
        for o in bpy.data.objects:
            if o.type != 'MESH' or o.data.name in done: continue
            done.add(o.data.name); P = np.empty(len(o.data.vertices) * 3); o.data.vertices.foreach_get('co', P); nn = np.empty(len(o.data.loops) * 3); o.data.corner_normals.foreach_get('vector', nn); o.data.vertices.foreach_set('co', longer(P.reshape(-1, 3)).ravel()); o.data.update(); o.data.normals_split_custom_set(nn.reshape(-1, 3).tolist())
    return w
# ---------------------------------------------------------------- jacket
def jacket():
    CAVITY[0] = .55; g = Grid((-.24, -.18, .80), (.26, .17, 1.66), .0056); b = jacketf(g); f = b
    fo = ss_(1.16, 1.06, g.z) * ss_(.98, 1.04, g.z); f = f + .0028 * fo * np.sin(150 * g.z + 5 * g.x)                                     # a few creases above the belt
    f = I(.004, f, .842 + .012 * np.cos(np.arctan2(g.x, g.y) * 2) - g.z, g.z - 1.60); cal = (blur(f, 4), 1 + 0 * f)
    shape('Jacket', g, f, JACK, 3400, cal); fr = lambda P: [(x, reach(g, f, x, z, 1) or .1, z) for x, z in P]
    X, Z = g.x, g.z; yoke = I(.002, f - .0040, -(f + .004), 1.395 + .16 * (X - .19) * (g.y > 0) - Z, Z - 1.525, .010 - X); shape('YokeR', g, yoke, LEATHER, 560, cal)                                  # a leather yoke over his right shoulder
    dashes('YokeSt', g, f - .0040, [[(x, 1.405 + .16 * (x - .19)) for x in np.linspace(.022, .170, 9)]], THREAD, 1); dashes('YokeStB', g, f - .0040, [[(x, 1.405) for x in np.linspace(.022, .170, 9)]], THREAD, -1)
    patch('Side', g, f, [(.056, 1.180), (.120, 1.190), (.130, 1.045), (.060, 1.040)], JACK3, rows=5); patch('SideB', g, f, [(.030, 1.33), (.150, 1.33), (.140, 1.10), (.040, 1.10)], JACK3, -1); patch('Skirt', g, f, [(.062, .926), (.160, .920), (.168, .860), (.066, .856)], JACK2)
    # the front laps over, closed by three flat loops
    L = [(-.012, 1.530), (.012, 1.44), (.026, 1.32), (.030, 1.20), (.030, 1.08), (.034, .96), (.044, .856)]; band('Lap', g, f, fr(L), .022, .0050, JACK2, False, 2, .001); dashes('LapSt', g, f - .0062, [[(x + .0, z) for x, z in L]], THREAD, 1)
    for i, z in enumerate((1.345, 1.245, 1.115)): p = float(np.interp(z, [q[1] for q in L[::-1]], [q[0] for q in L[::-1]])); band(f'Loop{i}', g, f, fr([(p - .018, z + .002), (p + .012, z), (p + .044, z - .002)]), .013, .0046, LEATHERL, False, 1, .006); tube(f'Peg{i}', [(p + .036, reach(g, f, p + .036, z, 1) + .014, z - .011), (p + .037, reach(g, f, p + .037, z, 1) + .014, z + .009)], .0052, GRIP, 8)
    c = Grid((-.12, -.13, 1.49), (.12, .10, 1.67), .0044); nk = ell(c, [1.48, 1.53, 1.58, 1.62, 1.66], [.092, .080, .074, .076, .080], [.054, .048, .052, .058, .064], [-.108, -.098, -.092, -.092, -.094], 2.1); top = 1.628 - .018 * ss_(.0, .07, c.y); slit = c.ax * .9 - np.clip((c.z - 1.545) * .30, 0, .05) - .004
    shape('Collar', c, I(.0035, nk, -(nk + .009), c.z - top, 1.505 - c.z, np.where(c.y > 0, -slit, -1)), JACK2, 1500)                   # a high collar, open under his chin
    n = Grid((-.09, -.12, 1.50), (.09, .10, 1.70), .0046); shape('Neck', n, U(.02, n.cone((0, -.030, 1.50), (0, -.006, 1.68), .056, .054), n.ball((0, .022, 1.60), (.014, .016, .020))), SKIN, 700)
def belt():
    g = Grid((-.24, -.19, .90), (.26, .19, 1.10), .0056); f = jacketf(g); ring = lambda z, tx=0: [(.21 * math.sin(t), -.005 + .16 * math.cos(t), z + tx * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 41)[:-1]]
    band('Belt', g, f, ring(1.000), .050, .0062, LEATHERL, True, 0, .001); [dashes(f'BeltSt{i}', g, f - .0072, [dense(ring(1.000 + o) + ring(1.000 + o)[:1], 2)], THREAD, 1, .013, .010, .0036) for i, o in enumerate((.018, -.018))]
    band('GunBelt', g, f, ring(.948, -.034), .042, .0062, LEATHER, True, 0, .006)
    y = reach(g, f, .055, 1.0, 1) + .012; o = [(-.027, -.030), (.027, -.030), (.027, .030), (-.027, .030)]
    for i in range(4): a, b = o[i], o[(i + 1) % 4]; tube(f'Buckle{i}', [(.055 + a[0], y - .10 * a[0], 1.0 + a[1]), (.055 + b[0], y - .10 * b[0], 1.0 + b[1])], .0050, BUCK, 7)
    tube('BuckleTongue', [(.030, y, 1.0), (.084, y - .001, 1.0)], .0036, BUCK, 6)
# ---------------------------------------------------------------- arms
def armpts(sh, el, wr): return [V3(sh) - (V3(el) - V3(sh)) * .06, P2(sh, el, .25), P2(sh, el, .55), P2(sh, el, .85), P2(el, wr, .02), P2(el, wr, .22), P2(el, wr, .50), P2(el, wr, .80), P2(el, wr, .97)]
def sleeveR(): sleeve_(1)
def sleeveL(): sleeve_(-1)
def sleeve_(m):
    CAVITY[0] = .6; fl = V3((m, 1, 1)); a, b, c = SH * fl, EL * fl, WR * fl; lo, hi = np.minimum(np.minimum(a, b), c) - .11, np.maximum(np.maximum(a, b), c) + .11; g = Grid(lo, hi, .0056); n = 'R' if m > 0 else 'L'
    f = sweep(g, armpts(a, b, c), [.063, .0640, .0600, .0560, .0550, .0545, .0500, .0455, .0440], 1.08); s = ((g.x - b[0]) * m * .55 - (g.z - b[2]) * .84); near = np.exp(-(s / .060)**2); f = f + .0034 * near * np.sin(170 * s + 2 * np.arctan2(g.y - b[1], (g.x - b[0]) * m))
    d = unit(c - b); t = (g.x - c[0]) * d[0] + (g.y - c[1]) * d[1] + (g.z - c[2]) * d[2]; shape('Sleeve' + n, g, I(.004, f, t + .012), JACK, 1800, (blur(f, 3), 1 + 0 * f))
    e = blur(f, 2); at = lambda p, r, k, z0=V3((0, 1, 0)): None
    u = unit(np.cross(d, (0, 1, 0))); v = np.cross(d, u); ring = lambda q, r=.07: [b + (c - b) * q + (u * math.cos(k) + v * math.sin(k)) * r for k in np.linspace(0, 2 * math.pi, 19)[:-1]]
    L = float(np.linalg.norm(c - b)); band('Cuff' + n, g, e, ring(.80), .066, .0058, LEATHER, True, 0, .001)
    for i, o in enumerate((.70, .90)): dashes(f'CuffSt{i}{n}', g, e - .0068, [dense(ring(o) + ring(o)[:1], 2)], THREAD, 1, .011, .009, .0036)
    if m > 0:                                                              # an elbow piece, sewn on
        o = unit(V3((.75, -.55, .12))); c_ = hug(g, e, EL + o * .06, .0); w = [(.044 * math.cos(k), .060 * math.sin(k)) for k in np.linspace(0, 2 * math.pi, 15)[:-1]]; decal('Elbow', g, e, c_, (0, 1, 0), w, JACK3, .0030, 4); no = slope(g, e, c_); uu = unit(V3((0, 1, 0)) - no * no[1]); vv = np.cross(no, uu); dashes('ElbowSt', g, e, [[c_ + uu * x * .82 + vv * y * .84 for x, y in w + w[:1]]], THREAD, 1, .010, .009, .0036, .0044)
def handR(): hand_(1)
def handL(): hand_(-1)
def hand_(m):
    CAVITY[0] = .8; fl = V3((m, 1, 1)); el, wr, D, S = EL * fl, WR * fl, HD * fl, HS * fl; d, s, nn = hand_axes2(D, S, 1); nn = nn if (nn @ V3((m, .2, 0))) > 0 else -nn; w = wr.copy(); lo = np.minimum(w, w + d * .22 + s * .09) - .055; hi = np.maximum(w, w + d * .22 + s * .09) + .055; g = Grid(lo, hi, .0033)
    h = U(.016, round_hand(g, w, d, s, nn, 1.16), g.cone(P2(el, wr, .84), w + d * .010, .0290, .0245)); shape('Hand' + ('R' if m > 0 else 'L'), g, blur(h, 1), SKIN, 2300)
def arm3f(g):
    f = sweep(g, [S3 - (E3 - S3) * .10, P2(S3, E3, .20), P2(S3, E3, .50), P2(S3, E3, .84), P2(E3, W3, .02), P2(E3, W3, .16), P2(E3, W3, .36), P2(E3, W3, .64), P2(E3, W3, .88), P2(E3, W3, 1.04)], [.050, .0505, .0475, .0375, .0360, .0420, .0410, .0310, .0255, .0250], 1.06)
    f = U(.018, f, g.cone(tuple(P2(S3, E3, .34) + V3((.006, .020, 0))), tuple(P2(S3, E3, .66) + V3((.004, .017, 0))), .0350, .0270)); f = U(.016, f, g.cone(tuple(P2(S3, E3, .26) + V3((.010, -.022, 0))), tuple(P2(S3, E3, .60) + V3((.006, -.018, 0))), .0340, .0270))
    f = U(.012, f, g.ball(tuple(E3 + V3((.010, -.020, .004))), (.024, .022, .026))); return U(.014, f, g.cone(tuple(P2(E3, W3, .05) + V3((.012, .004, 0))), tuple(P2(E3, W3, .42) + V3((.004, .002, 0))), .0330, .0260))
def arm3():
    """the third arm: a real one, longer and leaner than the others. A row of tally marks on the forearm, fingers black from powder"""
    CAVITY[0] = .55; g = Grid((.05, -.17, .66), (.48, .13, 1.36), .0052); f = arm3f(g); d3 = unit(W3 - E3); t = (g.x - W3[0]) * d3[0] + (g.y - W3[1]) * d3[1] + (g.z - W3[2]) * d3[2]; shape('Arm3', g, I(.003, f, t - .004), ASH, 2800, (blur(f, 2), 1 + 0 * f))
    A_ = lambda n, P, w, k=14: stroke(n, g, f, P, w, ASHD, .0010, k, 2, .08)
    u0, v0 = unit(E3 - S3), d3; o1 = unit(np.cross(u0, (0, 1, 0))); o1 = o1 if o1[0] > 0 else -o1; A_('A3Bi', [P2(S3, E3, .46) + V3((.02, .06, .0)), P2(S3, E3, .66) + V3((.015, .06, 0)), P2(S3, E3, .86) + V3((0, .05, 0))], .0044); A_('A3El', [E3 + V3((-.02, .05, .012)), E3 + V3((.004, .055, .004)), E3 + V3((.026, .045, .008))], .0040, 10); A_('A3Fo', [P2(E3, W3, .10) + V3((-.012, .06, 0)), P2(E3, W3, .30) + V3((-.004, .06, 0)), P2(E3, W3, .52) + V3((.0, .05, 0))], .0042)
    A_('A3Tri', [P2(S3, E3, .40) + V3((.03, -.05, 0)), P2(S3, E3, .66) + V3((.03, -.05, 0)), P2(S3, E3, .88) + V3((.02, -.04, 0))], .0042)
    e1 = unit(V3((.30, .95, .10))); e1 = unit(e1 - d3 * (e1 @ d3)); e2 = np.cross(d3, e1)                                              # the marks: fives, on the side you see
    for r in range(5):
        q = .13 + .118 * r; c = P2(E3, W3, q)
        for i in range(4): x = (i - 1.5) * .0078; p = c + e1 * .06 + e2 * x; stroke(f'Tally{r}{i}', g, f, [p - d3 * .0125, p + d3 * .0125], .0036, INKM, .0013, 6, 0, .7)
        if r < 4: p = c + e1 * .06; stroke(f'TallyX{r}', g, f, [p - e2 * .0185 + d3 * .010, p + e2 * .0185 - d3 * .010], .0036, INKM, .0016, 9, 0, .7)
    d, s, nn = hand_axes2(H3, T3, 1); nn = nn if nn[0] > 0 else -nn; w = W3; lo = np.minimum(w, w + d * .27 + s * .10) - .055; hi = np.maximum(w, w + d * .27 + s * .10) + .055; h = Grid(lo, hi, .0034); q = blur(U(.016, round_hand(h, w, d, s, nn, 1.34), h.cone(P2(E3, W3, .86), w + d * .012, .0275, .0250)), 1); T = (h.x - w[0]) * d[0] + (h.y - w[1]) * d[1] + (h.z - w[2]) * d[2]; A = (h.x - w[0]) * s[0] + (h.y - w[1]) * s[1] + (h.z - w[2]) * s[2]
    edge = T - .118 + .006 * np.sin(A * 160) ; edge = np.maximum(edge, -1) ; th = .070 - A - .10 * (T - .08); dark = np.maximum(-edge, 0 * T - 1); dark = np.minimum(-edge, I(.0, th, .078 - T)); shape('Hand3', h, I(.0004, q, -dark), ASH, 1600); shape('Hand3Soot', h, I(.0004, q - .0002, dark), SOOT, 1600)
    # its cuff: a strap wound twice round the wrist
    e3 = unit(np.cross(d3, (0, 1, 0))); e4 = np.cross(d3, e3); wrap_ = [P2(E3, W3, .86 + .10 * k / 34) + (e3 * math.cos(k / 34 * 4.4 * math.pi) + e4 * math.sin(k / 34 * 4.4 * math.pi)) * .045 for k in range(35)]; band('Wrap3', g, f, wrap_, .020, .0042, LEATHER, False, 0, .001)
def hole():
    """the third armhole: a wide leather piece let into the jacket under his arm, and a short sleeve on it, cut and hemmed"""
    CAVITY[0] = .5; u = unit(E3 - S3); g = Grid((.02, -.17, 1.02), (.34, .15, 1.42), .0048); t = (g.x - S3[0]) * u[0] + (g.y - S3[1]) * u[1] + (g.z - S3[2]) * u[2]; j = jacketf(g); f = U(.045, j, g.cone(tuple(S3), tuple(S3 + u * .20), .076, .067)); en = .150; rr = np.sqrt(np.maximum((g.x - S3[0])**2 + (g.y - S3[1])**2 + (g.z - S3[2])**2 - t * t, 0))
    a3 = g.cone(tuple(S3), tuple(S3 + u * .3), .057, .054); f2 = f - .0040; shape('Stub', g, I(.003, f2, t - en, rr - .112, -np.maximum(np.minimum(j + .004, a3), -1), .030 - g.x), LEATHER, 1600, (blur(f, 4), 1 + 0 * f))
    e1 = unit(np.cross(u, (0, 1, 0))); e2 = np.cross(u, e1); ring = lambda s_, r: [S3 + u * s_ + (e1 * math.cos(k) + e2 * math.sin(k)) * r for k in np.linspace(0, 2 * math.pi, 25)[:-1]]; c = lambda r_: dense(r_ + r_[:1], 2)
    pipe('StubRim', g, f2, ring(en - .002, .072), .0088, LEATHERL, lift=-.002, smooth=0); dashes('StubSt', g, f2, [c(ring(en - .022, .075))], THREAD, 1, .012, .009, .0036); dashes('StubSt2', g, f2, [c(ring(.045, .104))], THREAD, 1, .012, .009, .0036, on=np.maximum(.036 - g.x, rr - .112))
# ---------------------------------------------------------------- poncho
AP = [V3(p) for p in ((-.196, -.022, 1.492), (-.350, -.045, 1.262), (-.432, .004, 1.112))]
def ponchof(g):
    x, y, z = g.x, g.y, g.z
    core = profile_body(g, [.55, .75, 1.00, 1.25, 1.40, 1.49, 1.54, 1.58, 1.62], [.262, .250, .232, .214, .208, .186, .135, .108, .100], [.190, .182, .168, .156, .146, .110, .086, .080, .082], [-.225, -.205, -.180, -.162, -.156, -.136, -.118, -.106, -.104], 2.2)
    XZ = outline(x[:, 0, :], z[:, 0, :], [(.02, 1.50), (-.190, 1.500), (-.352, 1.268), (-.462, 1.100), (-.492, .98), (-.40, .80), (-.22, .60), (.02, .55)], 1)[:, None, :] + 0 * x; dy = np.interp(-x, [0, .2, .35, .5], [.150, .120, .098, .082]) ; yc = np.interp(-x, [0, .2, .35, .5], [-.02, -.02, -.026, .0]); slab = I(.05, XZ, np.abs(y - yc) - dy)
    arm = U(.03, g.cone(tuple(AP[0]), tuple(AP[1]), .084, .084), g.cone(tuple(AP[1]), tuple(AP[2]), .084, .080)); f = U(.085, core, U(.05, slab, arm))
    ph = np.arctan2(x + .035, 1.60 - z); r = np.hypot(x + .035, 1.60 - z); w = lambda q: np.sin(q + .55 * np.sin(q)); amp = .0165 * ss_(.18, .85, r); s_ = np.where(y > 0, 1, 0) ; m_ = ss_(-.03, .03, y)
    f = f - amp * (w(ph * 13.0 + .6) * m_ + w(ph * 12.0 + 2.4) * (1 - m_)) * ss_(.0, .05, np.abs(y - yc) + .02); f = f - .0055 * ss_(.12, .30, r) * ss_(.62, .40, r) * np.sin(ph * 21 + 1)
    return f
FE = [(1.66, .118), (1.56, .112), (1.50, .104), (1.42, .070), (1.32, .030), (1.20, .004), (1.05, -.012), (.90, -.020), (.60, -.022)]                       # the front edge, x at each height
def pregion(g):
    zz = [p[0] for p in FE][::-1]; xx = [p[1] for p in FE][::-1]; a = g.x - smooth(g.z, zz, xx); b = g.x - np.interp(g.z, [.55, 1.2, 1.45, 1.55], [.236, .218, .200, .16]); w = ss_(-.030, .040, g.y); side = a * w + b * (1 - w)
    hf = .690 + .60 * np.abs(g.x + .050) + .10 * np.clip(-g.x - .30, 0, 1); hb = .600 + .56 * np.abs(g.x - .01) + .20 * np.clip(-g.x - .30, 0, 1); hem = hf * w + hb * (1 - w); return side, (hem - g.z) * .86
def pgrid(): return Grid((-.585, -.285, .555), (.300, .275, 1.625), .0076)
def poncho():
    CAVITY[0] = .42; g = pgrid(); f = ponchof(g); side, hem = pregion(g); neck = -(ell(g, [1.48, 1.55, 1.62], [.092, .092, .100], [.066, .066, .074], [-.112, -.106, -.106], 2.1)); arm_out = V3(AP[2] - AP[1]); arm_out = unit(arm_out); ao = (g.x - AP[2][0]) * arm_out[0] + (g.y - AP[2][1]) * arm_out[1] + (g.z - AP[2][2]) * arm_out[2] - .030
    cut_ = I(.004, side, hem, neck, g.z - (1.592 - .085 * ss_(-.02, .10, g.y)), np.where(g.x < -.33, ao, -1)); cal = (blur(f, 5), .75 + 0 * f)
    shape('Poncho', g, I(.004, f, -(f + .0180), cut_), INK, 7000, cal); shape('PonchoIn', g, I(.003, f + .0150, -(f + .0300), np.maximum(cut_, .10 - np.hypot(g.x + .19, g.z - 1.42)) + .003), LININ, 2600)
    ed = .026; shape('PonchoEdge', g, I(.0022, f - .0096, -(f + .0180), cut_ - .002, -(np.maximum(np.maximum(side, hem), np.where(g.x < -.33, ao, -1)) + ed)), EDGE, 2400, cal)
    P_ = lambda n, poly, mt, l, sd=1, rows=0, tr=380: patch(n, g, f, poly, mt, sd, l, True, tr, cut_ + ed - .004, rows)
    P_('PA', [(.110, 1.425), (-.122, 1.442), (-.128, 1.262), (.040, 1.246)], SLATE, .0056); P_('PC', [(.040, 1.262), (-.142, 1.278), (-.156, 1.020), (-.040, 1.008)], PLUM, .0068, 1, 11); P_('PB', [(-.142, 1.330), (-.292, 1.296), (-.330, 1.105), (-.150, 1.118)], UMBER, .0060); P_('PS', [(-.150, 1.478), (-.268, 1.420), (-.300, 1.285), (-.152, 1.318)], PLUM, .0090, 1, 0, 520)
    P_('PF', [(-.300, 1.250), (-.460, 1.200), (-.490, 1.000), (-.322, 1.060)], SLATE, .0072); P_('PD', [(-.120, 1.032), (-.292, 1.120), (-.306, .840), (-.128, .720)], CANVAS, .0080); P_('PG', [(-.010, .905), (-.136, .895), (-.140, .660), (-.010, .660)], SLATE, .0066); P_('PE', [(-.100, 1.306), (-.166, 1.312), (-.170, 1.222), (-.104, 1.216)], PALEP, .0092)
    P_('BA', [(.240, 1.440), (.030, 1.450), (.024, 1.215), (.240, 1.200)], PLUM, .0056, -1); P_('BB', [(.036, 1.400), (-.166, 1.385), (-.180, 1.120), (.030, 1.130)], SLATE, .0070, -1, 11); P_('BC', [(.240, 1.216), (.050, 1.222), (.056, .930), (.240, .950)], UMBER, .0076, -1); P_('BE', [(-.168, 1.330), (-.330, 1.300), (-.372, 1.080), (-.176, 1.065)], UMBER, .0060, -1)
    P_('BD', [(.068, .990), (-.130, 1.010), (-.136, .620), (.062, .590)], CANVAS, .0084, -1); P_('BG', [(-.120, 1.135), (-.262, 1.120), (-.280, .760), (-.128, .690)], PLUM, .0092, -1, 0, 800); P_('BF', [(.108, 1.275), (.040, 1.280), (.036, 1.190), (.104, 1.184)], PALEP, .0094, -1)
    # stitches along the border, from the shoulder down the front edge and round the hem
    zz = np.linspace(1.50, .72, 40); fe = lambda z: float(np.interp(z, [p[0] for p in FE][::-1], [p[1] for p in FE][::-1])); hf = lambda x: .690 + .60 * abs(x + .050) + .10 * max(0, -x - .30); hb = lambda x: .600 + .56 * abs(x - .01) + .20 * max(0, -x - .30)
    for i, o in enumerate((ed - .006,)): dashes(f'EdSt{i}', g, f - .0096, [[(fe(z) - o - .004, z) for z in zz]], THREAD, 1, on=cut_); dashes(f'EdStH{i}', g, f - .0096, [[(x, hf(x) + o + .006) for x in np.linspace(-.036, -.440, 26)]], THREAD, 1, on=np.maximum(cut_, -1)); dashes(f'EdStB{i}', g, f - .0096, [[(x, hb(x) + o + .008) for x in np.linspace(.205, -.440, 40)]], THREAD, -1, on=cut_)
def cowlf(g):
    T_ = np.linspace(0, 2 * math.pi, 40)[:-1]; f = None
    for i, (r1, r2, z, rad, tx, ty) in enumerate(((.118, .112, 1.552, .029, -.012, -.022), (.142, .132, 1.520, .033, -.016, -.036))):
        P = [(r1 * math.sin(t) * (1 + .03 * math.sin(3 * t + i)), -.016 + r2 * math.cos(t), z + tx * math.sin(t) + ty * math.cos(t) + .006 * math.sin(2 * t + i * 2)) for t in T_]; h = None
        for a, b in zip(P, P[1:] + P[:1]): e = g.cone(a, b, rad); h = e if h is None else np.minimum(h, e)
        f = h if f is None else U(.012, f, h)
    return f
def cowl():
    """the neck of the poncho, a thick roll of cloth, and what is thrown back over his right shoulder"""
    CAVITY[0] = .6; g = Grid((-.26, -.24, 1.36), (.30, .22, 1.66), .0060); f = cowlf(g)
    a = np.arctan2(g.x, g.y + .016); f = blur(f + .0030 * np.sin(a * 7 + g.z * 60), 2); shape('Cowl', g, f, INK, 2200, (blur(f, 3), .6 + 0 * f))
    g = Grid((-.02, -.33, .92), (.36, .24, 1.68), .0060); base = blur(U(.05, jacketf(g), g.cone(tuple(SH - V3((.10, 0, -.01))), tuple(P2(SH, EL, .30)), .066, .070), ponchof(g) + .004, cowlf(g) + .001), 2)
    nu, nv = 37, 26; U_ = np.linspace(0, 1, nu); K_ = [((.020, .15, 1.325), (.128, .15, 1.395)), ((.050, .15, 1.440), (.168, .12, 1.470)), ((.092, .07, 1.570), (.212, .05, 1.550)), ((.100, -.03, 1.600), (.226, -.03, 1.565)), ((.096, -.12, 1.560), (.222, -.11, 1.520)), ((.086, -.20, 1.430), (.226, -.17, 1.400)), ((.080, -.24, 1.250), (.236, -.19, 1.250)), ((.078, -.26, 1.060), (.240, -.21, 1.090))]
    A, B_ = np.array([k[0] for k in K_]), np.array([k[1] for k in K_]); tk = np.linspace(0, 1, len(K_)); T_ = np.append(np.linspace(0, .955, nv - 1), 1.); a_, b_ = (np.stack([smooth(T_, tk, Q_[:, k]) for k in range(3)], 1) for Q_ in (A, B_)); top, low, hemq = [], [], []
    pl = lambda u, t: (.5 + .5 * math.sin(2 * math.pi * (3.1 * u + .10 * math.sin(5 * t)) - 1.2))**1.4 * .024 * (.55 + .45 * abs(2 * t - 1)) * min(1, u / .06, (1 - u) / .06)
    for t, a, b in zip(T_, a_, b_):
        for u in U_:
            p0 = hug(g, base, a * (1 - u) + b * u, .010 + .010 * ss_(.45, .62, t)); n0 = slope(g, base, p0); top.append(p0 + n0 * pl(u, t)); low.append(p0 + n0 * (pl(u, t) - .006))
    V = [tuple(p) for p in top + low]; m = nu * nv; I_ = lambda i, j, k=0: k * m + i * nu + j; Q, E = [], []; he = nv - 2
    for i in range(nv - 1):
        for j in range(nu - 1): (E if i >= he or j == 0 or j == nu - 2 else Q).append((I_(i, j), I_(i, j + 1), I_(i + 1, j + 1), I_(i + 1, j))); Q.append((I_(i, j, 1), I_(i + 1, j, 1), I_(i + 1, j + 1, 1), I_(i, j + 1, 1)))
    for i in range(nv - 1):
        for j in (0, nu - 1): E.append((I_(i, j), I_(i + 1, j), I_(i + 1, j, 1), I_(i, j, 1)))
    for j in range(nu - 1):
        for i in (0, nv - 1): E.append((I_(i, j), I_(i, j + 1), I_(i, j + 1, 1), I_(i, j, 1)))
    o = fix(make('Whole', V, Q + E, LINING)); F_ = [tuple(p.vertices) for p in o.data.polygons]; mid = V3(o.data.polygons[(nv // 2 * (nu - 1) + nu // 2) * 2].normal); vn = np.array([tuple(v.normal) for v in o.data.vertices]); bpy.data.objects.remove(o); nq = len(Q)
    for nm, fs, mt in (('Thrown', F_[:nq], LINING), ('ThrownEdge', F_[nq:], EDGE)): use = sorted({i for q in fs for i in q}); k = {v: i for i, v in enumerate(use)}; o = make(nm, [V[i] for i in use], [tuple(k[i] for i in q) for q in fs], mt); o.data.set_sharp_from_angle(angle=math.radians(50))
    on_top = [[top[(nv - 4) * nu + j] for j in range(2, nu - 2)]]; P = []
    Vd, Qd = [], []                                                        # its hem stitches
    for j in range(2, nu - 3, 2):
        c0, c1 = V3(top[he * nu + j]), V3(top[he * nu + j + 1]); dn = unit(V3(top[(he - 1) * nu + j]) - c0); c0, c1 = c0 + dn * .006, c1 + dn * .006; dn = dn * .0038; no = unit(np.cross(c1 - c0, dn)); no = no if no[1] < 0 else -no; b = len(Vd); Vd += [tuple(c0 + no * .002), tuple(c1 + no * .002), tuple(c1 + dn + no * .002), tuple(c0 + dn + no * .002)]; q = (b, b + 1, b + 2, b + 3); Qd.append(q if np.cross(c1 - c0, dn) @ no > 0 else q[::-1])
    make('ThrownSt', Vd, Qd, THREAD)
# ---------------------------------------------------------------- legs
def legs():
    CAVITY[0] = .6; g = Grid((-.25, -.17, .40), (.25, .18, 1.03), .0058); hip = I(.02, profile_body(g, [.80, .88, .96, 1.03], [.150, .156, .152, .142], [.098, .102, .098, .092], [-.112, -.116, -.108, -.096], 2.5), .825 - g.z)
    f = U(.030, hip, g.cone((.088, -.004, .87), (.112, .010, .54), .080, .053, True)); f = U(.02, f, g.cone((.112, .010, .54), (.120, -.004, .40), .053, .049, True)); s = g.z; f = f + .0018 * ss_(.66, .58, s) * ss_(.44, .50, s) * np.sin(120 * s + 6 * (g.y)); f = I(.004, f, .425 - g.z); cal = (blur(f, 3), 1 + 0 * f); shape('Trousers', g, f, TR, 2500, cal)
    for m, n in ((1, 'R'), (-1, 'L')): patch('Knee' + n, g, f, [(m * x, z) for x, z in ((.072, .640), (.150, .646), (.156, .500), (.078, .494))], TR2 if m > 0 else UMBER, rows=6 if m < 0 else 0)
    patch('ThighL', g, f, [(-.056, .810), (-.138, .800), (-.138, .690), (-.062, .694)], TR2); dashes('LegSt', g, f, [[(.160 - .01 * t, .01, .90 - .44 * t) for t in np.linspace(0, 1, 12)], [(-.160 + .01 * t, .01, .90 - .44 * t) for t in np.linspace(0, 1, 12)]], THREAD, 1)
    g = Grid((.035, -.16, -.004), (.265, .25, .53), .0052); r = rot(0, 0, -10); cx = np.interp(g.z, [0, .11, .5], [.138, .134, .122]); up = profile_body(g, [.02, .09, .16, .26, .36, .44, .50], [.040, .0400, .0425, .0500, .0555, .0565, .0600], [.040, .039, .040, .046, .053, .057, .061], [-.058, -.054, -.061, -.074, -.073, -.066, -.063], 2.2, np.abs(g.x - cx))
    foot = U(.03, g.box((.160, .045, .044), (.037, .106, .034), .030, r), g.cone((.168, .118, .036), (.182, .190, .026), .0330, .0195), g.ball((.138, -.030, .062), (.037, .043, .050))); f = U(.032, foot, I(.004, up, g.z - .478)); arch = I(.01, .030 - g.z + 0, np.abs(g.y - .022) - .034); f = cut(.008, f, I(.004, g.z - .026, np.abs(g.y - .020) - .036)); f = I(.004, f, -g.z)
    cr = .0026 * np.exp(-((g.z - .135) / .035)**2) * np.sin(180 * g.z + 20 * g.y); f = f + cr; cal = (blur(f, 3), 1 + 0 * f); top = .455 + .020 * np.sign(g.y) * ss_(0, .05, np.abs(g.y)); shape('BootR', g, I(.004, f, g.z - top - .012), BOOT, 1800, cal); shape('BootTopR', g, I(.003, f - .0052, -(f + .012), np.abs(g.z - top + .012) - .024), LEATHER, 560, cal)
    shape('BootFootR', g, I(.003, f - .0036, -(f + .004), g.z - .118 + .55 * np.clip(g.y - .01, -.04, .09), .020 - g.z, np.minimum(.072 - g.y, 1)), BOOT2, 560, cal); shape('BootHeelCapR', g, I(.003, f - .0036, -(f + .004), g.z - .090, .012 - g.z, g.y + .030), BOOT2, 320, cal)
    shape('SoleR', g, I(.002, f - .0052, g.z - .0150, -g.z, .045 - g.y), LEATHER, 420); shape('HeelR', g, I(.003, f - .0030, g.z - .036, -g.z, g.y + .016), LEATHER, 320)
    ring = lambda z, tilt=0: [(float(np.interp(z, [0, .11, .5], [.138, .134, .122])) + .09 * math.sin(t), -.01 + .10 * math.cos(t), z + tilt * math.cos(t)) for t in np.linspace(0, 2 * math.pi, 25)[:-1]]
    dashes('BootSt1R', g, f - .0052, [dense(ring(.428, .020) + ring(.428, .020)[:1], 2)], THREAD, 1, .012, .010, .0038); dashes('BootSt2R', g, f, [[(.20, -.005 - .02 * t, .40 - .27 * t) for t in np.linspace(0, 1, 10)]], THREAD, 1, .012, .010, .0038)
    for i, z in enumerate((.200,)): band(f'BootStrapR', g, f, ring(z, .010), .024, .0050, LEATHERL, True, 0, .001)
    for o in [o for o in bpy.data.objects if o.name[-1] == 'R' and o.name.startswith(('Boot', 'Sole', 'Heel'))]: mirror(o, o.name[:-1] + 'L')
def holster():
    """low on his right thigh, where the third hand hangs"""
    CAVITY[0] = .5; g = Grid((.10, -.16, .52), (.30, .16, .98), .0050); c = V3((.208, .012, .775)); R = rot(8, -4, 0); q = [g.x - c[0], g.y - c[1], g.z - c[2]]; f = U(.02, g.box(tuple(c + V3((0, 0, .02))), (.0250, .054, .100), .022, R), g.box(tuple(c + V3((.008, .012, -.115))), (.0215, .034, .105), .020, R)); f = I(.004, f, (g.z - .862) + .5 * (g.y - .01))
    shape('Holster', g, f, LEATHER, 1100); shape('HolsterLip', g, I(.003, f - .0045, (g.z - .862) + .5 * (g.y - .01), .834 - g.z - .5 * (g.y - .01)), LEATHERL, 420); dashes('HolsterSt', g, f, [[(.245, -.030, .82), (.250, -.030, .74), (.250, -.018, .66)], [(.245, .046, .80), (.250, .046, .72), (.250, .040, .66)]], THREAD, 1, .012, .010, .0040)
    h = Grid((.02, -.14, .60), (.26, .14, .84), .0058); t = U(.0, h.cone((.088, -.004, .87), (.112, .010, .54), .080, .053)); ring = lambda z: [(.105 + .10 * math.sin(a), .004 + .10 * math.cos(a), z + .02 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 27)[:-1]]; band('ThighStrap', h, t, ring(.690), .026, .0056, LEATHERL, True, 0, .001)
    tube('HolsterHang', [(.196, .0, .945), (.206, .0, .905), (.206, .002, .860)], .0125, LEATHER, 8, 1)
def iron():
    """the pistol as it sits in the holster; in the game it is a thing of its own (lejen_gun)"""
    from lejen_gun import build, SEAT; build()
    for o in list(bpy.data.objects): o.data.transform(SEAT)
# ---------------------------------------------------------------- hat
HM = Matrix.Translation((0, -.004, CHINZ + .186)) @ Matrix.Rotation(math.radians(-5), 4, 'X') @ Matrix.Rotation(math.radians(3.5), 4, 'Y')
def hatp(a, r):
    """a point of the brim: a radians round from the front to his right; sagging at the sides, a little down in front, up behind"""
    s, c = math.sin(a), math.cos(a); q = max(0, (r - .11) / .22); z = .016 * q - .070 * q**1.7 * abs(s)**1.6 - (.034 * q**1.5 if c > 0 else -.010 * q) * abs(c)**2 + .0060 * q * math.sin(3 * a + 1.1) + .0045 * q * math.sin(5 * a + .4); return (r * s, r * c, z)
def rimr(a): d = lambda c, w: math.exp(-(((a - c + math.pi) % (2 * math.pi) - math.pi) / w)**2); return .322 + .006 * math.sin(4 * a + .5) - .052 * d(2.35, .10) - .020 * d(-.95, .07) - .012 * d(.42, .05)
def hat():
    n = 64; rnd = np.random.RandomState(7); A_ = [2 * math.pi * i / n for i in range(n)]; coils = 11
    # the crown: coils of plaited straw laid on each other, a soft round top pressed in at the front
    prof = [(.1015, .000), (.1010, .016), (.0990, .034), (.0965, .052), (.0930, .070), (.0880, .087), (.0800, .101), (.0670, .110), (.0500, .114), (.0320, .115), (.0150, .115), (0, .115)]
    def crown(a, i, up): r, z = prof[i]; c, s = math.cos(a), math.sin(a); r_ = r * (1 + .04 * c * c); dent = .016 * max(0, 1 - (r / .085)**2) + .010 * max(0, c) * ss_(.06, .11, z); return (r_ * s, r_ * c * 1.05, z - dent + up)
    for i in range(len(prof) - 2):                                          # each coil a rounded ring standing a little proud of the next
        V, Q = [], []
        for a in A_:
            p0, p1 = V3(crown(a, i, 0)), V3(crown(a, i + 1, 0)); t = unit(p1 - p0); o = V3((math.sin(a), math.cos(a), 0)); nn = unit(o - t * (o @ t)) if abs(t[2]) > .25 else V3((0, 0, 1)); 
            for u, h in ((-.04, -.004), (.06, .0032), (.90, .0032), (1.04, -.004)): V.append(tuple(HM @ Vector(tuple(p0 + (p1 - p0) * u + nn * h))))
        for k in range(n): Q += [(k * 4 + j, ((k + 1) % n) * 4 + j, ((k + 1) % n) * 4 + j + 1, k * 4 + j + 1) for j in range(3)]
        fix(make(f'Coil{i}', V, Q, STRAW if i % 3 else STRAWL))
    c0 = V3(crown(0, len(prof) - 2, .001)); fix(make('CrownTop', [tuple(HM @ Vector((0, 0, prof[-1][1] - .014)))] + [tuple(HM @ Vector(crown(a, len(prof) - 2, .002))) for a in A_], [(0, 1 + k, 1 + (k + 1) % n) for k in range(n)], STRAW))
    shell = [(.096, prof[0][1] - .002)] + [(r - .004, z - .003) for r, z in prof[1:]]; V = [tuple(HM @ Vector((r * math.sin(a), r * math.cos(a) * 1.05, z - .018 * (r < .07)))) for a in A_ for r, z in shell]; m = len(shell); fix(make('CrownIn', V, [(k * m + j, ((k + 1) % n) * m + j, ((k + 1) % n) * m + j + 1, k * m + j + 1) for k in range(n) for j in range(m - 1)], STRAWD))
    for i in range(coils):                                                  # the brim
        V, Q = [], []
        for a in A_:
            R = rimr(a); r0, r1 = (.098 + (R - .098) * (i + d) / coils for d in (0, 1)); p0, p1 = V3(hatp(a, r0)), V3(hatp(a, r1)); nn = V3((0, 0, 1))
            for u, h in ((-.03, -.0030), (.08, .0032), (.90, .0030), (1.03, -.0030), (.5, -.0052)): V.append(tuple(HM @ Vector(tuple(p0 + (p1 - p0) * u + nn * h))))
        for k in range(n): Q += [(k * 5 + j, ((k + 1) % n) * 5 + j, ((k + 1) % n) * 5 + (j + 1) % 5, k * 5 + (j + 1) % 5) for j in range(5)]
        fix(make(f'Brim{i}', V, Q, STRAWL if i % 4 == 2 else STRAWD if i == coils - 1 else STRAW))
    V, Q = [], []                                                           # loose straws at the edge, most where it is broken
    def straw(p, d, L, w, bend):
        d = unit(d); s = unit(np.cross(d, (0, 0, 1))); b = len(V); up = V3((0, 0, 1))
        for t, q in ((0, 1), (.55, .85), (1, .25)): c = V3(p) + d * L * t + up * bend * t * t; V.extend([tuple(HM @ Vector(tuple(c + s * w * q))), tuple(HM @ Vector(tuple(c + up * w * .8 * q))), tuple(HM @ Vector(tuple(c - s * w * q))), tuple(HM @ Vector(tuple(c - up * w * .8 * q)))])
        for i in range(2): Q.extend([(b + i*4 + j, b + i*4 + (j+1) % 4, b + i*4 + 4 + (j+1) % 4, b + i*4 + 4 + j) for j in range(4)])
    for i in range(110):
        a = rnd.rand() * 2 * math.pi; hole_ = max(math.exp(-(((a - 2.35 + math.pi) % (2 * math.pi) - math.pi) / .17)**2), .7 * math.exp(-(((a + .95 + math.pi) % (2 * math.pi) - math.pi) / .12)**2)); p = V3(hatp(a, rimr(a) - .004)); o = V3((math.sin(a), math.cos(a), 0)); tn = V3((math.cos(a), -math.sin(a), 0)); straw(p, o + tn * (rnd.rand() - .5) * 1.5 + V3((0, 0, -.25 * rnd.rand())), (.008 + .018 * rnd.rand()) * (1 + 1.5 * hole_), .0019, -.008 * rnd.rand())
    for i in range(16): a = 2.35 + (rnd.rand() - .5) * .26; p = V3(hatp(a, rimr(a) - .004)); straw(p, V3((math.sin(a), math.cos(a), 0)) + V3((math.cos(a), -math.sin(a), 0)) * (rnd.rand() - .5) * 1.1, .026 + .026 * rnd.rand(), .0021, -.012 * rnd.rand())
    fix(make('Fray', V, Q, STRAWL)); V, Q = [], []
    for a in A_:                                                            # a strip of his own cloth round the crown
        for u, h in ((.004, .000), (.0070, .003), (.0070, .024), (.003, .027)): r, z = .1015 - .10 * h * (h > .01) + u, h + .002; V.append(tuple(HM @ Vector((r * math.sin(a) * (1 + .04 * math.cos(a)**2), r * math.cos(a) * (1 + .04 * math.cos(a)**2) * 1.05, z + .003 * math.sin(a)))))
    for k in range(n): Q += [(k * 4 + j, ((k + 1) % n) * 4 + j, ((k + 1) % n) * 4 + j + 1, k * 4 + j + 1) for j in range(3)]
    fix(make('HatBand', V, Q, CORD)); V, Q = [], []
    for i in range(34):
        a0 = 2 * math.pi * i / 34; q = []
        for a, z in ((a0, .0145), (a0 + .10, .0145), (a0 + .10, .0185), (a0, .0185)): r = .1015 - .10 * .014 + .0082; q.append(tuple(HM @ Vector((r * math.sin(a) * (1 + .04 * math.cos(a)**2), r * math.cos(a) * (1 + .04 * math.cos(a)**2) * 1.05, z + .003 * math.sin(a)))))
        b = len(V); V += q; Q.append((b, b + 1, b + 2, b + 3))
    o = make('BandSt', V, Q, THREAD); p = o.data.polygons[0]
    if V3(p.normal) @ (V3(p.center) - V3((0, 0, p.center[2]))) < 0: o.data.flip_normals()
# ---------------------------------------------------------------- face
def skull(g):
    """longer and leaner than Bali's: a narrow jaw, hollow cheeks, a straight nose"""
    zs = [-.002, .004, .010, .018, .028, .040, .054, .070, .090, .112, .135, .160, .185, .208, .226, .238]
    wide = [.016, .0260, .0312, .0375, .0445, .0520, .0590, .0645, .0690, .0710, .0712, .0712, .0680, .0590, .0450, .019]
    front = [.083, .0965, .1015, .1020, .1000, .1005, .1030, .1040, .1035, .1005, .1055, .1050, .0950, .0750, .0480, .013]
    back = [.050, .0360, .0300, .0220, .0130, -.002, -.026, -.056, -.078, -.091, -.097, -.095, -.091, -.079, -.060, -.030]
    base = I(.010, profile_body(g, zs, wide, front, back, 2.45), g.z - .2375, -.0005 - g.z + .16 * np.clip(.060 - g.y, 0, .12)); f = U(.018, base, g.ball((.0460, .0670, .0900), (.0205, .0225, .0165), True)); f = U(.018, f, g.cone((.036, .056, .022), (.0530, .002, .054), .0110, .0110, True)); f = cut(.020, f, g.ball((.0580, .0760, .0580), (.0110, .0200, .0190), True))
    f = cut(.014, f, g.ball((.0395, .1015, .1165), (.0230, .0195, .0122), True)); f = U(.012, f, g.cone((.010, .0965, .1375), (.050, .0770, .1410), .0100, .0085, True)); f = U(.003, f, g.ball((.0390, .0645, .1165), (.0225, .0222, .0200), True))
    f = U(.010, f, g.ball((0, .0935, .0140), (.0200, .0125, .0125))); lips = U(.005, g.cone((0, .0990, .0500), (.0250, .0850, .0440), .0072, .0040, True), g.cone((0, .0970, .0390), (.0205, .0850, .0405), .0082, .0050, True)); f = U(.006, f, lips)
    nose = U(.009, g.cone((0, .0925, .1280), (0, .1100, .0900), .0085, .0098), g.ball((0, .1130, .0795), (.0120, .0140, .0115)), g.ball((.0140, .0985, .0760), (.0085, .0125, .0092), True)); f = U(.009, f, nose); return f, base, f
_bh = head
def face():
    _bh(); CAVITY[0] = .3; g = Grid((-.086, -.020, -.012), (.086, .125, .100), .0024); f, base, r = skull(g); ax = g.ax                                                   # his beard of three days, a darker piece of the face with a clean edge
    ch = np.interp(g.y, [-.02, .010, .040, .062, .080, .100, .125], [.092, .086, .058, .049, .0475, .0480, .048]); lip = outline(g.x[:, 0, :], g.z[:, 0, :], [(-.0275, .0475), (-.014, .0545), (0, .0525), (.014, .0545), (.0275, .0435), (.016, .0325), (0, .0295), (-.016, .0325)], 1)[:, None, :]
    mo = np.maximum(np.maximum(g.z - .0635 + .35 * np.maximum(ax - .006, 0), .0475 - g.z), ax - .036); reg = np.minimum(g.z - ch, np.where(g.y > .07, mo, 1)); up = np.where(g.y > .078, lip, -1); q = I(.0006, f - .0009, -(f + .003), reg, -np.where(g.y > .078, lip + 0 * f, 1), .012 - g.y + 0 * f)
    o = shape('Stubble', g, q, STUB, 2200, (blur(base, 5), .85 + 0 * f)); me = o.data; nn = np.empty(len(me.loops) * 3); me.corner_normals.foreach_get('vector', nn); lv = np.empty(len(me.loops), int); me.loops.foreach_get('vertex_index', lv); N = np.zeros((len(me.vertices), 3)); N[lv] = nn.reshape(-1, 3); P = np.array([tuple(v.co) for v in me.vertices]); me.normals_split_custom_set_from_vertices(jaw_light(P, N).tolist()); place([o], 1.0, (0, 0, CHINZ))
def hair():
    """dark brown, to his jaw, uncombed: loose waves that come out from under the hat, thinner towards the ends"""
    CAVITY[0] = .6; g = Grid((-.105, -.125, .02), (.105, .120, .255), .0044); f, _, _ = skull(g); hl = np.interp(g.y, [-.12, -.04, .0, .03, .06, .10], [.045, .060, .125, .160, .190, .200]); shape('Cap', g, I(.006, f - .0085, hl - g.z, g.z - .232), HAIRM, 1500); obs = [bpy.data.objects['Cap']]; rnd = np.random.RandomState(21); k = 0
    for lay, (A, L0, w0, out, mt) in enumerate((((74, 88, 103, 118, 134, 150, 166, 180), .188, .0175, .010, HAIRM), ((62, 79, 96, 112, 127, 143, 159, 174), .158, .0145, .020, HAIRL))):
        for a in A:
            for m in (1, -1):
                if a == 180 and m < 0: continue
                k += 1; front = max(0, (88 - a) / 26); L = L0 + (rnd.rand() - .5) * .050 - .040 * front; w = w0 * (.80 + .5 * rnd.rand()); t = math.radians(a + (rnd.rand() - .5) * 7) * m; ph = rnd.rand() * 6.28; R = lambda q, o, z: V3(((.0745 + o) * math.sin(q), -.006 + (.0975 + o) * math.cos(q), z)); mt_ = mt if rnd.rand() < .75 else (HAIRL if mt is HAIRM else HAIRM)
                sw = lambda x: .10 * math.sin(ph + 4.6 * x) * x; P = [R(t, .001, .196), R(t + sw(.3), out * .75, .196 - L * .26), R(t + sw(.6), out * 1.35, .196 - L * .52), R(t + sw(.85), out * .95, .196 - L * .80), R(t + sw(1) + .10 * (rnd.rand() - .5), out * (1.0 + 1.6 * rnd.rand()) + .004, .196 - L)]; tw = .5 * (rnd.rand() - .5)
                obs.append(lock(f'Lock{k}', P, w, .0095, V3((math.cos(t + tw), -math.sin(t + tw), .15 * (rnd.rand() - .5))), mt_, (.70, .92, 1, .92, .70, .40, .03), 12))
    for i, (P, w, mt) in enumerate((([(.016, .098, .196), (.040, .114, .172), (.063, .096, .150), (.073, .074, .122), (.074, .066, .098)], .0088, HAIRM), ([(-.008, .098, .198), (-.034, .118, .178), (-.058, .102, .152), (-.070, .080, .120), (-.069, .074, .086)], .0095, HAIRL), ([(.002, .098, .198), (.010, .122, .184), (.022, .122, .164), (.026, .119, .150)], .0055, HAIRM))): obs.append(lock(f'Fringe{i}', P, w, .0055, (.8, .5, .3), mt, (.70, .95, 1, .85, .60, .32, .04), 11))
    place(obs, 1.0, (0, 0, CHINZ))
finish('lejen', {k: v if k == 'iron' else tall_(v) for k, v in dict(jacket=jacket, belt=belt, sleeveR=sleeveR, sleeveL=sleeveL, handR=handR, handL=handL, arm3=arm3, hole=hole, poncho=poncho, cowl=cowl, legs=legs, holster=holster, iron=iron, hat=hat, face=face, hair=hair).items()})
