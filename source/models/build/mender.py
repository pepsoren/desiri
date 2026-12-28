"""The mutation healer (no name yet), measured off concepts/round-10/buddy-sheet.jpg and -face.jpg (the designer's own pictures), in the game's shapes.
x: his right, y: forward, z: up. 1.96 m with the hat. His right arm is far longer than his left. The creature is its own model (buddy.py)."""
import sys, os; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
src = open(os.path.join(HERE, 'anka.py')).read().split("finish('anka'")[0]; exec(compile(src, 'anka', 'exec'))
shape = shape_
S = 500.; X = lambda px: (388 - px) / S; ZZ = lambda py: (1080 - py) / S
SKIN = mat('skin', 'd0957a'); FACE_ = mat('skin_face', 'f0b896'); NECK = mat('skin_neck', 'b57b64'); BROW = mat('brow', '1d171c'); LIP = mat('lip', 'b77f69'); MARK = mat('mark', 'f6e2bd')
UNDER = mat('under', '20212b'); NAVY = mat('cloth_navy', '3a4156'); SLATE = mat('cloth_slate', '4b4f63'); PLUM = mat('cloth_plum', '584d5e'); UMBER = mat('cloth_umber', '65535a'); PALE = mat('cloth_pale', '6d6f80')
HAT = mat('hat', '5a5766'); HATL = mat('hat_light', '77748a'); HATD = mat('hat_dark', '37394b'); HATB = mat('hat_band', '454c6b'); STRIP = mat('strip', '484654'); STRIPL = mat('strip_light', '5d5a69'); STRIPD = mat('strip_dark', '35323f')
CLOTHS = [NAVY, SLATE, PLUM, NAVY, SLATE, UMBER]
CHINZ = 1.656; K = 1.03
R_SH, R_EL, R_WR = V3((.220, -.005, 1.484)), V3((.418, -.022, 1.172)), V3((.590, .040, .872))
L_SH, L_EL, L_WR = V3((-.220, -.005, 1.484)), V3((-.408, -.022, 1.262)), V3((-.556, .040, 1.058))
HIP, KNEE, ANK = V3((.088, .0, .930)), V3((.128, .012, .540)), V3((.150, -.030, .110))
def P2(a, b, t): return V3(a) * (1 - t) + V3(b) * t
def wrap(name, g, f, a, b, t, r, w, mt, tilt=(0, 0), th=.0042, lift=.0, n=14, gap=None):
    """one turn of cloth round a limb from a to b at t. tilt: how far it climbs towards x and y; gap (from, to) in turns leaves it open"""
    a, b = V3(a), V3(b); d = unit(b - a); u = unit(np.cross(d, (0, 1, 0))); v = np.cross(d, u); c = a + (b - a) * t; q = []
    A = np.linspace(0, 2 * np.pi, n, endpoint=False) if gap is None else np.linspace(gap[0] * 2 * np.pi, gap[1] * 2 * np.pi, n)
    for k in A: q.append(c + u * math.cos(k) * r + v * math.sin(k) * r + d * (tilt[0] * math.cos(k) + tilt[1] * math.sin(k)))
    return band(name, g, f, q, w, th, mt, gap is None, 1, lift)
# ---------------------------------------------------------------- body
ZB = [.860, .92, .98, 1.05, 1.12, 1.19, 1.27, 1.36, 1.44, 1.50, 1.55, 1.59, 1.63]
def trunk(g):
    f = profile_body(g, ZB, [.138, .156, .157, .146, .134, .127, .137, .158, .174, .182, .132, .084, .056], [.100, .108, .106, .098, .094, .094, .104, .120, .124, .112, .088, .066, .056], [-.112, -.128, -.124, -.104, -.090, -.088, -.098, -.114, -.122, -.118, -.100, -.080, -.064], 2.35)
    f = U(.05, f, g.ball((.194, -.006, 1.478), (.054, .060, .054), True)); return f
def body():
    CAVITY[0] = .8; g = Grid((-.30, -.17, .82), (.30, .17, 1.72), .0062); f = trunk(g); nk = g.cone((0, -.016, 1.55), (0, -.008, 1.700), .0590, .0545)
    f = U(.030, f, nk); f = f - .0028 * np.cos(np.clip((g.z - 1.605) / .016, -np.pi, np.pi * 3) * 2) * ss_(1.585, 1.60, g.z); shape('Shirt', g, I(.004, f, g.z - 1.664 - .30 * np.clip(-g.y, -.02, .06), .885 - g.z), UNDER, 4200)
def wraps():
    """the strips round his chest and waist, each its own piece of cloth lying over the last"""
    g = Grid((-.32, -.19, .82), (.32, .19, 1.70), .0062); f = trunk(g); o = V3((0, 0, .84)); top = V3((0, 0, 1.64)); at = lambda z: (z - .84) / .80
    for i, (z, w, tx, ty, m) in enumerate(((1.292, .060, .030, .0, NAVY), (1.236, .058, -.026, .008, SLATE), (1.186, .056, .012, -.006, NAVY), (1.138, .056, -.020, .004, PLUM), (1.090, .058, .014, .008, SLATE), (1.352, .058, -.034, .006, NAVY))): wrap(f'Waist{i}', g, f, o, top, at(z), .17, w, m, (tx, ty), .0044, .0010 + .0012 * (i % 3), 18)
    # over the shoulders and across: two broad ones in front that cross, the same at the back
    fr = lambda pts: [(x, .15, z) for x, z in pts]; bk = lambda pts: [(x, -.16, z) for x, z in pts]
    def cross(n, m, w, mt, lift, pts): band(n, g, f, [(x * m, y, z) for x, y, z in pts], w, .0054, mt, True, 2, lift)
    cross('CrossA', 1, .074, SLATE, .0070, [(.150, .100, 1.520), (.085, .130, 1.440), (.0, .140, 1.350), (-.090, .125, 1.265), (-.150, .040, 1.205), (-.140, -.060, 1.205), (-.080, -.115, 1.265), (.0, -.125, 1.350), (.085, -.130, 1.450), (.150, -.100, 1.530), (.166, .0, 1.548)])
    cross('CrossB', -1, .074, NAVY, .0125, [(.150, .100, 1.520), (.085, .130, 1.440), (.0, .140, 1.350), (-.090, .125, 1.265), (-.150, .040, 1.205), (-.140, -.060, 1.205), (-.080, -.115, 1.265), (.0, -.125, 1.350), (.085, -.130, 1.450), (.150, -.100, 1.530), (.166, .0, 1.548)])
    cross('CrossC', 1, .050, UMBER, .0030, [(.095, .100, 1.560), (.040, .130, 1.480), (-.045, .140, 1.400), (-.130, .110, 1.330), (-.166, .0, 1.300), (-.120, -.110, 1.340), (-.040, -.125, 1.410), (.050, -.125, 1.500), (.100, -.090, 1.565), (.112, .0, 1.590)])
    cross('CrossD', -1, .050, PLUM, .0045, [(.098, .100, 1.560), (.045, .130, 1.470), (-.045, .140, 1.385), (-.130, .110, 1.312), (-.166, .0, 1.285), (-.120, -.110, 1.320), (-.040, -.125, 1.390), (.050, -.125, 1.480), (.100, -.090, 1.560), (.116, .0, 1.588)])
    # caps over the shoulders
    for m, n in ((1, 'R'), (-1, 'L')):
        for i, (x0, x1, dz, mt, l) in enumerate(((.176, .186, 0, SLATE, .016), (.214, .226, 0, NAVY, .012))): band(f'Cap{i}{n}', g, f, [(m * (x0 - .030), .110, 1.450), (m * x0, .085, 1.505), (m * x1, .040, 1.535), (m * x1, -.030, 1.538), (m * x0, -.090, 1.510), (m * (x0 - .030), -.120, 1.450)], .052, .0050, mt, False, 2, l)
    # the hips: a brown belt strip running down to his left, two under it
    for i, (z, w, tx, ty, m, l) in enumerate(((1.040, .058, .0, .006, NAVY, .002), (.985, .062, .026, -.004, SLATE, .0035), (.930, .060, -.030, .004, NAVY, .0045), (1.012, .054, -.050, .004, UMBER, .0090))): wrap(f'Hip{i}', g, f, o, top, at(z), .20, w, m, (tx, ty), .0048, l, 18)
def tail():
    """the loose end at his left hip"""
    sheetcloth('Tail', [(V3(c), V3(w)) for c, w in (((-.166, .030, .985), (.004, .030, 0)), ((-.198, .030, .90), (.004, .029, 0)), ((-.210, .026, .78), (.005, .027, 0)), ((-.216, .018, .66), (.006, .025, 0)), ((-.222, .006, .560), (.006, .024, 0)))], NAVY, [1, .985, .97, .955, .94, .93, .92, .915, .90, .89, .87, .86, .84])
# ---------------------------------------------------------------- legs
def leg(g):
    f = U(.03, g.cone(HIP, P2(HIP, KNEE, .55), .080, .063, True), g.cone(P2(HIP, KNEE, .5), KNEE, .064, .050, True)); calf = P2(KNEE, ANK, .30) + V3((.002, -.014, 0))
    return U(.03, f, g.cone(KNEE, calf, .047, .052, True), g.cone(calf, ANK, .052, .033, True))
def legs():
    CAVITY[0] = .8; g = Grid((-.005, -.15, .08), (.26, .15, 1.02), .0062); f = leg(g); o = shape('LegR', g, I(.01, f, .09 - g.z, -.004 - g.x), UNDER, 1900); mirror(o, 'LegL')
    for m, n in ((1, 'R'), (-1, 'L')):
        R = np.random.RandomState(3 if m > 0 else 8); g = Grid((-.01, -.16, .06), (.27, .16, 1.02), .0066); f = leg(g); q = 0; old = set(bpy.data.objects)
        for a, b, ts in ((HIP, KNEE, (.10, .235, .37, .505, .64, .775)), (KNEE, ANK, (.10, .215, .33, .445, .56, .675, .79, .90))):
            for t in ts:
                low = a is KNEE; w = (.050 if low else .056) * (1 + (R.rand() - .5) * .2); wrap(f'Leg{q}{n}', g, f, a, b, t, .075, w, CLOTHS[(q * 2 + (m < 0)) % 6], ((R.rand() - .5) * .030 + (.012 if q % 2 else -.012), (R.rand() - .5) * .016), .0042, .0008 + .0014 * (q % 2) + (.0035 if low and t < .4 else 0), 12); q += 1
        if m < 0:
            for o in set(bpy.data.objects) - old: o.scale.x = -1
def shoes():
    g = Grid((.07, -.13, -.004), (.27, .22, .15), .0048); c = ANK
    f = U(.03, g.cone((.150, -.050, .046), (.166, .070, .040), .043, .044), g.cone((.166, .060, .036), (.182, .152, .028), .046, .034), g.cone((.150, -.034, .05), ANK + V3((0, 0, .02)), .044, .038))
    sole = I(.004, f - .006, g.z - .016, -g.z); o = shape('ShoeR', g, I(.006, f, .010 - g.z), HATD, 1500); s = shape('SoleR', g, sole, STRIPD, 500); mirror(o, 'ShoeL'); mirror(s, 'SoleL')
    for m, n in ((1, 'R'), (-1, 'L')):
        b = [band(f'ShoeA{n}', g, f, [(.108, .040, .030), (.128, .050, .075), (.168, .075, .085), (.205, .105, .060), (.222, .110, .025)], .046, .0044, NAVY, False, 2, .001), band(f'ShoeB{n}', g, f, [(.222, .015, .025), (.205, .030, .070), (.170, .065, .088), (.135, .100, .068), (.122, .112, .025)], .042, .0044, SLATE, False, 2, .005), wrap(f'ShoeC{n}', g, f, ANK + V3((0, 0, -.045)), ANK + V3((0, 0, .02)), .5, .05, .040, PLUM, (.006, .012), .0044, .002, 12)]
        if m < 0:
            for o in b: o.scale.x = -1
# ---------------------------------------------------------------- arms
def round_hand(g, w, d, s, back, k):
    """a lean, long hand in metres, nothing in it but round forms. back: out of the back of the hand"""
    P = lambda t, a=0, b=0: w + (d * t + s * a + back * b) * k; R = np.stack([s, back, d], 1).astype(F)
    f = g.ball(tuple(P(.048, .002, .000)), (.0345 * k, .0165 * k, .052 * k), False, R)                                         # the palm: a flat egg, not a box
    f = U(.014 * k, f, g.cone(P(.0), P(.030), .0205 * k, .0200 * k), g.cone(P(.018, .018, -.006), P(.058, .030, -.008), .0150 * k, .0130 * k), g.cone(P(.020, -.018, -.004), P(.068, -.026, -.004), .0140 * k, .0115 * k))   # ball of the thumb, edge of the hand
    for a0, t0, a1, L, r in ((.0265, .086, .034, .076, .0092), (.0090, .092, .011, .086, .0095), (-.0085, .089, -.011, .080, .0091), (-.0245, .080, -.034, .062, .0080)):
        lean = (a1 - a0); q = [P(t0, a0, .002), P(t0 + L * .43, a0 + lean * .6, .001), P(t0 + L * .74, a0 + lean * .95, -.008), P(t0 + L * .98, a0 + lean, -.022)]; r *= k
        fin = U(.004, g.cone(q[0], q[1], r, r * .95), g.cone(q[1], q[2], r * .95, r * .86), g.cone(q[2], q[3], r * .86, r * .70)); f = U(.009 * k, f, g.cone(P(t0 - .034, a0 * .8, .002), q[0], r * 1.0, r * 1.06)); f = U(.0035 * k, f, fin); f = U(.007 * k, f, g.ball(tuple(P(t0 - .002, a0, .0062)), r * .80))
    q = [P(.026, .026, -.006), P(.060, .049, -.013), P(.090, .056, -.019), P(.115, .055, -.026)]; return U(.007 * k, f, U(.004, g.cone(q[0], q[1], .0125 * k, .0108 * k), g.cone(q[1], q[2], .0108 * k, .0098 * k), g.cone(q[2], q[3], .0098 * k, .0074 * k)))
def arm(sh, el, wr, n, seed, hd, thumb, k):
    m = 1 if n == 'R' else -1; lo = np.minimum.reduce([sh, el, wr]) - .10; hi = np.maximum.reduce([sh, el, wr]) + .10; g = Grid(lo, hi, .0060); far = P2(el, wr, .28)
    f = U(.02, g.cone(sh, P2(sh, el, .45), .052, .044), g.cone(P2(sh, el, .4), el, .045, .036), g.cone(el, far, .036, .0400), g.cone(far, wr, .040, .0270)); CAVITY[0] = .7
    d = unit(el - sh); along_ = (g.x - sh[0]) * d[0] + (g.y - sh[1]) * d[1] + (g.z - sh[2]) * d[2]; L = np.linalg.norm(el - sh)
    shape('ArmSkin' + n, g, I(.004, f, along_ - L * .50), SKIN, 900); shape('ArmUnder' + n, g, I(.004, f - .0012, L * .42 - along_), UNDER, 1300)
    R = np.random.RandomState(seed); q = 0; long = n == 'R'
    wrap(f'ArmTop{n}', g, f, sh, el, .20 if long else .24, .05, .034, SLATE, (.018 * m, .010), .0040, .001, 12)
    for a, b, ts in ((sh, el, (.42, .56, .70, .84) if long else (.50, .68, .86)), (el, wr, (.02, .15, .28, .41, .54, .67, .80) if long else (.04, .21, .38, .55, .72))):
        for t in ts: wrap(f'Arm{q}{n}', g, f, a, b, t, .045, .046 * (1 + (R.rand() - .5) * .25), CLOTHS[(q * 5 + seed) % 6], ((R.rand() - .5) * .02 + (.010 if q % 2 else -.010), (R.rand() - .5) * .018), .0040, .0008 + .0014 * (q % 2), 12); q += 1
    d, s, nn = hand_axes(hd, thumb); w = wr - unit(wr - el) * .004; hg = Grid(np.minimum(w, w + d * .21 + s * .08) - .055, np.maximum(w, w + d * .21 + s * .08) + .055, .0034)
    h = round_hand(hg, w, d, s, nn if n == 'R' else -nn, k); h = U(.016, h, hg.cone(P2(el, wr, .80), w + d * .012, .0250, .0215)); CAVITY[0] = 1.0; shape('Hand' + n, hg, blur(h, 1), SKIN, 4200)
    # the strip round his wrist and palm
    band(f'Palm0{n}', hg, h, [tuple(w + d * (.000 + .006 * math.cos(a)) * k + (s * math.cos(a) + nn * math.sin(a)) * .03) for a in np.linspace(0, 2 * np.pi, 12, endpoint=False)], .034, .0034, NAVY, True, 1, .0008)
    band(f'Palm1{n}', hg, h, [tuple(w + d * (.046 - .026 * math.cos(a)) * k + (s * math.cos(a) * 1.4 + nn * math.sin(a)) * .035) for a in np.linspace(0, 2 * np.pi, 14, endpoint=False)], .022, .0032, SLATE, True, 1, .0012)
def armR(): arm(R_SH, R_EL, R_WR, 'R', 4, (.10, .10, -.99), (-.30, .95, .06), 1.02)
def armL(): arm(L_SH, L_EL, L_WR, 'L', 9, (-.18, .10, -.98), (.30, .95, .04), .96)
# ---------------------------------------------------------------- the hat
HZ = 1.862; HC = (0, .008)
def hat():
    M = T((HC[0], HC[1], HZ)) @ Matrix.Rotation(math.radians(-2), 4, 'X')
    lathe('Crown', [(.098, .010), (.0965, .030), (.0885, .080), (.084, .0915), (.077, .0955), (0, .098)], HAT, M, 24); lathe('CrownBand', [(.098, .008), (.1055, .010), (.1035, .030), (.0955, .032)], HATB, M, 28)
    lathe('Brim', [(.080, .013), (.110, .0115), (.180, .003), (.250, -.0085), (.270, -.0125)], HAT, M, 48); lathe('BrimLow', [(.270, -.024), (.250, -.0195), (.180, -.010), (.110, -.002), (0, .000)], STRIPD, M, 40)
    low = bpy.data.objects['BrimLow'].data # seen from below: an open sheet, so nothing tells it which side is out
    if sum(p.normal.z * p.area for p in low.polygons) > 0: low.flip_normals(); print('PART brim turned')
    lathe('BrimLip', [(.268, -.0125), (.2745, -.0115), (.2795, -.0155), (.2790, -.0225), (.2735, -.0260), (.268, -.0240)], HATL, M, 56)
    for o in (bpy.data.objects['Crown'],): o.data.set_sharp_from_angle(angle=math.radians(24))
def fringe():
    """strips of cloth hanging from the brim, every one a little different, a few cut short"""
    R = np.random.RandomState(11); N = 68
    for lot, mt in enumerate((STRIP, STRIPL, STRIPD)):
        V, Q = [], []
        for i in range(N):
            if [0, 1, 0, 2, 0, 1, 0, 0, 2][(i * 4) % 9] != lot: continue
            a = 2 * math.pi * (i + (R.rand() - .5) * .16 * (3 < i < N - 3)) / N; r = .2645 + (i % 2) * .004; L = .098 + (R.rand() - .5) * .014 - (.020 if R.rand() > .90 else 0); w = .0091 * (1 + (R.rand() - .5) * .14); out = V3((math.sin(a), math.cos(a), 0)); si = V3((math.cos(a), -math.sin(a), 0)); lean = (R.rand() - .5) * .010; sway = (R.rand() - .3) * .010; b = len(V); m = 4
            for j in range(m + 1):
                t = j / m; c = V3((HC[0], HC[1], HZ - .017)) + out * (r + sway * t * t) + si * lean * t - V3((0, 0, L * t)); ww = w * (1 + .10 * t); cutz = (R.rand() - .5) * .006 if j == m else 0
                for x, y in ((-1, .5), (1, .5), (1, -.5), (-1, -.5)): V.append(tuple(c + si * ww * x + out * y * .0030 + V3((0, 0, cutz * x))))
            for j in range(m):
                for k in range(4): Q.append((b + j*4+k, b + j*4+(k+1) % 4, b + j*4+4+(k+1) % 4, b + j*4+4+k))
            Q += [(b, b+3, b+2, b+1), (b + m*4, b + m*4+1, b + m*4+2, b + m*4+3)]
        M = T((HC[0], HC[1], HZ)) @ Matrix.Rotation(math.radians(-2), 4, 'X') @ T((-HC[0], -HC[1], -HZ - .006)); o = fix(make(f'Fringe{lot}', [tuple(M @ Vector(v)) for v in V], Q, mt)); o.data.set_sharp_from_angle(angle=.6)
# ---------------------------------------------------------------- the head. chin at 0
FX = lambda px: (503 - px) / 1664 / K; FZ = lambda py: (650 - py) / 1664 / K
def skull(g):
    zs = [-.004, .003, .008, .014, .022, .032, .044, .060, .080, .104, .130, .160, .190, .215, .235]
    wide = [.018, .0290, .0340, .0385, .0435, .0490, .0545, .0605, .0665, .0705, .0740, .0750, .0730, .0640, .042]
    front = [.080, .0985, .1040, .1060, .1050, .1035, .1060, .1070, .1060, .1050, .1090, .1100, .1020, .0820, .050]
    back = [.055, .0400, .0300, .0220, .0140, .0050, -.006, -.024, -.046, -.066, -.078, -.084, -.084, -.074, -.050]
    base = I(.010, profile_body(g, zs, wide, front, back, 2.7), -.0005 - g.z + .22 * np.clip(.060 - g.y, 0, .1))
    f = U(.016, base, g.ball((.0480, .0720, .0900), (.0200, .0230, .0150), True)); f = U(.014, f, g.cone((.044, .054, .024), (.060, .008, .060), .0115, .0120, True))                # high cheekbones, a hard jaw
    f = cut(.020, f, g.ball((.0640, .0820, .0600), (.0150, .0200, .0200), True, rot(0, -14, 0)))                                                                                             # hollow cheeks
    f = cut(.014, f, g.ball((.0360, .1080, .1220), (.0220, .0160, .0120), True)); f = U(.010, f, g.cone((.010, .0980, .1410), (.050, .0800, .1470), .0095, .0080, True)); f = U(.003, f, g.ball((.0360, .0730, .1215), (.0225, .0220, .0200), True))
    f = U(.010, f, g.cone((-.013, .0950, .0140), (.013, .0950, .0140), .0125, .0125)); lips = U(.004, g.cone((0, .1020, .0515), (.026, .0875, .0490), .0064, .0028, True), g.cone((0, .0995, .0430), (.020, .0890, .0445), .0078, .0040, True)); f = U(.006, f, lips); soft = f
    nose = U(.008, g.cone((0, .1010, .1290), (0, .1275, .0790), .0085, .0105), g.ball((0, .1270, .0725), (.0118, .0145, .0110)), g.ball((.0128, .1080, .0715), (.0080, .0130, .0080), True)); f = U(.008, f, nose); r = f
    f = cut(.0025, f, g.ball((.0085, .1140, .0635), (.0050, .0070, .0030), True, rot(0, 0, 18)))
    fold = np.abs((g.ax - .0205) - (.070 - g.z) * .42) - .0010; f = f + .0022 * np.exp(-(fold / .0032)**2) * ss_(.030, .040, g.z) * ss_(.078, .066, g.z) * np.where(g.y > .06, 1, 0)       # the lines from nose to mouth
    return f, base, r
def head():
    CAVITY[0] = .45; g = Grid((-.104, -.105, -.014), (.104, .150, .242), .0030); f, base, r = skull(g); ax = g.ax; no = ss_(.030, .016, ax) * ss_(.054, .064, g.z) * ss_(.140, .122, g.z)
    calm = blur(r, 5) * .5 + blur(base, 5) * .5; calm = calm * (1 - no) + blur(r, 6) * no; obs = [shape('Head', g, f, FACE_, 5000, (calm, .62 + 0 * no))]
    ca = obs[0].data.color_attributes['Color']; c = np.empty(len(ca.data) * 4); ca.data.foreach_get('color', c); c = c.reshape(-1, 4); q = np.array([v.co for v in obs[0].data.vertices]); sh = ss_(.130, .160, q[:, 2]) * ss_(.070, .030, q[:, 1]) + ss_(.136, .152, q[:, 2]); c[:, :3] *= 1 - np.clip(sh, 0, 1)[:, None] * np.array([.86, .85, .80]); ca.data.foreach_set('color', c.ravel())   # shaved
    e = Grid((.055, -.060, .050), (.115, .025, .150), .0020); R_ = rot(-9, 0, -24); c = (.0815, -.016, .1020); ear = e.ball(c, (.0068, .0180, .0330), False, R_); ear = cut(.004, ear, e.ball((.0885, -.0115, .1060), (.0055, .0115, .0205), False, R_)); ear = U(.006, ear, e.ball((.0790, -.0075, .0740), (.0052, .0085, .0100)))
    a = shape('EarR', e, ear, FACE_, 600); b = mirror(a, 'EarL'); b.data = b.data.copy(); obs += [a, b]
    n_ = Grid((-.07, -.09, -.13), (.07, .07, .07), .0040); nf = n_.cone((0, -.020, -.13), (0, .002, .070), .0490, .0430); obs.append(shape('NeckSkin', n_, I(.004, nf, n_.z - .068 + 0 * nf), NECK, 600))
    p = Grid((-.072, .040, -.002), (.072, .128, .170), .0017); q, _, _ = skull(p); Xp, Zp = p.x, p.z
    def paint(n, pts, mt, lift, t, both=True, soft=1): d = outline((np.abs(Xp) if both else Xp)[:, 0, :], Zp[:, 0, :], pts, soft)[:, None, :]; obs.append(shape(n, p, I(.0008, q - lift, -q - .0035, d + 0 * q, .045 - p.y), mt, t))
    c0, cz = .0365, .1215
    paint('LidShade', [(.012, cz), (.018, cz + .009), (.036, cz + .013), (.056, cz + .009), (.061, cz - .001), (.050, cz - .011), (.034, cz - .012), (.020, cz - .008)], mat('lid_shade', '6f3f38'), .0005, 300, soft=2)
    paint('Lash', [(.0145, cz - .001), (.0200, cz + .0060), (.0360, cz + .0085), (.0530, cz + .0055), (.0590, cz + .0015), (.0500, cz - .0050), (.0360, cz - .0060), (.0230, cz - .0045)], mat('lash', '17100f'), .0010, 360)
    paint('White', [(.0180, cz - .001), (.0225, cz + .0035), (.0360, cz + .0055), (.0500, cz + .0030), (.0535, cz + .0005), (.0480, cz - .0035), (.0360, cz - .0044), (.0250, cz - .0032)], mat('eye', 'e6ddcf'), .0018, 260)
    ring = lambda r, cx, c_: [(cx + r * math.cos(t), min(c_ + r * math.sin(t), cz + .0052)) for t in np.linspace(0, 2 * math.pi, 17)[:-1]]
    paint('Iris', ring(.0074, .0355, cz + .0004), mat('iris', '191117'), .0025, 200, soft=0); paint('Glint', [(.0372, cz + .0010), (.0372, cz + .0034), (.0398, cz + .0034), (.0398, cz + .0010)], mat('glint', 'ffffff'), .0032, 40, soft=0)
    paint('Brow', [(.0085, cz + .0130), (.0080, cz + .0210), (.0250, cz + .0265), (.0450, cz + .0305), (.0640, cz + .0200), (.0660, cz + .0150), (.0440, cz + .0215), (.0250, cz + .0180)], BROW, .0024, 400)
    paint('Mouth', [(.0370, .0440), (.0300, .0468), (.0150, .0484), (0, .0478), (-.0150, .0484), (-.0300, .0468), (-.0370, .0440), (-.0300, .0452), (-.0150, .0461), (0, .0456), (.0150, .0461), (.0300, .0452)], mat('mouth_line', '4a2426'), .0012, 360, False, 0)
    for m in (1, -1):                                                                                                    # the years: nose to mouth, and down the hollow of the cheek
        obs.append(stroke(f'Fold{m}', p, q, [(m * .0165, .108, .0715), (m * .0270, .100, .0600), (m * .0375, .090, .0480), (m * .0400, .088, .0380)], .0030, mat('fold', '9c6450'), .0008, 18, 1, .15)); obs.append(stroke(f'Hollow{m}', p, q, [(m * .0580, .080, .0800), (m * .0520, .083, .0620), (m * .0500, .083, .0440)], .0034, mat('fold', '9c6450'), .0008, 16, 1, .10)); obs.append(stroke(f'UnderLip{m}', p, q, [(m * .0010, .100, .0325), (m * .0080, .100, .0322), (m * .0150, .098, .0335)], .0022, mat('fold', '9c6450'), .0008, 10, 1, .2))
    for i, (x, z0, z1, w) in enumerate(((.0290, .064, .020, .0044), (.0145, .036, .010, .0040), (-.0015, .036, .003, .0066), (-.0440, .062, .026, .0042), (.0480, .060, .034, .0036))):                         # the pale lines on his cheeks and chin
        obs.append(stroke(f'Mark{i}', p, q, [(x, .10, z0), (x - .0006, .10, (z0 + z1) / 2), (x - .001, .10, z1)], w, MARK, .0012, 14, 0, .06))
    place(obs, K, (0, .0, CHINZ))
finish('mender', dict(body=body, wraps=wraps, tail=tail, legs=legs, shoes=shoes, armR=armR, armL=armL, hat=hat, fringe=fringe, head=head))
