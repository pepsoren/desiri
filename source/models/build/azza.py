"""Azza: version A of concepts/round-7/azza-pick.png, in the game's own shapes. x: her right, y: forward, z: up. The staff is azza_staff.py"""
import sys, os; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from kit import *
from azza_face import visage, blade
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
M_ = mat('copper', 'a5655c'); MD = mat('copper_dark', '6e3d40'); ML = mat('copper_light', 'd29a86'); CL = mat('cloth', '26232c'); WINE = mat('wine', '6a2142'); WIND = mat('wine_dark', '4a1833')
IR = mat('iron', '474a56'); HOT = mat('glow_hot', 'fff1c9', True); HAIR = mat('hair', '1d1a22'); HAIRL = mat('hair_light', '3b3546')
T = Matrix.Translation; D_ = lambda *s: Matrix.Diagonal((*s, 1)); CHIN = (0, .004, 1.632); O = V3((0, 0, 0))
SH, EL, WR = V3((.166, -.012, 1.470)), V3((.335, -.035, 1.232)), V3((.440, .058, 1.012)); HS = (-.35, .92, 0); HD = unit(V3((.10, .12, -.98)) * .5 + unit(WR - EL) * .5)
def axes(o, d, up):
    z = Vector(d).normalized(); y = Vector(up); y = (y - z * y.dot(z)).normalized(); x = y.cross(z); return Matrix(((x.x, y.x, z.x, o[0]), (x.y, y.y, z.y, o[1]), (x.z, y.z, z.z, o[2]), (0, 0, 0, 1)))
def curl(pts, n=2):
    pts = [Vector(p) for p in pts]
    for _ in range(n): pts = [pts[0]] + [v for a, b in zip(pts, pts[1:]) for v in (a * .75 + b * .25, a * .25 + b * .75)] + [pts[-1]]
    return pts
ZS = [.88, .96, 1.04, 1.12, 1.19, 1.27, 1.35, 1.43, 1.495, 1.54, 1.575, 1.61]
def trunk(g, grow=0):
    f = profile_body(g, ZS, [.176, .180, .158, .124, .110, .121, .142, .162, .166, .124, .068, .048], [.104, .108, .102, .092, .089, .100, .118, .114, .092, .070, .054, .047], [-.122, -.124, -.104, -.082, -.076, -.088, -.102, -.102, -.092, -.074, -.058, -.047], 2.4)
    return U(.035, f, g.ball((.062, .078, 1.392), (.064, .054, .058), True)) - grow
def plate(g, lift, lo, hi, k=.004): return I(k, trunk(g, lift), -(trunk(g, lift) + .012), lo - g.z, g.z - hi)
def body():
    g = Grid((-.24, -.17, .88), (.24, .19, 1.72), .0048); f = U(.02, I(.01, trunk(g), g.z - 1.60), g.cone((0, -.012, 1.52), (0, .006, 1.72), .049, .044)); shape('Under', g, f, CL, 2600)
    g = Grid((-.24, -.18, .98), (.24, .21, 1.60), .0046); a = g.ax
    neck = 1.468 + .62 * np.clip(a - .012, 0, .14); neck = np.where(g.y > 0, neck, 1.525)                    # an open neckline in front, high behind
    arm = a - (.151 - .22 * np.clip(g.z - 1.40, 0, .06) + .55 * np.clip(1.34 - g.z, 0, .3)); low = 1.232 - .42 * np.clip(.075 - a, 0, .075)
    bodice = I(.004, plate(g, .015, low, neck), arm); shape('Bodice', g, bodice, M_, 3800)
    shape('NeckTrim', g, I(.002, trunk(g, .0205), -(trunk(g, .0205) + .012), np.abs(g.z - neck + .006) - .0075, arm, -.02 - g.y), ML, 900)
    shape('Keel', g, I(.002, trunk(g, .0215), -(trunk(g, .0215) + .012), a - .0055 - .05 * np.clip(g.z - 1.38, 0, .1), 1.205 - g.z, g.z - 1.468, .03 - g.y), ML, 420)
    for i in range(4):                                    # plates of the waist, each tucked under the one above, pointed in front
        z = 1.222 - i * .043; c = g.z - z + .42 * np.clip(.075 - a, 0, .075) * (g.y > 0); shape(f'Waist{i}', g, I(.0035, trunk(g, .0135 - .0014 * i), -(trunk(g, .0135) + .013), np.abs(c) - .0195), (MD, M_)[i % 2], 760)
    lathe('Belt', [(1.0, -.020), (1.055, -.017), (1.055, .017), (1.0, .020)], IR, T((0, -.004, 1.030)) @ D_(.172, .118, 1), 40)
    A = axes((0, .116, 1.028), (0, 1, 0), (0, 0, 1)); lathe('Core', [(0, .024), (.024, .024), (.029, .034), (.041, .030), (.046, .0)], ML, A, 8); lathe('CoreHot', [(0, .031), (.0235, .027)], HOT, A, 8)
def scarf():
    g = Grid((-.18, -.17, 1.46), (.18, .17, 1.66), .0046); r = lambda R, z, w, h, tx, ty: (np.sqrt(((np.hypot(g.x, (g.y - .004) * 1.08) - R) / w)**2 + ((g.z - z - tx * g.x - ty * g.y) / h)**2) - 1) * w
    f = U(.008, r(.098, 1.545, .028, .034, .10, -.42), r(.084, 1.566, .028, .030, 0, -.33), r(.079, 1.588, .021, .027, -.10, -.25)); a = np.arctan2(g.x, g.y); f = f + .0016 * np.sin(a * 5 + 1); shape('Scarf', g, f, WINE, 2600)
def pauls():
    U_ = unit(EL - SH)
    for i, (t, r, m) in enumerate(((.070, .064, MD), (.030, .072, M_), (-.012, .076, M_))):                 # three plates over the shoulder, the top one largest
        c = SH + U_ * t + V3((.006, 0, .004)); d = unit(V3((.62, 0, .78)) + U_ * .35 * i * .0); n = 11
        lathe(f'Paul{i}R', [(r * math.sin(a), r * math.cos(a) * .92) for a in np.linspace(0, 1.72, n)] + [(r * .90, -.17 * r)], m, axes(tuple(c), tuple(unit(-U_ * .55 + V3((.55, 0, .62)))), (0, 1, 0)) @ D_(1, 1.02, .90), 26)
    d = unit(-U_ * .55 + V3((.55, 0, .62))); c = SH - U_ * .012 + V3((.006, 0, .004))
    for i, (y, l, w) in enumerate(((-.034, .085, .015), (0, .125, .019), (.034, .085, .015))): blade(f'Spike{i}R', axes(tuple(c + d * .046 + V3((0, y * .9, 0))), tuple(unit(d + V3((.15, y * 9, 0)))), (0, 1, 0)), l, w, .009, M_, ML)
    for o in [o for o in bpy.data.objects if o.name.split('.')[0][:4] in ('Paul', 'Spik')]: mirror(o, o.name.replace('R', 'L'))
def hands():
    g = Grid((.08, -.13, .76), (.58, .19, 1.56), .0048); ax = unit(WR - EL); u = unit(EL - SH); L = np.linalg.norm(WR - EL); k = .64
    f = U(.02, g.ball(tuple(SH), (.050, .054, .054)), g.cone(SH, EL, .046, .035), g.cone(EL, tuple(EL + ax * .12), .036, .034)); q = (g.x - SH[0]) * u[0] + (g.y - SH[1]) * u[1] + (g.z - SH[2]) * u[2]
    f = f + .0014 * np.sin(q * 150 + 5 * g.y); f = I(.004, f, (g.x - EL[0]) * ax[0] + (g.y - EL[1]) * ax[1] + (g.z - EL[2]) * ax[2] - .10); shape('SleeveR', g, f, CL, 1700)
    a_ = (g.x - EL[0]) * ax[0] + (g.y - EL[1]) * ax[1] + (g.z - EL[2]) * ax[2]; fore = g.cone(tuple(EL + ax * .02), tuple(EL + ax * (L + .004)), .053, .0385)
    out = unit(np.cross(ax, (0, 1, 0))); out = out if out[0] > 0 else -out; s = (g.x - EL[0]) * out[0] + (g.y - EL[1]) * out[1] + (g.z - EL[2]) * out[2]; top = .040 - .75 * np.clip(s, 0, .05)      # drawn out to a point over the elbow
    shape('VamR', g, I(.004, fore, top - a_, a_ - L + .004), M_, 1700); shape('VamTopR', g, I(.002, fore - .0048, np.abs(a_ - top - .010) - .0075), ML, 600); shape('VamEndR', g, I(.002, fore - .0050, np.abs(a_ - L + .012) - .0085), ML, 460)
    h = hand(g, WR + HD * .002, HD, HS, k, .92, .010, True); shape('GloveR', g, U(.012, h, g.cone(tuple(WR - ax * .03), tuple(WR + HD * .02), .026, .026)), IR, 2600)
    d, s_, n = hand_axes(HD, HS); P = lambda t, a=0, b=0: tuple(WR + HD * .002 + (d * t + s_ * a + n * b) * k)
    decal('BackR', g, h, P(.075, 0, .05), tuple(s_), [(-.026, -.022), (.026, -.022), (.030, .010), (0, .034), (-.030, .010)], M_, .0040)
    for o in [o for o in bpy.data.objects if o.name.endswith('R')]: mirror(o, o.name[:-1] + 'L')
def legs():
    g = Grid((-.24, -.17, .10), (.24, .17, 1.02), .0052); hip = I(.02, profile_body(g, [.80, .88, .96, 1.02], [.160, .172, .174, .160], [.096, .102, .106, .102], [-.114, -.120, -.118, -.104], 2.5), .815 - g.z)
    f = U(.03, hip, g.cone((.088, 0, .86), (.106, .010, .50), .082, .048, True)); f = U(.02, f, g.cone((.106, .010, .50), (.116, -.018, .12), .048, .033, True), g.ball((.110, -.026, .37), (.044, .050, .100), True)); shape('Trousers', g, f, CL, 2800)
    g = Grid((.03, -.13, -.004), (.23, .22, .62), .0044); leg = U(.02, g.cone((.106, .010, .50), (.116, -.018, .10), .058, .043), g.ball((.110, -.024, .37), (.054, .060, .105)))
    top = .455 + .9 * np.clip(g.y - .015, 0, .05); shape('GreaveR', g, I(.004, leg, g.z - top, .125 - g.z), M_, 1500); shape('GreaveTopR', g, I(.002, leg - .0048, np.abs(g.z - top + .010) - .0078), ML, 520)
    shape('ShinRidgeR', g, I(.002, leg - .0045, np.abs(g.x - .111 - .02 * (.45 - g.z)) - .0055, .15 - g.z, g.z - .47, .01 - g.y), ML, 260)
    shape('KneeR', g, I(.004, g.ball((.106, .014, .528), (.050, .056, .056)), .024 - g.y, .488 - g.z), MD, 620)
    foot = U(.026, g.box((.121, .030, .050), (.033, .078, .030), .026, rot(0, 0, -7)), g.cone((.127, .090, .036), (.137, .165, .022), .032, .013), g.ball((.116, -.026, .072), (.036, .042, .046)), g.cone((.116, -.020, .20), (.116, -.020, .08), .034, .035)); heel = g.cone((.116, -.046, .0), (.116, -.040, .06), .019, .027); foot = U(.010, I(.003, foot, .012 - .22 * np.clip(.02 - g.y, 0, .1) - g.z), heel); shape('BootR', g, I(.003, foot, -g.z), IR, 1700)
    shape('ToeR', g, I(.003, foot - .0045, .088 - g.y, .020 - g.z), M_, 420)
    for o in [o for o in bpy.data.objects if o.name.endswith('R')]: mirror(o, o.name[:-1] + 'L')
def skirt():
    """two long tails of cloth from the belt, open in front, a shorter dark one under them"""
    g = Grid((-.42, -.36, .20), (.42, .34, 1.06), .0088); t = np.clip((1.03 - g.z) / .80, 0, 1); a = np.arctan2(g.x, g.y); w, d = .180 + .160 * t, .122 + .165 * t; r = np.sqrt((g.x / w)**2 + (g.y / d)**2); f = g.dist((r - 1) * d + t * .013 * np.sin(np.abs(a) * 9))
    hem = .235 + .10 * np.abs(np.sin(a * 3.2 + .5)) + .05 * np.abs(np.sin(a * 7.1)); shape('Tails', g, I(.004, np.abs(f) - .0085, g.z - 1.035, hem - g.z, .018 + .16 * t - g.ax - 2 * np.clip(-g.y, 0, 1)), WINE, 5200)
    for m in (1, -1):                                     # copper leaves over the hips, like the crown
        for i, (an, l) in enumerate(((52, .19), (82, .23), (112, .19))): a = math.radians(an); u = Vector((m * math.sin(a) * .34, math.cos(a) * .34, -1)).normalized(); blade(f'Leaf{i}{"R" if m > 0 else "L"}', axes((m * .186 * math.sin(a), .134 * math.cos(a), 1.034), u, (m * math.sin(a), math.cos(a), .3)), l, .034, .010, *((M_, ML) if m > 0 else (ML, M_)), .42)
def cape():
    z0, z1, wide, back = 1.555, .13, .43, .40; g = Grid((-.54, -.50, .10), (.54, .20, 1.58), .0098); t = np.clip((z0 - g.z) / (z0 - z1), 0, 1); a = np.arctan2(g.x, -g.y); w, b = .112 + (wide - .112) * t**.60, .106 + (back - .106) * t**.72
    r = np.sqrt((g.x / w)**2 + np.where(g.y < 0, g.y / b, g.y / (.6 * w))**2); d = g.dist((r - 1) * np.minimum(w, b) + t * (.015 * np.sin(a * 8 + 2) + .008 * np.sin(a * 17 + g.z * 3)))
    hem = z1 + .17 * (.5 + .5 * np.sin(a * 5.3 + 2)) * (.55 + .45 * np.sin(a * 11.7 + 6)) + .06 * np.abs(((a * 3.1 + 2) % 1) - .5) * 2; half = math.pi - (1.28 + .36 * t)
    shape('Cape', g, I(.004, np.abs(d) - .0088, g.z - z0, hem - g.z, (np.abs(a) - half) * np.maximum(r * np.minimum(w, b), .05)), WINE, 6200)
def head():
    TN = [mat(f'glass{i}', c) for i, c in enumerate(('15121c', '262231', '3b3648', '5b5468', '8c859a'))]
    visage(TN, M_, ML, HOT, ['F0 F1 B1 G', 'F1 T2', '-B2 -E2', '-E4 -C1 -H -J1', '-H -J2', 'E4 C2 J2', 'CC P1 J1'], CHIN)
    g = Grid((-.13, -.15, 1.62), (.13, .13, 1.93), .0044); f = U(.03, g.ball((0, -.004, 1.790), (.094, .112, .112)), g.cone((0, .010, 1.750), (0, .000, 1.680), .070, .050), g.ball((0, -.050, 1.800), (.090, .092, .092))); an = np.arctan2(g.x, g.z - 1.76)
    line = smooth(g.z, [1.62, 1.70, 1.76, 1.80, 1.835, 1.87, 1.93], [-.02, .004, .030, .046, .062, .082, .10]) + .020 * np.exp(-(g.x / .014)**2) * (g.z > 1.8) * -1
    shape('Hair', g, I(.004, f + .0020 * np.sin(an * 16), g.y - line, 1.665 - g.z), HAIR, 2600)
    for m in (1, -1):
        for i, p in enumerate((((.020, .070, 1.880), (.030, .010, 1.905), (.024, -.060, 1.895)), ((.060, .060, 1.850), (.074, .000, 1.862), (.056, -.070, 1.850)))): stroke(f'Sheen{i}{m}', g, f, [(m * x, y, z) for x, y, z in p], .0075, HAIRL, .0012, 16)
    c = Vector((0, .024, 1.795)); at = lambda a, r0=.103: c + Vector((r0 * .93 * math.sin(a), .030 * math.cos(a) - .014 * abs(math.sin(a)), r0 * math.cos(a)))
    tube('Band', [at(a) for a in np.linspace(-1.75, 1.75, 29)], [.004] + [.0078] * 27 + [.004], M_, 8)
    for i, (d, l, w) in enumerate(((-58, .105, .017), (-39, .130, .019), (-20, .160, .021), (0, .205, .024), (20, .160, .021), (39, .130, .019), (58, .105, .017))): a = math.radians(d); u = Vector((math.sin(a), -.22, math.cos(a))).normalized(); blade(f'Ray{i}', axes(at(a) - u * .010, u, (0, 1, .2)), l, w, .009, M_, ML)
def plait():
    """over her right shoulder: three strands laid through one another"""
    P = curl([(.030, -.110, 1.770), (.085, -.085, 1.700), (.112, .010, 1.620), (.100, .112, 1.520), (.086, .160, 1.410), (.082, .150, 1.290), (.086, .142, 1.170), (.084, .150, 1.090)], 3); d = [0]
    for a, b in zip(P, P[1:]): d.append(d[-1] + (b - a).length)
    n = 76; S = [Vector([float(np.interp(s, d, [p[k] for p in P])) for k in range(3)]) for s in np.linspace(0, d[-1], n)]
    for j in range(3):
        Q, R = [], []
        for i, p in enumerate(S):
            tn = (S[min(i + 1, n - 1)] - S[max(i - 1, 0)]).normalized(); x = Vector((.35, 1, .2)).cross(tn).normalized(); y = tn.cross(x); th = i / n * 2 * math.pi * 5.0 + j * 2 * math.pi / 3; e = min(1, .45 + i / n * 3) * (1 if i < n * .90 else 1 - .5 * (i - n * .90) / (n * .10)); Q.append(p + x * (.0155 * math.sin(th)) * e + y * (.0085 * math.sin(2 * th)) * e); R.append(.0152 * e)
        tube(f'Strand{j}', Q, R, HAIR if j else HAIRL, 7)
    i = int(n * .90); lathe('Tie', [(.018, -.018), (.030, -.015), (.030, .015), (.018, .018)], ML, axes(S[i], S[i + 1] - S[i], (1, 0, 0)), 14); e = S[-1]; lock('End', [tuple(S[i]), tuple(e), (.080, .158, 1.035), (.086, .152, .985)], .020, .018, (1, 0, 0), HAIR)
finish('azza', dict(body=body, scarf=scarf, pauls=pauls, hands=hands, legs=legs, skirt=skirt, cape=cape, head=head, plait=plait))
