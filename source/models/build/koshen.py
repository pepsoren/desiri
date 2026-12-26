"""Koshen, measured off concepts/round-3/sheet-koshen.png"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
SKIN = mat('skin', 'ecd6c6'); SKIND = mat('skin_dark', 'bf9190'); FOLD = mat('fold', 'cba69b'); NOSE = mat('nose', 'cf7a78'); HOLE = mat('hole', '5a2a34'); WHITE = mat('eye', 'fbf4f6'); MOUTH = mat('mouth', '4a2630'); CLAW = mat('claw', 'd3c7a8'); CLAWD = mat('claw_dark', '9a8a68')
SHIRT = mat('shirt', '2c2d37'); STRAP = mat('strap', '4e3d33'); STRAPD = mat('strap_dark', '2f2520'); BELT = mat('belt', '35332c'); STEEL = mat('steel', '9c9da0'); TROU = mat('trousers', '37373a'); SEAM = mat('seam', '1b1b20'); POST = mat('post', '8d8c8a'); RUST = mat('rust', '8a5640')
YEL = mat('yellow', 'd9a63a'); YELD = mat('yellow_dark', 'a87c30'); INK = mat('ink', '4c4426'); BARE = mat('bare', 'a3a5a4'); EDGE = mat('edge', 'b0a27a')
SH, EL, WR = V3((.350, .040, 1.335)), V3((.560, -.050, 1.090)), V3((.706, .180, .820)); D, S = V3((.035, .100, -.150)), V3((-.60, .78, .05))
ZS = [.74, .80, .90, 1.0, 1.1, 1.2, 1.3, 1.4, 1.48, 1.54, 1.58, 1.597]
def torso(g): return U(.03, g.ball((0, .285, 1.262), (.175, .100, .075)), torso0(g))
def torso0(g): return I(.03, profile_body(g, ZS, [.272, .278, .290, .300, .306, .312, .312, .300, .268, .210, .130, .045], [.215, .240, .285, .310, .322, .325, .320, .315, .30, .27, .215, .16], [-.200, -.205, -.215, -.230, -.236, -.236, -.215, -.160, -.100, -.03, .045, .10], 2.25), g.z - 1.592)
def headfield(g):
    f = U(.05, g.cone((0, .20, 1.415), (0, .385, 1.402), .172, .150), g.cone((0, .385, 1.402), (0, .535, 1.365), .148, .076), g.cone((0, .535, 1.365), (0, .628, 1.335), .070, .042)); f = U(.05, f, g.ball((.075, .365, 1.335), (.080, .100, .070), True))
    f = U(.018, f, g.cone((.042, .512, 1.432), (.122, .440, 1.472), .016, .018, True))
    f = U(.02, f, g.ball((.050, .52, 1.325), (.036, .070, .030), True))
    for y, z in ((.505, 1.448), (.522, 1.440), (.540, 1.431)): f = f + .0028 * np.exp(-(((g.y - y) + .35 * (g.z - z)) / .0042)**2) * (g.ax < .034) * (g.z > 1.38)
    return U(.004, f, cut(.006, g.ball((.158, .325, 1.482), (.016, .030, .034), True), g.ball((.176, .332, 1.482), (.014, .018, .022), True)))
def body():
    CAVITY[0] = .32
    g = Grid((-.35, -.26, 1.02), (.35, .70, 1.62), .0078); f = U(.045, torso(g), headfield(g))
    f = f + .005 * np.exp(-((np.hypot(g.y - .19, g.z - 1.50) - .175) / .007)**2) * (g.ax < .16) * (g.y < .19) * 0
    line = 1.555 - (g.y - .04) * 1.42 + 4 * g.ax**2; g.skinmask = line; shape('Skin', g, I(.01, f, line - .05 - g.z), SKIN, 9000)
    g = Grid((-.20, .30, 1.22), (.20, .70, 1.54), .0050); f = headfield(g); E = (.090, reach(g, f, .090, 1.424), 1.424); U_ = (.80, -.60, .10); D_ = lambda n, poly, mt, lift: decal(n, g, f, E, U_, [(x * 1.12, y * 1.05) for x, y in poly], mt, lift, 3, True)
    D_('EyeShade', [(-.052, -.016), (-.040, .004), (.0, .017), (.040, .022), (.054, .010), (.036, -.012), (.004, -.022), (-.030, -.024)], SKIND, .0010); D_('EyeLine', [(-.044, -.0135), (-.022, -.0005), (.010, .0110), (.040, .0155), (.046, .0085), (.028, -.0045), (.002, -.0120), (-.024, -.0155)], MOUTH, .0020); D_('Eye', [(-.032, -.0115), (-.014, -.0020), (.010, .0058), (.032, .0100), (.038, .0065), (.024, -.0030), (.002, -.0092), (-.018, -.0125)], WHITE, .0032)
    st = lambda n, pts, w, mt=FOLD: stroke(n, g, f, pts, w * 1.5, mt, .0016, 22, m=True)
    st('Brow', [(.034, .55, 1.424), (.070, .52, 1.446), (.125, .46, 1.470)], .013, SKIND); st('Ring', [(.160, .30, 1.520), (.180, .32, 1.420), (.168, .33, 1.330), (.110, .37, 1.262), (.0, .40, 1.235)], .010, SKIND); st('Muzzle', [(.052, .56, 1.330), (.082, .50, 1.340), (.105, .46, 1.305)], .007); st('Cheek', [(.135, .42, 1.385), (.150, .39, 1.340), (.140, .39, 1.295)], .008); st('Jowl', [(.110, .43, 1.265), (.06, .45, 1.245), (.0, .46, 1.240)], .010)
    for i, y in enumerate((.545, .562, .580)): stroke(f'Wrinkle{i}', g, f, [(-.030, y, 1.42), (0, y + .004, 1.42), (.030, y, 1.42)], .0060, FOLD, .0014, 12)
    stroke('Mouth', g, f, [(-.112, .43, 1.281), (-.098, .47, 1.297), (-.062, .56, 1.302), (0, .62, 1.300), (.062, .56, 1.302), (.098, .47, 1.297), (.112, .43, 1.281)], .0080, MOUTH, .0018, 46)
    n = U(.012, g.ball((0, .652, 1.338), (.044, .032, .037)), g.ball((.022, .660, 1.335), (.022, .024, .026), True)); h = g.ball((.0205, .686, 1.334), (.0105, .016, .0135), True); shape('Nose', g, cut(.004, n, h), NOSE, 900); shape('Nostrils', g, I(.001, n + .004, h - .0022), HOLE, 260)
def wear():
    g = Grid((-.35, -.27, .70), (.35, .36, 1.62), .0078); f = torso(g); fold = .005 * np.sin((g.z + .22 * g.ax + .04 * np.sin(g.x * 9)) / .017) * np.exp(-((g.z - .905) / .05)**2) + .004 * np.sin((g.z - .5 * g.ax) / .02) * np.exp(-((g.z - 1.10) / .05)**2) * np.clip(g.y / .2, 0, 1)
    line = 1.555 - (g.y - .04) * 1.42 + 4 * g.ax**2; d = f - .007 + fold; t = I(.004, d, g.z - line, .80 - g.z); shape('Shirt', g, t, SHIRT, 4600); P = []
    for t in np.linspace(0, 2 * math.pi, 61)[:-1]:
        q = lambda r_: V3((r_ * math.sin(t), .19 + r_ * math.cos(t), 1.555 - (.15 + r_ * math.cos(t)) * 1.42 + 4 * (r_ * math.sin(t))**2)); lo, hi = .02, .33
        for _ in range(22):
            m_ = (lo + hi) / 2; k = q(m_); inside = (k[2] < 1.60) and float(sample(g, f, k[None])[0]) < .004; lo, hi = (m_, hi) if inside else (lo, m_)
        P.append(q(lo))
    band('Neckline', g, f - .006, P, .013, .0045, SEAM, True, 1)
    for i, (p, w) in enumerate([(((-.20, .30, 1.02), (-.08, .33, .985), (.03, .33, 1.0)), .012), (((.21, .30, 1.00), (.10, .33, .965), (.02, .33, .962)), .012), (((.15, .33, 1.13), (.06, .34, 1.105), (-.04, .34, 1.11)), .010), (((-.24, .22, .90), (-.14, .29, .875), (-.05, .30, .88)), .010), (((.24, -.12, .92), (.12, -.24, .895), (.0, -.25, .90)), .011), (((-.25, -.12, .96), (-.14, -.24, .93), (-.04, -.25, .94)), .011)]): stroke(f'Crease{i}', g, d, p, w, SEAM, .0016, 20)
def harness():
    g = Grid((-.42, -.30, .66), (.42, .40, 1.64), .0095); f = torso(g) - .008
    for k in (1, -1):
        loop = [(.225, -.20, 1.46), (.232, -.10, 1.53), (.236, .02, 1.56), (.238, .13, 1.53), (.246, .24, 1.42), (.256, .29, 1.27), (.268, .27, 1.13), (.31, .13, 1.055), (.32, -.06, 1.03), (.26, -.21, 1.075), (.12, -.25, 1.10)]; band('Strap' + 'RL'[k < 0], g, f, [(k * x, y, z) for x, y, z in loop], .060, .013, STRAP, lift=.002)
    for z, w in ((1.455, .23), (1.105, .20)): band(f'Cross{int(z*100)}', g, f, [(-w, -.18, z), (-.10, -.24, z), (.10, -.24, z), (w, -.18, z)], .055, .012, STRAPD, lift=.004)
    ft = torso(g); b = I(.004, ft - .019, np.abs(g.z - .772) - .034); shape('Belt', g, b, BELT, 1500); y = reach(g, b, 0, .772); bend = lambda x: reach(g, b, x, .772)
    tube('Buckle', [(x, bend(x) + .007, .772 + z) for x, z in ((-.040, -.040), (0, -.041), (.040, -.040), (.043, 0), (.040, .040), (0, .041), (-.040, .040), (-.043, 0))], .0068, STEEL, 7, closed=True); tube('Prong', [(.040, y + .011, .772), (-.034, y + .013, .772)], .0050, STEEL, 6)
    for i, x in enumerate((-.205, -.125, .125, .205)): q = hug(g, b, (x, bend(x), .772), .004); n = slope(g, b, q); M = frame(q, np.cross((0, 0, 1), n), (0, 0, 1)); g2 = Grid(q - .06, q + .06, .0045); shape(f'Loop{i}', g2, g2.box(q, (.013, .008, .045), .005, np.array(M.to_3x3(), F) @ np.array([[1, 0, 0], [0, 0, 1], [0, 1, 0]], F)), SEAM, 160)
    seam('BeltTip', g, b, [(-.115, .752), (-.128, .772), (-.115, .792)], .006, SEAM, 1)
def arms():
    CAVITY[0] = .32
    g = Grid((.10, -.20, .56), (.94, .46, 1.60), .0088); u = unit(EL - SH); d, s, n = hand_axes(D, S); R = np.stack([n, s, d], 1).astype(F); w = WR; P = lambda t, a=0, b=0: tuple(w + d * t + s * a + n * b)
    delt = g.ball((.372, .022, 1.352), (.128, .150, .150), False, rot(0, 35, 0)); chest = g.ball((.245, .130, 1.33), (.115, .125, .125)); lat = g.ball((.265, -.035, 1.30), (.095, .115, .13)); trap = g.cone((.215, -.005, 1.462), (.345, .0, 1.425), .085, .085); f = U(.05, delt, chest, lat, trap)
    bi = g.cone((.425, .085, 1.245), (.520, .060, 1.120), .098, .080); tri = g.cone((.420, -.060, 1.290), (.555, -.085, 1.130), .100, .080); f = U(.012, f, bi, tri); f = U(.03, f, g.ball(EL + V3((.012, -.012, 0)), .082))
    fo = g.cone((.590, -.030, 1.105), (.690, .085, .920), .086, .076); fi = g.cone((.535, .045, 1.060), (.630, .140, .900), .084, .070); f = U(.012, f, fo, fi); f = U(.030, f, g.cone((.655, .115, .915), WR, .086, .080))
    f = U(.012, f, g.cone((.500, -.060, 1.245), (.600, -.040, 1.120), .058, .040))                                    # the outer head, a clear edge over the elbow
    palm = g.box(P(.085, -.004), (.056, .128, .094), .050, R); f = U(.04, f, palm)
    CL = []
    for i, (o, L, r) in enumerate(((-.096, .128, .038), (-.030, .150, .041), (.038, .146, .041))): a, b = P(.118, o * .92, .010), P(.120 + L * .52, o * 1.14, .004); f = U(.007, f, g.cone(a, b, r, r * .94)); f = U(.009, f, g.ball(P(.128, o * .94, .042), .022)); CL.append((V3(b), o))
    ta, tb = P(.045, .100, -.016), P(.125, .166, -.046); f = U(.018, f, g.cone(ta, tb, .050, .040)); shape('ArmR', g, f, SKIN, 8200)
    st = lambda n_, pts, w, mt=FOLD: stroke(n_ + 'R', g, f, pts, w * 1.9, mt, .0018, 22)
    st('Mus1', [(.300, .175, 1.270), (.395, .175, 1.225), (.470, .150, 1.225), (.520, .10, 1.250)], .014); st('Mus2', [(.500, -.10, 1.330), (.545, -.05, 1.235), (.600, .01, 1.165)], .012); st('Mus3', [(.440, .165, 1.135), (.530, .150, 1.065), (.600, .165, 1.005)], .013); st('Mus4', [(.655, -.05, 1.085), (.735, .06, .985), (.765, .14, .890)], .011); st('Mus5', [(.420, -.185, 1.300), (.480, -.185, 1.200), (.545, -.170, 1.110)], .013); st('Mus6', [(.280, .10, 1.460), (.340, .150, 1.420), (.420, .160, 1.375)], .009)
    for i, o in enumerate((-.064, .004, .068)): st(f'Tendon{i}', [P(.050, o * .75, .07), P(.105, o * .95, .07), P(.150, o, .06)], .0075)
    for i, (b, o) in enumerate(CL + [(V3(tb), .17)]):
        L = (.225, .258, .245, .205)[i]; o_ = b - d * .008; dn = V3((0, .02, -1)); out = unit(d * .90 + n * .42 + s * (.18 if i == 3 else o * .9)); pts = [o_ + (out * t * (1 - t * .50) + dn * t * t * .66 - n * t * t * .52 - (s * t * t * .30 if i == 3 else 0)) * L for t in np.linspace(0, 1, 8)]; tube(f'Claw{i}R', pts, [.0350, .0345, .0325, .0290, .0238, .0170, .0092, .0008], CLAW, 10, 1)
        M = along(o_ + out * .004, o_ + out); lathe(f'Quick{i}R', [(.026, .0), (.0385, .002), (.0400, .012), (.0350, .022), (.028, .023)], SKIND, M, 12)
    for o in [o for o in bpy.data.objects if o.name.endswith('R')]: mirror(o, o.name[:-1] + 'L')
def legs():
    g = Grid((-.34, -.24, .12), (.34, .28, .78), .0080); hip = profile_body(g, [.50, .60, .68, .74, .78], [.285, .298, .292, .280, .272], [.17, .195, .212, .222, .225], [-.175, -.212, -.226, -.216, -.20], 2.5)
    f = U(.08, I(.07, hip, .600 - g.z), g.cone((.160, .000, .640), (.190, .034, .42), .172, .116, True)); f = U(.03, f, g.cone((.192, .026, .40), (.188, .006, .255), .116, .100, True), g.ball((.190, .010, .235), (.112, .118, .058), True), g.ball((.196, .030, .355), (.120, .122, .055), True))
    f = f + .0075 * np.sin((g.z + .45 * (g.ax - .19) - .30 * g.y + .02 * np.sin(g.x * 22)) / .0145) * np.exp(-((g.z - .30) / .085)**2) + .0055 * np.sin((g.z * .75 + .9 * g.ax) / .019) * np.exp(-((g.z - .585) / .055)**2); f = I(.008, f, .180 - g.z)
    cuff = I(.006, np.sqrt(((g.ax - .186) / .092)**2 + ((g.y - .004) / .104)**2) - 1, np.abs(g.z - .176) / .10 - .22) * .095; shape('Trousers', g, f, TROU, 5400); shape('Cuffs', g, cuff, SHIRT, 700)
    for k in (1, -1): stroke(f'KneeF{k}', g, f, [(k * .27, .10, .40), (k * .20, .16, .355), (k * .12, .12, .375)], .018, SEAM, .0018); stroke(f'KneeG{k}', g, f, [(k * .10, .10, .30), (k * .18, .15, .290), (k * .26, .10, .315)], .015, SEAM, .0018); stroke(f'KneeB{k}', g, f, [(k * .27, -.06, .42), (k * .19, -.11, .405), (k * .11, -.08, .425)], .017, SEAM, .0018); stroke(f'Crotch{k}', g, f, [(k * .03, .15, .575), (k * .10, .19, .600), (k * .19, .20, .640)], .015, SEAM, .0018); stroke(f'Side{k}', g, f, [(k * .33, .0, .70), (k * .33, .02, .55), (k * .32, .03, .42), (k * .30, .01, .26)], .006, SEAM, .0016)
    for k in (1, -1): seam(f'PocketF{k}', g, f, [(k * .175, .735), (k * .215, .690), (k * .262, .672)], .0065, SEAM, 1); seam(f'PocketB{k}', g, f, [(k * .075, .655), (k * .175, .662)], .0075, SEAM, -1); 
    seam('Fly', g, f, [(0, .735), (.002, .66), (.0, .615)], .0065, SEAM, 1)
    g = Grid((.08, -.13, -.01), (.40, .30, .20), .0056); f = U(.04, g.cone((.188, -.030, .17), (.192, -.030, .075), .066, .060), g.ball((.190, -.048, .042), (.056, .060, .046)), g.cone((.200, .02, .075), (.236, .125, .046), .062, .046), g.box((.232, .110, .032), (.076, .060, .032), .028, rot(0, 0, -14)))
    TO = [(.180, .172, .030), (.222, .190, .029), (.262, .180, .027), (.298, .152, .025)]
    for i, (x, y, r) in enumerate(TO): f = U(.010, f, g.cone((x - .012 + .0, y - .065, .044), (x, y, .031), r * .95, r * .92))
    f = U(.012, f, g.ball((.150, -.018, .100), (.020, .022, .020)), g.ball((.248, -.018, .098), (.018, .022, .020))); f = I(.004, f, -g.z); shape('FootR', g, f, SKIN, 3000)
    for i, (x, y, r) in enumerate(TO): dx = (x - .222) * .5; tube(f'Toe{i}R', [(x, y + .010, .040), (x + dx * .3, y + .040, .042), (x + dx * .7, y + .066, .030), (x + dx, y + .084, .006)], [.0185, .0175, .0115, .0008], CLAW, 8, 1)
    for o in [o for o in bpy.data.objects if o.name.endswith('R')]: mirror(o, o.name[:-1] + 'L')
def sign():
    up = unit((0, .178, .656)); out = unit(np.cross((1, 0, 0), up)); out = out if out[1] < 0 else -out; c = V3((0, -.300, 1.350)); t = math.radians(7); u0 = unit(np.cross(up, out)); v = up * math.cos(t) - V3((1, 0, 0)) * math.sin(t); u = unit(np.cross(v, out)); w, h = .234, .340
    def rr(a, b, r, n=5): return [(sx * (a - r) + r * math.cos(q), sy * (b - r) + r * math.sin(q)) for sx, sy, q0 in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)) for q in np.radians(np.linspace(q0, q0 + 90, n))]
    B = Matrix(((u[0], v[0], out[0], c[0]), (u[1], v[1], out[1], c[1]), (u[2], v[2], out[2], c[2]), (0, 0, 0, 1))); O = rr(w, h, .045); m = len(O); V = [tuple(B @ Vector((x * k, y * k, z))) for k, z in ((.985, -.012), (1, -.009), (1, .009), (.985, .012)) for x, y in O]; Q = [(a * m + i, a * m + (i + 1) % m, (a + 1) * m + (i + 1) % m, (a + 1) * m + i) for a in range(3) for i in range(m)] + [tuple(range(m)), tuple(3 * m + i for i in range(m))]; ob = fix(make('Plate', V, Q, EDGE))
    for p in ob.data.polygons: p.use_smooth = False
    r = np.random.default_rng(4); FR = B @ Matrix.Translation((0, 0, .012)); BK = B @ Matrix.Translation((0, 0, -.012)) @ Matrix.Rotation(math.pi, 4, 'Y')
    def ringpatch(name, M, a, b, r1, th, mt, l): o, i_ = rr(a, b, r1), rr(a - th, b - th, max(r1 - th, .004)); n = len(o); V = [tuple(M @ Vector((x, y, l))) for x, y in o + i_]; return make(name, V, [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)], mt)
    def blob(cx, cy, a, b, seed, n=30): q = np.random.default_rng(seed); p1, p2 = q.uniform(0, 6, 2); return [(cx + a * k * math.cos(t), cy + b * k * math.sin(t)) for t in np.linspace(0, 2 * math.pi, n + 1)[:-1] for k in (.80 + .13 * math.sin(3 * t + p1) + .10 * math.sin(5 * t + p2) + q.uniform(-.12, .12),)]
    clip = lambda poly, a, b: [(min(max(x, -a), a), min(max(y, -b), b)) for x, y in poly]
    for M, tag in ((FR, 'B'), (BK, 'F')):
        flat('Paint' + tag, M, [rr(w - .012, h - .012, .036)], YEL, .0012); ringpatch('Line' + tag, M, w - .026, h - .026, .030, .013, INK, .0024)
        flat('Grime' + tag, M, [clip(blob(.075, -.175, .070, .080, 3), w - .05, h - .05), clip(blob(-.02, .235, .020, .060, 5), w - .05, h - .05), clip(blob(-.12, -.05, .030, .070, 6), w - .05, h - .05)], YELD, .0030)
        flat('Bare' + tag, M, [clip(blob(-w + .03, h - .05, .075, .085, 11), w - .010, h - .010), clip(blob(w - .02, h - .04, .050, .060, 12), w - .010, h - .010), clip(blob(w - .04, -h + .09, .060, .075, 13), w - .010, h - .010), clip(blob(-w + .04, -h + .05, .070, .065, 14), w - .010, h - .010), blob(-.115, .130, .014, .026, 15), blob(-.150, .185, .012, .022, 16), blob(.10, .17, .006, .013, 17), [(-.02, -.030), (.10, .085), (.185, .160), (.187, .154), (.104, .076), (-.014, -.034)], [(-.13, -.19), (-.08, -.115), (-.076, -.119), (-.124, -.195)]], BARE, .0038)
        for y in (.262, -.262): lathe(f'Bolt{tag}{y}', [(.0145, .002), (.0150, .007), (.010, .012), (0, .013)], STEEL, M @ Matrix.Translation((0, y, .002)), 10)
    a, b = c - out * .038 + v * .425, c - out * .038 - v * .465; tube('Post', [a, a * .5 + b * .5, b], .0270, POST, 12); lathe('PostHole', [(0, .0012), (.019, .0012)], SEAM, along(a, a + v), 12)
    g = Grid(np.minimum(a, b) - .05, np.maximum(a, b) + .05, .006); pf = g.cone(a, b, .0268)
    for i, (t, w, l) in enumerate(((.03, .020, .050), (.86, .024, .10), (.93, .020, .06), (.55, .012, .05))): q = a + (b - a) * t; stroke(f'RustP{i}', g, pf, [q + out * (.03 if i % 2 else -.03) + u * .012 * (i - 1.5), q + out * (.03 if i % 2 else -.03) + v * -l], w, RUST, .0014, 10, 0)
    for i, y in enumerate((.150, -.215)): q = c - out * .040 + v * y; g = Grid(q - .10, q + .10, .006); R = np.stack([u, v, out], 1).astype(F); shape(f'Clasp{i}', g, U(.004, g.box(q, (.048, .030, .036), .008, R), g.box(q - out * .038, (.026, .022, .022), .006, R)), STRAPD, 320)
finish('koshen', dict(body=body, wear=wear, harness=harness, arms=arms, legs=legs, sign=sign))
