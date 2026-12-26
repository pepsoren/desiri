"""Morra's charge weapon, off concepts/round-4/sheet-morra-charge-a-3.png (the designer picked A, rails).
y runs to the muzzle, z up, x the right side; the origin is where the right hand holds the grip. Pixels are the sheet's right side view, 1025 a metre."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
import bmesh
ME = mat('metal', '9fafa2'); MEL = mat('metal_light', 'c3d0c1'); MED = mat('metal_dark', '66736c'); IN = mat('inside', '2b3338'); SEAM = mat('seam', '3a4544'); RUST = mat('rust', '8a7258')
ST = mat('steel', '85888b'); STL = mat('steel_light', 'b4b6b4'); WOOD = mat('wood', '7a4636'); WOODD = mat('wood_dark', '4b2a24'); WOODL = mat('wood_light', '9c6148'); BAM = mat('bamboo', 'a8895a'); BAML = mat('bamboo_light', 'cfab74'); LINE = mat('line', 'c0ab82'); LINED = mat('line_dark', '8a7654')
CL = [mat('cloth0', '5a566f'), mat('cloth1', '4a4860')]; PA = mat('patch', '7a8893'); EDGE = mat('cloth_edge', '22222d'); GL = mat('glow_stitch', '8fdcff', True); CH = mat('glow_charge', '65a3ca', True); CHL = mat('glow_shine', 'dcf8ff', True)
S = 1025.0; Y = lambda u: (u - 132) / S; Z = lambda v: (215 - v) / S; P = lambda u, v, x=0: (x, Y(u), Z(v)); K = lambda px: px / S
def plate(name, pts, x0, x1, mt, inset=.0):
    n = len(pts); cx, cy = np.mean(pts, 0); q = [((a - cx) * (1 - inset) + cx, (b - cy) * (1 - inset) + cy) for a, b in pts]
    V = [P(a, b, x0) for a, b in pts] + [P(a, b, x1) for a, b in q]; ob = fix(make(name, V, [tuple(range(n)), tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)], mt))
    for p in ob.data.polygons: p.use_smooth = False
    return ob
PU = [84, 100, 125, 150, 200, 250, 266, 290, 312]                                  # the housing: top, bottom and half width along it
TOP = [93, 84, 76, 73, 73, 72, 69, 69, 71]; BOT = [150, 158, 168, 175, 186, 191, 193, 194, 194]; HW = [24, 29, 35, 38, 40, 41, 43, 44, 44]
def housing(step=.0034):
    g = Grid((-.050, Y(78), Z(202)), (.050, Y(318), Z(60)), step); a, b, w = (smooth(g.y, [Y(p) for p in PU], v).astype(F) for v in ([Z(t) for t in TOP], [Z(t) for t in BOT], [K(t) for t in HW])); c, h = (a + b) / 2, (a - b) / 2
    e = ((g.ax / w)**2.7 + (np.abs(g.z - c) / h)**2.7)**(1 / 2.7); f = I(.004, g.dist((e - 1) * np.minimum(w, h)), Y(90) - g.y, g.y - Y(308))
    f = cut(.004, f, g.box((0, Y(203), Z(78)), (K(27), K(56), K(27)), .022)); f = cut(.010, f, g.box((0, Y(203), Z(70)), (.08, K(52), K(30)), .016))         # the window over the charge, its sides scooped low
    f = cut(.002, f, g.cone((0, Y(140), Z(112)), (0, Y(330), Z(112)), K(31)))        # and the bore it lies in
    f = cut(.002, f, g.box((0, Y(300), Z(131)), (K(31), K(30), K(24)), .010)); return g, f
def body():
    g, f = housing(); shape('Housing', g, f, ME, 3600)
    for k in (1, -1):
        def dab(n, pts, w, m, l=.0009): stroke(f'{n}{k}', g, f, [P(u, v, k * .05) for u, v in pts], w, m, l, 18)
        dab('Seam', [(96, 128), (150, 133), (200, 134), (246, 134)], .0024, SEAM); dab('SeamDown', [(258, 74), (257, 100), (257, 118)], .0020, SEAM); dab('SeamLow', [(257, 146), (257, 170), (257, 190)], .0020, SEAM)
        dab('Light', [(108, 92), (128, 84), (143, 82)], .0060, MEL); dab('Light2', [(268, 80), (286, 78), (300, 79)], .0060, MEL); dab('Dark', [(170, 172), (215, 183), (250, 186)], .0075, MED); dab('Dark2', [(104, 146), (125, 155), (150, 163)], .0060, MED)
        dab('Rust1', [(238, 118), (243, 126), (240, 136)], .0060, RUST); dab('Rust2', [(118, 98), (124, 106), (121, 112)], .0040, RUST); dab('Chip', [(222, 150), (229, 157), (224, 166)], .0045, MEL)
        for i, (u, v) in enumerate(((104, 121), (104, 143))): q = hug(g, f, P(u, v, k * .04), .0); n = slope(g, f, q); lathe(f'Screw{i}{k}', [(.0052, -.002), (.0050, .0020), (.0030, .0032), (0, .0034)], MED, along(tuple(q), tuple(q + n)), 9)
    # rear cap, turned
    lathe('Cap', [(0, 0), (K(17), 0), (K(21), .003), (K(21), .008), (K(27), .010), (K(29), .014), (K(29), .022), (K(24), .026)], ME, along(P(74, 121), P(110, 121)), 22); lathe('CapRing', [(K(29.4), .0145), (K(29.9), .016), (K(29.9), .018), (K(29.4), .0195)], MED, along(P(74, 121), P(110, 121)), 22)
def grip():
    pts = [(116, 158), (174, 166), (176, 182), (170, 204), (158, 232), (146, 262), (141, 284), (130, 288), (108, 278), (88, 264), (92, 246), (104, 218), (114, 188)]
    g = Grid((-.032, Y(80), Z(296)), (.032, Y(184), Z(152)), .0030); zs = [Z(v) for v in (290, 262, 232, 204, 182, 160)]; fr = smooth(g.z, zs, [Y(u) for u in (138, 146, 158, 169, 174, 176)]).astype(F); bk = smooth(g.z, zs, [Y(u) for u in (84, 90, 100, 110, 116, 118)]).astype(F); hw = smooth(g.z, zs, [K(v) for v in (25, 25, 22, 22, 24, 25)]).astype(F)
    c, h = (fr + bk) / 2, (fr - bk) / 2; e = ((g.ax / hw)**2.5 + (np.abs(g.y - c) / h)**2.5)**(1 / 2.5); f = I(.006, g.dist((e - 1) * .022), -(g.z - Z(284) + (g.y - Y(114)) * .42), g.z - Z(158)); shape('Grip', g, f, WOOD, 1300)
    for k in (1, -1):
        for i, (q, w, m) in enumerate((([(156, 186), (140, 222), (120, 262)], .0026, WOODD), ([(136, 184), (126, 214), (108, 250)], .0022, WOODD), ([(148, 236), (138, 256), (130, 276)], .0022, WOODD), ([(126, 180), (116, 206), (102, 240)], .0062, WOODL), ([(150, 196), (146, 208), (142, 218)], .0050, WOODL))): stroke(f'Grain{i}{k}', g, f, [P(u, v, k * .03) for u, v in q], w, m, .0008, 14)
    tube('Guard', [P(172, 178), P(176, 196), P(186, 214), P(206, 224), P(230, 222), (0, Y(246), Z(208)), P(250, 188)], [.0048, .0046, .0044, .0042, .0042, .0046, .0050], ME, 8, 2); tube('Trigger', [P(206, 186), P(202, 196), P(200, 206), P(205, 216)], [.0044, .0042, .0034, .0022], STL, 7, 2)
def rails():
    for tag, v0, v1, s0, s1, sl in (('Top', 75, 102, 94, 109, 1), ('Low', 160, 188, 152, 168, -1)):
        g = Grid((-.030, Y(290), Z(max(v1, s1) + 6)), (.030, Y(902), Z(min(v0, s0) - 6)), .0036); m = (v0 + v1) / 2
        q = g.box((0, Y(598), Z(m)), (K(23.5), K(296), K((v1 - v0) / 2)), .0095); end = (g.y - Y(893)) + (g.z - Z(m)) * (.18 if sl > 0 else -.45); f = I(.003, q, end)
        f = cut(.002, f, g.box((0, Y(620), Z(109 if sl > 0 else 152)), (K(13), K(320), K(11)), .003)); shape('Rail' + tag, g, f, ME, 1500)
        for k in (1, -1): b = [(306, s0 if sl > 0 else s0), (890, s0), (890, s1), (306, s1)]; plate(f'Lip{tag}{k}', b, k * K(10.5), k * K(18), MED)
        fl = 101 if sl > 0 else 160; plate(f'Floor{tag}', [(306, fl - 2), (888, fl - 2), (888, fl + 2), (306, fl + 2)], -K(11.5), K(11.5), IN)
        for k in (1, -1):
            hi = v0 + 5 if sl > 0 else v0 + 5; stroke(f'RailLight{tag}{k}', g, f, [P(330, hi, k * .04), P(600, hi, k * .04), P(870, hi, k * .04)], .0044, MEL, .0008, 26)
            for i, (u, v, l, w, m_) in enumerate(((372, 91, 26, .0040, RUST), (655, 96, 18, .0034, RUST), (850, 88, 14, .0045, MEL), (520, 98, 40, .0024, MED), (764, 82, 22, .0024, MED)) if sl > 0 else ((402, 168, 24, .0042, RUST), (640, 180, 20, .0034, RUST), (842, 176, 22, .0040, MEL), (440, 183, 44, .0026, MED), (668, 170, 20, .0022, MED))): stroke(f'Wear{tag}{i}{k}', g, f, [P(u - l / 2, v, k * .04), P(u, v + 1.5, k * .04), P(u + l / 2, v - 1, k * .04)], w, m_, .0008, 10)
    # the hold under the front, lashed on
    g = Grid((-.036, Y(446), Z(220)), (.036, Y(630), Z(162)), .0034); us = [Y(u) for u in (452, 470, 540, 600, 616, 624)]; t, b = smooth(g.y, us, [Z(v) for v in (180, 170, 172, 169, 170, 180)]).astype(F), smooth(g.y, us, [Z(v) for v in (200, 212, 207, 203, 204, 194)]).astype(F); c, h = (t + b) / 2, (t - b) / 2
    f = I(.005, g.dist((((g.ax / K(29))**2.8 + (np.abs(g.z - c) / h)**2.8)**(1 / 2.8) - 1) * .018), Y(455) - g.y, g.y - Y(620)); shape('Hold', g, f, WOOD, 1000)
    for k in (1, -1):
        for i, (q, w, m) in enumerate((([(470, 190), (540, 189), (605, 186)], .0024, WOODD), ([(480, 201), (530, 199), (566, 197)], .0022, WOODD), ([(470, 178), (540, 180), (606, 177)], .0050, WOODL))): stroke(f'HoldGrain{i}{k}', g, f, [P(u, v, k * .05) for u, v in q], w, m, .0008, 14)
    for i, u in enumerate((490, 580)):
        for j, (a, b_) in enumerate(((-10, 9), (9, -9), (-3, 2))):
            r = K(1); L = [(x, Y(u + a + (b_ - a) * t), z) for t, x, z in ((0, .0245, Z(154)), (.12, .0262, Z(166)), (.42, .0312, Z(184)), (.80, .0300, Z(205)), (1, .0140, Z(214.5)))]
            for k in (1, -1): tube(f'Lash{i}{j}{k}', [(x * k, y, z) for x, y, z in L], .0024, BAML if j else BAM, 6, 1)
            if j < 2: tube(f'LashUnder{i}{j}', [(k_ * .0140, L[-1][1], Z(214.5)) for k_ in (1, 0, -1)], .0024, BAM, 6)
def plates():
    g, f = housing(.0042)
    def on(name, poly, k, mt, lift): c = np.mean(poly, 0); return decal(name, g, f, P(c[0], c[1], k * .045), (0, k, 0), [(K(u - c[0]), K(c[1] - v)) for u, v in poly], mt, lift, 4)
    def pad(name, poly, k, mt, th=.0026, rim=None):                                 # a metal patch, thick, with its rivets
        c = np.mean(poly, 0); on(name, poly, k, mt, th); n = len(poly); V = []
        for l in (.0002, th): V += [tuple(hug(g, f, hug(g, f, P(*p, k * .045), l), l)) for p in poly]
        fix(make(name + 'Side', V, [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)], rim or ST))
    def riv(name, u, v, k, l=.0026, r=.0042): q = hug(g, f, P(u, v, k * .045), l); n = slope(g, f, q); lathe(name, [(r, -.001), (r * .95, .0018), (r * .5, .0030), (0, .0033)], STL, along(tuple(q), tuple(q + n)), 8)
    pad('Patch', [(157, 122), (194, 113), (210, 150), (173, 164)], 1, ST)
    for i, (u, v) in enumerate(((165, 127), (190, 121), (202, 147), (177, 156))): riv(f'PatchRivet{i}', u, v, 1)
    for k in (1, -1):
        pad(f'Strap{k}', [(243, 132), (247, 123), (257, 120), (300, 120), (300, 143), (257, 143), (247, 140)], k, ME, .0030, MED); riv(f'StrapPin{k}', 254, 131.5, k, .0030, .0056)
        pad(f'Foot{k}', [(252, 171), (287, 169), (289, 193), (255, 193)], k, ST); riv(f'FootA{k}', 260, 181, k); riv(f'FootB{k}', 281, 181, k)
    # a scrap of kite cloth stuffed under the patch, hanging out of the window
    G = [[(176, 97, 1), (192, 95, 1), (207, 96, 1), (223, 99, 1)], [(184, 108, 1), (196, 109, 1), (207, 109, 1), (217, 107, 1)], [(191, 118, 1), (199, 120, 1), (207, 120, 1), (211, 116, 1)], [(195, 124, 1), (202, 122, 1), (209, 131, 1), (212, 126, 1)]]
    V = [tuple(hug(g, f, P(u, v, .045), .0055 + .002 * math.sin(i * 2.1 + j))) for j, r in enumerate(G) for i, (u, v, _) in enumerate(r)]; ob = facing(make('Scrap', V, [(j * 4 + i, j * 4 + i + 1, j * 4 + i + 5, j * 4 + i + 4) for j in range(3) for i in range(3)], CL[0]), g, f)
def charge():
    """what is in the window and what is ready between the rails"""
    z = Z(112); r = K(26)
    def capsule(name, a, b, r, z, mt): n = 6; lathe(name, [(r * math.sin(t), r - r * math.cos(t)) for t in np.linspace(0, math.pi / 2, n)] + [(r * math.cos(t), Y(b) - Y(a) - r + r * math.sin(t)) for t in np.linspace(0, math.pi / 2, n)], mt, along((0, Y(a), z), (0, Y(b), z)), 20)
    capsule('Tank', 142, 266, r, z, CH); capsule('Ready', 280, 385, K(21), Z(131), CH)
    def streak(name, a, b, r, z, ang, wide, mt):
        V = []; n = 10
        for i in range(n):
            t = i / (n - 1); y = Y(a) + (Y(b) - Y(a)) * t; w = wide * min(1, 5 * t + .25, 5 * (1 - t) + .25)
            for s in (-1, -.33, .33, 1): q = ang + s * w; V.append((math.sin(q) * r * 1.02, y, z + math.cos(q) * r * 1.02))
        ob = make(name, V, [(i * 4 + j, i * 4 + j + 1, i * 4 + j + 5, i * 4 + j + 4) for i in range(n - 1) for j in range(3)], mt); m = ob.data.polygons[4]
        if V3(m.normal) @ (V3(m.center) - V3((0, m.center[1], z))) < 0: ob.data.flip_normals()
    streak('TankShine', 164, 246, r, z, -.30, .22, CHL)
    for k in (1, -1): streak(f'ReadyShine{k}', 314, 366, K(21), Z(131), k * .95, .20, CHL)
    lathe('Seat', [(K(29), 0), (K(29), .010), (K(22), .012), (K(20), .008)], IN, along(P(298, 131), P(330, 131)), 20)
def fins():
    A, B, C, D = (V3((K(o), Y(u), Z(v))) for u, o, v in ((787, 27, 173), (731, 92, 194), (683, 108, 206), (700, 30, 177)))
    for k in (1, -1):
        m = V3((k, 1, 1)); plate(f'Rail{k}', [(683, 175), (689, 167), (797, 167), (803, 175), (797, 184), (689, 184)], k * K(22), k * K(27), ME)
        for i, u in enumerate((692, 794)): lathe(f'Bolt{i}{k}', [(.0062, 0), (.0060, .003), (.0035, .0046), (0, .005)], MED, frame(P(u, 175.5, k * K(27)), (0, k, 0), (0, 0, 1)), 9)
        q = lambda t: (A + (B - A) * t / .55) if t < .55 else (B + (C - B) * (t - .55) / .45)
        tube(f'PoleA{k}', [tuple((A + (B - A) * t) * m) for t in (-.02, .5, 1.06)], [.0060, .0056, .0052], BAM, 9); tube(f'PoleB{k}', [tuple((B + (C - B) * t) * m) for t in (-.08, .5, 1.10)], [.0052, .0046, .0038], BAM, 9)
        tube(f'PoleLight{k}', [tuple((A + (B - A) * t) * m + V3((0, .0008, .0020))) for t in (.06, .5, .96)], .0044, BAML, 7); tube(f'PoleLightB{k}', [tuple((B + (C - B) * t) * m + V3((0, .0008, .0018))) for t in (.05, .5, 1.02)], [.0040, .0036, .0030], BAML, 7)
        for i, t in enumerate((.44, .49, .55, .60, .955)): a, b = q(t - .012) * m, q(t + .012) * m; lathe(f'Tie{i}{k}', [(.0050, 0), (.0072, .001), (.0072, .0032), (.0050, .0042)], LINE if i % 2 else LINED, along(tuple(a), tuple(b)), 9)
        n, r = 13, 9; G = []
        for j in range(r):
            v = j / (r - 1)
            for i in range(n):
                t = i / (n - 1); root = A + (D - A) * t; pole = q(t * .97); torn = (1 - v * .15) * t; p = root + (pole - root) * v; back = V3((0, 1, 0)) * (K(9) * math.sin(math.pi * v) + K(5) * math.sin(v * 13 + k)) * t**3; G.append((p + back + V3((0, 0, -1)) * K(5) * math.sin(math.pi * v) * math.sin(math.pi * t)) * m)
        N = unit(np.cross(B - A, D - A)) * m; N = N * (1 if N[2] > 0 else -1); idx = lambda i, j: j * n + i
        for s in (1, -1):
            cols = [[], []]
            for j in range(r - 1):
                for i in range(1, n - 1): cols[0 if i + j * .7 < 9 else 1].append((idx(i, j), idx(i + 1, j), idx(i + 1, j + 1), idx(i, j + 1)))
                cols[0].append((idx(0, 0), idx(1, j), idx(1, j + 1)))
            for c, Q in enumerate(cols):
                ob = make(f'Cloth{k}{s}{c}', [tuple(V3(p) + N * s * .0012) for p in G], Q, CL[c]); bm = bmesh.new(); bm.from_mesh(ob.data); bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS'); tot = sum((V3(f.normal) for f in bm.faces), np.zeros(3))
                if tot @ N * s < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
                bm.to_mesh(ob.data); bm.free()
        def at(t, v, s, l=.0024): return tuple(np.array([np.interp(v * (r - 1), range(r), [np.interp(t * (n - 1), range(n), [G[idx(i, j)][c] for i in range(n)]) for j in range(r)]) for c in range(3)]) + N * s * l)
        tube(f'Hem{k}', [tuple(G[idx(n - 1, j)]) for j in range(r)], .0017, EDGE, 5); tube(f'Root{k}', [tuple(G[idx(i, 0)]) for i in range(n)], .0015, EDGE, 5)
        for s in (1, -1):
            R = [(.70, .30), (.93, .26), (.95, .56), (.72, .60)]; ob = make(f'Patch{k}{s}', [at(a, b, s, .0026) for a, b in R], [(0, 1, 2, 3)], PA)
            if V3(ob.data.polygons[0].normal) @ N * s < 0: ob.data.flip_normals()
            for e, (a, b, L) in enumerate((((.42, .92), (.70, .60), 5), ((.72, .60), (.95, .56), 5), ((.70, .30), (.72, .60), 5), ((.50, .10), (.70, .30), 3))):
                for i in range(L):
                    t = (i + .5) / L; c, d = V3(at(a[0] + (b[0] - a[0]) * (t - .03), a[1] + (b[1] - a[1]) * (t - .03), s, .0032)), V3(at(a[0] + (b[0] - a[0]) * (t + .03), a[1] + (b[1] - a[1]) * (t + .03), s, .0032)); w = unit(np.cross(unit(d - c), N)); mid = (c + d) / 2; tube(f'Stitch{k}{s}{e}{i}', [tuple(mid - w * .0046), tuple(mid + w * .0046)], .0010, GL, 4)
def spool():
    M = frame(P(178, 143, -K(38)), (0, -1, 0), (0, 0, 1)); assert M.col[2][0] < 0
    lathe('Axle', [(.0075, 0), (.0075, K(56)), (.0050, K(59)), (0, K(59))], ST, M, 10)
    for j, z in enumerate((K(10), K(44))): lathe(f'Flange{j}', [(.007, z), (.0275, z), (.0290, z + .0014), (.0290, z + .0060), (.0275, z + .0074), (.007, z + .0074)], BAM, M, 24)
    lathe('FlangeFace', [(.0275, K(44) + .0076), (.0240, K(44) + .0077), (.0240, K(44) + .0076)], BAML, M, 24)
    n = 8; z0, z1 = K(17.8), K(44)
    for j in range(n): a = z0 + (z1 - z0) * j / n; w = (z1 - z0) / n; r = .0195 if j % 2 else .0184; lathe(f'Wound{j}', [(r - .003, a), (r, a + w * .25), (r, a + w * .75), (r - .003, a + w)], LINE if j % 3 else LINED, M, 18)
    lathe('Hub', [(.0110, K(52)), (.0105, K(55)), (0, K(55))], STL, M, 12)
    for j, a in enumerate((.4, 2.4, 4.5)): tube(f'Ring{j}', [tuple(M @ Vector((math.cos(a + t) * .0205, math.sin(a + t) * .0205, K(44) + .0082))) for t in (0, .35, .7)], .0008, WOODD, 4)
    plate('Clip', [(263, 152), (277, 152), (277, 172), (263, 172)], -K(40), -K(51), ST); plate('ClipSlot', [(266, 158), (274, 158), (274, 163), (266, 163)], -K(51), -K(51.6), IN)
    tube('Run', [tuple(M @ Vector((.0, .0195, K(30)))), P(230, 141, -K(60)), P(270, 160, -K(50))], .0020, LINE, 5, 1); tube('Loose', [P(270, 162, -K(51)), P(276, 176, -K(53)), P(286, 188, -K(52)), P(287, 204, -K(50)), P(292, 217, -K(49))], .0020, LINE, 5, 2)
finish('morra_charge', dict(body=body, grip=grip, rails=rails, plates=plates, charge=charge, fins=fins, spool=spool))
