"""Sella, after concepts/round-7/sella-pick.png. x: her right, y: forward, z: up. Skull top at 1.12, coral to about 1.4"""
import sys, os; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from kit import *
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
SKIN = mat('skin', 'e6e1d8'); SHADE = mat('skin_shade', 'bdb3b2'); COAT = mat('coat', '55545c'); COATD = mat('coat_dark', '3c3b43'); CUFF = mat('cuff', '7a7679'); PATCH = mat('patch', '8f8475'); PATCHD = mat('stitch', '2c2a30'); BOOT = mat('boot', '403d42'); SOLE = mat('sole', '2a282d'); INK = mat('ink', '1f1a20'); SEED = int(os.environ.get('SEED', 169)); CORAL = 'e6e1d8'; PINK = 'eb99a3'
T = Matrix.Translation; CH = V3((0, .006, .890))                                # chin
SH, EL, WR = V3((.108, -.006, .792)), V3((.200, -.016, .640)), V3((.272, .040, .508)); ax = unit(WR - EL); HD = unit(ax * .6 + V3((.30, .16, -.94)) * .4); HS = (-.35, .92, 0)
lin = lambda x: np.array([((int(x[i:i+2], 16) / 255 + .055) / 1.055)**2.4 for i in (0, 2, 4)])
def ring(x, z, a, b, n=18, tilt=0.0): c, s = math.cos(tilt), math.sin(tilt); return [(x + a * math.cos(t) * c - b * math.sin(t) * s, z + a * math.cos(t) * s + b * math.sin(t) * c) for t in np.linspace(0, 2 * math.pi, n + 1)[:-1]]
def coralpaint(ob, segs, reach_=.085):
    """white, running into pink along the last stretch of each arm"""
    A, B_, L_, K_ = [], [], [], []
    for arm in segs:
        left = 0
        for a, b, r0, r1 in reversed(arm): A.append(a); B_.append(b); L_.append(left); K_.append(PINKS.get(id(arm), reach_)); left += np.linalg.norm(b - a)
    A, B_, L_, K_ = np.array(A), np.array(B_), np.array(L_), np.array(K_); D_ = B_ - A; LL = (D_ * D_).sum(1); me = ob.data; Q = np.array([v.co for v in me.vertices]); left = np.empty(len(Q))
    for i in range(0, len(Q), 2000):
        q = Q[i:i+2000, None] - A[None]; t = np.clip((q * D_).sum(2) / LL, 0, 1); d = np.linalg.norm(q - D_ * t[..., None], axis=2); m = d.argmin(1); n = np.arange(len(m)); left[i:i+2000] = (L_[m] + (1 - t[n, m]) * np.sqrt(LL[m]) + np.maximum(d[n, m] - .03, 0) * 9) / K_[m]
    k = np.clip(1.25 - left, 0, 1)[:, None]; k = k * k * (3 - 2 * k); col = lin(CORAL) * (1 - k) + lin(PINK) * k
    ca = me.color_attributes['Color']; old = np.empty(len(ca.data) * 4); ca.data.foreach_get('color', old); old = old.reshape(-1, 4); old[:, :3] *= col; ca.data.foreach_set('color', old.ravel())
def arm(segs, pts, r0, r1, pink=.1):
    """one arm through points measured off the sheet: a smooth line, thinner towards a round end"""
    P = [np.array(p, float) for p in pts]; P = [2 * P[0] - P[1]] + P + [2 * P[-1] - P[-2]]; Q = []
    for a, b, c, d in zip(P, P[1:], P[2:], P[3:]):
        for t in np.arange(5) / 5: Q.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t**3))
    Q.append(P[-2]); Q = [q + CH for q in Q]; d = np.r_[0, np.cumsum([np.linalg.norm(b - a) for a, b in zip(Q, Q[1:])])]; d /= d[-1]; R = r0 + (r1 - r0) * d**.8; me = [(a, b, x, y) for a, b, x, y in zip(Q, Q[1:], R, R[1:])]; segs.append(me); PINKS[id(me)] = pink
PINKS = {}
def branch(segs, tips, p, d, l, r, up, depth, rnd):
    """the little coral in her sleeve"""
    p, d = V3(p), unit(d); side = unit(np.cross(d, V3((0, 1, 0)))) * (1 if rnd.random() < .5 else -1); w = side * .10 * l; m = p + d * l * .45; o = p - CH
    arm(segs, [o, o + d * l * .5 + w, o + d * l], r, r * .62, .05); arm(segs, [o + d * l * .45 + w * .9, o + d * l * .62 + side * l * .22, o + d * l * .86 + side * l * .30], r * .78, r * .55, .05); tips.append(p + d * l)
EARZ = float(os.environ.get('EARZ', 42))
def flat_(segs): return [s for arm in segs for s in arm]
EYE = (.0585, .111)                                                             # measured off the picture: x, height over the chin
BROW = ((.022, .0960, .1360), (.038, .0960, .1450), (.055, .0890, .1480), (.071, .0750, .1440), (.084, .0560, .1340))
def headfield(g, plain=False):
    """her head without the coral, chin at z 0 of g. Profile off the sheet: forehead .108, bridge .100, nose .115, lips .104, chin .088, back -.133"""
    f = U(.040, g.ball((0, -.018, .122), (.106, .115, .082)), g.ball((.030, .026, .076), (.058, .052, .056), True), g.ball((0, .044, .032), (.040, .036, .031)))
    f = U(.030, f, g.ball((0, .036, .158), (.068, .071, .046)), g.ball((.046, .046, .064), (.036, .043, .031), True))         # round forehead, full cheeks
    f = U(.012, f, g.ball((0, .064, .0400), (.026, .0305, .019)), g.ball((0, .062, .0150), (.021, .0265, .0145)))                # the mouth stands forward, then a small chin set back
    f = U(.012, f, g.ball((0, .0770, .0575), (.025, .0262, .0170)))                                                              # from the nose straight down to the lip
    if plain: return f
    f = cut(.016, f, g.ball((EYE[0] + .006, .1080, EYE[1] - .001), (.0370, .0270, .0270), True))
    for a, b in zip(BROW, BROW[1:]): f = U(.012, f, g.cone(a, b, .0105, .0105, True))
    f = U(.018, f, g.cone((0, .0925, .122), (0, .0980, .086), .0065, .0080)); f = U(.0080, f, g.ball((0, .1012, .0748), (.0112, .0128, .0098)), g.ball((.0108, .0940, .0765), (.0068, .0088, .0064), True))
    return U(.0080, f, g.ball((0, .0935, .0450), (.0150, .0070, .0056)), g.ball((0, .0862, .0330), (.0120, .0068, .0056)))
# X, Z off the front of the sheet, Y off its side; radii at root and tip; how far the pink runs down
F_X = lambda X, Y, y: ((408 - X) / 1000, y / 1000, (665 - Y) / 1000)
B_X = lambda X, Y, y: ((X - 1988) / 1000, y / 1000, (665 - Y) / 1000)
ROOTS = (([F_X(352, 490, 55), F_X(318, 425, 58), F_X(278, 362, 46), F_X(212, 315, 26), F_X(165, 250, 0), F_X(146, 190, -22), F_X(112, 135, -38), F_X(105, 88, -46)], 26, 11.5, .15), ([F_X(345, 520, 62), F_X(305, 492, 54), F_X(255, 463, 30), F_X(180, 440, -30), F_X(115, 395, -100), F_X(84, 345, -160), F_X(36, 308, -215)], 24, 10.5, .13),
    ([F_X(330, 520, 70), F_X(296, 486, 74), F_X(252, 452, 62), F_X(228, 402, 44), F_X(208, 380, 32)], 15, 8.5, .02), ([F_X(395, 470, 78), F_X(386, 425, 68), F_X(376, 372, 58), F_X(403, 314, 50)], 17, 8.5, .02), ([F_X(430, 470, 76), F_X(444, 400, 62), F_X(440, 330, 48), F_X(456, 262, 38)], 17, 8.5, .03),
    ([F_X(448, 495, 55), F_X(478, 430, 58), F_X(520, 348, 44), F_X(572, 272, 18), F_X(566, 185, -12), F_X(534, 118, -34), F_X(522, 42, -46)], 28, 13.5, .17), ([F_X(462, 530, 60), F_X(502, 487, 50), F_X(562, 437, 14), F_X(658, 405, -70), F_X(706, 342, -130), F_X(760, 290, -172), F_X(772, 236, -192)], 25, 10.5, .13),
    ([F_X(330, 545, -40), F_X(292, 525, -52), F_X(248, 545, -110), F_X(190, 550, -180), F_X(138, 527, -235)], 14, 8.5, .06), ([F_X(480, 540, -40), F_X(530, 518, -52), F_X(590, 525, -120), F_X(640, 546, -180), F_X(691, 508, -245)], 14, 8.5, .06), ([F_X(330, 515, -20), F_X(280, 512, -34), F_X(218, 512, -70), F_X(178, 483, -100)], 11, 7, .02),
    ([B_X(1932, 520, -70), B_X(1912, 455, -108), B_X(1888, 395, -132), B_X(1868, 335, -150)], 25, 9, .02), ([B_X(1965, 470, -30), B_X(1955, 395, -62), B_X(1948, 330, -80), B_X(1972, 262, -92), B_X(1976, 215, -96)], 17, 8.5, .06), ([B_X(2005, 480, -50), B_X(2015, 395, -84), B_X(2018, 340, -104), B_X(2031, 288, -118)], 16, 8, .02),
    ([B_X(2060, 520, -60), B_X(2094, 452, -98), B_X(2150, 400, -150), B_X(2172, 372, -178), B_X(2196, 345, -200)], 18, 8, .03), ([B_X(1930, 535, -70), B_X(1890, 488, -100), B_X(1820, 420, -160), B_X(1775, 370, -200), B_X(1763, 336, -214)], 17, 8, .05), ([B_X(2020, 560, -90), B_X(2050, 500, -128), B_X(2078, 440, -170), B_X(2070, 392, -196)], 16, 8, .02))
TWIGS = (([F_X(148, 196, -20), F_X(166, 160, -8), F_X(163, 114, 0)], 13, 9.5, .09), ([F_X(165, 252, 0), F_X(114, 242, 4), F_X(74, 207, 2)], 13, 9, .06), ([F_X(250, 340, 38), F_X(230, 270, 36), F_X(236, 205, 30), F_X(256, 160, 26), F_X(248, 128, 24)], 17, 10.5, .10), ([F_X(236, 232, 32), F_X(224, 205, 24), F_X(214, 183, 18)], 10, 8, .05),
    ([F_X(312, 405, 56), F_X(318, 325, 52), F_X(344, 262, 40), F_X(346, 210, 32), F_X(337, 174, 28)], 19, 10.5, .09), ([F_X(322, 305, 50), F_X(303, 268, 42), F_X(294, 230, 36)], 11, 8, .05), ([F_X(122, 400, -95), F_X(135, 365, -90), F_X(134, 333, -86)], 12, 8.5, .03), ([F_X(178, 440, -30), F_X(120, 455, -70), F_X(66, 440, -130), F_X(20, 408, -190)], 15, 9, .08), ([F_X(92, 452, -96), F_X(74, 480, -112)], 10, 8, .04),
    ([F_X(212, 550, -155), F_X(206, 570, -166), F_X(194, 586, -176)], 10, 7.5, .02), ([F_X(570, 200, -8), F_X(606, 158, -6), F_X(620, 92, 4)], 15, 10, .11), ([F_X(566, 190, -10), F_X(556, 150, -44), F_X(557, 106, -66)], 11, 8.5, .08), ([F_X(556, 300, 26), F_X(618, 278, 14), F_X(650, 214, 0)], 16, 9.5, .06), ([F_X(498, 388, 50), F_X(518, 310, 60), F_X(500, 238, 58), F_X(470, 195, 50), F_X(457, 138, 44)], 19, 10.5, .09),
    ([F_X(498, 236, 58), F_X(512, 210, 66), F_X(512, 178, 70)], 11, 8.5, .05), ([F_X(704, 345, -128), F_X(692, 300, -118), F_X(702, 256, -112)], 13, 9, .06), ([F_X(600, 425, -20), F_X(608, 372, -30), F_X(640, 334, -44)], 14, 8.5, .02), ([F_X(645, 412, -58), F_X(712, 440, -150), F_X(772, 437, -232)], 14, 8.5, .06), ([F_X(716, 440, -155), F_X(742, 406, -170)], 10, 7.5, .05),
    ([F_X(596, 526, -126), F_X(612, 502, -150), F_X(628, 480, -168)], 10, 7.5, .02), ([B_X(1950, 318, -82), B_X(1990, 270, -70), B_X(2004, 246, -64)], 11, 7.5, .05), ([B_X(2176, 370, -180), B_X(2190, 385, -220), B_X(2222, 372, -240)], 9, 7, .02), ([B_X(2016, 350, -100), B_X(2000, 318, -122), B_X(1998, 300, -128)], 9, 7, .02))
def whole(g, segs):
    """head and coral as one skin; g in world metres"""
    g1 = Shift(g, CH); hf = headfield(g1); f = hf.copy()
    def near(arm, k, extra=.05):
        P = np.array([s[0] for s in arm] + [s[1] for s in arm]); l_ = np.maximum(((P.min(0) - extra - np.array(g.lo)) / g.step).astype(int), 0); h_ = np.minimum(((P.max(0) + extra - np.array(g.lo)) / g.step).astype(int) + 2, g.n)
        if np.any(h_ - l_ < 3): return
        sl = tuple(slice(i, j) for i, j in zip(l_, h_)); sub = Sub(g, sl); c = None
        for a, b, r0, r1 in arm: v = sub.cone(a, b, r0, r1); c = v if c is None else np.minimum(c, v)
        f[sl] = U(k, f[sl], c)
    for k, a in enumerate(segs): near(a, .026 if k < len(ROOTS) else .010)
    return f, hf
def grown():
    segs = []
    for pts, a, b, pink in ROOTS + TWIGS: arm(segs, pts, a / 1000, b / 1000, pink)
    return segs, [a[-1][1] for a in segs]
class Shift:
    def __init__(s, g, o): s.x, s.y, s.z = g.x - o[0], g.y - o[1], g.z - o[2]; s.ax = np.abs(s.x); s._p = lambda m: (s.ax if m else s.x, s.y, s.z); s.ball = lambda c, *a: Grid.ball(s, c, *a); s.cone = lambda *a: Grid.cone(s, *a)
class Sub:
    def __init__(s, g, sl): s.x, s.y, s.z = g.x[np.ix_(*[np.arange(i.start, i.stop) if m > 1 else [0] for i, m in zip(sl, g.x.shape)])], g.y[np.ix_(*[np.arange(i.start, i.stop) if m > 1 else [0] for i, m in zip(sl, g.y.shape)])], g.z[np.ix_(*[np.arange(i.start, i.stop) if m > 1 else [0] for i, m in zip(sl, g.z.shape)])]; s.ax = np.abs(s.x)
    def cone(s, a, b, r0, r1): d = b - a; L = d @ d; t = np.clip(((s.x - a[0]) * d[0] + (s.y - a[1]) * d[1] + (s.z - a[2]) * d[2]) / L, 0, 1); return (np.sqrt((s.x - a[0] - d[0] * t)**2 + (s.y - a[1] - d[1] * t)**2 + (s.z - a[2] - d[2] * t)**2) - (r0 + (r1 - r0) * t)).astype(np.float32)
def closed(P, n=5):
    """a smooth closed outline through the points"""
    P = [np.array(p, float) for p in P]; m = len(P); return [tuple(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t**3)) for a, b, c, d in ((P[i - 1], P[i], P[(i + 1) % m], P[(i + 2) % m]) for i in range(m)) for t in np.arange(n) / n]
def eyeball(s, g, f, c, poly, _):
    """a real eye: a wet dark dome in its socket, skin lids round it, a glint lying on the dome"""
    def surf(x, z):
        y = c[1]
        for _ in range(24): y -= float(sample(g, f, np.array([[x, y, z]]))[0]) * .9
        return V3((x, y, z))
    H = .0082; c = V3(c); c = surf(c[0], c[2]); n = unit(V3((s * .30, .95, .02))); P = np.array(poly); th = np.arctan2(P[:, 1], P[:, 0]); o = np.argsort(th); rad = lambda t: np.interp(t, th[o], np.hypot(P[o, 0], P[o, 1]), period=2 * math.pi)
    def pt(a, b, lift=0.0): t = math.atan2(b, a); q = min(math.hypot(a, b) / rad(t), 1); R = rad(t); e = surf(c[0] + R * math.cos(t), c[2] + R * math.sin(t)); q2 = q * q; return np.array([c[0] + a, c[1] * (1 - q2) + e[1] * q2, c[2] + b]) + n * V3((.35, 1, 1)) * (H * math.sqrt(max(1 - q2, 0)) - .0022 + lift)
    def dome(name, pts, mt, lift, rings, off=(0, 0)):
        V, Q, k = [tuple(pt(*off, lift))], [], len(pts)
        for i in range(1, rings + 1): w = math.sin(i / rings * math.pi / 2); V += [tuple(pt(off[0] + a * w, off[1] + b * w, lift)) for a, b in pts]
        for i in range(k):
            j = (i + 1) % k; Q.append((0, 1 + i, 1 + j)); Q += [(1 + m*k + i, 1 + (m+1)*k + i, 1 + (m+1)*k + j, 1 + m*k + j) for m in range(rings - 1)]
        ob = make(name, V, Q, mt); flip_ = bool(V3(ob.data.polygons[0].normal) @ n < 0)
        if flip_: ob.data.flip_normals()
        for p in ob.data.polygons: p.use_smooth = True
        return ob
    dome(f'Eye{s}', poly, INK, 0, 7); dome(f'Iris{s}', [(a * .86, b * .86 - .0008) for a, b in poly], mat('iris', '2c2b35'), .0005, 6)
    dome(f'Glint{s}', [(.0038 * math.cos(t), .0031 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 15)[:-1]], mat('glint', 'fffaf6'), .0011, 2, (.0062, .0070))
    L_ = [surf(c[0] + a * 1.075, c[2] + b * 1.075) + V3((0, .0004, 0)) for a, b in poly]; up_ = [b > -.002 for a, b in poly]
    o_ = tube(f'Lid{s}', L_, [.0029 + .0008 * min(max((b + .006) / .012, 0), 1) - .0010 for a, b in poly], mat('coral_lid', CORAL), 8, 0, True); o_.data.normals_split_custom_set_from_vertices([tuple(unit(V3(v.co) - CH - V3((0, -.34, -.17)))) for v in o_.data.vertices])
def head():
    segs, tips = grown(); F_ = flat_(segs); P = np.array([s[0] for s in F_] + [s[1] for s in F_]); g = Grid(tuple(np.minimum(P.min(0) - .03, CH + V3((-.16, -.13, -.15)))), tuple(np.maximum(P.max(0) + .03, CH + V3((.16, .14, .2)))), .0040); g = Grid(tuple(CH + V3((-.15, -.15, -.06))), tuple(CH + V3((.15, .14, .24))), .0034) if os.environ.get('FACE') else g; f, hf = whole(g, segs); q = Shift(g, CH)
    f = U(.018, f, q.cone((0, -.012, -.15), (0, -.030, .06), .037, .037))
    ear = cut(.006, q.ball((.1130, -.044, .086), (.0100, .0270, .0320), True, rot(0, -8, EARZ)), q.ball((.1185, -.0375, .088), (.0075, .0180, .0215), True, rot(0, -8, EARZ))); f = U(.008, f, ear)
    calm = headfield(q, True) + .42 * q.z; bd = np.minimum.reduce([q.cone(a, b, 0, 0, True) for a, b in zip(BROW, BROW[1:])]); w = np.clip((.185 - q.z) / .05, 0, 1) * np.clip((q.z + .002) / .018, 0, 1) * np.clip((.098 - q.ax) / .022, 0, 1) * np.clip((q.y - .02) / .03, 0, 1) * .93 * (1 - .42 * np.exp(-((q.x / .019)**2 + ((q.z - .078) / .013)**2)**2)) * (1 - .06 * np.exp(-(bd / .017)**2))
    o = shape('Head', g, f, mat('coral', 'ffffff'), 12000 if os.environ.get('FACE') else 27000, (calm, w)); coralpaint(o, segs, .062)
    # soft shadow painted into the skin: over the eyes, under the nose, under the lip, inside the ears
    me = o.data; Q = np.array([v.co for v in me.vertices]) - CH; ax_ = np.abs(Q[:, 0]); fr = Q[:, 1] > .02; bump = lambda x, z, a, b: np.exp(-(((ax_ - x) / a)**2 + ((Q[:, 2] - z) / b)**2) * 1.0) * fr
    k = np.maximum.reduce([.30 * bump(EYE[0], EYE[1], .032, .026), .98 * np.exp(-((np.hypot((ax_ - EYE[0]) / 1.12, Q[:, 2] - EYE[1] + .002) - .0258) / .0085)**2) * np.clip((Q[:, 2] - EYE[1] - .002) / .014, 0, 1) * fr, .38 * bump(EYE[0] - .026, EYE[1] + .006, .008, .014), .42 * bump(0, .0672, .016, .0050), .16 * bump(.0195, .077, .005, .008), .26 * bump(0, .0275, .011, .0040), .55 * np.exp(-(((ax_ - .122) / .012)**2 + ((Q[:, 1] + .036) / .012)**2 + ((Q[:, 2] - .088) / .018)**2))]); ca = me.color_attributes['Color']; old = np.empty(len(ca.data) * 4); ca.data.foreach_get('color', old); old = old.reshape(-1, 4); base = lin(CORAL); clean = (np.clip((.185 - Q[:, 2]) / .03, 0, 1) * np.clip((.100 - ax_) / .012, 0, 1) * (Q[:, 1] > .015))[:, None]; old[:, :3] = old[:, :3] * (1 - clean) + base * clean; old[:, :3] *= (1 - k[:, None]) + k[:, None] * lin('a3a09f') / lin(CORAL); ca.data.foreach_set('color', old.ravel())
    at = lambda x, z: V3((x, .11, z)) + CH; oval = lambda a, b, n=30, p=2.0, lid=0.0: [(a * np.sign(math.cos(t)) * abs(math.cos(t))**(2 / p), b * math.sin(t) * (1 - lid * (math.sin(t) > 0) * abs(math.cos(t)))) for t in np.linspace(0, 2 * math.pi, n + 1)[:-1]]
    def on(name, x, z, poly, mt, lift, tilt=0.0, r=3): return decal(name, g, hf_, at(x, z), (1, 0, 0), [(u * math.cos(tilt) - v * math.sin(tilt), u * math.sin(tilt) + v * math.cos(tilt)) for u, v in poly], mt, lift, r)
    hf_ = f
    for s in (1, -1):
        ex, ez = EYE; tear = closed([(.0212, .0022), (.0172, .0112), (.0060, .0168), (-.0070, .0150), (-.0165, .0062), (-.0216, -.0062), (-.0165, -.0126), (-.0030, -.0162), (.0110, -.0138), (.0190, -.0066)]); sh = lambda k, dx=0, dz=0: [(s * (u * k + dx), v * k + dz) for u, v in tear]
        eyeball(s, g, f, at(s * ex, ez), sh(1.05), None)
        cm = closed([(.0074, .0030), (.0036, .0034), (-.0040, .0006), (-.0076, -.0020), (-.0030, -.0032), (.0040, -.0024), (.0078, .0002)])
        for nm, k_, c_, li in (('NoseSoft', 1.18, 'd0cbc5', .0006), ('NoseShade', .88, 'aaa49f', .0011), ('Nostril', .52, '746c6c', .0016)): on(f'{nm}{s}', s * (.0114 - .0012 * (k_ < .6)), .0700, [(s * u * k_, v * k_) for u, v in cm], mat(nm.lower(), c_), li, 0, 2)
    for s in (1, -1): e0 = V3((s * .1185, -.0375, .088)) + CH; ev = unit(V3((-s * .67, .74, 0))); stroke(f'EarFold{s}', g, f, [tuple(e0 + ev * y + V3((0, 0, z))) for y, z in ((.009, .012), (.001, .017), (-.007, .010), (-.006, -.001), (.001, -.004), (.002, -.012))], .0042, mat('ear_fold', '8f898c'), .0009, 20)
    LIP = mat('mouth_line', '4d474a'); on('LipTop', 0, .0412, [(-.0175, -.0014), (-.0085, .0034), (-.0028, .0050), (0, .0040), (.0028, .0050), (.0085, .0034), (.0175, -.0014), (.0075, -.0012), (0, -.0018), (-.0075, -.0012)], mat('lip', 'b7b0ad'), .0008, 0, 2)
    stroke('Mouth', g, f, [at(-.0198, .0378), at(-.0095, .0404), at(0, .0394), at(.0095, .0404), at(.0198, .0378)], .0036, LIP, .0014, 18); on('LipLow', 0, .0290, oval(.0078, .0013, 16), mat('lip', 'b7b0ad'), .0008, 0, 1)
    M_ = T(Vector(CH)) @ Matrix.Scale(.90, 4) @ T(-Vector(CH)); [ob.data.transform(M_) for ob in bpy.data.objects if ob.type == 'MESH']
ZC = [.29, .38, .48, .58, .68, .76, .815, .850, .875]
def coatf(g):
    t = np.clip((.70 - g.z) / .40, 0, 1); a = np.arctan2(g.x, g.y); f = profile_body(g, ZC, [.206, .190, .172, .157, .145, .138, .124, .092, .066], [.160, .150, .138, .128, .120, .108, .090, .070, .058], [-.172, -.158, -.142, -.128, -.118, -.108, -.092, -.074, -.060], 2.3)
    return f + t * (.0065 * np.sin(np.abs(a) * 7 + .6) + .003 * np.sin(np.abs(a) * 13 + g.z * 9))
def coat():
    g = Grid((-.235, -.20, .26), (.235, .19, .90), .0052); f = coatf(g); vee = np.where(g.y > 0, .765 + 1.6 * np.maximum(g.ax - .004, 0), 2); a = np.arctan2(g.x, g.y)
    s = I(.005, f, np.where(g.z < .60, -(f + .012), -1), .300 + .007 * np.sin(a * 5 + 1) - g.z, g.z - .868, np.maximum(g.z - vee, -.1)); slit = .30 * np.clip(.425 - g.z, -.02, .2); s = cut(.004, s, I(0, g.ax - slit, -g.y)); shape('Coat', g, s, COAT, 6200)
    shape('Neckskin', Grid((-.09, -.08, .74), (.09, .12, .91), .0046), (lambda q: I(.008, U(.02, q.cone((0, -.010, .735), (0, -.014, .80), .044, .022), q.ball((0, .010, .786), (.085, .066, .058))), .752 - q.z))(Grid((-.09, -.08, .74), (.09, .12, .91), .0046)), SKIN, 900)
    seam('Placket', g, f, [(.016, .765), (.017, .60), (.017, .42)], .0042, COATD, 1, n=30); shape('Hemline', g, I(.002, f - .0014, -(f + .010), np.abs(g.z - .328) - .0028, slit + .004 - g.ax - 2 * np.clip(-g.y, 0, 1)), COATD, 700)
    for i, z in enumerate((.692, .580, .466)): y = reach(g, f, -.001, z); n = slope(g, f, V3((-.001, y, z))); lathe(f'Button{i}', [(0, .0085), (.0110, .0080), (.0158, .0040), (.0158, -.004)], mat('button', '26242a'), Matrix.Translation((-.001, y, z)) @ Vector(n).to_track_quat('Z', 'Y').to_matrix().to_4x4(), 12)
    for s in (1, -1):                                       # pocket flaps, a little askew
        u = g.x * s - .122; v = g.z - .478 - .10 * u; shape(f'Pocket{s}', g, I(.006, f - .0095, -(f + .004), np.abs(u) - .044 - .06 * np.clip(-v, 0, .1), np.abs(v) - .066, .02 - g.y), mat('pocket', '4c4b53'), 700)
        v = g.z - .546 + .16 * u; shape(f'Flap{s}', g, I(.004, f - .0150, -(f - .002), np.abs(u) - .049, np.abs(v) - .019 + .10 * np.abs(u), .02 - g.y), COAT, 600); seam(f'FlapLine{s}', g, f - .0095, [(s * (.122 + a), .546 - .16 * a - .0225 + .10 * abs(a)) for a in np.linspace(-.047, .047, 9)], .0055, COATD, 1, .0012, 12)
    def patch(n, c, w, h, tilt, back=False, lift=.0050):
        cx, cz = c; u = (g.x - cx) * math.cos(tilt) + (g.z - cz) * math.sin(tilt); v = -(g.x - cx) * math.sin(tilt) + (g.z - cz) * math.cos(tilt); shape(n, g, I(.002, f - lift, -(f + .004), np.abs(u) - w - .003 * np.sin(v * 160), np.abs(v) - h - .003 * np.sin(u * 150), (g.y if back else -g.y) + .02), PATCH, 620); k = 0
        for uu, vv, d in [(x * w, y * h, (0, 1)) for x in (-.62, 0, .62) for y in (-1, 1)] + [(x * w, y * h, (1, 0)) for x in (-1, 1) for y in (-.5, .5)]:
            q = lambda e: (cx + (uu + d[0] * e) * math.cos(tilt) - (vv + d[1] * e) * math.sin(tilt), cz + (uu + d[0] * e) * math.sin(tilt) + (vv + d[1] * e) * math.cos(tilt)); seam(f'{n}s{k}', g, f - lift, [q(-.011), q(.011)], .0050, PATCHD, -1 if back else 1, .0012, 5); k += 1
    patch('PatchA', (.064, .366), .042, .044, .03); patch('PatchB', (-.116, .402), .036, .034, -.16, False, .0145); patch('PatchC', (-.074, .424), .044, .042, .03, True); patch('PatchD', (.080, .530), .034, .033, .50, True)
def hood():
    """thrown back, torn: a deep fold round the neck, open at the throat"""
    g = Grid((-.17, -.21, .70), (.17, .13, .945), .0046); top = .885 - .55 * np.clip(g.y + .02, 0, .15) + .10 * np.clip(-g.y - .02, 0, .2); r = np.sqrt((g.x / .112)**2 + ((g.y + .020) / .098)**2)
    ringf = (np.sqrt(((r - 1) * .100 / .030)**2 + ((g.z - top + .042) / .050)**2) - 1) * .030; a = np.arctan2(g.x, g.y + .02); ringf = ringf + .003 * np.sin(np.abs(a) * 6 + g.z * 40); ringf = I(.008, ringf, .012 + .42 * np.clip(.90 - g.z, 0, .2) * (g.y > 0) - g.ax - 2 * np.clip(.04 - g.y, 0, 1))
    bag = g.ball((0, -.128, .800), (.092, .060, .080)); bag = cut(.012, bag, g.ball((0, -.105, .905), (.076, .052, .058))); shape('Hood', g, U(.022, ringf, bag), COAT, 3200)
    for s in (1, -1): x = s * .040; tube(f'String{s}', [(x * .9, .088, .815), (x, .118, .790), (x * 1.05, .127, .745), (x * 1.0, .130, .700 - .015 * s)], [.0036, .0036, .0036, .0036], CUFF, 6, 2); tube(f'Knot{s}', [(x * 1.0, .130, .706 - .015 * s), (x * 1.0, .130, .690 - .015 * s)], [.0068, .0055], CUFF, 7)
def arms():
    u = unit(EL - SH); L = np.linalg.norm(WR - EL)
    g = Grid((.05, -.105, .45), (.36, .125, .87), .0048); al = (g.x - EL[0]) * ax[0] + (g.y - EL[1]) * ax[1] + (g.z - EL[2]) * ax[2]; up = (g.x - SH[0]) * u[0] + (g.y - SH[1]) * u[1] + (g.z - SH[2]) * u[2]
    f = U(.022, g.ball(tuple(SH + V3((-.012, 0, -.002))), (.058, .062, .056)), g.cone(SH, EL, .052, .050), g.cone(EL, tuple(EL + ax * L), .050, .056)); f = f + .0024 * np.sin(up * 75 + g.y * 22) * np.clip(1 - np.abs(up - .14) / .10, 0, 1)
    sl = I(.004, f, al - L + .030); sl = cut(.004, sl, I(.004, g.cone(tuple(EL), tuple(EL + ax * (L + .05)), .036, .046), .065 - al)); shape('SleeveR', g, sl, COAT, 2600)
    for o in [bpy.data.objects['SleeveR']]: mirror(o, 'SleeveL')
    cu = I(.009, f - .0140, -(f + .006), np.abs(al - L + .034) - .035 - .003 * np.sin(np.arctan2(g.y, g.x - .24) * 3)); shape('CuffR', g, cu, CUFF, 1500); mirror(bpy.data.objects['CuffR'], 'CuffL')
    g2 = Grid((.17, -.07, .33), (.38, .16, .62), .0036); h = hand(g2, WR + HD * .004, HD, HS, .385, 1.0, .004); shape('HandR', g2, U(.012, h, g2.cone(tuple(EL + ax * L * .35), tuple(WR + HD * .008), .0185, .0150)), SKIN, 2200); mirror(bpy.data.objects['HandR'], 'HandL')
    # the tear in her right sleeve, and what looks out of it
    c = SH * .52 + EL * .48; out = unit(V3((.86, .42, .22))); rim = [c + out * .050 + (unit(np.cross(out, u)) * math.cos(t) * .026 + u * math.sin(t) * .032) * (1 + .22 * math.sin(3 * t + 1)) for t in np.linspace(0, 2 * math.pi, 15)[:-1]]; decal('TearR', g, f, tuple(c + out * .052), tuple(unit(np.cross(out, u))), [(.027 * math.cos(t) * (1 + .24 * math.sin(4 * t)), .031 * math.sin(t) * (1 + .20 * math.cos(3 * t))) for t in np.linspace(0, 2 * math.pi, 19)[:-1]], INK, .0014)
    for i, t in enumerate((.3, 1.7, 2.9, 4.4, 5.4)): p = c + (unit(np.cross(out, u)) * math.cos(t) * .029 + u * math.sin(t) * .034); p = p + out * .046; lock(f'Shred{i}R', [tuple(p), tuple(p + (p - c - out * .046) * .25 + out * .012), tuple(p + (p - c - out * .046) * .55 + out * .016)], .010, .005, tuple(unit(np.cross(out, p - c))), COAT, (1, .8, .5, .1), 5)
    rnd = np.random.default_rng(5); segs, tips = [], []
    o = c + out * .030 - CH; at_ = lambda *q: tuple(o + V3(q))
    for pts, a, b, pk in (([at_(-.01, -.004, -.012), at_(.010, .006, .040), at_(.003, .008, .082), at_(.010, .010, .128)], .0135, .0082, .075), ([at_(.009, .006, .050), at_(.030, .012, .064), at_(.038, .012, .094)], .0095, .0072, .05), ([at_(.006, .008, .070), at_(-.012, .016, .084), at_(-.014, .016, .108)], .0088, .0070, .045), ([at_(0, 0, 0), at_(.022, .022, .014), at_(.036, .028, .034)], .0110, .0080, .045), ([at_(0, 0, 0), at_(.004, .028, -.006), at_(.010, .040, .012)], .0100, .0078, .04)): arm(segs, pts, a, b, pk)
    P = np.array([s[0] for s in flat_(segs)] + [s[1] for s in flat_(segs)]); g3 = Grid(tuple(P.min(0) - .03), tuple(P.max(0) + .03), .0040); f3 = U(.008, *[np.minimum.reduce([g3.cone(tuple(a), tuple(b), r0, r1) for a, b, r0, r1 in arm]) for arm in segs]); coralpaint(shape('SleeveCoralR', g3, f3, mat('coral', 'ffffff'), 1500), segs, .042)
    g4 = Grid((-.26, -.10, .62), (-.05, .12, .84), .0048); f4 = np.interp(0, [0, 1], [0, 1]) + U(.022, g4.ball((-(SH[0] - .012), SH[1], SH[2] - .002), (.058, .062, .056)), g4.cone((-SH[0], SH[1], SH[2]), (-EL[0], EL[1], EL[2]), .052, .050)); decal('PatchL', g4, f4, (-.185, .035, .735), (.4, 1, 0), [(-.034, -.034), (-.010, -.030), (.012, -.036), (.032, -.032), (.036, -.004), (.031, .030), (.006, .027), (-.016, .034), (-.031, .029), (-.035, .002)], PATCH, .0026, 5)
    for k_, (a, b) in enumerate((((-.018, -.044), (-.018, -.024)), ((.016, -.044), (.016, -.024)), ((-.018, .040), (-.018, .020)), ((.014, .040), (.014, .020)), ((-.044, .010), (-.024, .010)), ((.044, -.012), (.024, -.012)))): u1 = V3((.35, .94, 0)); stroke(f'Stitch{k_}L', g4, f4, [V3((-.185, .035, .735)) + u1 * a[0] + V3((0, 0, a[1])), V3((-.185, .035, .735)) + u1 * b[0] + V3((0, 0, b[1]))], .0050, PATCHD, .0038, 5)
def legs():
    for m, n in ((1, 'R'), (-1, 'L')):
        g = Grid((min(m * .02, m * .15), -.085, .05), (max(m * .02, m * .15), .085, .52), .0050); k = lambda p: (m * p[0], p[1], p[2]); shape('Leg' + n, g, U(.016, g.cone(k((.066, 0, .50)), k((.074, .006, .275)), .048, .035), g.cone(k((.074, .006, .275)), k((.082, -.010, .075)), .035, .0245), g.ball(k((.077, -.016, .20)), (.031, .034, .055)), g.ball(k((.074, .022, .278)), (.025, .020, .026))), SKIN, 1300)
    g = Grid((.015, -.095, -.004), (.165, .165, .235), .0044); bt = U(.026, g.cone((.081, -.008, .200), (.084, -.010, .06), .049, .046), g.ball((.092, .062, .040), (.049, .078, .044)), g.ball((.086, -.018, .045), (.046, .050, .046))); shape('BootR', g, I(.004, cut(.006, bt, I(.004, g.cone((.081, -.006, .24), (.082, -.008, .10), .040, .038), .12 - g.z)), .012 - g.z, g.z - .212 - .06 * g.y), BOOT, 1900)
    shape('SoleR', g, I(.003, bt - .005, g.z - .017, -g.z), SOLE, 700); shape('BootBandR', g, I(.003, bt - .0045, -(bt + .006), np.abs(g.z - .196 - .06 * g.y) - .011), mat('boot_light', '57535a'), 700)
    g = Grid((-.165, -.085, -.004), (-.035, .150, .125), .0036); F = U(.018, g.cone((-.082, -.010, .11), (-.083, -.014, .045), .0245, .027), g.ball((-.084, -.026, .026), (.026, .032, .026)), g.cone((-.086, .0, .036), (-.093, .070, .020), .028, .024), g.ball((-.094, .066, .018), (.036, .030, .017)))
    for i, (x, y, r) in enumerate(((-.071, .108, .0135), (-.089, .110, .0098), (-.103, .104, .0092), (-.115, .096, .0086), (-.126, .085, .0080))): F = U(.006, F, g.cone((x * .9 - .009, y - .040, .015), (x, y, .011), r * .9, r))
    shape('FootL', g, I(.003, F, -g.z), SKIN, 1900)
finish('sella', dict(head=head, coat=coat, hood=hood, arms=arms, legs=legs))
