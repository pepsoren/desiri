"""Korda, after concepts/round-8/korda-sheet.png, in the game's own shapes. x: their right, y: forward, z: up.
The sheet's side view is wrong about the reels: they face backwards, so from the side they are seen edge-on."""
import sys, os; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from kit import *
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
TAPE = [mat('tape%d' % i, h) for i, h in enumerate(('6e4d3b', '553a2e', '86614a'))]; LINE = mat('lining', '2e211d'); HOOD = mat('hood', '6a4937'); BLK = mat('cloth_black', '26272f'); BOOT = mat('boots', '3f383d'); BOOTL = mat('boots_light', '554b50')
WIND = mat('wound', '2b2220'); SKIN = mat('skin', 'd3a184'); BONE = mat('bone', 'ead6b0'); METAL = mat('metal', '9a9ea2'); METALD = mat('metal_dark', '5c6167'); CASE = mat('case', '6d7274'); CASEL = mat('case_light', '868c8e'); PACK = mat('pack', '241a18'); STRAP = mat('strap', '26262c')
TORN = sys.argv[-1] == 'torn'                                                                                          # the far side: the same body with the light broken through
HOT = mat('glow_tape', 'ff2fb0', True)
T = Matrix.Translation
SH, EL, WR = V3((.200, -.012, 1.475)), V3((.415, -.032, 1.270)), V3((.615, .045, 1.080)); HS = (-.25, .95, .05); HD = unit(V3((.60, .22, -.77)))
UA = unit(EL - SH)
ZC = [.50, .80, 1.05, 1.30, 1.42, 1.50, 1.54]; EW = [.318, .280, .240, .208, .200, .150, .10]; ED = [.250, .222, .192, .164, .150, .112, .08]; CY = -.012
def el(z): return float(np.interp(z, ZC, EW)), float(np.interp(z, ZC, ED))
def cloak_field(g):
    W, D = smooth(g.z, ZC, EW), smooth(g.z, ZC, ED); return g.dist((np.sqrt((g.x / W)**2 + ((g.y - CY) / D)**2) - 1) * np.minimum(W, D))
def ribbon(name, rows, th, mt, bulge=.004, slant=0.0, fade=None):
    """a flat strip of tape: rows of (middle, half width across, outward normal)"""
    V, Q = [], []; m = len(rows)
    for i, (c, w, n) in enumerate(rows):
        c, w, n = V3(c), V3(w), unit(n); e = slant if i == m - 1 else 0; t = unit(V3(rows[i][0]) - V3(rows[i - 1][0])) if i else V3((0, 0, 0))
        for u, h in ((-1, 0), (0, bulge), (1, 0), (1, -th), (0, bulge - th), (-1, -th)): V.append(tuple(c + w * u + n * h + t * e * u))
    for i in range(m - 1):
        for k in range(6): Q.append((i*6+k, i*6+(k+1) % 6, (i+1)*6+(k+1) % 6, (i+1)*6+k))
    Q += [(0, 5, 4, 1), (1, 4, 3, 2), tuple((m-1)*6 + k for k in (0, 1, 4, 5)), tuple((m-1)*6 + k for k in (1, 2, 3, 4))]
    ob = fix(make(name, V, Q, mt)); ob.data.set_sharp_from_angle(angle=math.radians(40)); me = ob.data
    if fade:
        t = np.repeat(np.linspace(0, 1, m), 6); c = fade[0] + (fade[1] - fade[0]) * t**.8; c[np.arange(len(c)) % 6 >= 3] *= .62; ca = me.color_attributes.new('Color', 'FLOAT_COLOR', 'POINT'); ca.data.foreach_set('color', np.c_[c, c, c, np.ones(len(c))].ravel()); me.color_attributes.active_color = ca
    return ob
def layer(name, zt, zb, n, w, lifts, seed, gap=.050):
    """one ring of strips hanging round the body, open in front"""
    R = np.random.RandomState(seed); W, D = el(zt); a0 = math.asin(min(1, (gap + w * .5) / W)); A = np.linspace(a0, 2 * math.pi - a0, n)
    for i, a in enumerate(A):
        long = (R.rand() - .5) * .060 + (.024 if i % 2 else -.016); tw = (R.rand() - .5) * .36; sway = (R.rand() - .5) * .05; rows = []; up = zt - (.03 if abs(math.sin(a)) > .8 and zt > 1.2 else 0)
        for t in (0, .3, .65, 1):
            z = up + (zb + long - up) * t; W_, D_ = el(z); q = a + sway * t; n_ = unit((math.sin(q) / W_, math.cos(q) / D_, 0)); s = unit(np.cross((0, 0, 1), n_)); s = s * math.cos(tw * t) + n_ * math.sin(tw * t)
            lift = lifts[0] + (lifts[1] - lifts[0]) * t**1.3 + .012 * (i % 2); rows.append(((W_ * math.sin(q) + n_[0] * lift, CY + D_ * math.cos(q) + n_[1] * lift, z), s * w * (.5 - .02 * t), n_ + V3((0, 0, .15))))
        ribbon(f'{name}{i}', rows, .007, TAPE[R.randint(3)], .004, (R.rand() - .5) * .030, (.50, 1.12))
def body():
    g = Grid((-.27, -.20, .84), (.27, .20, 1.64), .0056); f = profile_body(g, [.84, .92, 1.0, 1.1, 1.2, 1.32, 1.42, 1.49, 1.54, 1.60], [.166, .170, .160, .152, .162, .184, .192, .160, .085, .056], [.102, .106, .104, .104, .114, .126, .118, .090, .066, .052], [-.116, -.118, -.108, -.100, -.108, -.118, -.112, -.092, -.070, -.052], 2.4)
    shape('Shirt', g, U(.02, f, g.cone((0, -.008, 1.50), (0, .006, 1.64), .056, .052)), BLK, 2200)
    g = Grid((-.36, -.30, .54), (.36, .28, 1.52), .0085); f = cloak_field(g); shape('Lining', g, I(.003, f + .002, -(f + .013), .575 - g.z, g.z - 1.49, np.where(g.y > 0, .062 - g.ax, -1)), LINE, 3000)
def cloak():
    layer('Low', .800, .545, 24, .066, (.004, .026), 3); layer('Mid', 1.085, .765, 22, .064, (.006, .036), 5); layer('Top', 1.350, 1.040, 20, .062, (.008, .042), 8)
def sleeves():
    """strips along the upper arm, and the short cape over both shoulders"""
    R = np.random.RandomState(4); e1 = unit(np.cross(UA, (0, 1, 0))); e1 = e1 if e1[2] > 0 else -e1; e2 = np.cross(UA, e1); n = 11
    for i in range(n):
        a = 2 * math.pi * i / n + .1; d = e1 * math.cos(a) + e2 * math.sin(a); s = unit(np.cross(UA, d)); inner = max(0, -math.cos(a)); t0 = -.02 + .09 * inner; t1 = .245 + (R.rand() - .5) * .035 + (.012 if i % 2 else -.008); rows = []
        for t in (0, .4, .75, 1):
            q = t0 + (t1 - t0) * t; r = .074 + .040 * t + .005 * (i % 2); rows.append((SH + UA * q + d * r * V3((1, .98, 1)) + V3((0, 0, -.012 * t * t)), s * .066 * (.5 + .05 * t), d))
        ribbon(f'Sleeve{i}R', rows, .007, TAPE[R.randint(3)], .005, (R.rand() - .5) * .024, (.62, 1.12))
    g = Grid((-.52, -.27, 1.10), (.52, .25, 1.60), .0085); f = U(.05, cloak_field(g), g.cone(tuple(SH - UA * .02), tuple(SH + UA * .30), .092, .124, True)); f = U(.03, f, g.cone((0, -.012, 1.48), (0, -.012, 1.60), .105, .085))
    A = [24, 46, 66, 84, 102, 122, 143, 164]; k = 0
    for m in (1, -1):
        for i, a in enumerate(A):
            a = math.radians(a); side = math.sin(a)**3; p0 = V3((.098 * math.sin(a), CY + .086 * math.cos(a), 1.548)); W, D = el(1.33); low = V3((W * math.sin(a) * 1.02, CY + D * math.cos(a) * 1.02, 1.315 + (R.rand() - .5) * .03)); arm = SH + UA * (.135 + (R.rand() - .5) * .03) + V3((0, math.cos(a) * .115, .085)); p2 = low * (1 - side) + arm * side
            p1 = p0 * .45 + p2 * .55 + V3((0, 0, .035)); P = [p * V3((m, 1, 1)) for p in (p0, p1, p2)]
            ob = band(f'Cape{i}{"R" if m > 0 else "L"}', g, f, P, .072, .0050, TAPE[R.randint(3)], False, 2, .012 + .008 * (i % 2)); k += 1
    for o in [o for o in bpy.data.objects if o.name.startswith('Sleeve')]: mirror(o, o.name[:-1] + 'L')
def hands():
    ax = unit(WR - EL); g = Grid((.13, -.14, .84), (.86, .20, 1.56), .0056)
    shape('UpperR', g, I(.004, g.cone(SH, EL, .056, .040), (g.x - EL[0]) * UA[0] + (g.y - EL[1]) * UA[1] + (g.z - EL[2]) * UA[2] + .085), BLK, 700)
    f = U(.02, g.cone(tuple(SH + UA * .17), EL, .047, .044), g.cone(EL, WR, .045, .031)); f = U(.014, f, g.cone(tuple(EL + ax * .03 + V3((.004, .006, .008))), tuple(EL + ax * .15), .045, .032), g.cone(tuple(EL + ax * .04 + V3((0, -.012, -.008))), tuple(EL + ax * .17), .038, .028)); fore = f
    h = hand(g, WR + HD * .002, HD, HS, .74, .94, .011, True); f = U(.014, f, h, g.cone(tuple(WR - ax * .03), tuple(WR + HD * .03), .031, .031)); shape('ArmR', g, f, SKIN, 5200)
    e1 = unit(np.cross(ax, (0, 1, 0))); e2 = np.cross(ax, e1); L = np.linalg.norm(WR - EL)
    for j, (t0, t1, turns, ph, w) in enumerate(((-.02, L - .035, 2.6, .4, .030), (L - .040, .03, -1.6, 1.2, .026))):      # wound round the bare forearm, crossing itself
        P = [EL + ax * (t0 + (t1 - t0) * t) + (e1 * math.cos(ph + 2 * math.pi * turns * t) + e2 * math.sin(ph + 2 * math.pi * turns * t)) * .05 for t in np.linspace(0, 1, int(abs(turns) * 11))]
        band(f'Wound{j}R', g, f, P, w, .0040, WIND, False, 0, .0015 + .004 * j)
    band('WoundWristR', g, f, [WR - ax * .006 + (e1 * math.cos(a) + e2 * math.sin(a)) * .036 for a in np.linspace(0, 2 * math.pi, 11)[:-1]], .026, .0045, WIND, True, 0, .003)
    d, s, n = hand_axes(HD, HS); P = lambda t, a=0, b=0: WR + HD * .002 + (d * t + s * a + n * b) * .74                # across the palm and round the back of the hand
    band('WoundPalmR', g, f, [P(.01, -.02, .05), P(.05, .03, .05), P(.09, .085, .035), P(.115, .10, -.03), P(.105, .03, -.05), P(.085, -.05, -.05), P(.07, -.105, -.01), P(.045, -.07, .04)], .020, .0035, WIND, True, 1, .001)
    for o in [o for o in bpy.data.objects if o.name.endswith('R')]: mirror(o, o.name[:-1] + 'L')
def legs():
    g = Grid((-.26, -.17, .24), (.26, .18, 1.0), .0058); hip = I(.02, profile_body(g, [.78, .86, .94, 1.0], [.168, .176, .172, .160], [.104, .110, .110, .104], [-.116, -.122, -.118, -.106], 2.5), .80 - g.z)
    f = U(.03, hip, g.cone((.094, 0, .84), (.120, .010, .50), .092, .064, True)); f = U(.02, f, g.cone((.120, .010, .50), (.130, -.010, .26), .064, .056, True)); f = U(.012, f, g.ball((.124, .010, .375), (.070, .074, .038), True), g.ball((.120, .012, .47), (.068, .072, .040), True)); shape('Trousers', g, I(.004, f, .27 - g.z), BLK, 3000)
    g = Grid((.04, -.15, -.004), (.27, .25, .36), .0052); r = rot(0, 0, -9); up = profile_body(g, [.02, .10, .20, .28, .325, .36], [.050, .050, .058, .067, .071, .071], [.052, .050, .058, .067, .071, .071], [-.066, -.062, -.070, -.076, -.078, -.078], 2.2, np.abs(g.x - .136))
    foot = U(.03, g.box((.158, .046, .040), (.047, .112, .040), .034, r), g.cone((.166, .120, .034), (.174, .172, .028), .044, .031), g.ball((.138, -.026, .055), (.047, .052, .052))); f = I(.004, U(.03, foot, I(.004, up, g.z - .330)), -g.z); shape('BootR', g, f, BOOT, 2200)
    shape('BootRimR', g, I(.003, up - .006, np.abs(g.z - .318) - .013), BOOTL, 500); shape('SoleR', g, I(.002, f - .005, g.z - .022, -g.z), BLK, 500); shape('HeelR', g, I(.003, f - .004, g.z - .034, -g.z, g.y + .030), BLK, 260)
    for o in [o for o in bpy.data.objects if o.name.endswith('R')]: mirror(o, o.name[:-1] + 'L')
def reel(name, c, R, d, mt, windows=3, turn=0.0, thick=.0065, step=.0032, tris=1700):
    """an old tape reel facing along y: two discs with openings, the wound tape between them, a hub with a slit of light"""
    c = V3(c); g = Grid(tuple(c - (R + .012, d / 2 + .02, R + .012)), tuple(c + (R + .012, d / 2 + .02, R + .012)), step); x, y, z = g.x - c[0], g.y - c[1], g.z - c[2]; r = np.hypot(x, z); a = np.arctan2(x, z) + turn; p = 2 * math.pi / windows; q = (a + p / 2) % p - p / 2
    open_ = I(.006 * R / .15, r - R * .83, R * .36 - r, (np.abs(q) - p * .335) * np.maximum(r, R * .3)); two = np.minimum(np.abs(y - d / 2), np.abs(y + d / 2)) - thick / 2
    shape(name.replace('Reel', 'Discs'), g, I(.0015, two, r - R, -open_), mt, tris); return g, r, x, y, z
def machine():
    c = (.176, -.292, 1.615); R = .158; d = .046; g, r, x, y, z = reel('ReelR', c, R, d, METAL, 3, .35)
    shape('PackR', g, I(.002, r - R * .74, np.abs(y) - d * .40), PACK, 500); shape('RimR', g, I(.0012, np.minimum(np.abs(y - d / 2), np.abs(y + d / 2)) - .0058, np.abs(r - R + .004) - .0062), METAL, 1500)
    shape('HubR', g, I(.002, r - R * .27, np.abs(y) - d * .5 - .006), METALD, 420)
    M = Matrix(((-1, 0, 0, c[0]), (0, 0, -1, c[1] - d / 2 - .006), (0, 1, 0, c[2]), (0, 0, 0, 1)))
    ring = [(math.cos(t), math.sin(t)) for t in np.linspace(0, 2 * math.pi, 25)[:-1]]
    for i in range(24):
        (x0, z0), (x1, z1) = ring[i], ring[(i + 1) % 24]; flat(f'Halo{i}R', M, [[(x0 * .036, z0 * .036), (x1 * .036, z1 * .036), (x1 * .0305, z1 * .0305), (x0 * .0305, z0 * .0305)]], HOT, .0015)
    if TORN:
        for k_ in (1, -1): shape(f'Fire{k_ + 1}R', g, I(.001, np.abs(y - k_ * d * .43) - .0022, r - R * .84, R * .34 - r), HOT, 260)
    flat('SlitR', M, [[(-.0042, -.024), (.0042, -.024), (.0042, .024), (-.0042, .024)]], HOT, .0015)
    for o in [o for o in bpy.data.objects if o.name.split('.')[0].endswith('R')]: mirror(o, o.name.split('.')[0][:-1] + 'L')
    g = Grid((-.20, -.40, 1.19), (.20, -.13, 1.70), .0056)
    shape('Case', g, g.box((0, -.250, 1.325), (.170, .072, .112), .016), CASE, 700); shape('Lid', g, g.box((0, -.326, 1.318), (.132, .014, .070), .008), CASEL, 420)
    shape('Post', g, g.box((0, -.222, 1.53), (.088, .034, .135), .014), CASE, 500); shape('ArmBar', g, g.cone((-.176, -.246, 1.615), (.176, -.246, 1.615), .020, .020), METALD, 400)
    for m in (1, -1): lathe(f'Knob{m}', [(0, .018), (.017, .018), (.021, .012), (.021, 0)], METALD, T((m * .110, -.340, 1.412 - .004)) @ Matrix.Rotation(math.radians(90), 4, 'X'), 14)
def straps():
    for m, n in ((1, 'R'), (-1, 'L')):
        P = [((.140, -.200, 1.475), (.3, -1, .4)), ((.150, -.110, 1.565), (.1, -.5, 1)), ((.158, .010, 1.592), (.1, .1, 1)), ((.166, .098, 1.538), (.1, .7, .8)), ((.174, .146, 1.450), (.2, 1, .3)), ((.184, .168, 1.350), (.3, 1, 0)), ((.206, .152, 1.262), (.7, 1, -.1)), ((.238, .075, 1.215), (1, .5, -.1)), ((.240, -.050, 1.210), (1, -.4, 0)), ((.190, -.170, 1.230), (.6, -1, 0))]
        rows = []
        for i, (p, no) in enumerate(P):
            t = unit(V3(P[min(i + 1, len(P) - 1)][0]) - V3(P[max(i - 1, 0)][0])); s = unit(np.cross(t, unit(no))); rows.append((V3(p) * (m, 1, 1), s * (m, 1, 1) * .021 * (1 if m > 0 else -1), V3(no) * (m, 1, 1)))
        ribbon('Strap' + n, rows, .011, STRAP, .002)
def mask_field(g):
    k = np.clip((1.735 - g.z) / .12, 0, 1); f = g.dist((np.sqrt((g.x / (.0880 - .021 * k**2.0))**2 + ((g.y - .030) / (.088 - .006 * k))**2 + ((g.z - 1.722) / .122)**2) - 1) * .085); return f
def head():
    g = Grid((-.12, -.10, 1.56), (.12, .15, 1.88), .0040); f = mask_field(g); shape('Mask', g, I(.004, f, .012 - g.y), BONE, 2400)
    shape('Inner', g, U(.02, g.ball((0, -.004, 1.745), (.090, .092, .115)), g.cone((0, 0, 1.66), (0, 0, 1.57), .062, .066)), BLK, 700)
    for m, n in ((1, 'R'), (-1, 'L')):                                                                                 # a small reel in each eye
        c = V3((m * .0425, .10, 1.752)); c = hug(g, f, c, 0); no = slope(g, f, c); no = unit(no * (.55, 1, .4)); u = unit(np.cross((0, 0, 1), no)); M = frame(tuple(c + no * .0075), tuple(-u), (0, 0, 1)); M = M if (M.to_3x3() @ Vector((0, 0, 1))).dot(Vector(no)) > 0 else frame(tuple(c + no * .0075), tuple(u), (0, 0, 1)); R = .0405
        lathe('EyeRim' + n, [(R * .80, -.018), (R * .80, .007), (R * .86, .0095), (R * .97, .0085), (R * 1.0, .004), (R * 1.0, -.020)], METAL, M, 26); lathe('EyeDark' + n, [(0, .001), (R * .82, .001)], PACK, M, 26)
        for i in range(3):
            a = i * 2 * math.pi / 3 + .5 * m; d, s = (math.cos(a), math.sin(a)), (-math.sin(a), math.cos(a)); q = lambda r, w: (d[0] * r + s[0] * w, d[1] * r + s[1] * w); flat(f'Spoke{i}{n}', M, [[q(R * .2, -.0044), q(R * .84, -.0062), q(R * .84, .0062), q(R * .2, .0044)]], METAL, .0058)
        lathe('EyeHub' + n, [(0, .0072), (R * .24, .0072), (R * .36, .0068), (R * .40, .004)], METALD, M, 20); ring = [(math.cos(t), math.sin(t)) for t in np.linspace(0, 2 * math.pi, 21)[:-1]]
        for i in range(20): (x0, z0), (x1, z1) = ring[i], ring[(i + 1) % 20]; flat(f'EyeRing{i}{n}', M, [[(x0 * R * .37, z0 * R * .37), (x1 * R * .37, z1 * R * .37), (x1 * R * .28, z1 * R * .28), (x0 * R * .28, z0 * R * .28)]], HOT, .0085)
        flat('EyeSlit' + n, M, [[(-.0026, -R * .22), (.0026, -R * .22), (.0026, R * .22), (-.0026, R * .22)]], HOT, .0088)
        if TORN: lathe('EyeFire' + n, [(R * .42, .0030), (R * .79, .0030)], HOT, M, 26)
    if TORN:
        for i, (w, P) in enumerate(CRACKS): stroke(f'Crack{i}', g, f, [(x, .12, z) for x, z in P], w, HOT, .0012, 20, 0, .30)
CRACKS = [(.0100, [(.016, 1.840), (.004, 1.806), (.014, 1.785), (-.004, 1.752), (.006, 1.722), (-.010, 1.690), (.002, 1.655), (-.006, 1.612)]), (.0055, [(.006, 1.722), (.030, 1.704), (.040, 1.682), (.066, 1.672)]), (.0050, [(-.010, 1.690), (-.034, 1.680), (-.046, 1.655), (-.062, 1.648)]), (.0050, [(.004, 1.806), (-.022, 1.812), (-.040, 1.802)]), (.0045, [(.002, 1.655), (.022, 1.640), (.030, 1.622)])]
def whips():
    """far side only: tape torn loose, one edge of it burning"""
    from korda_whips import WHIPS, curve
    for name, (_, P) in WHIPS.items():
        n = 34; C = curve(P, n); V, Q, E, F_ = [], [], [], []; ref = unit((.2, .9, .35))
        for i, c in enumerate(C):
            t = unit(C[min(i + 1, n - 1)] - C[max(i - 1, 0)]); a = unit(np.cross(t, ref)); b = np.cross(a, t); th = .5 + 1.5 * i / n; w = unit(b * math.cos(th) + a * math.sin(th)); no = np.cross(t, w); u = i / (n - 1); h = .031 * (.75 + .5 * math.sin(math.pi * min(1, u * 1.25))) * (1 if u < .86 else max(.04, (1 - u) / .14))
            for x, y in ((-1, .0022), (1, .0022), (1, -.0022), (-1, -.0022)): V.append(tuple(c + w * h * x + no * y))
            for x, y in ((.80, .0036), (1.16, .0036), (1.16, -.0036), (.80, -.0036)): E.append(tuple(c + w * h * x + no * y))
        for i in range(n - 1):
            for k in range(4): Q.append((i*4+k, i*4+(k+1) % 4, (i+1)*4+(k+1) % 4, (i+1)*4+k))
        Q += [(0, 3, 2, 1), tuple((n-1)*4 + k for k in range(4))]
        for nm, vv, m in ((name, V, WIND), (name + 'Edge', E, HOT)): o = fix(make(nm, vv, Q, m)); o.data.set_sharp_from_angle(angle=math.radians(40))
def ss_(t): t = np.clip(t, 0, 1); return t * t * (3 - 2 * t)
def hood():
    g = Grid((-.24, -.22, 1.44), (.24, .22, 1.94), .0056); a = g.ax
    out = U(.05, g.ball((0, -.014, 1.768), (.131, .140, .148)), g.ball((0, -.085, 1.800), (.088, .085, .098)), g.cone((0, -.075, 1.850), (0, -.128, 1.895), .066, .030), g.cone((0, -.004, 1.70), (0, -.004, 1.60), .118, .112))
    skirt = profile_body(g, [1.44, 1.50, 1.55, 1.60, 1.66], [.185, .165, .140, .122, .115], [.140, .132, .122, .112, .105], [-.150, -.142, -.130, -.122, -.118], 2.1); drop = 1.505 - .055 * np.clip(1 - a / .12, 0, 1) * (g.y > 0); out = U(.035, out, I(.006, skirt, drop - g.z, g.z - 1.66)); out = U(.012, out, g.ball((0, 0, 1.585), (.142, .134, .024)))
    ins = U(.03, g.ball((0, -.004, 1.745), (.108, .118, .132)), g.cone((0, 0, 1.70), (0, 0, 1.40), .100, .108))
    op = I(.02, np.sqrt((g.x / .097)**2 + ((g.z - 1.728) / np.where(g.z > 1.728, .143, .150))**2) * .1 - .1, .020 - g.y)          # the opening for the face
    f = I(.010, U(0, I(.004, out, -ins)), -op); lip = I(.004, U(0, np.abs(np.sqrt((g.x / .102)**2 + ((g.z - 1.728) / np.where(g.z > 1.728, .148, .155))**2) * .11 - .11) - .010), np.abs(out - .001) - .009, .035 - g.y); f = U(.010, f, lip)
    fo = ss_((g.y + .13) / .10) * ss_((.075 - g.y) / .05) * ss_((g.ax - .03) / .06) * ss_((1.90 - g.z) / .05); f = f + .0050 * fo * np.sin(46 * (g.z + .55 * g.y) + 1.3 * np.sin(9 * g.y)); f = f + .0022 * np.sin(12 * np.arctan2(g.x, g.y - .02) + 8 * g.z) * np.clip((1.66 - g.z) / .1, 0, 1); shape('Hood', g, f, HOOD, 4200)
if TORN: sys.argv.pop()
finish('korda_torn' if TORN else 'korda', dict(body=body, cloak=cloak, sleeves=sleeves, hands=hands, legs=legs, machine=machine, straps=straps, head=head, hood=hood, **(dict(whips=whips) if TORN else {})))
