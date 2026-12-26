"""Merjensy, measured off concepts/round-3/sheet-merjensy.png"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
H = Sheet(535, 541, 1345, 1280)
CREAM = mat('cream', 'f2dfbc'); RUST = mat('rust', '9a5232'); RUSTD = mat('rust_dark', '614232'); PIPE = mat('pipe', '74503c'); PIPEL = mat('pipe_light', '98613f'); IRON = mat('iron', '4b4c4a'); IRONL = mat('iron_light', '7a7a74')
DARK = mat('dark', '2a2628'); SHADE = mat('cream_dark', 'd2b083'); GREEN = mat('glow_green', '4dffa0', True); CORE = mat('glow_core', 'd8ffd8', True); PANE = mat('glow_pane', '17503c', True); GLASS = mat('glass', '8fc0ae'); GLASSL = mat('glass_light', 'c4e6dc'); WICK = mat('glow_wick', 'e8ffb0', True)
SH, EL, WR = H.p(405, 355, 1313), H.p(275, 582, 1337), H.p(162, 787, 1270)
HIP, KN, AN = H.p(440, 668, 1347), H.p(441, 940, 1330), H.p(442, 1222, 1357)
CAB = [(.141, H.y(1282), H.z(575)), (-.141, H.y(1282), H.z(575)), (-.150, H.y(1405), H.z(555)), (.150, H.y(1405), H.z(555)), (.166, H.y(1225), H.z(312)), (-.166, H.y(1225), H.z(312)), (-.166, H.y(1392), H.z(262)), (.166, H.y(1392), H.z(262))]
def rusty(name, M, w, h, seed, amount=1.0, mt=RUST):
    """chipped corners and edges on a face w x h"""
    r = np.random.default_rng(seed); P = []
    for sx in (-1, 1):
        for sy in (-1, 1):
            a, b = r.uniform(.055, .098, 2) * amount; q = [(0, 0), (a, 0), (a * .90, b * .10), (a * .74, b * .13), (a * .70, b * .30), (a * .46, b * .27), (a * .44, b * .52), (a * .30, b * .55), (a * .26, b * .80), (a * .10, b * .82), (0, b)]; q = [(x * r.uniform(.88, 1.12), y * r.uniform(.88, 1.12)) for x, y in q]; P.append([(sx * (w - x), sy * (h - y)) for x, y in q])
    for side in range(4):                                   # worn edges
        for _ in range(2):
            L, o = (h, w) if side < 2 else (w, h); m = r.uniform(-.55, .55) * L; n = 8; ln = r.uniform(.022, .055) * amount; dp = r.uniform(.004, .010); e = [(m - ln, 0)] + [(m - ln + 2 * ln * k / n, dp * r.uniform(.4, 1.2)) for k in range(1, n)] + [(m + ln, 0)]; sg = 1 if side % 2 else -1; P.append([((sg * (o - d), t) if side < 2 else (t, sg * (o - d))) for t, d in e])
    for _ in range(2):
        x, y = r.uniform(-.7, .7) * w, r.uniform(-.7, .7) * h; a, b = r.uniform(.006, .012, 2); P.append([(x + a * math.cos(t) * r.uniform(.6, 1.2), y + b * math.sin(t) * r.uniform(.6, 1.3)) for t in np.linspace(0, 2 * math.pi, 7)[:-1]])
    return flat(name, M, P, mt, .0022)
def cabinet():
    g = Grid((-.20, -.16, 1.28), (.20, .27, 1.95), .0065); f = solid(g, CAB, .016); shape('Cabinet', g, f, CREAM, 1500)
    c = [V3(p) for p in CAB]; mid = (c[0] + c[1] + c[4] + c[5]) / 4; v = c[4] + c[5] - c[0] - c[1]
    M = frame(mid, (-1, 0, 0), v)        # front face: u to its left (the viewer's right), v up
    w, h = .150, float(np.linalg.norm(v)) / 4
    flat('DoorGap', M, [[(-.117, -h + .032), (.117, -h + .032), (.121, h - .034), (-.121, h - .034)]], DARK, .0015)
    flat('Door', M, [[(-.112, -h + .037), (.112, -h + .037), (.116, h - .039), (-.116, h - .039)]], CREAM, .0045)
    flat('DoorShade', M, [[(-.112, -h + .037), (-.02, -h + .037), (.03, -.02), (-.03, .06), (-.09, .11), (-.114, .06)], [(.03, h - .06), (.09, h - .05), (.10, h - .12), (.05, h - .10)]], SHADE, .0058) if False else None
    D = M @ Matrix.Translation((0, 0, .004)); rusty('DoorRust', D, .113, h - .040, 5, .62); rusty('FrontRust', M, w - .008, h - .010, 2, .8)
    flat('Hinges', M, [[(-.140, z - .023), (-.092, z - .023), (-.092, z + .023), (-.140, z + .023)] for z in (h - .11, -h + .10)], IRON, .009)
    M2 = M @ Matrix.Translation((.088, .025, .014)); lathe('Handle', [(0, -.042), (.009, -.042), (.010, -.03), (.010, .03), (.009, .042), (0, .042)], DARK, M2 @ Matrix.Rotation(math.radians(-90), 4, 'X'), 8)
    b = (c[2] + c[3] + c[6] + c[7]) / 4; vb = c[6] + c[7] - c[2] - c[3]; hb = float(np.linalg.norm(vb)) / 4; rusty('BackRust', frame(b, (1, 0, 0), vb), .150, hb - .008, 9, .8)
    for s in (1, -1):
        q = (c[0] + c[3] + c[4] + c[7]) / 4 * V3((s, 1, 1)); rusty('SideRust' + 'RL'[s < 0], frame(q, (0, s, 0), (0, 0, 1)), .098, .215, 11 + s, .6)
    # stem and base of the head lantern
    lathe('NeckBase', [(0, .034), (.040, .034), (.046, .022), (.074, .018), (.080, .008), (.080, -.012), (0, -.012)], RUSTD, Matrix.Translation(H.p(541, 281, 1303)) @ Matrix.Rotation(math.radians(-16), 4, 'X'), 18)
    # spring and hips
    zs = np.linspace(H.z(612), H.z(572), 13); lathe('Spring', [(0, zs[0])] + [(.068 if i % 4 in (1, 2) else .054, z) for i, z in enumerate(zs)] + [(0, zs[-1])], IRON, n=16)
    g = Grid((-.16, -.14, 1.03), (.16, .16, 1.28), .0065); y = H.y; z = H.z
    shape('Hips', g, solid(g, [(.090, y(1296), z(711)), (-.090, y(1296), z(711)), (-.090, y(1386), z(711)), (.090, y(1386), z(711)), (.118, y(1283), z(613)), (-.118, y(1283), z(613)), (-.118, y(1398), z(613)), (.118, y(1398), z(613))], .014), CREAM, 700)
    fv = (0, y(1283) - y(1296), z(613) - z(711)); rusty('HipRust', frame((0, (y(1283) + y(1296)) / 2, (z(613) + z(711)) / 2), (-1, 0, 0), fv), .096, .078, 21, .6); rusty('HipRustB', frame((0, (y(1386) + y(1398)) / 2, (z(613) + z(711)) / 2), (1, 0, 0), (0, y(1398) - y(1386), .18)), .096, .078, 22, .6)
    lathe('HipAxle', [(0, -.20), (.030, -.20), (.030, .20), (0, .20)], IRON, along((0, HIP[1], HIP[2]), (1, HIP[1], HIP[2])), 12); lathe('ShoulderAxle', [(0, -.24), (.036, -.24), (.036, .24), (0, .24)], IRON, along((0, SH[1], SH[2]), (1, SH[1], SH[2])), 12)
def head():
    x, y = 0, H.y(1273); z = H.z
    tube('Stem', [H.p(541, 285, 1303), H.p(541, 250, 1288), H.p(541, 225, 1274), H.p(541, 205, 1273)], [.024, .022, .021, .024], IRON, 10, 1)
    lathe('Cup', [(0, z(218)), (.030, z(218)), (.058, z(204)), (.062, z(196)), (0, z(196))], IRON, Matrix.Translation((x, y, 0)), 14)
    def sq(name, a, za, b, zb, mt, k=.006, tris=260, step=.0055):
        g = Grid((-.13, y - .13, za - .02), (.13, y + .13, zb + .02), step); c = [(a, y + a, za), (-a, y + a, za), (-a, y - a, za), (a, y - a, za), (b, y + b, zb), (-b, y + b, zb), (-b, y - b, zb), (b, y - b, zb)]; return shape(name, g, solid(g, c, k), mt, tris)
    sq('LanternFloor', .078, z(197), .080, z(186), IRON); sq('LanternTop', .090, z(96), .092, z(86), IRON); sq('Eave', .110, z(87), .107, z(79), IRONL); sq('Roof', .100, z(81), .038, z(52), IRON, .008)
    lathe('Knob', [(0, z(54)), (.020, z(54)), (.016, z(47)), (0, z(47))], IRONL, Matrix.Translation((x, y, 0)), 10)
    tube('Ring', [(.023 * math.cos(t), y, z(35) + .023 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 13)[:-1]], .0065, IRON, 6, closed=True)
    lo, hi = .064, .083
    for sx in (1, -1):
        for sy in (1, -1): tube(f'Post{sx}{sy}', [(sx * lo, y + sy * lo, z(188)), (sx * hi, y + sy * hi, z(93))], .0105, IRON, 6)
    sq('Pane', .058, z(187), .076, z(95), PANE, .002, 60)
    bpy.data.objects['Pane'].data.flip_normals()
    T = Matrix.Translation((x, y, z(186))); lathe('Burner', [(0, .026), (.016, .025), (.022, .018), (.026, 0), (0, 0)], IRONL, T, 10)
    lathe('Flame', [(.0, .026), (.016, .030), (.026, .044), (.028, .058), (.022, .076), (.013, .094), (.007, .112), (.003, .130), (0, .142)], GREEN, T, 10)
    V, Q = [], []; rz = lambda zz: float(np.interp(zz, [.030, .044, .058, .076, .094], [.016, .026, .028, .022, .013])) + .0009
    for i in range(20):
        a = 2 * math.pi * i / 20; top = (.088, .064, .074, .060)[i % 4]; k = math.cos(math.pi / 10) if i % 2 else 1
        for zz in (.036, .046, .058, top): V.append(tuple(T @ Vector((rz(zz) * k * math.sin(a), -rz(zz) * k * math.cos(a), zz))))
    for i in range(20):
        for q in range(3): Q.append((i*4+q, ((i+1) % 20)*4+q, ((i+1) % 20)*4+q+1, i*4+q+1))
    fix(make('FlameHot', V, Q, CORE))
def rack():
    z, y = H.z(243), H.y(1372); e = .80
    pts = [(-e, y, z), (e, y, z)]; tube('Bar', pts, .0135, PIPE, 10)
    for s in (1, -1):
        c = V3((s * .838, y, z + .036)); tube('Scroll' + 'RL'[s < 0], [(s * e, y, z)] + [tuple(c + V3((s * .036 * math.sin(t), 0, -.036 * math.cos(t)))) for t in np.linspace(.1, 4.6, 13)], [.0135] * 11 + [.012, .010, .006], PIPE, 8)
        tube('Brace' + 'RL'[s < 0], [H.p(541 - s * 104, 322, 1372), H.p(541 - s * 125, 312, 1372), H.p(541 - s * 165, 280, 1372), H.p(541 - s * 215, 258, 1372), H.p(541 - s * 265, 250, 1372)], [.010, .010, .009, .008, .006], PIPE, 6, 1)
        g = Grid((s * .179 - .04, y - .05, 1.62), (s * .179 + .04, y + .05, 2.0), .0055); shape('Clamp' + 'RL'[s < 0], g, U(.003, g.box((s * .179, y, 1.80), (.015, .030, .165), .005), g.box((s * .179, y, z), (.019, .026, .030), .006)), RUSTD, 420)
def arms():
    up, lo = along(SH, EL), along(EL, WR); L1, L2 = math.dist(SH, EL), math.dist(EL, WR)
    lathe('BallR', [(.052 * math.sin(t), -.052 * math.cos(t)) for t in np.linspace(0, math.pi, 10)], RUSTD, Matrix.Translation(SH), 16); lathe('BallCapR', [(0, .047), (.026, .045), (.030, .036), (.026, .03)], PIPEL, along(SH, (SH[0] + .6, SH[1] + .8, SH[2] + .9)), 10)
    lathe('UpperR', [(0, .02), (.036, .03), (.037, .06), (.030, .12), (.025, L1 * .55), (.024, L1 - .07), (.030, L1 - .035), (.022, L1 - .01), (0, L1)], PIPE, up, 12)
    lathe('ForeR', [(0, 0), (.022, .01), (.033, .045), (.034, .075), (.027, L2 * .45), (.022, L2 - .05), (.021, L2), (0, L2)], PIPE, lo, 12)
    streaks('StreakUR', SH, EL, [.039, .032, .030, .0262, .0262], MARKS); streaks('StreakFR', EL, WR, [.0355, .0355, .0325, .0285, .0225], MARKS)
    ax = unit(np.cross(V3(EL) - V3(SH), (0, 1, 0)))
    disc('ElbowR', EL, ax, .040, .040)
    lathe('CuffR', [(.024, -.034), (.037, -.032), (.039, -.02), (.038, .004), (.033, .010), (.022, .010)], CREAM, along(WR, V3(WR) + V3(WR) - V3(EL)), 14)
    g = Grid((.62, .00, .58), (.92, .34, .96), .0042); D = (V3(H.p(128, 905, 1225)) - V3(WR)); shape('HandR', g, hand(g, V3(WR) + unit(D) * .010, D, (-.30, .95, .0), .86, .58, .003, True), PIPE, 2600)
    for o in [o for o in bpy.data.objects if o.name.endswith('R')]: mirror(o, o.name[:-1] + 'L')
def disc(name, p, ax, r, half):
    """cream wheels either side of a dark hub"""
    M = along(p, V3(p) + V3(ax)); w = half
    lathe('Hub' + name, [(0, -w * .9), (r * .62, -w * .9), (r * .62, w * .9), (0, w * .9)], IRON, M, 12)
    for i, s in enumerate((1, -1)):
        lathe(f'Wheel{i}' + name, [(r * .50, s * w * .42), (r * .96, s * w * .42), (r * 1.04, s * w * .55), (r * 1.04, s * w * .88), (r * .96, s * w), (r * .60, s * w), (r * .55, s * w * .9)], CREAM, M, 16); lathe(f'Pin{i}' + name, [(0, s * w * .97), (r * .40, s * w * .95), (r * .46, s * w * .86)], IRONL, M, 10)
def streaks(name, a, b, r, marks):
    M = along(a, b); L = math.dist(a, b); V, Q = [], []
    for ang, t0, t1, w in marks:
        b0 = len(V); m = 7
        for i in range(m):
            t = t0 + (t1 - t0) * i / (m - 1); ww = w * (.25 + .75 * math.sin(math.pi * min(max(i / (m - 1), .06), .94))) * (1 + .3 * math.sin(i * 2.3 + ang)); R = float(np.interp(t, [0, .15, .3, .5, 1], r)) + .0016
            for k in (-1, 0, 1): q = ang + k * ww / R; V.append(tuple(M @ Vector((R * math.sin(q), -R * math.cos(q), t * L))))
        for i in range(m - 1):
            for k in (0, 1): p = b0 + i * 3 + k; Q.append((p, p + 1, p + 4, p + 3))
    return make(name, V, Q, PIPEL)
MARKS = [(.4, .12, .46, .010), (2.3, .28, .62, .009), (3.9, .10, .38, .011), (5.2, .50, .88, .008), (1.3, .66, .90, .008)]
def legs():
    L1, L2 = math.dist(HIP, KN), math.dist(KN, AN)
    lathe('HipJointR', [(0, -.050), (.042, -.046), (.050, -.030), (.050, .030), (.042, .046), (0, .050)], PIPE, along(HIP, V3(HIP) + V3((1, 0, 0))), 16); lathe('HipPinR', [(0, .058), (.026, .056), (.032, .046)], IRON, along(HIP, V3(HIP) + V3((1, 0, 0))), 12)
    lathe('ThighR', [(0, .0), (.040, .01), (.041, .06), (.034, .12), (.030, L1 * .5), (.027, L1 - .08), (.031, L1 - .045), (.024, L1), (0, L1)], PIPE, along(HIP, KN), 12)
    lathe('ShinR', [(0, 0), (.026, .01), (.033, .045), (.038, .095), (.033, .17), (.026, L2 * .6), (.022, L2 - .05), (.022, L2), (0, L2)], PIPE, along(KN, AN), 12)
    streaks('StreakTR', HIP, KN, [.044, .038, .0335, .0312, .031], MARKS); streaks('StreakSR', KN, AN, [.036, .0385, .034, .029, .0232], MARKS)
    disc('KneeR', KN, (1, 0, 0), .046, .048); disc('AnkleR', AN, (1, 0, 0), .029, .040)
    g = Grid((.09, -.13, -.02), (.29, .25, .13), .0055); x = AN[0]
    heel = solid(g, [(x + .058, .03, 0), (x - .058, .03, 0), (x - .050, -.092, 0), (x + .050, -.092, 0), (x + .040, .015, .092), (x - .040, .015, .092), (x - .036, -.070, .092), (x + .036, -.070, .092)], .008)
    mid = solid(g, [(x + .062, .115, 0), (x - .062, .115, 0), (x - .058, .02, .010), (x + .058, .02, .010), (x + .046, .105, .058), (x - .046, .105, .058), (x - .042, .0, .088), (x + .042, .0, .088)], .008)
    toe = solid(g, [(x + .050, .205, 0), (x - .050, .205, 0), (x - .062, .112, 0), (x + .062, .112, 0), (x + .040, .200, .020), (x - .040, .200, .020), (x - .046, .108, .056), (x + .046, .108, .056)], .007)
    shape('FootR', g, U(.002, heel, mid, toe), PIPE, 700)
    for o in [o for o in bpy.data.objects if o.name.endswith('R')]: mirror(o, o.name[:-1] + 'L')
def lamp():
    """one hanging lantern, hanging from the origin; the rack holds three"""
    z = lambda px: (243 - px) / 535 + .002
    for tag, (x, k, dz) in dict(a=(H.x(145), 1, 0), b=(H.x(287), .93, .034), c=(H.x(935), 1, 0)).items():
        o = Matrix.Translation((x, H.y(1378), H.z(243))); T = o @ Matrix.Translation((0, 0, dz)) @ Matrix.Scale(k, 4); n = lambda s: f'Lamp_{tag}_{s}'
        t = lambda name, pts, r, mt, c=6, sm=0, cl=False: tube(n(name), [tuple(o @ Vector(p)) if name == 'Hook' else tuple(T @ Vector(p)) for p in pts], r, mt, c, sm, cl)
        t('Hook', [(-.020, 0, .002), (-.014, 0, .020), (.002, 0, .026), (.018, 0, .016), (.019, 0, -.006), (.006, 0, -.032), (-.004, 0, -.060), (-.013, 0, -.086 + dz * .5), (-.012, 0, -.112 + dz), (0, 0, -.1245 + dz), (.013, 0, -.114 + dz), (.014, 0, -.098 + dz)], .0072, IRON, 7, 1)
        t('Bail', [(-.066, 0, z(388)), (-.064, 0, z(345)), (-.040, 0, z(318)), (0, 0, (z(312))), (.040, 0, z(318)), (.064, 0, z(345)), (.066, 0, z(388))], .0038, IRONL, 5, 1)
        for s in (1, -1): t('Tube' + 'ab'[s < 0], [(s * .026, 0, z(369)), (s * .056, 0, z(376)), (s * .066, 0, z(400)), (s * .074, 0, z(438)), (s * .062, 0, z(462)), (s * .040, 0, z(468))], .0088, PIPE, 6, 1)
        L = lambda name, prof, mt, c=14: lathe(n(name), prof, mt, T, c)
        L('Cap', [(0, z(352)), (.012, z(353)), (.020, z(358)), (.032, z(362)), (.030, z(384)), (.038, z(388)), (.036, z(394)), (0, z(394))], PIPE)
        L('Glass', [(.026, z(393)), (.036, z(402)), (.047, z(424)), (.047, z(436)), (.036, z(454)), (.028, z(458))], GLASS)
        L('Base', [(0, z(456)), (.034, z(456)), (.038, z(464)), (.052, z(468)), (.058, z(476)), (.064, z(480)), (.066, z(488)), (0, z(488))], PIPE)
        L('Band', [(.053, z(469)), (.0605, z(474)), (.0605, z(478)), (.056, z(480))], PIPEL)
        bpy.data.objects[n('Glass')].data.flip_normals()
        L('Wick', [(0, z(456)), (.010, z(455)), (.013, z(446)), (.008, z(434)), (0, z(424))], WICK, 8)
        for i in range(4):
            M = T @ Matrix.Rotation(i * math.pi / 2 + .5, 4, 'Z') @ frame((0, .0475, z(430)), (-1, 0, 0), (0, 0, 1)); flat(n(f'Shine{i}'), M, [[(-.020, -.006), (-.011, -.014), (-.006, .022), (-.013, .028)]], GLASSL, .0006)
            a = i * math.pi / 2 + math.pi / 4; c = lambda r, zz, d=0: (r * math.sin(a + d), r * math.cos(a + d), z(zz)); t(f'Wire{i}', [c(.037, 400, -.7), c(.050, 430), c(.037, 456, .7)], .0022, IRON, 4, 1)
PARTS = dict(cabinet=cabinet, head=head, rack=rack, arms=arms, legs=legs, lamp=lamp)
finish('merjensy', PARTS)
