"""The creature: two people grown into one body, measured off concepts/round-10/buddy-creature-sheet.jpg. It stands on its own ground here
(775 px a metre in the sheet); how it hangs on him is a pose. x: its right, y: forward, z: up."""
import sys, os, copy; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
src = open(os.path.join(HERE, 'anka.py')).read().split("finish('anka'")[0]; exec(compile(src, 'anka', 'exec'))
shape = shape_
FL = mat('flesh', 'ffffff'); NAIL = mat('nail', 'e9dec0'); BONE = mat('quill', 'eee3c2'); BONED = mat('quill_dark', 'b9a27f'); WHITE = mat('eye', 'eef0ea'); DARKM = mat('maw', '2a1420'); TONGUE = mat('tongue', 'b4524f'); TOOTH = mat('tooth', 'ece0c4'); GUM = mat('gum', '8e3a40')
NAVY = mat('cloth_navy', '3a4156'); SLATE = mat('cloth_slate', '4b4f63'); UMBER = mat('cloth_umber', '65535a'); UNDER = mat('under', '2b2f3d')
hexl = lambda h: np.array([((int(h[i:i+2], 16) / 255 + .055) / 1.055)**2.4 for i in (0, 2, 4)])
TEAL, DEEP, LITE, CORAL, RAW, LILAC, MURK = [hexl(h) for h in ('5f868c', '486579', '7aa09c', 'b2706a', '96484b', 'a08c9b', '575470')]
def P2(a, b, t): return V3(a) * (1 - t) + V3(b) * t
R_ = dict(sh=V3((.128, .062, .432)), el=V3((.205, .020, .240)), wr=V3((.176, .172, .062)), d=(.02, .97, -.22), s=(-.97, .05, .2))
L_ = dict(sh=V3((-.128, .062, .432)), el=V3((-.246, .066, .282)), wr=V3((-.098, .186, .188)), d=(.22, .42, -.88), s=(.80, .42, .40))
HIP, KNEE, ANK, TOE = V3((.092, -.205, .372)), V3((.130, -.112, .205)), V3((.122, -.270, .134)), V3((.140, -.165, .030))
TOPY = [-.300, -.284, -.219, -.142, -.050, .040, .130, .194]; TOPZ = [.300, .348, .490, .555, .587, .587, .555, .510]
def spine(y): return float(np.interp(y, TOPY, TOPZ))
def paint(ob, fn):
    """fn(P, N) gives a linear colour for every point; kept on top of the painted folds"""
    me = ob.data; n = len(me.vertices); P = np.empty(n * 3); me.vertices.foreach_get('co', P); P = P.reshape(-1, 3); N = np.empty(n * 3); me.vertex_normals.foreach_get('vector', N); N = N.reshape(-1, 3)
    ca = me.color_attributes['Color']; c = np.empty(n * 4); ca.data.foreach_get('color', c); c = c.reshape(-1, 4); c[:, :3] = np.clip(c[:, :3], .55, 1.15) * fn(P, N); ca.data.foreach_set('color', c.ravel()); return ob
def mix(a, b, t): t = np.clip(t, 0, 1)[:, None]; return a * (1 - t) + b * t
def step_(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def hide(P, N):
    """teal above, raw below, the seam along its back red"""
    c = np.repeat(TEAL[None], len(P), 0); c = mix(c, LITE, step_(.55, .95, N[:, 2]) * .6); c = mix(c, DEEP, step_(.42, .20, P[:, 2]) * .8)
    belly = step_(-.235, -.17, P[:, 1]) * step_(-.25, -.80, N[:, 2]) * step_(.16, .24, P[:, 2]) * step_(.21, .13, np.abs(P[:, 0])); c = mix(c, CORAL, belly)
    top = np.interp(P[:, 1], TOPY, TOPZ); seam_ = np.exp(-((P[:, 0] - .004) / .0135)**2) * step_(.05, .012, top - P[:, 2]) * step_(-.262, -.235, P[:, 1]); return mix(c, CORAL, seam_ * 1.1)
def limb(P, N, a, b, wr, hand_):
    c = np.repeat(TEAL[None], len(P), 0); d = unit(V3(wr) - V3(b)); t = (P - V3(b)) @ d / np.linalg.norm(V3(wr) - V3(b)); up = step_(1.2, .2, np.linalg.norm(P - V3(a), axis=1) / np.linalg.norm(V3(b) - V3(a)))
    c = mix(c, LITE, step_(.5, .95, N[:, 2]) * .5); c = mix(c, DEEP, step_(-.2, 1.0, t) * .35); inner = step_(.25, .85, -np.sign(a[0]) * N[:, 0]) * up; c = mix(c, CORAL, inner * .85); return mix(c, LILAC, step_(.80, 1.12, t) * hand_)
# ---------------------------------------------------------------- body
def trunk(g):
    f = U(.10, g.ball((0, .058, .432), (.128, .170, .150)), g.ball((0, -.070, .438), (.112, .160, .132)), g.ball((0, -.195, .395), (.128, .115, .128)))
    f = U(.07, f, g.ball((.105, .062, .440), (.062, .070, .074), True)); f = U(.06, f, g.cone((0, .090, .440), (0, .140, .425), .098, .080)); f = U(.09, f, g.ball((0, -.262, .365), (.112, .070, .088)))
    top = np.interp(g.y, TOPY, TOPZ); r = np.exp(-(g.x / .020)**2) * np.clip(1 - (top - g.z) / .07, 0, 1); f = f - .010 * r                                                                                                # the ridge the quills grow from
    ribs = np.sin((g.y + .16 * (g.z - .4)) / .0165) * np.exp(-((g.z - .43) / .085)**2) * step_(.055, .095, g.ax) * step_(-.17, -.10, g.y) * step_(.10, .02, g.y); f = f + .0040 * ribs
    skin_ = np.sin((np.abs(g.y - .165) + .25 * g.ax) / .0072) * np.exp(-((g.y - .165) / .035)**2) * step_(.52, .46, g.z); return f + .0026 * skin_                                                                                    # loose folds at the neck
def body():
    CAVITY[0] = .9; g = Grid((-.215, -.390, .235), (.215, .290, .640), .0058); f = trunk(g); paint(shape('Trunk', g, f, FL, 7500), hide)
# ---------------------------------------------------------------- limbs
def claws(tips, dirs, r, long, n):
    for i, (p, d) in enumerate(zip(tips, dirs)): d = unit(d); claw(f'Nail{n}{i}', [p - d * r * .9, p + d * long * .5, p + d * long + V3((0, 0, -long * .28))], r, NAIL, 7)
def foreleg(q, n, k):
    sh, el, wr = q['sh'], q['el'], q['wr']; d, s, nn = hand_axes(q['d'], q['s']); s2 = s; far = wr + d * .19 * k; lo = np.minimum.reduce([sh, el, wr, far]) - .075; hi = np.maximum.reduce([sh, el, wr, far]) + .075; lo[2] = max(lo[2], -.012); g = Grid(lo, hi, .0044)
    f = U(.035, g.cone(sh, P2(sh, el, .42), .056, .045), g.cone(P2(sh, el, .38), el, .046, .033)); f = U(.012, f, g.ball(el, .0335)); f = U(.022, f, g.cone(el, P2(el, wr, .32), .031, .0365), g.cone(P2(el, wr, .3), wr, .0365, .0225))
    tips, dirs = [], []; P = lambda t, a=0, b=0: wr + (d * t + s * a + nn * b) * k; up = nn if nn[2] > 0 else -nn
    h = U(.022, g.cone(P(.0), P(.045), .024, .026), g.cone(P(.030, .030), P(.080, .038), .021, .018), g.cone(P(.030, -.028), P(.080, -.034), .020, .017), g.cone(P(.03), P(.082), .022, .019)); drop = V3((0, 0, -1)) if n == 'R' else V3((0, .25, -1))
    for a0, a1, L in ((.040, .072, .088), (.014, .024, .104), (-.014, -.026, .100), (-.040, -.072, .080)):
        b0, b3 = P(.080, a0), P(.080 + L, a1); arch = up * .020 * k if n == 'R' else -V3(up) * 0 + s * 0 + d * 0; b1, b2 = P2(b0, b3, .38) + arch, P2(b0, b3, .72) + arch * .55; h = U(.006, h, g.cone(b0, b1, .0125, .0110), g.cone(b1, b2, .0112, .0095), g.cone(b2, b3, .0095, .0080)); h = U(.006, h, g.ball(b1, .0122)); tips.append(b3); dirs.append(b3 - b2)
    t0, t1, t2 = P(.020, .024), P(.060, .080), P(.098, .100); h = U(.010, h, g.cone(t0, t1, .0165, .0125), g.cone(t1, t2, .0125, .0090)); tips.append(t2); dirs.append(t2 - t1)
    CAVITY[0] = 1.0; o = shape('Arm' + n, g, blur(U(.012, f, h), 1), FL, 6400); paint(o, lambda P_, N_: limb(P_, N_, sh, el, wr, 1.0)); claws(tips, dirs, .0072, .022, n)
def armR(): foreleg(R_, 'R', 1.0)
def armL(): foreleg(L_, 'L', .92)
def hindlegs():
    CAVITY[0] = 1.0; g = Grid((.010, -.345, -.006), (.235, .010, .480), .0048); f = U(.03, g.ball(HIP, (.066, .090, .096)), g.cone(HIP, P2(HIP, KNEE, .55), .084, .066), g.cone(P2(HIP, KNEE, .5), KNEE, .066, .046)); f = U(.020, f, g.cone(KNEE + V3((0, -.004, -.004)), P2(KNEE, ANK, .55), .044, .034), g.cone(P2(KNEE, ANK, .5), ANK, .035, .030)); f = U(.014, f, g.cone(ANK, ANK + V3((.004, .035, -.055)), .031, .028), g.cone(ANK + V3((.004, .035, -.055)), TOE + V3((0, -.02, 0)), .030, .027))
    tips, dirs = [], []
    for x, y in ((.044, .030), (.004, .046), (-.036, .030)): e = TOE + V3((x, y, -.012)); m_ = TOE + V3((x * .7, y * .35, .012)); f = U(.010, f, g.cone(TOE + V3((x * .35, -.03, .002)), m_, .020, .0175), g.cone(m_, e, .0175, .0130)); tips.append(e); dirs.append(e - m_)
    f = I(.004, f, .002 - g.z); o = shape('LegR', g, f, FL, 3400)
    paint(o, lambda P_, N_: mix(mix(np.repeat(DEEP[None], len(P_), 0), TEAL, step_(.20, .36, P_[:, 2])), MURK, step_(.15, .04, P_[:, 2]))); old = set(bpy.data.objects); claws(tips, dirs, .0088, .026, 'FR'); mirror(o, 'LegL')
    for c in set(bpy.data.objects) - old - {bpy.data.objects['LegL']}: mirror(c, c.name.replace('FR', 'FL'))
# ---------------------------------------------------------------- quills
QUILLS = [(-.246, .046), (-.232, .062), (-.214, .080), (-.186, .100), (-.158, .122), (-.128, .142), (-.098, .162), (-.066, .150), (-.034, .158), (.000, .126), (.034, .130), (.066, .092), (.096, .098), (.122, .066), (.146, .052), (.166, .032)]
def quills():
    R = np.random.RandomState(4); g = Grid((-.05, -.390, .30), (.05, .290, .640), .0058); f = trunk(g)
    for i, (y, L) in enumerate(QUILLS):
        z = spine(y); dy = (spine(y + .02) - spine(y - .02)) / .04; n = unit(V3((0, -dy, 1))); t = unit(V3((0, 1, dy))); lean = -.55 + .75 * (i / 17) ; x = .004 + (R.rand() - .5) * .012; side = V3(((R.rand() - .35) * .22, 0, 0)); d = unit(n + t * (lean * .55 - .25) + side); p = hug(g, f, (x, y, z + .004), .002); r = .0068 + L * .030
        claw(f'Quill{i}', [p - d * .022, p + d * L * .45, p + d * L * .80 - t * L * .06, p + d * L - t * L * .16], r, BONE, 8); lathe(f'QuillRoot{i}', [(r * 1.65, -.010), (r * 1.40, .001), (r * 1.10, .005), (r * .9, .006)], mat('root', 'a9665f'), along(p, p + d), 12)
# ---------------------------------------------------------------- heads
HK = .80; HR = dict(c=(.0425, .1900, .3080), yaw=4, tilt=-7, roll=3); HL = dict(c=(-.0455, .1960, .2990), yaw=-5, tilt=-9, roll=-5)
def local(g, h):
    """the same grid seen from one head: chin at 0, face forward, in the head's own size"""
    R = rot(h['tilt'], h['roll'], -h['yaw']); q = [g.x - h['c'][0], g.y - h['c'][1] , g.z - h['c'][2]]; l = copy.copy(g); l.x, l.y, l.z = [sum(q[i] * R[i][j] for i in range(3)) / HK for j in range(3)]; l.ax = np.abs(l.x); l.step = g.step / HK; return l
def face(l, eye_, gape):
    """one gaunt bald head. eye_: which side still has an eye (+1 or -1)"""
    zs = [-.004, .003, .008, .014, .022, .032, .044, .060, .080, .104, .130, .160, .190, .218, .243]
    wide = [.018, .0280, .0350, .0420, .0475, .0525, .0560, .0600, .0660, .0710, .0745, .0770, .0745, .0640, .034]; front = [.080, .0985, .1040, .1060, .1050, .1035, .1060, .1070, .1060, .1050, .1090, .1120, .1050, .0850, .046]; back = [.055, .0400, .0300, .0220, .0140, .0050, -.006, -.024, -.046, -.066, -.080, -.090, -.090, -.076, -.044]
    base = I(.010, profile_body(l, zs, wide, front, back, 2.3), -.0005 - l.z + .22 * np.clip(.060 - l.y, 0, .1), l.z - .205); base = U(.030, base, l.ball((0, .008, .158), (.0770, .1020, .0980))); f = U(.014, base, l.ball((.0480, .0740, .0900), (.0180, .0220, .0120), True)); f = U(.014, f, l.cone((.050, .046, .030), (.058, .008, .060), .0100, .0110, True))
    f = cut(.018, f, l.ball((.0600, .0800, .0590), (.0165, .0230, .0230), True, rot(0, -14, 0))); f = cut(.012, f, l.ball((.0360, .1100, .1200), (.0235, .0190, .0150), True)); f = U(.010, f, l.cone((.010, .0980, .1410), (.050, .0800, .1450), .0095, .0080, True)); f = U(.003, f, l.ball((eye_ * .0360, .0760, .1200), (.0210, .0220, .0200)))
    f = U(.010, f, l.ball((0, .0940, .0150), (.0200, .0150, .0140))); f = U(.008, f, l.cone((0, .1010, .1290), (0, .1190, .0830), .0075, .0085), l.ball((0, .1180, .0780), (.0098, .0120, .0095)), l.ball((.0105, .1070, .0765), (.0070, .0120, .0072), True)); f = cut(.0025, f, l.ball((.0075, .1120, .0690), (.0045, .0070, .0030), True))
    f = U(.006, f, l.cone((0, .1040, .0560), (.034, .0810, .0510), .0062, .0046, True), l.cone((0, .1015, .0400), (.031, .0820, .0430), .0072, .0050, True))
    ear = l.ball((.0775, -.010, .108), (.0085, .0170, .0270), True, rot(-10, 0, -20)); ear = cut(.004, ear, l.ball((.0855, -.006, .110), (.006, .010, .017), True)); f = U(.006, f, ear)
    line_ = .0478 - .22 * np.clip(l.ax - .016, 0, .1) + .0010 * np.cos(l.x / .010); slit = I(.0015, np.abs(l.z - line_) - (.0020 + gape * np.clip(1 - l.ax / .040, 0, 1)), l.ax - .0375, .030 - l.y); maw = U(.002, slit, l.ball((0, .066, .0480), (.0300, .0330, .0150 + gape))); return cut(.0025, f, maw), maw
CLEFT = lambda g: g.x + .0020 - .0035 * np.sin((g.z - .30) / .021) - .0015 * np.sin(g.z / .008)
def heads_field(g):
    a, ma = face(local(g, HR), 1, .0060); b, mb = face(local(g, HL), -1, .0014); a, b = a * HK, b * HK; f = U(.016, a, b, g.ball((-.002, .228, .402), (.030, .040, .092))); c = CLEFT(g)
    split = np.maximum(np.abs(c) - .0050 - .006 * np.exp(-((g.z - .398) / .020)**2), .2360 - g.y - .05 * np.clip(g.z - .45, 0, .1)); split = np.maximum(split, .338 - g.z); f = cut(.006, f, split); hole = g.ball((-.002, .268, .397), (.017, .034, .0125)); f = cut(.004, f, hole)
    f = U(.030, f, U(.03, g.cone((.034, .185, .425), (.040, .080, .440), .066, .080), g.cone((-.040, .185, .420), (-.040, .080, .440), .066, .080))); return f, c, a, b, ma * HK, mb * HK
STR = [(.452, -.013, .015, .0036), (.437, .014, -.012, .0044), (.424, -.012, .014, .0034), (.412, .016, -.010, .0036), (.385, -.017, .014, .0040), (.374, .013, -.016, .0034), (.362, -.012, .013, .0042), (.350, .012, -.012, .0036)]
def heads():
    CAVITY[0] = .9; g = Grid((-.150, .060, .272), (.146, .335, .528), .0034); f, c, a, b, ma, mb = heads_field(g)
    for z, dx, dz, r in STR:                                                                                                       # what holds the two faces together
        y = max(reach(g, f, .020 * np.sign(dx), z) or .25, reach(g, f, -.020 * np.sign(dx), z) or .25) - .004; f = U(.008, f, g.cone((.019, y, z + dz * .5), (0, y - .004, z), r, r * .55), g.cone((0, y - .004, z), (-.021, y, z - dz * .5), r * .55, r))
    o = shape('Heads', g, f, FL, 15000)
    def col(P, N):
        k = np.repeat(TEAL[None], len(P), 0); k = mix(k, LITE, step_(.35, .9, N[:, 2]) * .7); k = mix(k, DEEP, step_(.345, .300, P[:, 2]) * .7); cc = np.abs(sample(g, c.astype(F), P)); k = mix(k, CORAL, step_(.026, .010, cc) * step_(.215, .250, P[:, 1]) * step_(.52, .48, P[:, 2])); k = mix(k, RAW, step_(.0062, .0030, cc) * step_(.245, .235, P[:, 1]) * .8)
        m = np.minimum(sample(g, ma.astype(F), P), sample(g, mb.astype(F), P)); k = mix(k, CORAL * .8, step_(.0060, .0015, m)); k = mix(k, hexl('3a1722'), step_(.0012, -.0006, m)); h = np.linalg.norm((P - V3((-.002, .268, .397))) / V3((.0215, .060, .0165)), axis=1); k = mix(k, hexl('2a1019'), step_(1.05, .80, np.hypot((P[:, 0] + .002) / .0205, (P[:, 2] - .397) / .0160)) * step_(.272, .262, P[:, 1]) * step_(.17, .19, P[:, 1])); return mix(k, CORAL, step_(-.45, -.95, N[:, 2]) * step_(.24, .20, P[:, 1]) * .8)
    paint(o, col)
    # the eyes that are left: the right one wide open and white, the left one half shut
    for n, h, sd, low, high in (('R', HR, 1, .0088, .0092), ('L', HL, -1, .0056, .0010)):
        R = rot(h['tilt'], h['roll'], -h['yaw']); W = lambda q: V3(h['c']) + R @ (V3(q) * HK); l = Grid(W((sd * .036, .09, .12)) - .036, W((sd * .036, .09, .12)) + .036, .0014); ll = local(l, h); q, _ = face(ll, sd, .001); q = q * HK; e = lambda pts: outline(ll.x * sd, ll.z, pts, 2)
        cz = .1200; lid = e([(.012, cz - .001), (.018, cz + high + .005), (.036, cz + high + .009), (.055, cz + high + .004), (.0615, cz - .002), (.052, cz - low - .004), (.036, cz - low - .007), (.020, cz - low - .003)]) * HK; wh = e([(.0165, cz - .001), (.0220, cz + high * .75), (.036, cz + high + .002), (.0500, cz + high * .72), (.0565, cz - .001), (.0490, cz - low * .8), (.036, cz - low - .001), (.0230, cz - low * .8)]) * HK
        o = shape('Lid' + n, l, I(.0006, q - .0005, -q - .003, lid), mat('lid', '2c3a4c'), 500); shape('White' + n, l, I(.0006, q - .0014, -q - .003, wh), WHITE if sd > 0 else mat('eye_dull', '8ea3a6'), 400)
        if sd > 0: shape('Pupil' + n, l, I(.0004, q - .0019, -q - .003, e([(.0385 + .0030 * math.cos(t), cz + .0012 + .0030 * math.sin(t)) for t in np.linspace(0, 6.283, 13)[:-1]]) * HK), mat('pupil', '5e7076'), 120)
def teeth():
    for n, h, big in (('R', HR, 1.0), ('L', HL, .85)):
        R = rot(h['tilt'], h['roll'], -h['yaw']); W = lambda q: V3(h['c']) + R @ (V3(q) * HK); D = lambda v: R @ V3(v)
        for up in (1, -1):
            for i in range(9):
                a = (i - 4) / 4; x = a * .0245; y = .0935 - .0185 * a * a - (.002 if up < 0 else 0); z = .0475 + up * .0062; L = (.0085 + .0030 * ((i * 7) % 3 == 0)) * big; M = along(W((x, y, z + up * .001)), W((x, y, z)) + D((0, .10 * up, -up)) * .01)
                lathe(f'Tooth{n}{"U" if up > 0 else "D"}{i}', [(.0024, -.002), (.0025, .001), (.0017, L * HK * .55), (0, L * HK)], TOOTH, M, 6)
        g = Grid(W((0, .06, .042)) - .035, W((0, .06, .042)) + .035, .0028); l = local(g, h); shape('Tongue' + n, g, l.ball((0, .064, .0370), (.0150, .0260, .0060)) * HK, TONGUE, 260)
finish('buddy', dict(body=body, armR=armR, armL=armL, hindlegs=hindlegs, quills=quills, heads=heads, teeth=teeth))
