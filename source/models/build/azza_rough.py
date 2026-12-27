"""Azza the caster, three rough ideas in the game's own shading. blender -b -P build/azza_rough.py -- a|b|c
Her fire is black with a white-hot edge. x: her right, y: forward, z: up."""
import sys, os; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from kit import *
from azza_face import visage, blade
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
K = sys.argv[-1]
MAIN, DARKER, LIGHT, CLOTH, CLOTH2 = {'a': ('a5655c', '6e3d40', 'cf938256'[:6], '26232c', '5c1f3a'), 'b': ('bd9566', '7f5d44', 'e2c59a', '2a2430', '4a3038'), 'c': ('8d8f99', '5f616c', 'b4b6be', '2a2a33', '1b1a21')}[K]
M_, MD, ML, CL, C2 = mat('main', MAIN), mat('main_dark', DARKER), mat('main_light', LIGHT), mat('cloth', CLOTH), mat('cloth2', CLOTH2)
IR = mat('iron_dark', '474a56'); ST = mat('steel_pale', '858a97'); BL = mat('black', '0c0b10'); HOT = mat('glow_hot', 'fff1c9', True); WH = mat('porcelain', 'e9e4da'); HR = mat('hair', '1d1a22')
T = Matrix.Translation; D = lambda *s: Matrix.Diagonal((*s, 1))
def sdf(name, lo, hi, step, fn, mt, tris, M=Matrix()):
    g = Grid(lo, hi, step); o = shape(name, g, fn(g), mt, tris); o.matrix_world = M; return o
def axes(o, d, up):
    z = Vector(d).normalized(); y = Vector(up); y = (y - z * y.dot(z)).normalized(); x = y.cross(z); return Matrix(((x.x, y.x, z.x, o[0]), (x.y, y.y, z.y, o[1]), (x.z, y.z, z.z, o[2]), (0, 0, 0, 1)))
def curl(pts, n=2):
    pts = [Vector(p) for p in pts]
    for _ in range(n): pts = [pts[0]] + [v for a, b in zip(pts, pts[1:]) for v in (a * .75 + b * .25, a * .25 + b * .75)] + [pts[-1]]
    return pts

# ---------- the staff: one for all three, its head differs
SX, SY = .475, .300                                     # where it stands
def flame(c, k):
    """a black flame and the white-hot skin that shows only round its edge"""
    p = [(0, -.052), (.030, -.046), (.054, -.022), (.060, .006), (.050, .040), (.030, .080), (.012, .125), (0, .158)]
    def one(name, M, prof, mt):
        o = lathe(name, prof, mt, M, 16)
        for v in o.data.vertices: w = v.co - Vector(c); t = max(0, (w.z / k + .02) / .18); v.co.x += .030 * k * math.sin(t * 4.2) * t; v.co.y += .016 * k * math.sin(t * 5 + 1) * t
        return o
    for i, (dx, dy, dz, q) in enumerate(((0, 0, 0, 1), (.034, .012, .010, .62), (-.032, -.014, .004, .55))):
        M = T(Vector(c) + Vector((dx, dy, dz)) * k) @ Matrix.Scale(k * q, 4); one(f'Flame{i}', M, p, BL); g_ = .009 / q
        o = one(f'FlameEdge{i}', M, [(max(r + g_, 0) if 0 < j < len(p) - 1 else 0, z + (g_ if j == len(p) - 1 else -g_ if j == 0 else 0)) for j, (r, z) in enumerate(p)], HOT); o.data.flip_normals()
def staff(top, kind):
    P = T((SX, SY, 0)); lathe('Pole', [(0, .02), (.014, .03), (.021, .10), (.017, .13), (.017, top)], IR, P, 12); lathe('Foot', [(.016, .12), (.028, .135), (.028, .165), (.016, .18)], M_, P, 14)
    C = T((SX, SY, top)); lathe('Neck', [(.017, -.13), (.030, -.12), (.030, -.05), (.052, -.02), (.080, .0), (.080, .018), (0, .018)], M_, C, 20)
    if kind == 'claw':                                   # four iron fingers close over the fire
        for i in range(4):
            a = i * math.pi / 2 + .78; u = lambda r, z: (r * math.cos(a), r * math.sin(a), z)
            tube(f'Claw{i}', [C @ Vector(u(*p)) for p in ((.066, .01), (.120, .06), (.128, .15), (.092, .235), (.040, .275))], [.017, .019, .016, .012, .004], IR, 8, 2)
        lathe('Ring', [(.108, .052), (.128, .050), (.130, .072), (.110, .074)], M_, C, 24); flame((SX, SY, top + .095), 1.15)
    elif kind == 'gate':                                 # a tall lantern of thick bars with a lid
        for i in range(6): a = i * math.pi / 3; tube(f'Bar{i}', [C @ Vector((.088 * math.cos(a), .088 * math.sin(a), z)) for z in (.0, .13, .26)], .0095, IR, 6)
        lathe('Base', [(.0, .012), (.104, .012), (.108, .022), (.108, .042), (.0, .046)], M_, C, 24); lathe('Lid', [(.108, .250), (.112, .262), (.090, .300), (.040, .330), (.020, .350), (.0, .385)], M_, C, 24); flame((SX, SY, top + .105), 1.10)
    else:                                                # a broken ring, open above
        R = [(.140 * math.sin(a), 0, .150 - .140 * math.cos(a)) for a in np.linspace(-2.45, 2.75, 22)]; tube('Hoop', [C @ Vector(p) for p in R], [.018] * 20 + [.012, .004], IR, 8)
        for s in (-1, 1): tube(f'Prong{s}', [C @ Vector((s * .135, 0, .15)), C @ Vector((s * .088, 0, .15))], [.012, .005], ML, 7)
        flame((SX, SY, top + .125), 1.25)

# ---------- arms
def fist(M, mt):
    """closed round the pole. local z: up the pole, y: towards her fingers"""
    def f(g):
        out = g.box((.012, -.040, 0), (.034, .022, .046), .018)
        for z, r in ((.036, .0135), (.012, .0145), (-.012, .0140), (-.035, .0125)):
            p = [(.030, -.030, z), (.036, .010, z), (.014, .034, z), (-.016, .026, z), (-.026, .002, z)]; out = U(.004, out, U(.004, *[g.cone(a, b, r, r * .94) for a, b in zip(p, p[1:])]))
        return U(.008, out, g.cone((-.012, -.042, .030), (-.034, -.006, .046), .016, .013))
    return sdf('Fist', (-.07, -.09, -.08), (.08, .07, .085), .0045, f, mt, 1500, M)
def arm_field(g, sh, el, wr, r=(.056, .043, .034)): return U(.02, g.cone(sh, el, r[0], r[1]), g.cone(el, wr, r[1] + .003, r[2]))
SHR, ELR = (.160, -.010, 1.470), (.335, .000, 1.220); GR = Vector((SX, SY, 1.265)); WRR = (.440, .222, 1.250)
SHL, ELL, WRL = (-.160, -.010, 1.470), (-.275, -.045, 1.220), (-.345, .045, .995)
def box_of(*p, m=.09): p = np.array(p, float); return tuple(p.min(0) - m), tuple(p.max(0) + m)
def grip(mt): y = Vector(GR) - Vector(WRR); y.z = 0; fist(axes(GR, (0, 0, 1), y), mt)
def left_hand(mt, k=.62): sdf('HandL', (-.52, -.06, .72), (-.26, .20, 1.02), .0045, lambda g: hand(g, WRL, (-.12, .22, -.97), (.55, .80, 0), k, 1.0, .008), mt, 1700)
def sleeve(name, sh, el, wr, mt, r, tris=1600): lo, hi = box_of(sh, el, wr); return sdf(name, lo, hi, .006, lambda g: arm_field(g, sh, el, wr, r), mt, tris)
def vambrace(name, a, b, r0, r1, mt, dark): 
    A = axes(a, Vector(b) - Vector(a), (0, 0, 1)); L = (Vector(b) - Vector(a)).length; lathe(name, [(r0 - .012, .0), (r0, .004), (r0 * 1.04, L * .3), (r1, L), (r1 - .012, L)], mt, A, 20); lathe(name + 'Rim', [(r0 * .9, -.012), (r0 * 1.12, -.010), (r0 * 1.12, .018), (r0 * .9, .022)], dark, A, 20)

# ---------- body
ZS = [.90, .98, 1.06, 1.14, 1.20, 1.28, 1.36, 1.44, 1.50, 1.545, 1.575, 1.61]
def trunk(g, grow=0):
    f = profile_body(g, ZS, [.182, .178, .148, .116, .110, .122, .142, .162, .168, .128, .070, .050], [.106, .108, .100, .090, .090, .102, .122, .116, .092, .070, .054, .047], [-.124, -.122, -.100, -.080, -.078, -.090, -.102, -.102, -.092, -.074, -.058, -.047], 2.4)
    return U(.035, f, g.ball((.062, .080, 1.392), (.064, .056, .058), True)) - grow
def boots(mt, plate, x=.100):
    for s in (-1, 1):
        sdf(f'Leg{s}', (min(0, s * .30), -.16, 0), (max(0, s * .30), .25, .98), .0075, lambda g: I(.004, U(.02, g.cone((s * .088, 0, .92), (s * x, .010, .50), .082, .050), g.cone((s * x, .010, .50), (s * (x + .010), -.018, .10), .048, .034), g.ball((s * (x + .004), -.026, .36), (.043, .050, .10)), g.box((s * (x + .014), .040, .040), (.036, .108, .038), .030)), -g.z + .001), mt, 2200)
        A = axes((s * (x + .001), .012, .505), Vector((s * .010, -.030, -.38)), (0, 1, 0)); lathe(f'Greave{s}', [(.045, .0), (.060, .010), (.066, .10), (.046, .40), (.050, .425), (.040, .425)], plate, A, 18); lathe(f'Knee{s}', [(0, .050), (.030, .044), (.050, .020), (.056, -.01)], ML, axes((s * x, .050, .535), (s * .1, 1, .1), (0, 0, 1)), 18)
def cape(name, mt, z0, z1, wide, back, hem, open_, seed=1, step=.010, th=.010, tris=5200, shift=0.0, folds=7):
    """a shell hanging behind her, open in front by the angle open_ (radians to each side of straight ahead)"""
    def f(g):
        t = np.clip((z0 - g.z) / (z0 - z1), 0, 1); a = np.arctan2(g.x - shift * t, -(g.y - .0)); w = .128 + (wide - .128) * t**.62; b = .118 + (back - .118) * t**.7
        r = np.sqrt(((g.x - shift * t) / w)**2 + (np.where(g.y < 0, g.y / b, g.y / (.6 * w)))**2); d = g.dist((r - 1) * np.minimum(w, b) + t * (.016 * np.sin(a * folds + seed) + .008 * np.sin(a * (folds * 2 + 1) + seed * 2 + g.z * 3)))
        ragged = z1 + hem * (.5 + .5 * np.sin(a * 5.3 + seed)) * (.55 + .45 * np.sin(a * 11.7 + seed * 3)) + hem * .35 * np.abs(((a * 3.1 + seed) % 1) - .5) * 2
        return I(.004, np.abs(d) - th, g.z - z0, ragged - g.z, np.abs(a) * -1 + 0 * a - 10, np.abs(a) - (math.pi - open_))
    return sdf(name, (-wide - .10 - abs(shift), -back - .10, z1 - .02), (wide + .10 + abs(shift), wide * .6 + .08, z0 + .02), step, f, mt, tris)
def pauldron(name, c, r, mt, M=None, squash=(1, 1, .8)):
    o = lathe(name, [(r * math.sin(a), r * math.cos(a)) for a in np.linspace(0, 1.75, 12)] + [(r * .90, -.18 * r)], mt, T(c) @ (M or Matrix()) @ D(*squash), 26); return o

# ---------- heads. chin at 1.625, crown about 1.86
HC = (0, .012, 1.745)
CHIN = (0, .004, 1.632)
def skull(g, grow=0): return U(.03, g.ball((0, -.004, 1.790), (.080 + grow, .098 + grow, .098 + grow)), g.cone((0, .024, 1.750), (0, .034, 1.690), .056 + grow, .034 + grow))
def neck(mt): sdf('Neck', (-.09, -.10, 1.52), (.09, .10, 1.72), .006, lambda g: g.cone((0, -.012, 1.52), (0, .004, 1.72), .049, .045), mt, 500)
def plate(g, lift, lo, hi, edge=.012):
    """a smooth metal face with a ridge down the middle"""
    f = skull(g, .012); f = U(.03, f, g.cone((0, .108, 1.800), (0, .104, 1.690), .022, .016)); return f - lift

def hair_long(mt):
    lo, hi = (-.13, -.14, 1.62), (.13, .17, 1.94)
    sdf('Hair', lo, hi, .0048, lambda g: I(.004, U(.02, skull(g, .014), g.ball((0, -.040, 1.800), (.088, .092, .090))) + .0020 * np.sin(np.arctan2(g.x, g.z - 1.76) * 15), g.y - .034 - .95 * np.clip(g.z - 1.785, 0, 1) + .45 * np.clip(.030 - g.ax, 0, 1) * (g.z > 1.80), 1.660 - g.z), mt, 2400)
def plait(pts):
    P = curl(pts); n = len(P); f = lambda i: .024 + .009 * abs(math.sin(i * 1.15))
    tube('Plait', P, [f(i) * min(1, .55 + i * .12) if i < n - 4 else .024 - .0065 * (i - n + 4) for i in range(n)], HR, 9)
    lathe('Tie', [(.024, -.020), (.034, -.018), (.034, .018), (.024, .020)], ML, axes(P[n - 5], P[n - 4] - P[n - 5], (1, 0, 0)), 14)
def crown(mt, mt2, rays, r0=.100, y=.022):
    """a band over the brow with rays of metal standing on it"""
    c = Vector((0, y, 1.795)); tube('Band', [c + Vector((r0 * .93 * math.sin(a), .030 * math.cos(a) - .012 * abs(math.sin(a)), r0 * math.cos(a))) for a in np.linspace(-1.75, 1.75, 25)], [.004] + [.0075] * 23 + [.004], mt, 8)
    for i, (d, l, w) in enumerate(rays):
        a = math.radians(d); u = Vector((math.sin(a), -.22, math.cos(a))).normalized(); o = c + Vector((r0 * .93 * math.sin(a), .030 * math.cos(a) - .012 * abs(math.sin(a)), r0 * math.cos(a))) - u * .010; blade(f'Ray{i}', axes(o, u, (0, 1, .2)), l, w, .009, mt, mt2)
def halo():
    """a half circle of metal leaves standing up behind her head, like the back of a throne"""
    c = Vector((0, -.105, 1.640))
    for i, d in enumerate(np.linspace(-84, 84, 9)):
        a = math.radians(d); u = Vector((math.sin(a), -.10, math.cos(a))).normalized(); l = .30 + .125 * math.cos(a)**2; blade(f'Leaf{i}', axes(c + u * .06 + Vector((0, -.004 * (i % 2), 0)), u, (0, 1, .1)), l, .046, .012, M_ if i % 2 else ML, MD if i % 2 else M_, .62)
    lathe('HaloHub', [(0, .02), (.085, .018), (.098, .0), (.085, -.02), (0, -.02)], IR, axes(c, (0, 1, .1), (0, 0, 1)), 26)

def herald():
    """A: closest to the picture's feeling. Bronze plates in layers, half cape, dark plait"""
    sdf('Under', (-.26, -.18, .88), (.26, .20, 1.62), .007, lambda g: I(.01, trunk(g), g.z - 1.60), CL, 3200); neck(CL)
    sdf('Cuirass', (-.26, -.19, 1.24), (.26, .23, 1.60), .006, lambda g: I(.005, trunk(g, .016), np.maximum(1.262 - .16 * np.clip(.12 - g.ax, 0, 1) - g.z, -1), g.z - 1.545, np.sqrt((g.x / .10)**2 + ((g.z - 1.60) / .075)**2) * -.06 + .06, g.ax - .152 + .55 * np.clip(g.z - 1.42, 0, 1) * .45), M_, 3600)
    sdf('Ridge', (-.03, .08, 1.24), (.03, .24, 1.54), .005, lambda g: I(.003, trunk(g, .028), g.ax - .010 - .02 * np.clip(g.z - 1.42, 0, 1), 1.25 - g.z, g.z - 1.515, .05 - g.y), ML, 500)
    for i in range(4):                                   # lames of the belly
        z = 1.236 - i * .056; sdf(f'Lame{i}', (-.24, -.18, z - .07), (.24, .20, z + .04), .006, lambda g: I(.004, trunk(g, .013 + .004 * (i % 2)), np.abs(g.z - z + .10 * (.12 - g.ax) * .8) - .024, .000 - g.y - .02), (MD, M_)[i % 2], 700)
    boots(CL, M_)
    # skirt: two long tails in front, open between
    def tails(g):
        t = np.clip((1.03 - g.z) / .85, 0, 1); a = np.arctan2(g.x, g.y); w, d = .185 + .15 * t, .125 + .16 * t; r = np.sqrt((g.x / w)**2 + (g.y / d)**2); f = g.dist((r - 1) * d + t * .014 * np.sin(a * 9)); return I(.004, np.abs(f) - .009, g.z - 1.04, .20 + .25 * np.abs(np.sin(a * 2.2 + .4)) - g.z, (.02 + .17 * t) - g.ax - 2 * np.clip(-g.y, 0, 1))
    sdf('Tails', (-.44, -.38, .16), (.44, .36, 1.06), .010, tails, C2, 5200)
    lathe('Belt', [(1.0, -.026), (1.07, -.022), (1.07, .022), (1.0, .026)], MD, T((0, -.004, 1.025)) @ D(.180, .126, 1), 36); lathe('Core', [(0, .036), (.022, .034), (.034, .024), (.046, .020), (.052, .0)], ML, axes((0, .122, 1.025), (0, 1, 0), (0, 0, 1)), 22); lathe('CoreHot', [(0, .040), (.021, .038)], HOT, axes((0, .122, 1.025), (0, 1, 0), (0, 0, 1)), 18)
    sleeve('ArmR', SHR, ELR, WRR, CL, (.048, .038, .031)); sleeve('ArmL', SHL, ELL, WRL, CL, (.048, .038, .031)); grip(IR); left_hand(IR, .64)
    for n, a, b in (('VamR', ELR, WRR), ('VamL', ELL, WRL)): a, b = Vector(a), Vector(b); vambrace(n, a.lerp(b, .16), b, .062, .043, M_, ML)
    for s in (-1, 1): pauldron(f'Paul{s}', (s * .178, -.012, 1.478), .086, M_, Matrix.Rotation(s * .55, 4, 'Y')); pauldron(f'PaulB{s}', (s * .210, -.014, 1.434), .076, MD, Matrix.Rotation(s * .80, 4, 'Y'))
    # collar of cloth, half cape over her left
    sdf('Scarf', (-.24, -.22, 1.46), (.24, .22, 1.68), .007, lambda g: U(.012, *[(np.sqrt(((np.hypot(g.x, (g.y - .008) * 1.12) - R) / .027)**2 + ((g.z - z + .25 * g.y + .06 * g.x) / .032)**2) - 1) * .027 for R, z in ((.106, 1.552), (.082, 1.592))]), C2, 2600)
    cape('Cape', C2, 1.56, .16, .46, .44, .20, 1.15, 2, shift=-.10)
    # mask: a woman's face in pieces of black glass, held together by light
    TN = [mat(f'glass{i}', c) for i, c in enumerate(('15121c', '262231', '3b3648', '5b5468', '8c859a'))]
    visage(TN, M_, ML, HOT, ['F0 F1 B1 G', 'F1 T2', '-B2 -E2', '-E4 -C1 -H -J1', '-H -J2', 'E4 C2 J2', 'CC P1 J1'], CHIN)
    hair_long(HR); crown(M_, ML, [(-58, .105, .017), (-39, .130, .019), (-20, .160, .021), (0, .205, .024), (20, .160, .021), (39, .130, .019), (58, .105, .017)])
    plait([(.050, -.070, 1.760), (.098, -.050, 1.690), (.112, .040, 1.600), (.092, .130, 1.500), (.080, .160, 1.390), (.078, .142, 1.270), (.082, .140, 1.150), (.080, .146, 1.080)])
    staff(1.90, 'claw')

def furnace():
    """B: a walking furnace. Skirt of iron strips to the floor, a collar like an open door, a grate for a face"""
    sdf('Under', (-.26, -.18, .88), (.26, .20, 1.62), .007, lambda g: I(.01, trunk(g), g.z - 1.60), CL, 3000); neck(CL)
    N = 14
    for i in range(N):                                   # strips, every second one on top
        a = 2 * math.pi * (i + .5) / N; up = i % 2; k = 1.05 + .035 * up; e = lambda t: Vector(((.158 + .235 * t**1.25) * k * math.sin(a), (.108 + .270 * t**1.25) * k * math.cos(a), 1.09 - 1.03 * t)); V, Q = [], []; m = 9
        s = Vector((math.cos(a), -math.sin(a), 0)); out = Vector((math.sin(a), math.cos(a), .25)).normalized()
        for j in range(m):
            t = j / (m - 1); w = (.040 + .058 * t**1.1) * (1.0 if j < m - 1 else .72); z = Vector((0, 0, 0 if j < m - 1 else 0)); c = e(t)
            for u, h in ((-1, -.004), (-.55, .012), (.55, .012), (1, -.004), (1, -.014), (-1, -.014)): V.append(tuple(c + s * (w * u) + out * h + z))
        for j in range(m - 1): Q += [(j*6+q, j*6+(q+1) % 6, (j+1)*6+(q+1) % 6, (j+1)*6+q) for q in range(6)]
        Q += [tuple(range(6))[::-1], tuple((m - 1) * 6 + q for q in range(6))]; o = make(f'Strip{i}', V, Q, M_ if up else MD); fix(o); o.data.set_sharp_from_angle(angle=.5)
    sdf('Inside', (-.42, -.40, .05), (.42, .40, 1.10), .012, lambda g: I(.01, g.dist((np.sqrt((g.x / (.150 + .215 * np.clip((1.09 - g.z) / 1.03, 0, 1)**1.25))**2 + (g.y / (.100 + .245 * np.clip((1.09 - g.z) / 1.03, 0, 1)**1.25))**2) - 1) * .2), .07 - g.z, g.z - 1.09), CL, 1600)
    lathe('Belt', [(1.0, -.034), (1.10, -.028), (1.10, .028), (1.0, .034)], IR, T((0, .0, 1.085)) @ D(.165, .115, 1), 36)
    sdf('Cuirass', (-.26, -.19, 1.10), (.26, .23, 1.60), .006, lambda g: I(.006, trunk(g, .017), 1.115 - g.z, g.z - 1.455 - .55 * np.clip(g.ax, 0, .13)), M_, 3400)
    H = axes((0, .150, 1.345), (0, 1, .12), (0, 0, 1)); lathe('Port', [(0, .024), (.050, .024), (.056, .036), (.074, .034), (.084, .016), (.088, -.03)], IR, H, 28); lathe('PortHot', [(0, .029), (.047, .027)], HOT, H, 24)
    for i in (-1, 0, 1): sdf(f'PortBar{i}', (-.06, -.012, .015), (.06, .012, .05), .004, lambda g: g.box((0, 0, .034), (.050 - .012 * abs(i), .0065, .008), .003), IR, 160, H @ T((0, i * .026, 0)))
    halo()
    for i in range(12):
        a = 2 * math.pi * (i + .5) / 12; o = Vector((.176 * math.sin(a), .124 * math.cos(a), 1.090)); u = Vector((math.sin(a) * .52, math.cos(a) * .52, -1)).normalized(); blade(f'Hip{i}', axes(o, u, (math.sin(a), math.cos(a), .5)), .25 + .05 * (i % 2), .052, .014, ML if i % 2 else M_, M_ if i % 2 else MD, .45)
    for s in (-1, 1):
        for i, (q, l) in enumerate(((.05, .20), (.50, .215), (.95, .20))): u = Vector((s, 0, .28 - q * .95)).normalized(); blade(f'Epau{s}{i}', axes(Vector((s * .135, -.012, 1.520 - i * .012)), u, (0, .25, 1)), l, .060, .022, (ML, M_, MD)[i], (M_, MD, MD)[i], .5)
    sleeve('ArmR', SHR, ELR, WRR, CL, (.050, .044, .040)); sleeve('ArmL', SHL, ELL, WRL, CL, (.050, .044, .040)); grip(IR); left_hand(IR, .64)
    for n, a, b in (('VamR', ELR, WRR), ('VamL', ELL, WRL)): a, b = Vector(a), Vector(b); vambrace(n, a.lerp(b, .28), b, .050, .060, M_, IR)
    # face: pale metal gone green at the edges, one long tear of light under each eye
    TN = [mat(f'pale{i}', c) for i, c in enumerate(('70533c', 'a37e58', 'd0ac80', 'ebd3b0', 'fcf2de'))]
    visage(TN, mat('lip_wine', '5c1f3a'), mat('lip_wine2', '7d3350'), HOT, ['E4 C1 H J1', '-E4 -C1 -H -J1', 'F0 F1 G'], CHIN)
    sdf('Cap', (-.13, -.14, 1.62), (.13, .13, 1.92), .0045, lambda g: I(.004, skull(g, .012), g.y - .052 - .10 * np.clip(g.z - 1.83, 0, 1), 1.665 - g.z), IR, 1600)
    sdf('Gorget', (-.13, -.12, 1.52), (.13, .13, 1.64), .005, lambda g: I(.004, g.dist((np.hypot(g.x / 1.05, g.y - .002) - .066 - .30 * np.clip(1.575 - g.z, 0, 1))), 1.535 - g.z, g.z - 1.625 + .15 * g.y), MD, 900)
    staff(1.88, 'gate')

def ash():
    """C: a hood, a cracked white face, one whole arm of iron, a cape torn to soot"""
    sdf('Coat', (-.42, -.38, .18), (.42, .38, 1.62), .010, lambda g: I(.006, U(.02, I(.01, trunk(g, .012), g.z - 1.60), (lambda t, a: I(.004, np.abs(g.dist((np.sqrt((g.x / (.185 + .11 * t))**2 + (g.y / (.128 + .10 * t))**2) - 1) * .15 + t * .010 * np.sin(a * 8))) - .010, g.z - 1.06, .20 + .12 * np.abs(np.sin(a * 1.5)) - g.z, .012 + .13 * t - g.ax - 2 * np.clip(-g.y, 0, 1)))(np.clip((1.05 - g.z) / .62, 0, 1.3), np.arctan2(g.x, g.y)))), CL, 5200)
    boots(mat('trousers', '34343e'), MD); neck(CL)
    lathe('Belt', [(1.0, -.036), (1.06, -.032), (1.06, .032), (1.0, .036)], MD, T((0, -.004, 1.055)) @ D(.188, .130, 1), 36)
    for i in range(3): z = 1.17 + i * .062; sdf(f'Rib{i}', (-.24, -.18, z - .04), (.24, .22, z + .04), .006, lambda g: I(.004, trunk(g, .024), np.abs(g.z - z - .12 * g.ax) - .019, .02 - g.y), M_, 620)
    # the iron arm: large, on the staff's side
    S, E, W = Vector((.225, -.012, 1.462)), Vector((.395, -.020, 1.205)), Vector(WRR)
    sdf('Ball', tuple(S - Vector((.15,) * 3)), tuple(S + Vector((.15,) * 3)), .007, lambda g: g.ball(tuple(S), .108), M_, 1100); lathe('BallRing', [(.095, -.018), (.120, -.014), (.120, .014), (.095, .018)], IR, axes(S, E - S, (0, 1, 0)), 28)
    A = axes(S, E - S, (0, 1, 0)); L = (E - S).length; lathe('Upper', [(.050, .06), (.060, .10), (.060, L - .05), (.045, L - .02)], IR, A, 18); sdf('Elbow', tuple(E - Vector((.11,) * 3)), tuple(E + Vector((.11,) * 3)), .007, lambda g: g.ball(tuple(E), .074), M_, 700)
    A = axes(E, W - E, (0, 0, 1)); L = (W - E).length; lathe('Fore', [(.050, .045), (.082, .060), (.092, .10), (.078, L - .02), (.060, L + .005), (.040, L + .010)], M_, A, 22); lathe('ForeBand', [(.080, L * .52), (.096, L * .53), (.092, L * .70), (.076, L * .71)], IR, A, 22); o = grip(IR); f_ = bpy.data.objects['Fist']; f_.matrix_world = f_.matrix_world @ Matrix.Scale(1.28, 4)
    sleeve('ArmL', (-.150, -.010, 1.440), ELL, WRL, CL, (.044, .042, .038)); left_hand(MD, .60)
    # mantle and hood
    def mantle(g):
        t = np.clip((1.60 - g.z) / .26, 0, 1); a = np.arctan2(g.x, g.y); f = g.dist((np.sqrt((g.x / (.080 + .215 * t**.50))**2 + (g.y / (.090 + .125 * t**.55))**2) - 1) * .15); return I(.010, f - .010, 1.335 + .05 * np.cos(a * 2) + .018 * np.sin(a * 5 + 1) - g.z, g.z - 1.64)
    sdf('Mantle', (-.38, -.28, 1.27), (.38, .28, 1.66), .008, mantle, M_, 3600)
    def hood(g):
        out = U(.05, g.ball((0, -.020, 1.790), (.122, .142, .146)), g.cone((0, -.055, 1.850), (0, -.150, 1.810), .090, .050), g.cone((0, -.02, 1.70), (0, -.02, 1.57), .112, .130)); face_ = g.ball((0, .130, 1.750), (.086, .175, .138)); return cut(.010, out, face_)
    sdf('Hood', (-.20, -.27, 1.50), (.20, .19, 2.02), .0062, lambda g: I(.008, hood(g), 1.545 - g.z), M_, 4600)
    TN = [mat(f'porc{i}', c) for i, c in enumerate(('8d8794', 'b3adb4', 'd0cac9', 'e9e4da', 'fbf8f0'))]
    visage(TN, mat('lip_dark', '2a2430'), mat('lip_dark2', '4a4254'), HOT, ['T2 F1 B1', 'F1 G -B1', '-E4 -C2 -H -MC', '-H -J1', 'E3 C2 H', 'CC P1 J1'], CHIN)
    c = Vector((0, -.120, 1.800)); R = lambda a, r: c + Vector((r * math.sin(a), 0, r * math.cos(a)))
    tube('Hoop', [R(a, .275) for a in np.linspace(-2.25, 1.02, 40)], [.004] + [.016] * 38 + [.012], ST, 8); tube('Hoop2', [R(a, .275) for a in np.linspace(1.22, 2.25, 14)], [.012] + [.016] * 12 + [.004], ST, 8)
    for d in (-100, -62, -24, 24, 100): a = math.radians(d); blade(f'Nail{d}', axes(R(a, .255), R(a, .5) - R(a, .2), (0, 1, 0)), .125 if abs(d) < 90 else .10, .017, .010, ST, IR, .3); tube(f'Spoke{d}', [R(a, .10), R(a, .275)], .007, IR, 6)
    for s in (-1, 1):
        for i, (dx, w, l) in enumerate(((0, .024, 1.27), (.020, .020, 1.36))): lock(f'Fall{s}{i}', [(s * .064, .062, 1.835), (s * (.080 + dx * .3), .104, 1.720), (s * (.080 + dx), .118, 1.600), (s * (.092 + dx), .178, 1.480), (s * (.068 + dx), .176, l)], w, .015, (1, .15, 0), HR, (.7, .9, 1, 1, .8, .5, .03))
    cape('Cape', C2, 1.50, .04, .52, .50, .34, .95, 4, folds=8)
    staff(1.94, 'ring')

{'a': herald, 'b': furnace, 'c': ash}[K]()
out = os.path.join(HERE, '..', 'out', 'azza_' + K); os.makedirs(out, exist_ok=True); bpy.ops.export_scene.gltf(filepath=os.path.join(out, 'all.glb'), export_format='GLB', export_yup=True, export_animations=False, export_vertex_color='ACTIVE'); print('done', K)
