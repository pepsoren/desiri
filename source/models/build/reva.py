"""Reva, after the middle figure of concepts/round-6/reva-gemini-pick-middle.png, in the game's own shapes"""
import sys, os; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from kit import *
import face
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
SKIN = mat('skin', 'dba47e'); BLK = mat('cloth_black', '2b2c36'); WRAP = mat('wrap', 'c9b28a'); WRAPD = mat('wrap_dark', '857558'); HAIR = mat('hair', '33282c'); HAIRL = mat('hair_light', '54444a'); BOOT = mat('boots', '25242c')
GRIP = mat('grip', '4e3d33'); STEEL = mat('steel', '8a96a4'); EDGE = mat('edge', 'dfe8ee')
TONES = [mat('mirror_%d' % i, h) for i, h in enumerate(('f1f6f8', 'c2d2da', '8fa9b4', '5f7f8c', '3b5a68'))]; SHINE = mat('glow_pane', 'e6eef5', True)
T = Matrix.Translation; K = 1.14; CHIN = (0, .022, 1.602)
HD = unit(V3((.10, .10, -.99)) * .5 + unit(V3((.505, .060, .985)) - V3((.392, -.035, 1.222))) * .5)
HS = (-.35, .92, 0)
SH, EL, WR = V3((.208, -.012, 1.475)), V3((.392, -.035, 1.222)), V3((.505, .060, .985))
def winds(name, g, f, c, r, tilts, w, mt, th=.0075, lift=0.0, n=10):
    """broad strips of cloth wound round a limb or the waist: centres c, a tilt for each, lying on the form"""
    for i, (p, (tx, ty)) in enumerate(zip(c, tilts)):
        band(f'{name}{i}', g, f, [(p[0] + r * math.sin(a), p[1] + r * math.cos(a), p[2] + tx * r * math.sin(a) + ty * r * math.cos(a)) for a in np.linspace(0, 2 * math.pi, n + 1)[:-1]], w, th, mt, True, 1, lift + .0035 * (i % 2))
ZT = [.88, .96, 1.04, 1.14, 1.26, 1.38, 1.47, 1.53, 1.575, 1.60]
def torso(g):
    f = profile_body(g, ZT, [.158, .168, .156, .146, .166, .200, .208, .165, .095, .06], [.100, .108, .104, .108, .128, .142, .122, .088, .068, .055], [-.105, -.112, -.098, -.090, -.108, -.125, -.118, -.095, -.07, -.05], 2.4)
    f = U(.02, f, g.ball((.080, .080, 1.385), (.088, .068, .058), True)); return I(.01, f, g.z - 1.60)
def body():
    g = Grid((-.27, -.20, .86), (.27, .22, 1.66), .0050); f = torso(g); neck = g.cone((0, -.008, 1.50), (0, .010, 1.66), .056, .052); f = U(.02, f, neck)
    shape('Top', g, f, BLK, 3000); a = np.arctan2(g.x, g.y)
    winds('Waist', g, f, [(0, 0, z) for z in (1.052, 1.092, 1.132, 1.172)], .19, [(.10, .02), (-.16, .05), (.13, -.04), (-.08, .03)], .054, WRAP)
    def sash(s, t):                                                               # from one shoulder down to the other side of the waist
        d = (g.x * s) * .74 + (g.z - 1.385) * -.67; return I(.003, f - t, -(f + .004), np.abs(d) - .044, 1.19 - g.z)
    shape('SashA', g, sash(-1, .013), WRAP, 1700); shape('SashB', g, sash(1, .021), WRAP, 1700)
    r = np.hypot(g.x, g.y - .012); hood = [(np.sqrt(((r - R) / .020)**2 + ((g.z - z - .10 * (g.y - .0) * -.6) / .034)**2) - 1) * .020 for R, z in ((.082, 1.545), (.071, 1.583))]; shape('Cowl', g, U(.004, *hood), WRAP, 1600)
def strip():
    n = [1, .97, .99, .93, .98, .90, .96, .92, 1, .95, .97, .91, .96]
    sheetcloth('End', [((.120, .134, 1.075), (.034, -.016, .004)), ((.134, .164, .98), (.036, -.016, .004)), ((.150, .176, .86), (.040, -.010, .006)), ((.162, .172, .72), (.044, -.006, .008)), ((.172, .155, .58), (.048, 0, .012))], WRAP, n)
def hands():
    """mutant arms: hands and forearms gone black, breaking up into his own skin half way up the upper arm, purple veins all along"""
    ax = unit(WR - EL); u = unit(EL - SH); L0, L = np.linalg.norm(EL - SH), np.linalg.norm(WR - EL); D = HD; g = Grid((.12, -.13, .70), (.66, .20, 1.58), .0050)
    f = U(.02, g.cone(SH, EL, .058, .043), g.ball(tuple(SH + u * .035 + V3((.012, 0, .012))), .070), g.cone(tuple(SH + u * .10 + V3((-.004, .020, 0))), tuple(SH + u * .22 + V3((0, .016, 0))), .044, .034), g.cone(tuple(SH + u * .09 + V3((.004, -.024, 0))), tuple(SH + u * .22 + V3((.004, -.014, 0))), .042, .034))
    f = U(.012, f, g.cone(EL, WR, .045, .031), g.cone(tuple(EL + ax * .03 + V3((.010, .008, 0))), tuple(EL + ax * .16), .046, .032), g.cone(tuple(EL + ax * .04 + V3((-.004, -.018, 0))), tuple(EL + ax * .18), .036, .026), g.ball(tuple(EL + V3((.014, -.026, 0))), .030))
    k = .74; h = hand(g, WR + D * .002, D, HS, k, .95, .012, True); d, s, n = hand_axes(D, HS); P = lambda t, a=0, b=0: tuple(WR + D * .002 + (d * t + s * a + n * b) * k)
    for o, l, r in ((.070, .150, .0265), (.024, .172, .0275), (-.023, .162, .0265), (-.068, .130, .0235)): h = U(.004, h, g.cone(P(.135 + l * .92, o * 1.05, -.020), P(.135 + l + .058, o * 1.0, -.050), r * k * .66, .0016))
    h = U(.004, h, g.cone(P(.190, .140, -.054), P(.252, .138, -.076), .021 * k * .85, .0016)); f = U(.014, f, h, g.cone(tuple(WR - ax * .03), tuple(WR + D * .03), .031, .031))
    e1 = unit(np.cross(u, (0, 1, 0))); e2 = np.cross(u, e1); a1 = unit(np.cross(ax, (0, 1, 0))); a2 = np.cross(ax, a1); ob = shape('ArmR', g, f, mat('arm_paint', 'ffffff'), 7000); me = ob.data
    Q = np.array([v.co for v in me.vertices]); q = (Q - SH) @ u; an = np.arctan2((Q - SH) @ e2, (Q - SH) @ e1); low = np.clip(((Q - EL) @ unit(u + ax)) / .02 + 1, 0, 1)
    edge = L0 * .47 + .030 * np.sin(3 * an + .7) + .020 * np.sin(5 * an + 2.1) + .012 * np.sin(9 * an); t = np.maximum(np.clip((q - edge) / .050, 0, 1), low); lin = lambda x: np.array([((int(x[i:i+2], 16) / 255 + .055) / 1.055)**2.4 for i in (0, 2, 4)])
    keys = [lin('dba47e'), lin('a8705f'), lin('5a3547'), lin('292132')]; col = np.stack([np.interp(t, [0, .30, .62, 1], [c[i] for c in keys]) for i in range(3)], 1); ca = me.color_attributes['Color']; old = np.empty(len(ca.data) * 4); ca.data.foreach_get('color', old); old = old.reshape(-1, 4); old[:, :3] *= col; ca.data.foreach_set('color', old.ravel())
    VEIN = mat('glow_vein', 'a64dff', True)
    def on(s_, a):                                                                  # s_: metres down the arm from the shoulder; a: round it, 0 outside, 90 behind or in front
        c, x, y = (SH + u * s_, e1, e2) if s_ < L0 else (EL + ax * (s_ - L0), a1, a2); a = math.radians(a); return c + (x * math.cos(a) + y * math.sin(a)) * .062
    end = L0 + L; V = [([(.135, 20), (.20, 34), (.27, 12), (.335, 30), (.41, 8), (.48, 24), (end - .01, 12)], .0095), ([(.165, 100), (.22, 84), (.29, 104), (.36, 82), (.43, 98), (end - .01, 74)], .0085), ([(.150, -62), (.215, -44), (.285, -66), (.35, -46), (.43, -60), (end - .01, -40)], .0085), ([(.175, 176), (.25, 158), (.32, 178), (.40, 160), (.49, 172)], .0075),
        ([(.27, 12), (.31, -10), (.355, -28), (.38, -50)], .0060), ([(.335, 30), (.375, 52), (.405, 78)], .0060), ([(.41, 8), (.445, -16), (.475, -44)], .0055), ([(.20, 34), (.228, 58), (.26, 88)], .0055), ([(.20, 34), (.17, 48), (.140, 46)], .0050), ([(.215, -44), (.18, -30), (.150, -22)], .0050)]
    for i, (p, w) in enumerate(V): stroke(f'Vein{i}R', g, f, [on(a, b) for a, b in p], w, VEIN, .0014, 34 if i < 4 else 14, 2, .15)
    for i, (o, l) in enumerate(((.070, .150), (.024, .172), (-.023, .162), (-.068, .130))): stroke(f'Vein1{i}R', g, f, [tuple(EL + ax * (L - .045) + (a1 * math.cos(math.radians(22)) + a2 * math.sin(math.radians(22))) * .055), P(-.005, o * .18, .05), P(.055, o * .55, .05), P(.115, o * .95 + .006, .045), P(.135 + l * .30, o * 1.06, .035)], .0058, VEIN, .0014, 18, 2, .15)
    for o in [o for o in bpy.data.objects if o.name.endswith('R')]: mirror(o, o.name[:-1] + 'L')
def legs():
    g = Grid((-.25, -.16, .06), (.25, .17, 1.02), .0052); hip = I(.02, profile_body(g, [.80, .88, .96, 1.02], [.160, .170, .168, .158], [.100, .106, .108, .104], [-.112, -.116, -.112, -.10], 2.5), .815 - g.z)
    f = U(.03, hip, g.cone((.092, 0, .86), (.128, .012, .52), .086, .053, True)); f = U(.02, f, g.cone((.128, .012, .52), (.146, -.020, .10), .053, .034, True), g.ball((.138, -.030, .37), (.049, .055, .100), True), g.ball((.128, .028, .515), (.046, .044, .055), True)); shape('Trousers', g, f, BLK, 3600)
    def at(z): t = (.86 - z) / .34 if z > .52 else (.52 - z) / .42; a, b = ((.092, 0), (.128, .012)) if z > .52 else ((.128, .012), (.146, -.020)); return a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
    for m, n in ((1, 'R'), (-1, 'L')):
        winds('Thigh' + n, g, f, [(m * at(z)[0], at(z)[1], z) for z in (.692, .650, .608)], .070, [(.16 * m, .05), (-.20 * m, .02), (.14 * m, -.04)], .054, WRAP)
        winds('Shin' + n, g, f, [(m * at(z)[0], at(z)[1] - .012, z) for z in (.415, .365, .312, .258, .204, .156)], .062, [(.20 * m, .06), (-.26 * m, 0), (.24 * m, .05), (-.22 * m, -.05), (.22 * m, .04), (-.12 * m, 0)], .074, WRAP)
    g = Grid((.06, -.12, -.004), (.27, .21, .20), .0046); r = rot(0, 0, -11); foot = U(.03, g.box((.172, .036, .036), (.041, .098, .034), .030, r), g.cone((.182, .098, .030), (.192, .150, .022), .038, .025), g.ball((.150, -.018, .070), (.042, .048, .046)), g.cone((.146, -.020, .18), (.148, -.020, .07), .038, .040)); foot = I(.003, foot, -g.z)
    q = (g.y - .02) - .3 * (g.z - .05); s_ = I(.003, foot - .008, -(foot + .004), np.abs(q) - .030, .012 - g.z)
    for s, n in ((1, 'R'), (-1, 'L')):
        for nm, h, m, t in (('Shoe', foot, BOOT, 1800), ('ShoeWrap', s_, WRAP, 600)):
            o = shape(nm + n, g, h, m, t)
            if s < 0: o.scale.x = -1
def head():
    obs, _, _ = face.head(SKIN, BLK, BLK, nose=.2)
    for o in obs[1:]: bpy.data.objects.remove(o)
    for v in obs[0].data.vertices: v.co.y = min(v.co.y, .074 - .9 * max(0, .03 - v.co.z)) if v.co.z < .20 else v.co.y
    place(obs[:1], K, CHIN); mk = []
    # the mask: a few big pieces of mirror, set like a cut stone, no two alike
    O = [(0, .232), (.050, .214), (.079, .158), (.076, .092), (.046, .030), (.002, -.014), (-.044, .026), (-.075, .086), (-.080, .152), (-.052, .212)]; y0 = lambda x, z: .106 - 5.2 * x * x - 1.6 * (z - .11)**2
    I_ = [(.006, .178), (.043, .128), (.012, .048), (-.036, .112)]; Y = [.137, .134, .137, .139]; V = [(x, y0(x, z), z) for x, z in O] + [(x, y, z) for (x, z), y in zip(I_, Y)] + [(x * .97, .038, z * .97 + .003) for x, z in O]; A, B, C, D_ = 10, 11, 12, 13
    Q = [((A, B, D_), None), ((D_, B, C), 1), ((0, 1, A), 2), ((1, B, A), 0), ((1, 2, B), 3), ((2, 3, B), 1), ((3, 4, B), 4), ((4, C, B), 2), ((4, 5, C), 0), ((5, 6, C), 3), ((6, D_, C), 2), ((6, 7, D_), 1), ((7, 8, D_), 4), ((8, 9, D_), 0), ((9, A, D_), 3), ((9, 0, A), 1)]
    side = [((i, (i + 1) % 10, 14 + (i + 1) % 10, 14 + i), 3) for i in range(10)]; pts = [V3(p) for p in V]; mid = V3((0, .05, .11))
    for n_, (q, m) in enumerate(Q + side):                                       # every piece on its own, so each keeps its flat tone
        nn = np.cross(pts[q[1]] - pts[q[0]], pts[q[2]] - pts[q[0]]); q = q if nn @ (np.mean([pts[i] for i in q], 0) - mid) > 0 else q[::-1]
        me = bpy.data.meshes.new(f'Mask{n_}'); me.from_pydata([V[i] for i in q], [], [tuple(range(len(q)))]); me.materials.append(SHINE if m is None else TONES[m]); ob = bpy.data.objects.new(f'Mask{n_}', me); bpy.context.collection.objects.link(ob); mk.append(ob)
    g = Grid((-.110, -.130, .015), (.110, .135, .290), .0032); skull = U(.03, g.ball((0, .008, .165), (.0880, .108, .1020)), g.ball((0, -.034, .110), (.072, .066, .088)))
    line = smooth(g.z, [.030, .070, .100, .150, .190, .215, .26], [-.040, -.018, .012, .034, .060, .092, .13]); mk.append(shape('Hair', g, I(.004, skull, g.y - line, .034 - g.z), HAIR, 2200))
    # soft broad locks: all grow from the crown and lie down over the head, a few hang over the edge of the mask
    crown = V3((-.018, -.030, .272)); c0 = V3((0, .004, .165)); SOFT = (.50, .86, 1, 1, .88, .60, .05)
    def lay(az, z_end, w, out=.010, bend=0.0, mt=HAIR, free=.012, k=5):
        """one lock from the crown to height z_end on the side az (0: front, 90: his right)"""
        a = math.radians(az); d1 = V3((math.sin(a), math.cos(a), 0)); P_ = []
        for t in np.linspace(0, 1, k):
            aa = a + bend * math.sin(math.pi * t); el = math.asin(np.clip((z_end - .165) / .106, -1, 1)); e = math.radians(80) * (1 - t) + el * t; d = V3((math.sin(aa) * math.cos(e), math.cos(aa) * math.cos(e), math.sin(e))); p = c0 + d * V3((.0885, .112, .106)) + V3((-.012, -.014, 0)) * (1 - t) + d * (out + free * max(0, t - .75) * 4); P_.append(p)
        if z_end < .10: P_[-1] = P_[-1] + V3((0, 0, -.012))
        n_ = unit(P_[2] - c0); return lock(f'Lock{len(mk)}', P_, w, .0115, np.cross(P_[3] - P_[1], n_), mt, SOFT, 11)
    for q in ((180, .050, .036), (150, .056, .036), (210, .052, .036), (122, .070, .035), (238, .066, .035), (100, .096, .031), (262, .092, .031), (166, .110, .038, .016), (196, .118, .038, .016), (136, .125, .036, .016), (226, .128, .036, .016), (250, .150, .034, .015), (108, .150, .034, .015)): mk.append(lay(*q))
    for q in ((78, .100, .025, .009, .10, HAIR, .004), (-78, .094, .025, .009, -.10, HAIR, .004), (58, .150, .028, .011, .20, HAIR, .006), (-64, .138, .028, .011, -.05, HAIR, .006), (38, .172, .031, .015, .45, HAIR, .010), (14, .160, .032, .020, .60, HAIR, .010), (-12, .180, .032, .018, .60, HAIR, .012), (-40, .160, .029, .016, .40, HAIR, .010), (92, .170, .036, .015, .1, HAIR, .004), (-94, .172, .036, .015, -.1, HAIR, .004)): mk.append(lay(*q))
    for q in ((22, .200, .013, .0225, .55, HAIRL, .004), (-22, .212, .012, .0215, .55, HAIRL, .004), (112, .180, .012, .0195, .1, HAIRL, 0), (200, .170, .012, .0205, 0, HAIRL, 0)): mk.append(lay(*q))
    place(mk, K, CHIN)
finish('reva', dict(body=body, strip=strip, hands=hands, legs=legs, head=head))
