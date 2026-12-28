"""Anka, measured off concepts/round-9/anka-sheet.jpeg (the designer's own pick), in the game's shapes. x: her right, y: forward, z: up. 1.98 m.
Her right side is alive and in steel, her left arm is stone with light in the cracks."""
import sys, os; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from kit import *
import face
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
H = Sheet(571, 580, 1290, 1340); Z = H.z
T = Matrix.Translation
SKIN = mat('skin', 'e9b79b'); BROW = mat('brow', '2a2026'); LIP = mat('lip', 'b8625a')
HAIR = mat('hair', 'efede4'); HAIRL = mat('hair_light', 'ffffff'); HAIRD = mat('hair_dark', 'c2c4c2')
STEEL = mat('steel', 'b3b5b0'); STEELL = mat('steel_light', 'dcdcd4'); STEELD = mat('steel_dark', '85898a'); RUST = mat('steel_worn', '968d80')
WINE = mat('wine', '7c2b43'); WINED = mat('wine_dark', '571f31'); WINEL = mat('wine_light', '8f3850')
HIDE = mat('hide', '6b4a3a'); HIDED = mat('hide_dark', '4c342b')
STONE = mat('stone', 'a9ada6'); STONED = mat('stone_dark', '7f847f'); STONEL = mat('stone_light', 'cdd1c8'); IRON = mat('iron', '565b64'); IRONL = mat('iron_light', '757b84')
SOLE = mat('sole', '6d6a66'); HOT = mat('glow_core', '63dfa8', True); RIFT = mat('glow_rift', '63dfa8', True)
SH, EL, WR = V3((.245, -.012, 1.560)), V3((.372, -.022, 1.292)), V3((.486, .048, 1.050)); HD = unit(V3((.10, .10, -.99))); HS = (-.35, .93, .05)
UA, FA = unit(EL - SH), unit(WR - EL)
flip = lambda p: V3(p) * V3((-1, 1, 1))
CUT = [.42]; shape_ = shape
def shape(n, g, f, mt, tris, calm=None): return shape_(n, g, f, mt, int(tris * CUT[0]), calm)                                # how much of the full detail goes into the game
K = .985; CHIN = (0, .034, 1.692)
def ss_(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def rivet(name, p, n, r, mt=None): return lathe(name, [(r, -r * .4), (r, r * .10), (r * .72, r * .50), (0, r * .66)], mt or STEELL, along(p, V3(p) + unit(n)), 10)
def on(g, f, p, lift=0.0): q = hug(g, f, p, lift); return q, slope(g, f, q)

# ---------------------------------------------------------------- body
ZT = [1.02, 1.10, 1.18, 1.26, 1.34, 1.42, 1.50, 1.56, 1.61, 1.65, 1.70]
def torso(g, t=0.0):
    f = profile_body(g, ZT, [.176, .160, .146, .144, .160, .180, .194, .188, .140, .092, .062], [.112, .108, .106, .110, .124, .140, .138, .112, .084, .064, .056], [-.120, -.106, -.094, -.092, -.106, -.126, -.134, -.120, -.092, -.066, -.050], 2.4)
    return f - t
def body():
    CUT[0] = 0.8
    g = Grid((-.26, -.19, 1.00), (.26, .21, 1.80), .0056); f = torso(g)
    a = np.arctan2(g.x, g.y); f = f + .0035 * np.exp(-((g.z - 1.225 - .010 * np.sin(a * 3)) / .009)**2) + .0030 * np.exp(-((g.z - 1.190 + .012 * np.sin(a * 2 + 1)) / .008)**2)
    shape('Shirt', g, I(.004, f, g.z - 1.640), WINED, 2600)
ZP = [1.255, 1.30, 1.36, 1.44, 1.51, 1.57, 1.62, 1.665]
def plate(g):
    """the outside of the breastplate: one full smooth form with a waist"""
    f = profile_body(g, ZP, [.176, .174, .184, .204, .212, .204, .172, .120], [.142, .142, .154, .178, .182, .154, .114, .084], [-.132, -.130, -.138, -.156, -.162, -.148, -.120, -.090], 2.5)
    f = U(.09, f, g.ball((.072, .118, 1.462), (.082, .080, .074), True)); f = f + .0045 * np.exp(-(g.x / .014)**2) * np.where(g.y > 0, 1, 0) * -1
    return f
def hem(g): return np.where(g.y > 0, 1.292 + .082 * np.clip(1 - (g.x / .165)**2, 0, 1), 1.285 + .012 * np.cos(np.clip(g.x / .2, -1, 1) * 1.5))
def neckline(g): return np.where(g.y > 0, 1.645 - .9 * np.clip(.095 - g.ax, 0, .1) * .75, 1.662)
def cuirass():
    CUT[0] = 0.3
    g = Grid((-.27, -.21, 1.22), (.27, .24, 1.70), .0050); f = plate(g); h = hem(g)
    f = U(.012, f, I(.006, f - .013, np.abs(g.z - h - .010) - .010))                                     # the flared edge along the bottom
    s = I(.004, f, -(f + .016), h - g.z, g.z - neckline(g)); hole = U(.02, g.ball((.268, -.006, 1.560), (.080, .120, .118), True), g.cone((.262, -.008, 1.50), (.262, -.006, 1.40), .052, .040, True)); s = cut(.006, s, hole)
    shape('Cuirass', g, s, STEEL, 9000); base = plate(g)
    # raised edge round the arm holes
    for m, n in ((1, 'R'), (-1, 'L')):
        P = [(.196, .118, 1.61), (.204, .132, 1.54), (.206, .118, 1.46), (.203, .070, 1.405), (.196, .0, 1.375), (.200, -.066, 1.405), (.204, -.112, 1.46), (.203, -.118, 1.54), (.190, -.105, 1.60)]
        band('Hole' + n, g, base, [flip(p) if m < 0 else p for p in P], .017, .0060, STEELL, False, 2, .001)
    # the seam of the upper plate, dipping to the core
    seam('Seam', g, base, [(-.150, 1.628), (-.108, 1.592), (-.060, 1.560), (0, 1.545), (.060, 1.560), (.108, 1.592), (.150, 1.628)], .0062, STEELD, 1, .0016, 44)
    seam('Fold', g, base, [(-.190, 1.440), (-.120, 1.425), (-.055, 1.396), (0, 1.384), (.055, 1.396), (.120, 1.425), (.190, 1.440)], .0050, STEELL, 1, .0016, 40)
    seam('Spine', g, base, [(0, 1.655), (0, 1.52), (0, 1.40), (0, 1.302)], .0060, STEELD, -1, .0016, 40)
    seam('BladeR', g, base, [(.050, 1.60), (.100, 1.52), (.120, 1.43), (.105, 1.35)], .0050, STEELD, -1, .0016, 30); seam('BladeL', g, base, [(-.050, 1.60), (-.100, 1.52), (-.120, 1.43), (-.105, 1.35)], .0050, STEELD, -1, .0016, 30)
    # the pointed plate over the stomach
    poly = [(-.085, 1.304), (-.073, 1.330), (0, 1.388), (.073, 1.330), (.085, 1.304), (.0, 1.236)]
    fr = np.maximum(base, -1); gg = Grid((-.11, .06, 1.21), (.11, .24, 1.42), .0036); bb = plate(gg)
    def poly_in(shrink): return I(.004, gg.plane((0, 0, 1.254 + shrink), (.45, 0, -.89), True), gg.plane((.080 - shrink, 0, 1.30), (1, 0, 0), True), gg.plane((0, 0, 1.392 - shrink), (.62, 0, .78), True), -gg.y)
    shape('Point', gg, I(.004, bb - .024, -(bb - .004), poly_in(0)), STEEL, 1100); shape('PointRim', gg, I(.002, bb - .027, -(bb - .010), poly_in(0), -poly_in(.0075)), STEELL, 900)
    for x in (.058, -.058): p, n = on(gg, bb, (x, .16, 1.314), .024); rivet(f'PointRivet{x}', p, n, .0068)
    # worn places: a few soft patches and scratches
    for i, (x, y, z, w, t, a) in enumerate(((.120, .15, 1.535, .020, .0035, 30), (-.112, .16, 1.462, .022, .0034, -25), (.075, .17, 1.420, .016, .003, 50), (-.150, .13, 1.565, .016, .003, 60), (.145, .12, 1.425, .015, .003, -40), (-.095, -.15, 1.50, .022, .0034, 25), (.060, -.155, 1.455, .018, .003, -35), (.110, -.14, 1.565, .018, .0032, 20), (-.050, -.145, 1.37, .018, .003, 40))):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a)); q = [(u * w * c - v * t * s, u * w * s + v * t * c) for u, v in ((-1, 0), (-.3, .9), (.5, 1), (1, .1), (.4, -.9), (-.4, -1))]; decal(f'Worn{i}', g, base, (x, y, z), (1, 0, 0), q, RUST if i % 3 else STEELL, .0018, 2)
def core():
    """the engine starter in the middle of her chest"""
    g = Grid((-.10, .08, 1.38), (.10, .26, 1.60), .0045); b = plate(g); p, n = on(g, b, (0, .19, 1.494), 0); n = unit(V3((0, 1, .10))); M = along(p - n * .018, p + n)
    lathe('CoreRim', [(.050, 0), (.066, .004), (.0665, .022), (.061, .031), (.052, .032), (.047, .026), (.046, .012)], STEEL, M, 32); lathe('CoreLip', [(.0605, .0312), (.0600, .0345), (.0540, .0350), (.0525, .0322)], STEELL, M, 32)
    lathe('CoreHot', [(.047, .018), (.040, .026), (.022, .031), (0, .0325)], HOT, M, 28)
def gorget():
    """a heavy collar standing well off her neck, its front plate leaning out, a notch either side of it"""
    g = Grid((-.17, -.16, 1.545), (.17, .20, 1.70), .0040); t = np.clip((g.z - 1.575) / .09, -.4, 1.2); c = g.y - .010 - .012 * t
    r = ((np.abs(g.x) / (.108 + .010 * t))**2.3 + (np.abs(c) / (.112 + .016 * t))**2.3)**(1 / 2.3); f = (r - 1) * .108
    front = ss_(-.02, .06, g.y); top = 1.678 + .004 * (1 - front) - front * (.020 * np.clip(1 - g.ax / .085, 0, 1)); low = 1.580 - .22 * np.clip(g.y - .02, 0, .1)
    s = I(.004, f, -(f + .015), g.z - top, low - g.z); notch = np.maximum(np.abs(g.ax - .0905) - .0035, np.maximum(1.612 - g.z, -g.y)); s = cut(.002, s, notch); shape('Gorget', g, s, STEEL, 3200)
    shape('GorgetRim', g, cut(.002, I(.003, np.sqrt((f + .0075)**2 + (g.z - top + .001)**2) - .0098, -(notch * 0 + 1)), notch), STEELL, 1700); seam('GorgetRidge', g, f, [(0, 1.566), (0, 1.61), (0, 1.650)], .0055, STEELL, 1, .0014, 16)
def straps():
    g = Grid((-.27, -.21, 1.28), (.27, .24, 1.72), .0056); f = U(.02, plate(g), torso(g))
    for m, n in ((1, 'R'), (-1, 'L')):
        q = lambda x, y, z: (x * m, y, z)
        band('Strap' + n, g, f, [q(.150, .118, 1.585), q(.146, .090, 1.625), q(.140, .020, 1.655), q(.140, -.050, 1.648), q(.146, -.110, 1.605), q(.150, -.138, 1.560)], .036, .0060, HIDE, False, 2, .003)
        for y, z, k in ((.124, 1.578, 1), (-.142, 1.555, -1)):
            p, no = on(g, f, q(.150, y, z), .010); M = frame(p, (1, 0, 0), np.cross(no, (1, 0, 0)) * -1) if False else Matrix(np.r_[np.c_[np.array([unit(np.cross((0, 0, 1), no)), unit(np.cross(no, np.cross((0, 0, 1), no))), no]).T, p], [[0, 0, 0, 1]]].tolist())
            tube(f'Buckle{n}{k}', [tuple(M @ Vector((a * .025, b * .020, .002))) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))], .0050, STEELL, 6, closed=True)
            tube(f'Tongue{n}{k}', [tuple(M @ Vector((0, -.020, .004))), tuple(M @ Vector((0, .020, .004)))], .0032, STEELL, 6)
        for i, z in enumerate((1.372, 1.322)):                                                             # straps that close the plate at her side
            band(f'Side{i}{n}', g, f, [q(.150, .112, z + .006), q(.184, .055, z), q(.188, -.005, z - .002), q(.184, -.060, z), q(.150, -.108, z + .006)], .026, .0060, HIDE, False, 2, .002)
            p, no = on(g, f, q(.180, .062, z), .009); u = unit(np.cross((0, 0, 1), no)); w = np.cross(no, u); tube(f'SideBuckle{i}{n}', [tuple(p + u * a * .014 + w * b * .017) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))], .0036, STEELL, 6, closed=True)

# ---------------------------------------------------------------- hips
ZH = [.84, .92, 1.00, 1.08, 1.16, 1.24]
def hipf(g): return profile_body(g, ZH, [.222, .216, .200, .176, .158, .148], [.132, .130, .124, .116, .110, .106], [-.150, -.150, -.142, -.124, -.108, -.098], 2.3)
def belt():
    g = Grid((-.21, -.17, 1.08), (.21, .18, 1.20), .0046); f = U(.02, hipf(g), torso(g)); shape('Belt', g, I(.004, f - .013, -(f - .001), np.abs(g.z - 1.140 - .0) - .021), HIDE, 1600)
    for z in (1.1575, 1.1225): shape(f'BeltEdge{z}', g, I(.002, f - .0150, -(f - .006), np.abs(g.z - z) - .0036), HIDED, 900)
    y = reach(g, f - .013, 0, 1.14); M = T((0, y, 1.140)) @ Matrix.Rotation(-math.pi / 2, 4, 'X')
    P = [(-.047, -.036), (.047, -.036), (.047, .036), (-.047, .036)]; c = .009; R_ = []
    for (a, b), (d, e) in zip(P, P[1:] + P[:1]): u = unit((d - a, e - b)); R_ += [(a + u[0] * c, b + u[1] * c), (d - u[0] * c, e - u[1] * c)]
    tube('Buckle', [(-x, y + .008, 1.140 + z) for x, z in R_], .0082, STEELL, 8, closed=True); tube('Pin', [(.0, y + .014, 1.140), (.046, y + .013, 1.140)], .0052, STEELL, 8, 0); lathe('PinEnd', [(0, 0), (.0085, .001), (.0085, .010), (0, .012)], STEELL, along((0, y + .006, 1.140), (0, y + .02, 1.140)), 10)
def tassets():
    CUT[0] = 0.24
    """three steel lames over each hip, open in front and behind for the cloth"""
    g = Grid((.04, -.22, .82), (.35, .20, 1.25), .0050); f = hipf(g); L = [(1.232, 1.028, .012, .034, .34), (1.075, .948, .022, .044, .32), (.995, .872, .032, .056, .06)]
    for i, (zt, zb, l0, l1, sl) in enumerate(L):
        t = np.clip((zt - g.z) / (zt - zb), 0, 1); out = l0 + (l1 - l0) * t; k = f - out + .13 * np.clip(1.17 - g.z, 0, 1)**1.0 * -.35 * np.clip(g.x - .08, 0, 1) / .15
        top = np.where(np.full_like(g.z, i) < 1, np.minimum(1.120 + 1.10 * (g.x - .112), 1.228), zt); k = k - (.024 * ss_(1.060, 1.140, g.z) + .024 * np.clip((g.z - 1.140) / .086, 0, 1.2) if i == 0 else 0)
        inner = innb = .110 + .37 * np.clip(1.120 - g.z, -.02, .3); bot = zb + sl * np.clip(g.x - (.110 + .37 * (1.120 - zb)), 0, .11)
        edge = np.where(g.y > 0, inner - g.x, innb - g.x)
        s = I(.004, k, -(k + .009), g.z - top, bot - g.z, edge); shape(f'Tasset{i}R', g, s, STEEL, 2600)
        shape(f'TassetRim{i}R', g, I(.002, k - .003, -(k + .010), np.abs(g.z - bot - .006) - .006, edge - .001), STEELL, 1100)
        for j, (dx, y, dz) in enumerate(((.024, .12, .024), (.024, .12, .072)) if i == 0 else ((.024, .12, .030),)):
            z = zb + dz + .010; x = .110 + .37 * (1.120 - z) + dx
            for sg in (1, -1): p, n = on(g, k, (x, sg * y, z), .001); rivet(f'TRivet{i}{j}{"FB"[sg < 0]}R', p, n, .0085)
        p, n = on(g, k, (.29, -.01, zb + .070), .001); rivet(f'TRivet{i}SR', p, n, .0085)
    for o in [o for o in bpy.data.objects if o.name.endswith('R')]: mirror(o, o.name[:-1] + 'L')
def cloth():
    CUT[0] = 0.9
    """the long panels in front and behind"""
    for name, s, w, zb in (('Front', 1, .114, .494), ('Back', -1, .112, .505)):
        n, m = 17, 15; V, Q = [], []; zs = np.linspace(1.140, zb, m)
        for side in (1, -1):
            for i in range(n):
                u = i / (n - 1) * 2 - 1
                for j, z in enumerate(zs):
                    t = j / (m - 1); y = np.interp(z, [.494, .70, .90, 1.0, 1.08, 1.14], [.158, .158, .154, .146, .134, .120]) if s > 0 else np.interp(z, [.494, .70, .90, 1.0, 1.08, 1.14], [-.196, -.186, -.176, -.166, -.146, -.122])
                    fold = .010 * math.sin(u * 5.2 + .6 + t * .5) * (.25 + .75 * t) + .004 * math.sin(u * 11 + 1.5) * t; x = u * w * (1 + .06 * t); zz = z - (.010 * math.sin(u * 5.2 + .4) + .004 * math.sin(u * 13)) * (t > .99); y -= s * .030 * u * u * (1 - .4 * t)
                    V.append((x, y + s * fold + side * .0035, zz))
        A = lambda q, i, j: q * n * m + i * m + j
        for i in range(n - 1):
            for j in range(m - 1): Q += [(A(0, i, j), A(0, i+1, j), A(0, i+1, j+1), A(0, i, j+1)), (A(1, i, j), A(1, i, j+1), A(1, i+1, j+1), A(1, i+1, j))]
            for j in (0, m - 1): Q.append((A(0, i, j), A(1, i, j), A(1, i+1, j), A(0, i+1, j)))
        for i in (0, n - 1):
            for j in range(m - 1): Q.append((A(0, i, j), A(0, i, j+1), A(1, i, j+1), A(1, i, j)))
        ob = fix(make(name, V, Q, WINE)); me = ob.data; P = np.array([v.co for v in me.vertices]); u = np.tile(np.repeat(np.linspace(-1, 1, n), m), 2); t = np.tile(np.linspace(0, 1, m), 2 * n)
        c = 1 + .20 * np.sin(u * 5.2 + .6 + t * .5) * (.3 + .7 * t) - .10 * (1 - t)**3; ca = me.color_attributes.new('Color', 'FLOAT_COLOR', 'POINT'); ca.data.foreach_set('color', np.c_[c, c, c, np.ones(len(c))].ravel()); me.color_attributes.active_color = ca

# ---------------------------------------------------------------- legs
HP, KN, AN = V3((.112, .000, .94)), V3((.190, .010, .575)), V3((.232, -.022, .150))
def leg(z):
    a, b, t = (HP, KN, (HP[2] - z) / (HP[2] - KN[2])) if z > KN[2] else (KN, AN, (KN[2] - z) / (KN[2] - AN[2])); return a + (b - a) * t
def legs():
    CUT[0] = 0.17
    g = Grid((-.30, -.19, .44), (.30, .18, 1.12), .0066); hip = I(.02, hipf(g) + .004, .86 - g.z, g.z - 1.10)
    f = U(.03, hip, g.cone(tuple(HP + V3((.006, -.004, -.03))), tuple(KN), .112, .078, True)); f = U(.012, f, g.ball((.182, .004, .688), (.094, .096, .030), True), g.ball((.186, .006, .640), (.090, .092, .024), True))        # cloth gathers over the knee
    shape('Trousers', g, I(.004, f, .47 - g.z), WINED, 3800)
    g2 = Grid((.03, -.19, .50), (.31, .18, .90), .0058); f2 = U(.03, g2.cone(tuple(HP + V3((.006, -.004, -.03))), tuple(KN), .112, .078)); f2 = U(.012, f2, g2.ball((.182, .004, .688), (.094, .096, .030)), g2.ball((.186, .006, .640), (.090, .092, .024)))
    for i, (z, w, tl) in enumerate(((.838, .030, .10), (.598, .026, 0))):
        c = leg(z); band(f'LegStrap{i}R', g2, f2, [(c[0] + .13 * math.sin(a), c[1] + .13 * math.cos(a), z + tl * .13 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 15)[:-1]], w, .0065, HIDE, True, 1, .002)
    knee(); shin(); boot()
    for o in [o for o in bpy.data.objects if o.name.endswith('R')]: mirror(o, o.name[:-1] + 'L')
def knee():
    g = Grid((.06, -.13, .42), (.33, .19, .75), .0044); c = KN + V3((.004, .012, .000)); ball = g.ball(tuple(c + V3((0, .012, .004))), (.092, .106, .096)); front = -.030 + 0 * g.y - (g.y - c[1])      # keeps only the front half
    rad = np.hypot(g.x - c[0], g.y - c[1])
    cop = I(.004, ball, -(ball + .012), front); shape('KneeR', g, cop, STEEL, 2600)
    t = np.clip((g.z - c[2] - .05) / .09, 0, 1); up = rad - (.088 + .030 * t); topz = c[2] + .108 + .030 * np.clip(1 - np.abs(g.x - c[0]) / .09, 0, 1); shape('KneeTopR', g, I(.004, up, -(up + .011), g.z - topz, c[2] + .050 - g.z, front - .012), STEEL, 1700); shape('KneeTopRimR', g, I(.002, up - .003, -(up + .012), g.z - topz - .002, topz - .012 - g.z, front - .012), STEELL, 1100)
    t = np.clip((c[2] - .030 - g.z) / .10, 0, 1); dn = rad - (.098 + .010 * t); botz = c[2] - .072 - .050 * np.clip(1 - np.abs(g.x - c[0]) / .10, 0, 1)**.8; shape('KneeLowR', g, I(.004, dn, -(dn + .011), g.z - c[2] + .034, botz - g.z, front - .020), STEEL, 1700); shape('KneeLowRimR', g, I(.002, dn - .003, -(dn + .012), g.z - botz - .011, botz - .001 - g.z, front - .020), STEELL, 1000)
    for s, k in ((1, 'O'), (-1, 'I')):
        p = c + V3((s * .094, -.012, .004)); M = along(p - V3((s * .012, 0, 0)), p + V3((s, 0, 0))); lathe(f'KneeDisc{k}R', [(.050, 0), (.054, .004), (.054, .017), (.048, .022), (.040, .022), (.037, .018), (0, .020)] if s > 0 else [(.036, 0), (.038, .010), (.032, .014), (0, .014)], STEEL, M, 26)
        if s > 0: lathe('KneeDiscLipR', [(.0545, .012), (.0555, .018), (.0480, .0245), (.0400, .0238)], STEELL, M, 26)
def shin():
    g = Grid((.07, -.17, .10), (.36, .15, .53), .0050); X = g.x - np.interp(g.z, [.15, .575], [AN[0], KN[0]]).astype(F); zs = [.10, .16, .22, .30, .39, .46, .53]
    f = profile_body(g, zs, [.074, .062, .064, .076, .090, .092, .090], [.066, .050, .054, .068, .082, .088, .088], [-.092, -.082, -.090, -.110, -.122, -.112, -.098], 2.2, np.abs(X)); f = f - .007 * np.exp(-(X / .016)**2) * (g.y > 0)          # a ridge down the front
    top = .512 - .030 * np.clip(g.y / .1, 0, 1); low = .152 - .016 * np.clip(g.y / .08, -1, 1) * -1; s = I(.004, f, -(f + .014), g.z - top, low - g.z); fl = I(.003, f - .008, -(f + .010), np.abs(g.z - low - .010) - .011); shape('GreaveR', g, U(.006, s, fl), STEEL, 4600)
    shape('GreaveRimR', g, I(.002, f - .004, -(f + .015), np.abs(g.z - top + .006) - .007), STEELL, 1300); shape('GreaveFlareR', g, I(.002, f - .0115, -(f + .010), np.abs(g.z - low - .003) - .0045), STEELL, 1300)
    P = lambda s_, y, z: (np.interp(z, [.15, .575], [AN[0], KN[0]]) + s_ * .10, y, z)
    for s_, k in ((1, 'O'), (-1, 'I')):
        stroke(f'GreaveSeam{k}R', g, f, [P(s_, -.030, .490), P(s_, -.034, .40), P(s_, -.026, .28), P(s_, -.022, .175)], .0062, STEELD, .0016, 30, 2, .5)
        for j, z in enumerate((.455, .205)): p, n = on(g, f, P(s_, .004, z), .001); rivet(f'GRivet{k}{j}R', p, n, .0085)
    for i, (y, z, w, a) in enumerate(((.08, .40, .016, 40), (.06, .27, .014, -30), (-.10, .36, .018, 20))): decal(f'GWorn{i}R', g, f, (P(1 if i % 2 else -.3, y, z)), (1, 0, 0), [(u * w * math.cos(math.radians(a)) - v * .003 * math.sin(math.radians(a)), u * w * math.sin(math.radians(a)) + v * .003 * math.cos(math.radians(a))) for u, v in ((-1, 0), (0, 1), (1, .2), (.2, -1))], RUST, .0018, 2)
def boot():
    g = Grid((.12, -.17, -.006), (.42, .27, .22), .0050); r = rot(0, 0, -13); q = lambda x, y, z: tuple(V3((AN[0], AN[1], 0)) + V3(r) @ V3((x, y, z)))
    f = U(.045, g.cone(q(0, -.012, .150), q(0, -.020, .070), .066, .070), g.box(q(0, .040, .060), (.064, .120, .050), .045, r), g.cone(q(.002, .125, .052), q(.006, .180, .046), .066, .056)); f = U(.03, f, g.ball(q(0, -.058, .060), (.060, .058, .056))); f = I(.004, f, .020 - g.z)
    u, v = (g.x - AN[0]) * r[0][1] + (g.y - AN[1]) * r[1][1], (g.x - AN[0]) * r[0][0] + (g.y - AN[1]) * r[1][0]; shape('BootR', g, f, STEEL, 3600)
    lam = [(.052, .150, .013), (.112, .088, .006)]                                                       # two plates lapping over the instep
    for i, (y0, z0, l) in enumerate(((.036, .112, .017), (.092, .080, .010))):
        d = np.abs((u - y0) * .80 + (g.z - z0) * -.60 + 1.6 * v * v) - .030; shape(f'Lame{i}R', g, I(.003, f - l, -(f - .001), d, .045 - g.z), STEEL, 1200); shape(f'LameRim{i}R', g, I(.002, f - l - .003, -(f - .002), np.abs(d + .005) - .0055, (y0 - u) - (g.z - z0) * -.75 - .0, .045 - g.z), STEELL, 800)
    s = I(.003, f - .010, g.z - .030, -g.z); shape('SoleR', g, s, SOLE, 900); shape('WeltR', g, I(.003, f - .0065, np.abs(g.z - .036) - .008), STEELL, 1100)
    for s_ in (1, -1): p, n = on(g, f - .013, q(s_ * .07, .040, .085), .001); rivet(f'BRivet{s_}R', p, n, .0080)

# ---------------------------------------------------------------- her living arm
def armR():
    g = Grid((.17, -.13, 1.02), (.60, .15, 1.66), .0052); up = U(.02, g.cone(SH, EL, .078, .058), g.cone(tuple(SH + UA * .06 + V3((0, .020, 0))), tuple(SH + UA * .20 + V3((0, .012, 0))), .054, .042), g.cone(tuple(SH + UA * .06 + V3((.004, -.022, 0))), tuple(SH + UA * .22 + V3((.004, -.012, 0))), .054, .042))
    q = (g.x - SH[0]) * UA[0] + (g.y - SH[1]) * UA[1] + (g.z - SH[2]) * UA[2]; L = np.linalg.norm(EL - SH); fo = U(.014, g.cone(EL, WR, .054, .038), g.cone(tuple(EL + FA * .03 + V3((.008, .008, 0))), tuple(EL + FA * .16), .056, .042)); f = U(.02, up, fo)
    shape('SkinR', g, I(.004, up, q - L * .99, L * .30 - q), SKIN, 1800)
    sl = up - .010 - .004 * np.sin(q * 70); shape('SleeveR', g, I(.004, sl, q - L * .52, -(up - .001) if False else -q - .05), WINED, 1400)
    e = (g.x - EL[0]) * FA[0] + (g.y - EL[1]) * FA[1] + (g.z - EL[2]) * FA[2]; lo = U(.02, fo, g.ball(tuple(EL), .058)); shape('LowSleeveR', g, I(.004, lo - .008 - .003 * np.sin(e * 80 + 1), -.018 - e, e - .13), WINED, 1500)
    ring = lambda n, at, w, th, mt, ff=f, lift=.004, tl=(0, 0): band(n, g, ff, [at + (e1 * math.cos(a) + e2 * math.sin(a)) * .075 + UA * (tl[0] * math.cos(a) + tl[1] * math.sin(a)) * .075 for a in np.linspace(0, 2 * math.pi, 15)[:-1]], w, th, mt, True, 1, lift)
    e1 = unit(np.cross(UA, (0, 1, 0))); e2 = np.cross(UA, e1); ring('CuffR', SH + UA * (L * .53), .030, .0070, HIDE, up - .009, .002); ring('ElbowStrapR', EL - UA * .020, .028, .0070, HIDE, up, .003)
    # leather on the inside of the forearm, steel on the outside
    a1 = unit(np.cross(FA, (0, 1, 0))); a1 = a1 if a1[0] > 0 else -a1; a2 = np.cross(FA, a1); LF = np.linalg.norm(WR - EL); s1 = (g.x - EL[0]) * a1[0] + (g.y - EL[1]) * a1[1] + (g.z - EL[2]) * a1[2]
    ga = Grid((.33, -.10, .99), (.60, .15, 1.34), .0044); e = (ga.x - EL[0]) * FA[0] + (ga.y - EL[1]) * FA[1] + (ga.z - EL[2]) * FA[2]; s1 = (ga.x - EL[0]) * a1[0] + (ga.y - EL[1]) * a1[1] + (ga.z - EL[2]) * a1[2]
    fo = U(.014, ga.cone(EL, WR, .054, .038), ga.cone(tuple(EL + FA * .03 + V3((.008, .008, 0))), tuple(EL + FA * .16), .056, .042)); le = fo - .010; shape('BracerR', ga, I(.004, le, -(fo - .001) if False else -1 + 0 * e, .066 - e, e - LF - .006), HIDE, 1700)
    fan = np.clip((e - .07) / .19, 0, 1); pl = fo - .024 + .006 * np.sin(math.pi * fan) - .012 * np.clip(1 - fan * 5, 0, 1); shape('VambraceR', ga, I(.004, pl, -(pl + .010), .062 - e, e - LF + .006, -.004 - s1), STEEL, 2400)
    for k, (a, b) in enumerate(((.062, .076), (LF - .020, LF - .006))): shape(f'VambraceRim{k}R', ga, I(.002, pl - .0045, -(pl + .011), a - e, e - b, -.005 - s1), STEELL, 900)
    for j, (t, sd) in enumerate(((.10, .85), (.10, -.85), (LF - .045, .75), (LF - .045, -.75))): p, n = on(ga, pl, EL + FA * t + (a1 * .55 + a2 * sd) * .07, .001); rivet(f'VRivet{j}R', p, n, .0072)
    for k, t in enumerate((.100, LF - .050)): band(f'BracerStrap{k}R', ga, le, [EL + FA * t + (a1 * math.cos(a) + a2 * math.sin(a)) * .07 for a in np.radians((95, 125, 155, 180, 205, 235, 265))], .022, .0060, HIDED, False, 1, .002)
    # elbow cop
    p = EL + a1 * .036 + V3((.004, -.010, .004)); gc = Grid(tuple(p - .10), tuple(p + .10), .0042); b = gc.ball(tuple(p), (.056, .062, .060)); d = (gc.x - EL[0]) * a1[0] + (gc.y - EL[1]) * a1[1] + (gc.z - EL[2]) * a1[2]
    shape('ElbowR', gc, I(.004, b, -(b + .011), .012 - d), STEEL, 1500); shape('ElbowRimR', gc, I(.002, b - .004, -(b + .012), np.abs(d - .016) - .007), STEELL, 900); M = along(p + a1 * .046, p + a1); lathe('ElbowDiscR', [(.030, 0), (.034, .003), (.034, .013), (.029, .017), (.022, .017), (.019, .013), (0, .016)], STEEL, M, 22); lathe('ElbowLipR', [(.0345, .009), (.0350, .014), (.0285, .0195), (.0220, .0185)], STEELL, M, 22)
def gauntlet():
    k = .80; g = Grid((.40, -.06, .76), (.64, .22, 1.10), .0040); w = WR + HD * .004; h = hand(g, w, HD, HS, k, 1.06, .010, True); d, s, n = hand_axes(HD, HS); P = lambda t, a=0, b=0: w + (d * t + s * a + n * b) * k
    f = U(.012, h, g.cone(tuple(WR - FA * .03), tuple(WR + HD * .04), .037, .036)); shape('GloveR', g, f, HIDE, 4200)
    u, v, o = [(g.x - w[0]) * a[0] + (g.y - w[1]) * a[1] + (g.z - w[2]) * a[2] for a in (d, s, n)]
    pl = f - .013; box = I(.006, .012 - u, u - .128 * k, np.abs(v) - .094 * k, .004 - o); shape('BackR', g, I(.003, pl, -(f - .002), box), STEEL, 1500); shape('BackRimR', g, I(.002, pl - .003, -(f - .003), box + .0, -(box + .007)), STEELL, 1200)
    for i, (a, l, r) in enumerate([(.070, .150, .0265), (.024, .172, .0275), (-.023, .162, .0265), (-.068, .130, .0235)]):
        for j, (t0, t1, r0) in enumerate(((.012, .052, 1.0), (.42 * l, .70 * l, .92))):
            c0, c1 = P(.135 + t0, a * (1 + .5 * t0), .010), P(.135 + t1, a * 1.06, .010); q = g.cone(tuple(c0), tuple(c1), r * k * 1.06 * r0 + .0055, r * k * 1.02 * r0 + .0045); shape(f'Finger{i}{j}R', g, I(.002, q, .003 - o - .010 * j * 0 - (.006 if j else 0)), STEELL if j == 0 else STEEL, 420)
    cf = U(.0, g.cone(tuple(WR - FA * .012), tuple(WR + FA * .012), .048, .046)); shape('WristR', g, I(.003, cf, np.abs((g.x - WR[0]) * FA[0] + (g.y - WR[1]) * FA[1] + (g.z - WR[2]) * FA[2]) - .014), HIDED, 700)
def pauldron():
    """the big steel shoulder: a dome, a lame under it, a tall flange towards the neck and a round pin in front and behind"""
    g = Grid((.13, -.23, 1.36), (.50, .22, 1.82), .0052); C = V3((.268, -.004, 1.545)); ax = unit(V3((.86, 0, -.50)));  e = lambda v, c=C: (g.x - c[0]) * v[0] + (g.y - c[1]) * v[1] + (g.z - c[2]) * v[2]
    b = g.ball(tuple(C), (.158, .152, .150)); dn = unit(V3((.30, 0, -.95))); low = e(dn) - .040; inn = -(e(V3((1, 0, 0))) + .078)
    s = I(.005, b, -(b + .013), low, inn); shape('PauldronR', g, s, STEEL, 5200)
    fl = I(.004, b - .016 - .25 * np.clip(e(dn) - .016, 0, 1), -(b + .004), low - .010, .014 - e(dn), inn); shape('PauldronFlareR', g, fl, STEEL, 2400); shape('PauldronRimR', g, I(.002, b - .0215 - .25 * np.clip(e(dn) - .016, 0, 1), -(b + .0), np.abs(e(dn) - .048) - .0052, inn), STEELL, 1500)
    b2 = g.ball(tuple(C + V3((.004, 0, -.020))), (.134, .134, .150)); shape('LameR', g, I(.004, b2, -(b2 + .010), e(dn) - .118, .046 - e(dn), inn - .02), STEEL, 2000); shape('LameRimR', g, I(.002, b2 - .0035, -(b2 + .011), np.abs(e(dn) - .113) - .0062, inn - .02), STEELL, 1200)
    # flange: a tall curved wall standing on the dome beside her neck
    r = np.hypot(e(V3((0, 1, 0))), e(V3((0, 0, 1)))); a = np.arctan2(e(V3((0, 1, 0))), e(V3((0, 0, 1)))); R = .150 + .058 * np.clip(np.cos(a * .80), 0, 1)**1.1; x = e(V3((1, 0, 0))) + .078 + .42 * np.clip(r - .13, 0, 1); keep = np.abs(a) - 1.75
    shape('FlangeR', g, I(.004, np.abs(x) - .0075, r - R, .120 - r, keep * .15), STEEL, 2600); shape('FlangeRimR', g, I(.003, np.abs(x) - .0115, r - R - .003, R - .010 - r, keep * .15), STEELL, 2000)
    for y, k in ((1, 'F'), (-1, 'B')):
        p = C + V3((-.052, y * .136, -.038)); n = unit(V3((-.10, y, -.05))); M = along(p, p + n); lathe(f'Pin{k}R', [(.0480, -.020), (.0500, .002), (.0500, .018), (.0440, .024), (.0350, .024), (.0320, .018), (.0320, .014)], STEEL, M, 28); lathe(f'PinLip{k}R', [(.0505, .012), (.0515, .019), (.0440, .0265), (.0350, .0258)], STEELL, M, 28); lathe(f'PinBoss{k}R', [(.0300, .012), (.0285, .022), (.0200, .031), (0, .035)], STEELL, M, 22)
    for i, (d, w, a_) in enumerate((((.35, .85, .40), .022, 30), ((.75, .55, .35), .026, -35), ((.55, .25, .80), .022, 15), ((.45, -.70, .55), .024, 40), ((.85, -.30, .30), .022, -20), ((.60, .75, .02), .018, 60), ((.3, -.9, .15), .018, -50))):
        c, s_ = math.cos(math.radians(a_)), math.sin(math.radians(a_)); decal(f'PWorn{i}R', g, b, C + unit(d) * .15, (.3, 1, 0) if abs(d[0]) > .6 else (1, 0, 0), [(u * w * c - v * .0040 * s_, u * w * s_ + v * .0040 * c) for u, v in ((-1, 0), (-.3, .9), (.5, 1), (1, .1), (.4, -.9), (-.4, -1))], RUST if i % 3 else STEELL, .0018, 2)

# ---------------------------------------------------------------- the dead arm
def chisel(g, f, seeds, bite, crack=None, width=.0050, deep=.018, seed=1, grain=.0):
    """cut a smooth form into flat faces, one for each seed on it; between chosen neighbours the stone has split.
    crack(i, j, middle) says which"""
    P = np.array([hug(g, f, p, 0) for p in seeds]); N = np.array([slope(g, f, p) for p in P]); R = np.random.RandomState(seed); N = N + (R.rand(*N.shape) - .5) * .22; N /= np.linalg.norm(N, axis=1, keepdims=True); near = np.abs(f) < .035
    X = np.stack([g.x[near], g.y[near], g.z[near]], 1).astype(F); D2 = ((X**2).sum(1)[:, None] - 2 * X @ P.T.astype(F) + (P**2).sum(1)[None].astype(F)); k_ = 5; o = np.argpartition(D2, k_, axis=1)[:, :k_]; dd = np.take_along_axis(D2, o, 1); q = np.argsort(dd, 1); o = np.take_along_axis(o, q, 1); dd = np.take_along_axis(dd, q, 1)
    i1, i2 = o[:, 0], o[:, 1]; d1, d2 = np.sqrt(np.maximum(dd[:, 0], 0)), np.sqrt(np.maximum(dd[:, 1], 0)); h = np.full(len(X), -9., F)
    for c in range(k_): a = N[o[:, c]]; h = np.maximum(h, np.where((a * N[i1]).sum(1) > .15, ((X - P[o[:, c]]) * a).sum(1) + bite * .5, -9))
    body_ = f[near]; out = f.copy(); out[near] = np.maximum(body_, np.minimum(h, body_ + bite))
    split = np.full(f.shape, 1., F)
    if crack is not None:
        pair = np.minimum(i1, i2) * 1000 + np.maximum(i1, i2); L = np.linalg.norm(P[i1] - P[i2], axis=1); edge = (d2**2 - d1**2) / (2 * np.maximum(L, 1e-4)); ok = np.zeros(len(X), bool)
        for q in np.unique(pair):
            a, b = int(q // 1000), int(q % 1000)
            if a != b and crack(a, b, (P[a] + P[b]) / 2): ok |= pair == q
        w = np.where(ok, edge - width, 1.); split[near] = w; out = np.maximum(out, -np.maximum(split, -(f + deep)))
    return out, P
def tones(ob, P, seed, amount=.13):
    """every face of the stone a shade of its own"""
    me = ob.data; Q = np.array([v.co for v in me.vertices]); i = np.argmin(((Q[:, None] - P[None])**2).sum(2), 1); t = 1 + (np.random.RandomState(seed).rand(len(P)) - .5) * 2 * amount; ca = me.color_attributes['Color']; c = np.empty(len(ca.data) * 4); ca.data.foreach_get('color', c); c = c.reshape(-1, 4); c[:, :3] *= t[i][:, None]; ca.data.foreach_set('color', c.ravel())
def cut_stone(ob, flat=9, edge=.0022, seed=1, amount=.07, light=1.16):
    """clean cut rock: big flat faces, every one its own shade, the edges between them worn bright"""
    import bmesh
    me = ob.data; me.normals_split_custom_set_from_vertices([(0, 0, 0)] * len(me.vertices)) if me.has_custom_normals else None
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.triangulate(bm, faces=bm.faces); bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(flat), verts=bm.verts, edges=bm.edges); bmesh.ops.connect_verts_concave(bm, faces=bm.faces); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    old = len(bm.faces); R = np.random.RandomState(seed); lay_ = bm.faces.layers.float.new('tone')
    for q in bm.faces: q[lay_] = 1 + (R.rand() - .5) * 2 * amount
    if edge:
        es = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > math.radians(flat) and e.is_convex]; res = bmesh.ops.bevel(bm, geom=es, offset=edge, segments=1, affect='EDGES', profile=.5, clamp_overlap=True)
        for q in res['faces']: q[lay_] = light
    bmesh.ops.triangulate(bm, faces=[q for q in bm.faces if len(q.verts) > 4]); tone = [q[lay_] for q in bm.faces]; new = bpy.data.meshes.new(me.name); bm.to_mesh(new); bm.free(); [new.materials.append(m) for m in me.materials]; ob.data = new
    for a in list(new.color_attributes): new.color_attributes.remove(a)
    for q in new.polygons: q.use_smooth = False
    col = np.ones((len(new.loops), 4))
    for q, t in zip(new.polygons, tone): col[q.loop_start:q.loop_start + q.loop_total, :3] = t
    ca = new.color_attributes.new('Color', 'FLOAT_COLOR', 'CORNER'); ca.data.foreach_set('color', col.ravel()); new.color_attributes.active_color = ca; print(f'{ob.name}: {len(new.polygons)} faces, {old} cuts'); return ob
def rows(a, b, r0, r1, n, m, seed, phase=0.0):
    """seeds in rings along a limb"""
    R = np.random.RandomState(seed); a, b = V3(a), V3(b); u = unit(b - a); e1 = unit(np.cross(u, (0, 1, 0))); e2 = np.cross(u, e1); out = []
    for i in range(n):
        t = (i + .5 + (R.rand() - .5) * .35) / n; r = r0 + (r1 - r0) * t
        for j in range(m): q = 2 * math.pi * (j + .5 * (i % 2) + (R.rand() - .5) * .45) / m + phase; tt = t + (R.rand() - .5) * .45 / n; out.append(a + (b - a) * tt + (e1 * math.cos(q) + e2 * math.sin(q)) * r)
    return out
sh, el, wr = flip(SH), flip(EL), flip(WR); ua, fa = unit(el - sh), unit(wr - el); hd_, hs_ = flip(HD), flip(HS); BIG = .90
def stonearm(g):
    f = U(.03, g.cone(tuple(sh + ua * .06), tuple(el), .092, .074), g.cone(tuple(sh + ua * .09 + V3((0, .026, 0))), tuple(sh + ua * .21 + V3((0, .018, 0))), .066, .052), g.cone(tuple(sh + ua * .10 + V3((-.006, -.030, 0))), tuple(sh + ua * .23 + V3((-.004, -.018, 0))), .062, .048))
    fo = U(.03, g.cone(tuple(el), tuple(wr), .076, .054), g.cone(tuple(el + fa * .035 + V3((-.016, .010, 0))), tuple(el + fa * .15), .086, .064), g.cone(tuple(el + fa * .04 + V3((.012, -.012, 0))), tuple(el + fa * .16), .072, .052)); return U(.022, f, fo)
def armL():
    CUT[0] = 1
    g = Grid((-.63, -.16, .98), (-.14, .17, 1.60), .0050); f = stonearm(g) - .008; X = g.x * 21 + 1.3; Y = g.y * 19; Zz = g.z * 17
    r_ = f + .0055 * np.sin(X + 1.7 * np.sin(Zz)) * np.sin(Y + 2.1) + .0050 * np.sin(Zz * 1.3 + X * .6); ob = cut_stone(shape('StoneL', g, r_, STONE, 300), 13, .0024, 3)
    from mathutils.bvhtree import BVHTree
    tree = BVHTree.FromPolygons([v.co[:] for v in ob.data.vertices], [q.vertices[:] for q in ob.data.polygons])
    def on_rock(p, n_, up): h_ = tree.ray_cast(Vector(p + n_ * .05), Vector(-n_), .12); return (V3(h_[0]) if h_[0] is not None else V3(p)) + n_ * up
    def split(n, pts, w, back=False):                                                                    # px of the turnaround sheet
        P = []
        for x, y in pts: X_, Z_ = ((x - 1980) if back else (580 - x)) / 571, (1340 - y) / 571; P.append((X_, reach(g, f, X_, Z_, -1 if back else 1), Z_))
        P = [p for p in P if p[1] is not None and np.isfinite(p[1])]; d_ = np.r_[0, np.cumsum([np.linalg.norm(V3(b) - V3(a)) for a, b in zip(P, P[1:])])]; m_ = max(8, int(d_[-1] / .0085)); A = np.array(P); C_ = [V3([np.interp(t, d_, A[:, k]) for k in range(3)]) for t in np.linspace(0, d_[-1], m_)]
        for nm, ww, mt, up in ((n + 'D', w * 1.8, STONED, .0012), (n, w, RIFT, .0024)):
            V, Q = [], []
            for i_, p in enumerate(C_):
                nn = slope(g, f, p); t = unit(C_[min(i_ + 1, m_ - 1)] - C_[max(i_ - 1, 0)]); sd = unit(np.cross(nn, t)); h_ = ww / 2 * (.35 + .65 * min(1, 4 * min(i_ + .3, m_ - .7 - i_) / m_)) * (1 + .14 * math.sin(i_ * 2.4)); V += [tuple(on_rock(p + sd * h_ * u, nn, up)) for u in (-1, 0, 1)]
            for i_ in range(m_ - 1): Q += [(3 * i_ + k, 3 * i_ + k + 1, 3 * i_ + k + 4, 3 * i_ + k + 3) for k in (0, 1)]
            facing(make(nm, V, Q, mt), g, f, False)
    split('RiftA', [(726, 508), (733, 525), (741, 542), (740, 556), (734, 564), (734, 584)], .0100); split('RiftB', [(799, 576), (796, 590), (791, 604), (788, 628), (800, 658)], .0145); split('RiftC', [(800, 658), (820, 664), (840, 679), (850, 700), (854, 716), (859, 740)], .0120)
    split('RiftD', [(750, 618), (766, 626), (787, 631)], .0100); split('RiftE', [(800, 656), (800, 682)], .0070); split('RiftF', [(846, 650), (840, 680)], .0070)
    split('RiftG', [(1840, 509), (1828, 535), (1818, 556)], .0110, True); split('RiftH', [(1818, 556), (1785, 567), (1766, 592), (1757, 604), (1754, 630), (1757, 652)], .0085, True); split('RiftI', [(1818, 627), (1800, 640), (1780, 650), (1757, 653), (1745, 678)], .0135, True); split('RiftJ', [(1745, 678), (1711, 697), (1700, 730), (1696, 752)], .0110, True); split('RiftK', [(1818, 556), (1823, 584), (1810, 610), (1804, 630)], .0070, True)
def handL():
    CUT[0] = 1
    CAVITY[0] = .55
    g = Grid((-.68, -.08, .72), (-.38, .24, 1.13), .0042); w = wr + hd_ * .004; k = BIG; d, s, n = unit(hd_), None, None; d = unit(hd_); s = unit(V3(hs_) - d * (V3(hs_) @ d)); n = np.cross(s, d); n = n if n[0] < 0 else -n; P = lambda t, a=0, b=0: tuple(w + (d * t + s * a + n * b) * k)
    R3 = np.stack([n, s, d], 1).astype(F); f = g.box(P(.075, .002), (.040 * k, .094 * k, .078 * k), .022 * k, R3); f = U(.014, f, g.cone(P(.030, .055, -.016), P(.105, .094, -.026), .046 * k, .038 * k)); f = U(.02, f, g.cone(tuple(wr - fa * .05), tuple(wr + hd_ * .03), .048, .046)); S = []
    for i, (o, l, r) in enumerate([(.070, .150, .0285), (.024, .172, .0295), (-.023, .162, .0285), (-.068, .130, .0255)]):       # blunt squared fingers
        r *= k * 1.10; a, b, c, e = P(.130, o, .004), P(.135 + l * .45, o * 1.08, .008), P(.135 + l * .76, o * 1.06, -.006), P(.135 + l * .98, o * 1.04, -.028); f = U(.002, f, g.cone(a, b, r, r * .95), g.cone(b, c, r * 1.0, r * .88), g.cone(c, e, r * .94, r * .76)); f = U(.006, f, g.ball(P(.128, o, .020), .022 * k))
        for t0, t1 in ((.16, .30), (.55, .7), (.86, .98)):
            for b_ in (.05, -.05): S.append(P(.135 + l * (t0 + t1) / 2, o * 1.07, b_ if b_ > 0 else -.06))
            S.append(P(.135 + l * (t0 + t1) / 2, o * 1.07 + .03, 0)); S.append(P(.135 + l * (t0 + t1) / 2, o * 1.07 - .03, 0))
    t = [P(.075, .095, -.024), P(.135, .140, -.044), P(.205, .142, -.056)]; f = U(.010, f, g.cone(t[0], t[1], .038 * k, .033 * k), g.cone(t[1], t[2], .034 * k, .026 * k))
    S += [P(a, b, c) for a in (.02, .075, .125) for b in (-.075, -.02, .035, .085) for c in (.05, -.05)] + [P(.05, .12, -.02), P(.11, .15, -.03), P(.17, .16, -.05), P(.17, .12, -.06), P(.10, -.10, 0), P(.03, -.09, 0)] + rows(wr - fa * .06, wr + hd_ * .01, .06, .06, 2, 6, 5)
    cut_stone(shape('HandL', g, f, STONE, 1700), 9, 0, 4, .04)
def boulder():
    """the lump of rock that was her shoulder, scrap iron grown into it"""
    import bmesh
    C = V3((-.278, -.004, 1.556)); half = [(-.158, .055, 1.662), (-.162, .100, 1.640), (-.232, .082, 1.655), (-.292, .062, 1.640), (-.172, .132, 1.588), (-.245, .143, 1.604), (-.316, .112, 1.592), (-.170, .124, 1.530), (-.226, .149, 1.532), (-.300, .134, 1.516), (-.346, .080, 1.545), (-.364, .034, 1.502), (-.202, .118, 1.490), (-.262, .124, 1.468), (-.326, .100, 1.450), (-.352, .046, 1.440), (-.338, .040, 1.602), (-.200, .040, 1.505)]
    R = np.random.RandomState(5); P = half + [(x + (R.rand() - .5) * .014, -y * .97 - .006, z + (R.rand() - .5) * .014) for x, y, z in half]; bm = bmesh.new(); [bm.verts.new(p) for p in P]; h_ = bmesh.ops.convex_hull(bm, input=bm.verts); bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS'); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.faces.ensure_lookup_table()
    g = Grid((-.45, -.20, 1.38), (-.10, .20, 1.72), .0060); f = np.full(np.broadcast(g.x, g.y, g.z).shape, -9., np.float32)
    for q in bm.faces: n_ = q.normal; f = np.maximum(f, (n_[0] * g.x + n_[1] * g.y + n_[2] * g.z - n_.dot(q.verts[0].co)).astype(np.float32))
    me = bpy.data.meshes.new('BoulderL'); bm.to_mesh(me); bm.free(); me.materials.append(STONE); ob = bpy.data.objects.new('BoulderL', me); bpy.context.collection.objects.link(ob); cut_stone(ob, 7, .0034, 7, .06)
    def shard(n, v, long, r, up=None, tip=.62, mt=IRON):
        p = hug(g, f, C + unit(v) * .13, -.022); d = unit(v if up is None else up); m = 6; M = along(p, p + d); V, Q = [], []; RR = np.random.RandomState(n); tw = RR.rand()
        for z, rr in ((0, r * 1.08), (long * .30, r * 1.04), (long * .80, r * .86), (long, r * tip * .55)):
            for k in range(m): a = 2 * math.pi * (k + tw) / m; sk = 1 + .16 * math.sin(k * 2.3 + n); V.append(tuple(M @ Vector((rr * math.cos(a) * sk, rr * math.sin(a) * sk, z + (.10 * long * math.cos(a) if z == long else 0)))))
        for j in range(3):
            for k in range(m): Q.append((j*m+k, j*m+(k+1) % m, (j+1)*m+(k+1) % m, (j+1)*m+k))
        Q += [tuple(range(m))[::-1], tuple(3*m + k for k in range(m))]; ob = fix(make(f'Shard{n}L', V, Q, mt))
        for q in ob.data.polygons: q.use_smooth = False
        c = np.array([1.35 if abs(V3(q.normal) @ unit((.3, .5, .8))) > .62 else .95 for q in ob.data.polygons]); col = np.ones((len(ob.data.loops), 4)); [col.__setitem__((slice(q.loop_start, q.loop_start + q.loop_total), slice(0, 3)), c[q.index]) for q in ob.data.polygons]; ca = ob.data.color_attributes.new('Color', 'FLOAT_COLOR', 'CORNER'); ca.data.foreach_set('color', col.ravel()); ob.data.color_attributes.active_color = ca
    shard(1, (-.10, .20, .95), .135, .032, (-.42, .06, .90)); shard(2, (.52, .02, .85), .072, .021, (.02, .1, 1)); shard(3, (-.95, .05, .42), .080, .024, (-.96, .05, .30)); shard(4, (.22, .95, .06), .050, .031, None, 1.0, IRONL); shard(5, (-.26, .90, -.36), .036, .018, None, 1.0); shard(6, (-.15, -.95, .20), .050, .027, None, 1.0, IRONL); shard(7, (-.70, -.70, .25), .060, .018, None, .7); shard(8, (-.25, -.30, .92), .055, .018, (-.3, -.35, .9))
    p = el + V3((-.060, .012, -.030))                                                                    # and one at the elbow
    M = along(p, p + V3((-.85, .1, .5)));
    ob = lathe('Shard10L', [(.026, 0), (.024, .02), (.017, .045), (.006, .056), (0, .056)], IRON, M, 6); ob.data.set_sharp_from_angle(angle=.3)

# ---------------------------------------------------------------- head, traced off the designer's two close-ups (anka-front.png, anka-side.png)
FX = lambda px: (674 - px) / 1780; FZ = lambda py: (563 - py) / 1780; SY = lambda px: (690 - px) / 1740; SZ = lambda py: (547 - py) / 1740
def outline(X, Z, pts, soft=2):
    """signed distance to any closed outline in x/z, its corners rounded `soft` times"""
    P = [np.array(p, float) for p in pts]
    for _ in range(soft): P = [q for a, b in zip(P, P[1:] + P[:1]) for q in (a * .75 + b * .25, a * .25 + b * .75)]
    d = np.full(X.shape, 1e3); ins = np.zeros(X.shape, bool)
    for a, b in zip(P, P[1:] + P[:1]):
        e = b - a; t = np.clip(((X - a[0]) * e[0] + (Z - a[1]) * e[1]) / max(e @ e, 1e-12), 0, 1); d = np.minimum(d, np.hypot(X - a[0] - e[0] * t, Z - a[1] - e[1] * t))
        c = (a[1] > Z) != (b[1] > Z); ins ^= c & (X < (b[0] - a[0]) * (Z - a[1]) / (b[1] - a[1] + 1e-15) + a[0])
    return np.where(ins, -d, d)
def face_field(g):
    zs = [-.004, .003, .007, .013, .020, .027, .038, .052, .069, .090, .114, .140, .170, .200, .225, .245]
    wide = [.014, .0250, .0330, .0425, .0505, .0565, .0635, .0688, .0718, .0732, .0730, .0728, .0726, .0664, .0522, .020]
    front = [.080, .1030, .1100, .1140, .1145, .1138, .1160, .1190, .1185, .1180, .1185, .1225, .1205, .1085, .0850, .030]
    back = [.060, .0420, .0340, .0260, .0180, .0100, -.002, -.020, -.040, -.064, -.082, -.092, -.096, -.090, -.070, -.030]
    base = I(.010, profile_body(g, zs, wide, front, back, 2.38), -.0005 - g.z + .02 * np.clip(.045 - g.y, 0, .1))
    f = U(.020, base, g.ball((.045, .0800, .082), (.020, .022, .020), True))                                                                            # cheekbones
    f = cut(.014, f, g.ball((.0400, .1170, .1195), (.0240, .0170, .0125), True)); f = U(.014, f, g.cone((.012, .1060, .1400), (.052, .0850, .1500), .0100, .0080, True))   # eye hollows and brow bone
    f = U(.003, f, g.ball((.0410, .0800, .1200), (.0230, .0225, .0205), True))                                                                           # eyeballs
    f = U(.010, f, g.ball((0, .1010, .0135), (.0180, .0150, .0130)))                                                                                   # chin
    f = U(.022, f, g.cone((.047, .052, .034), (.056, .010, .058), .0135, .0125, True))                                                                       # the corner of her jaw
    lips = U(.004, g.cone((0, .1135, .0535), (.024, .0985, .0505), .0082, .0030, True), g.cone((0, .1095, .0425), (.018, .0990, .0445), .0098, .0045, True)); f = U(.006, f, lips)
    soft = f
    nose = U(.010, g.cone((0, .1085, .1260), (0, .1235, .0920), .0085, .0100), g.ball((0, .1275, .0815), (.0118, .0140, .0112)), g.ball((.0112, .1165, .0775), (.0078, .0125, .0078), True)); f = U(.009, f, nose); round_ = f
    f = cut(.0025, f, g.ball((.0085, .1225, .0690), (.0052, .0070, .0030), True, rot(0, 0, 18)))
    return f, base, soft, round_
def head():
    CUT[0] = 0.72
    """round strong face, soft nose, full lips, brown eyes under thick black brows"""
    CAVITY[0] = .25; g = Grid((-.100, -.110, -.012), (.100, .155, .252), .0028); f, base, soft, round_ = face_field(g)
    ax = g.ax; nose = ss_(.030 - .012 * ss_(.090, .104, g.z), .016 - .006 * ss_(.090, .104, g.z), ax) * ss_(.058, .068, g.z) * ss_(.136, .118, g.z); calm = blur(base, 5) * (1 - nose) + blur(round_, 6) * nose; w = 1 - .16 * nose
    obs = [shape('Head', g, f, SKIN, 5200, (calm, w))]
    ca = obs[0].data.color_attributes['Color']; c_ = np.empty(len(ca.data) * 4); ca.data.foreach_get('color', c_); c_ = c_.reshape(-1, 4); q_ = np.array([v.co for v in obs[0].data.vertices]); q_[:, 0] = np.abs(q_[:, 0])                       # warm cheeks, nose and chin
    b_ = lambda c, r_: np.exp(-(((q_ - np.array(c)) / np.array(r_))**2).sum(1)); h_ = np.clip(.95 * b_((.050, .085, .084), (.020, .05, .016)) + .55 * b_((0, .140, .080), (.016, .02, .012)) + .25 * b_((0, .115, .012), (.016, .03, .010)) + .5 * b_((.040, .105, .134), (.024, .03, .010)), 0, 1)[:, None]; c_[:, :3] *= 1 - h_ * np.array([.03, .20, .22]); ca.data.foreach_set('color', c_.ravel())
    # her ears: a rim, a bowl, a lobe
    e = Grid((.050, -.060, .055), (.110, .025, .150), .0018); R_ = rot(-9, 0, -22); c = (.0790, -.018, .1050)
    ear = e.ball(c, (.0068, .0180, .0320), False, R_); ear = cut(.004, ear, e.ball((.0860, -.0135, .1090), (.0055, .0115, .0205), False, R_)); ear = U(.003, ear, e.cone((.0800, -.0140, .1230), (.0830, -.0200, .0980), .0028, .0024), e.cone((.0775, -.0030, .1010), (.0770, -.0030, .0930), .0040, .0036)); ear = U(.006, ear, e.ball((.0765, -.0095, .0790), (.0050, .0085, .0095)))
    bowl = e.ball((.0860, -.0135, .1090), (.0080, .0105, .0190), False, R_); bowl = cut(.001, bowl, e.cone((.0800, -.0140, .1230), (.0830, -.0200, .0980), .0036, .0030)); a = shape('EarR', e, ear, SKIN, 700); q_ = shape('EarInR', e, I(.0006, ear - .0007, -ear - .003, bowl), mat('ear_in', '9c5847'), 200); ml = [mirror(a, 'EarL'), mirror(q_, 'EarInL')]
    for o_ in ml: o_.data = o_.data.copy()
    obs += [a, q_] + ml
    # what is painted on her face, on a finer grid
    p = Grid((-.072, .050, .030), (.072, .135, .170), .00165); q, _, _, _ = face_field(p); X, Zp = p.x, p.z; A = np.abs(X)
    def paint(n, pts, mt, lift, t, both=True, soft=2, unit_=True):
        d = outline((A if both else X)[:, 0, :] if X.ndim == 3 else X, Zp[:, 0, :], pts, soft)[:, None, :]; obs.append(shape(n, p, I(.0008, q - lift, -q - .0035, d + 0 * q, .055 - p.y), mt, t))
    E = lambda pts: [((x - 674) / 1780, (563 - y) / 1780) for x, y in pts]
    paint('LidShade', E([(710, 351), (721, 337), (734, 328), (749, 325), (764, 328), (780, 337), (770, 345), (745, 365), (722, 362)]), mat('lid_shade', 'a8604c'), .0005, 320)
    paint('Lash', E([(708, 358), (715, 349), (727, 337), (740, 330.5), (755, 330.5), (768, 334), (778, 337), (789, 335), (784, 342), (777, 347), (770, 356), (758, 361.5), (744, 363), (728, 361), (717, 358)]), mat('lash', '17100f'), .0010, 520, soft=1)
    white = [(713, 356.5), (721, 349.5), (731, 342), (742, 338.8), (756, 339), (766, 341.5), (774, 345), (769, 351.5), (758, 357.5), (745, 359.5), (731, 358.5), (719, 357.5)]; paint('White', E(white), mat('eye', 'efe9e0'), .0018, 360, soft=1)
    ring_ = lambda r, cx, cy, lo=0.0: [(cx + r * math.cos(t), max(cy + r * math.sin(t), lo)) for t in np.linspace(0, 2 * math.pi, 21)[:-1]]
    paint('Iris', E(ring_(14.2, 743, 346.5, 336.5)), mat('iris', '7b4524'), .0025, 260, soft=0); paint('Pupil', E(ring_(7.0, 743, 345.5)), mat('pupil', '130c0c'), .0030, 120, soft=0)
    for m in (1, -1): obs.append(decal(f'Glint{m}', p, q, (m * FX(743) * -1 - .0025, .10, FZ(341)), (1, 0, 0), [(-.0014, -.0014), (.0014, -.0014), (.0014, .0014), (-.0014, .0014)], mat('glint', 'ffffff'), .0036, 1))
    paint('Brow', E([(696, 321), (697, 311), (704, 307), (722, 302), (745, 293), (767, 286), (779, 291), (793, 302), (801, 312), (786, 308), (775, 304.5), (762, 305.5), (742, 312), (722, 320.5), (708, 327), (700, 328)]), BROW, .0024, 460, soft=1)
    M = lambda pts: [((674 - x) / 1780, (563 - y) / 1780) for x, y in pts]
    paint('LipTop', M([(616, 474), (640, 468), (659, 462), (673, 465.5), (688, 462), (709, 468), (736, 473), (715, 478), (674, 479.5), (633, 478)]), LIP, .0006, 420, False, 1); paint('LipLow', M([(630, 478.5), (674, 480.5), (719, 478), (708, 489), (692, 498), (674, 500.5), (656, 498), (641, 490)]), mat('lip_low', 'c5766a'), .0006, 420, False, 1)
    paint('Mouth', M([(613, 473), (633, 476.5), (674, 477.5), (715, 476.5), (739, 472), (716, 479.8), (674, 481.5), (632, 480)]), mat('mouth_line', '5e2322'), .0013, 300, False, 0)
    # her neck is stone, split and lit on her left
    n = Grid((-.085, -.105, -.125), (.085, .075, .085), .0034); zz = [-.12, -.08, -.045, -.02, .01, .045, .08]; k = profile_body(n, zz, [.084, .072, .0610, .0575, .0565, .0560, .052], [.050, .046, .0440, .0445, .046, .040, .010], [-.090, -.084, -.074, -.067, -.062, -.060, -.058], 2.1)
    obs.append(shape('NeckStone', n, k, STONE, 1500, (blur(k, 3), .5 + 0 * k)))
    side = lambda pts, wd, nm, mt=RIFT, lf=.0012: obs.append(stroke(nm, n, k, [(-.050, SY(x) + .010, SZ(y)) for x, y in pts], wd, mt, lf, 18, 0, .45))
    side([(676, 455), (680, 474), (688, 493), (685, 521), (657, 547), (661, 575), (662, 604), (650, 640)], .0072, 'NeckRift0'); side([(657, 547), (643, 535), (638, 522), (626, 516)], .0040, 'NeckRift1'); side([(662, 598), (684, 603), (702, 600), (722, 582)], .0056, 'NeckRift2'); side([(702, 600), (716, 622), (712, 650)], .0044, 'NeckRift3')
    side([(740, 548), (727, 562), (722, 585)], .0026, 'NeckLine0', STONED, .0006); side([(722, 582), (752, 576), (782, 590), (800, 612)], .0026, 'NeckLine1', STONED, .0006); obs.append(stroke('NeckLine2', n, k, [(.030, .040, -.030), (.012, .046, -.036), (-.004, .046, -.030), (-.010, .046, -.055)], .0024, STONED, .0006, 14, 0, .4))
    place(obs, K, CHIN)
def hair():
    """short, white and thick: broad smooth locks that lie on one shape and fall from a parting on her left"""
    zs = np.array([0, .035, .060, .100, .140, .180, .204, .225, .240, .255, .266, .2745]); W = np.array([.106, .1150, .1200, .1210, .1190, .1120, .1045, .0960, .0855, .0700, .0510, .012]); F_ = np.array([.110, .124, .134, .142, .1475, .1475, .1440, .1300, .1170, .0980, .0720, .030]); B_ = np.array([-.092, -.104, -.112, -.1200, -.1235, -.1190, -.1090, -.0950, -.0810, -.0620, -.0420, -.005]); PW = 2.15
    def sec(z): return [smooth(np.asarray(z, float), list(zs), list(v)) for v in (W, F_, B_)]
    def val(p):
        w, a, b = sec(p[..., 2]); v = ((np.abs(p[..., 0]) / w)**PW + (np.abs(p[..., 1] - (a + b) / 2) / ((a - b) / 2))**PW)**(1 / PW); return np.where(p[..., 2] > zs[-1], 9.0, v)
    def cen(p): c = np.zeros_like(p); c[..., 1] = .012; c[..., 2] = np.minimum(p[..., 2], .130); return c
    def proj(p):
        c = cen(p); d = p - c; lo, hi = np.zeros(p.shape[:-1]), np.full(p.shape[:-1], 6.0)
        for _ in range(34): m = (lo + hi) / 2; o = val(c + d * m[..., None]) > 1; hi = np.where(o, m, hi); lo = np.where(o, lo, m)
        return c + d * lo[..., None]
    def nrm(p):
        e = .003; q = np.stack([val(p + d) - val(p - d) for d in np.eye(3) * e], -1); q = np.where(np.abs(q) > 2, np.sign(q) * 2, q); r = p - cen(p); r = r / np.linalg.norm(r, axis=-1, keepdims=True); q = q / np.maximum(np.linalg.norm(q, axis=-1, keepdims=True), 1e-9); q = q * .6 + r * .4; return q / np.linalg.norm(q, axis=-1, keepdims=True)
    def s_(px, py, hw, sd=-1):                                                                                          # a point of the side picture, on her left (-1) or her right (1)
        y, z = SY(px), SZ(py); w, a, b = [float(v) for v in sec(min(z, .272))]; c, d = (a + b) / 2, (a - b) / 2; t = (y - c) / d; o = max(abs(t) - .97, 0) * d * np.sign(t); t = np.clip(t, -.97, .97); return V3((sd * w * (1 - abs(t)**PW)**(1 / PW), c + d * t, min(z, .272))), hw / 1740, V3((0, o, max(z - .272, 0)))
    def f_(px, py, hw):                                                                                                 # a point of the front picture
        x, z = FX(px), FZ(py); w, a, b = [float(v) for v in sec(min(z, .272))]; c, d = (a + b) / 2, (a - b) / 2; t = x / w; o = max(abs(t) - .96, 0) * w * np.sign(t); t = np.clip(t, -.96, .96); return V3((w * t, c + d * (1 - abs(t)**PW)**(1 / PW), min(z, .272))), hw / 1780, V3((o, 0, max(z - .272, 0)))
    def m_(fx, sx, sy, hw): return V3((FX(fx), SY(sx), SZ(sy))), hw / 1760, V3((0, 0, 0))                                 # seen in both
    def x_(x, y, z, hw, o=(0, 0, 0)): return V3((x, y, z)), hw, V3(o)
    mk = []; NU = 7; US = np.linspace(-1, 1, NU)
    def lay(pts, lift=.0, th=.0075, free=False, mt=HAIR, n=13, tip=.004):
        k = len(pts); T = np.linspace(0, k - 1, n); C = np.array([p[0] for p in pts]); H_ = np.array([p[1] for p in pts]); O = np.array([p[2] for p in pts])
        def cr(A, t):
            i = min(int(t), k - 2); u = t - i; g_ = lambda j: A[j] if 0 <= j < k else (2 * A[0] - A[1] if j < 0 else 2 * A[-1] - A[-2]); a, b, c, d = g_(i - 1), g_(i), g_(i + 1), g_(i + 2); return .5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u * u + (3 * b - a - 3 * c + d) * u**3)
        P = np.array([cr(C, t) for t in T]); H1 = np.maximum(np.array([float(cr(H_[:, None], t)[0]) for t in T]), 0); O1 = np.array([cr(O, t) for t in T]); H1[-1] = 0
        if not free: P = proj(P)
        N = nrm(P); D = P + O1; V, Q = [], []
        for i in range(n):
            t = unit(D[min(i + 1, n - 1)] - D[max(i - 1, 0)]); nn = unit(N[i] - t * (N[i] @ t)); s = np.cross(t, nn); u = T[i] / (k - 1); h = H1[i]; up = lift * (1 - .0) + tip * u * u - .0040 * max(0, 1 - u / .10)**1.5; h *= .70 + .30 * min(1, u / .10)
            fat = th * min(1, (h / .009))**.8; row = P[i] + s[None] * (US[:, None] * h)
            if not free: row = proj(row)
            row = row + O1[i]; nr = nrm(row) if not free else np.repeat(nn[None], NU, 0)
            wrap = 1 - np.abs(US)**2.6; top = row + nr * (up * (u + (1 - u) * (.30 + .70 * wrap)) + fat * wrap)[:, None]; low = row[1:-1:2] + nr[1:-1:2] * (up - fat * .55)
            V += [tuple(v) for v in top] + [tuple(v) for v in low[::-1]]
        m = NU + len(US[1:-1:2])
        for i in range(n - 1):
            for j in range(m): Q.append((i * m + j, i * m + (j + 1) % m, (i + 1) * m + (j + 1) % m, (i + 1) * m + j))
        Q.append(tuple(range(m))); ob = fix(make(f'Lock{len(mk)}', V, Q, mt))
        tone = 1 + ((len(mk) * .618) % 1 - .5) * .07; col = np.ones((len(ob.data.vertices), 4)); ww = np.r_[[.74, .93, 1., 1.02, 1., .93, .74], [.72] * (m - NU)]
        for i in range(n): a_ = i / (n - 1); col[i * m:(i + 1) * m, :3] = (ww * tone * (.86 + .14 * min(1, a_ / .22)))[:, None]
        ca = ob.data.color_attributes.new('Color', 'FLOAT_COLOR', 'POINT'); ca.data.foreach_set('color', col.ravel()); ob.data.color_attributes.active_color = ca
        for q_ in ob.data.polygons: q_.use_smooth = True
        ob.data.set_sharp_from_angle(angle=1.05); mk.append(ob); return ob
    # what they lie on
    CAVITY[0] = .3; g = Grid((-.128, -.130, .010), (.128, .154, .282), .0034); f = profile_body(g, list(zs), list(W), list(F_), list(B_), PW) + .0020; f = np.maximum(f, g.z - .2735)
    f = f + .0060 * np.exp(-((g.x + .027) / .0065)**2) * ss_(-.03, .03, g.y)                                              # the parting
    line = smooth(g.z, [.010, .050, .100, .140, .170, .190, .205, .220, .235], [-.040, -.010, .040, .068, .092, .108, .126, .146, .18]); back_ = .020 + .55 * np.clip(g.y + .085, 0, .2)
    hole = outline(g.x[:, 0, :], g.z[:, 0, :], [(FX(a), FZ(b)) for a, b in [(722, 196), (750, 203), (771, 240), (787, 300), (797, 350), (798, 450), (798, 640), (546, 640), (548, 470), (556, 400), (588, 340), (621, 265), (655, 203), (690, 193)]], 1)[:, None, :]
    f = I(.005, f, g.y - line, back_ - g.z); f = cut(.004, f, np.maximum(hole, .012 - g.y) + 0 * f); f = cut(.004, f, g.ball((.135, -.014, .092), (.085, .034, .046), True)); mk.append(shape('Scalp', g, f, HAIR, 3000))
    S_ = lambda sd, pts: [s_(*p, sd) for p in pts]
    # round the back, lowest first: both sides, then the middle
    for sd in (-1, 1):
        lay(S_(sd, [(890, 300, 14), (893, 360, 15), (902, 395, 12), (928, 428, 0)]), .001); lay(S_(sd, [(865, 390, 18), (868, 440, 18), (870, 485, 13), (875, 523, 0)]), .001)
        lay(S_(sd, [(842, 380, 18), (848, 440, 19), (852, 490, 12), (858, 532, 0)]), .000); lay(S_(sd, [(822, 370, 18), (828, 440, 20), (834, 495, 14), (838, 538, 0)]), .002); lay(S_(sd, [(782, 380, 16), (786, 440, 20), (794, 495, 15), (803, 539, 0)]), .002)
        lay(S_(sd, [(772, 330, 14), (768, 385, 20), (757, 435, 20), (738, 480, 13), (710, 520, 0)]), .003); lay(S_(sd, [(765, 260, 16), (780, 335, 28), (796, 400, 23), (802, 440, 13), (804, 472, 0)]), .006)
        lay(S_(sd, [(800, 200, 18), (836, 290, 24), (858, 350, 21), (873, 400, 12), (890, 441, 0)]), .006); lay(S_(sd, [(845, 150, 16), (880, 230, 21), (902, 295, 17), (918, 335, 10), (952, 370, 0)]), .006)
    for x, dz in ((0, 0), (.036, .006), (-.036, .004)): lay([x_(x * .9, -.105, .150, .020), x_(x, -.120, .095, .022), x_(x * 1.05, -.110, .045, .015), x_(x * 1.2, -.098, .004 + dz, 0)], .003)
    for x, z1, o in ((.018, .062, -.014), (-.020, .055, -.016), (.052, .085, -.018), (-.054, .080, -.018)): lay([x_(x * .5, -.075, .235, .018), x_(x * .8, -.112, .170, .024), x_(x, -.121, .115, .019), x_(x * 1.25, -.118, z1, 0, (0, o, 0))], .007)
    for sd in (-1, 1):
        lay(S_(sd, [(745, 88, 14), (795, 150, 30), (838, 235, 32), (868, 300, 18), (900, 350, 0)]), .0055); lay(S_(sd, [(690, 80, 14), (725, 160, 36), (757, 240, 37), (785, 312, 21), (824, 368, 0)]), .0062)
    for x, o in ((.012, -.022), (-.030, -.020)): lay([x_(-.012, -.010, .272, .012), x_(x * .6, -.066, .250, .022), x_(x, -.106, .200, .024), x_(x * 1.5, -.119, .150, 0, (0, o, 0))], .0075)
    for sd in (-1, 1): lay(S_(sd, [(770, 88, 12), (820, 125, 20), (862, 185, 23), (895, 242, 14), (948, 281, 0)]), .0075)
    # beside her ear and her face
    for sd in (-1, 1):
        lay(S_(sd, [(640, 160, 16), (664, 250, 25), (677, 340, 19), (677, 430, 14), (664, 504, 0)]), .001); lay(S_(sd, [(604, 86, 16), (640, 138, 28), (682, 203, 26), (716, 243, 14), (762, 266, 0)]), .013)
    lay([m_(736, 500, 140, 10), m_(790, 545, 195, 26), m_(824, 592, 310, 31), m_(832, 620, 400, 32), m_(828, 626, 470, 25), m_(813, 612, 523, 14), m_(796, 594, 567, 0)], .003, free=True)
    lay([f_(727, 98, 12), f_(762, 100, 22), f_(812, 148, 26), f_(846, 225, 24), f_(864, 300, 15), f_(884, 372, 0)], .003); lay([f_(727, 124, 11), f_(756, 122, 20), f_(800, 172, 25), f_(834, 250, 24), f_(854, 325, 15), f_(868, 400, 0)], .0040)
    lay(S_(-1, [(548, 100, 14), (582, 178, 26), (612, 268, 32), (640, 335, 25), (668, 380, 12), (698, 409, 0)]), .009)
    lay([m_(724, 470, 174, 10), m_(748, 477, 186, 18), m_(782, 512, 232, 25), m_(806, 560, 310, 24), m_(813, 572, 375, 16), m_(800, 557, 439, 0)], .006, free=True)
    # her right side and the sweep over her brow
    lay([f_(470, 330, 18), f_(462, 410, 17), f_(467, 470, 13), f_(480, 524, 0)], .002); lay([f_(495, 350, 18), f_(488, 440, 17), f_(490, 490, 11), f_(500, 531, 0)], .003); lay([f_(490, 210, 14), f_(468, 280, 17), f_(450, 350, 12), f_(420, 418, 0)], .005)
    lay([m_(545, 560, 330, 20), m_(520, 590, 400, 22), m_(522, 600, 465, 20), m_(532, 598, 520, 13), m_(539, 594, 576, 0)], .003, free=True)
    lay([f_(690, 88, 8), f_(620, 88, 16), f_(552, 118, 19), f_(500, 172, 13), f_(437, 200, 0)], .011); lay([f_(704, 98, 8), f_(630, 105, 19), f_(560, 155, 26), f_(508, 222, 24), f_(466, 288, 16), f_(403, 337, 0)], .009); lay([f_(710, 115, 8), f_(645, 130, 21), f_(578, 188, 29), f_(530, 262, 28), f_(494, 325, 19), f_(445, 383, 0)], .007)
    lay([f_(716, 138, 7), f_(668, 156, 22), f_(615, 212, 32), f_(574, 290, 31), f_(542, 365, 24), f_(532, 418, 14), f_(544, 472, 0)], .005); lay([f_(718, 160, 6), f_(690, 178, 18), f_(669, 238, 21), f_(652, 305, 18), f_(630, 355, 11), f_(600, 400, 0)], .008)
    # over the crown, both ways from the parting, and the one that never lies down
    lay([x_(-.030, .050, .262, .012), x_(-.060, .030, .250, .024), x_(-.095, .012, .205, .024), x_(-.112, .000, .150, 0)], .006)
    lay([x_(-.026, .022, .268, .006), x_(-.020, .012, .279, .0125), x_(.006, -.004, .2895, .0100), x_(.040, -.022, .2830, 0)], 0, .006, True, tip=0)
    place(mk, K, CHIN)
finish('anka', dict(body=body, cuirass=cuirass, core=core, gorget=gorget, straps=straps, belt=belt, tassets=tassets, cloth=cloth, legs=legs, armR=armR, gauntlet=gauntlet, pauldron=pauldron, armL=armL, handL=handL, boulder=boulder, head=head, hair=hair))
