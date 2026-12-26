"""Morra's bolt thrower, off concepts/round-4/sheet-morra-thrower-3.png (its cloth a little larger, as on try 2).
y runs to the muzzle, z up, x the right side; the origin is the grip. Pictures are measured on the doubled crop: 1900 px a metre."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
WOOD = mat('wood', '73493a'); WOODD = mat('wood_dark', '4a2d28'); WOODL = mat('wood_light', '9a6246'); HOLD = mat('hold', '8a5f42'); HOLDL = mat('hold_light', 'b08058')
ST = mat('steel', '888a8a'); STL = mat('steel_light', 'b9b9b1'); STD = mat('steel_dark', '55565a'); DARK = mat('dark', '1c1a1e'); BAM = mat('bamboo', 'a8895a'); BAML = mat('bamboo_light', 'd0ac74'); BIND = mat('binding', '4f3f38'); LINE = mat('line', '9a8462'); FEA = mat('feather', 'c2ab80'); FEAD = mat('feather_dark', '8b7656')
CL = [mat('cloth0', '5a566f'), mat('cloth1', '665b6c'), mat('cloth2', '4a4860')]; PA = mat('patch', '7a8893'); THREAD = mat('thread', '15151c'); EDGE = mat('cloth_edge', '1f1f2a'); GL = mat('glow_stitch', '8fdcff', True)
S = 1900.0; Y = lambda u: (u - 470) / S; Z = lambda v: (150 - v) / S; P = lambda u, v, x=0: (x, Y(u), Z(v))
def plate(name, pts, x0, x1, mt, inset=.0):
    n = len(pts); cx, cy = np.mean(pts, 0); q = [((a - cx) * (1 - inset) + cx, (b - cy) * (1 - inset) + cy) for a, b in pts]
    V = [P(a, b, x0) for a, b in pts] + [P(a, b, x1) for a, b in q]; ob = fix(make(name, V, [tuple(range(n)), tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)], mt))
    for p in ob.data.polygons: p.use_smooth = False
    return ob
def rivet(name, u, v, x, r=.0045): lathe(name, [(r, 0), (r * .95, .0025), (r * .5, .0042), (0, .0045)], STL, frame(P(u, v, x), (0, 1 if x > 0 else -1, 0), (0, 0, 1)), 8)
PX = [40, 70, 150, 250, 325, 350, 372, 400, 440, 500, 570, 640, 700, 900, 1475]
TOP = [150, 146, 139, 131, 125, 134, 146, 150, 141, 118, 92, 74, 80, 82, 82]; BOT = [360, 354, 325, 288, 262, 253, 246, 238, 226, 208, 198, 194, 194, 195, 195]; HW = [43, 45, 45, 43, 38, 36, 35, 35, 37, 43, 46, 46, 45, 45, 44]
def stock():
    g = Grid((-.032, Y(34), Z(366)), (.032, Y(1478), Z(66)), .0036); a, b, w = (smooth(g.y, [Y(p) for p in PX], v).astype(F) for v in ([Z(t) for t in TOP], [Z(t) for t in BOT], [t / S for t in HW])); c, h = (a + b) / 2, (a - b) / 2
    e = ((g.ax / w)**3.6 + (np.abs(g.z - c) / h)**3.6)**(1 / 3.6); f = g.dist((e - 1) * np.minimum(w, h)); f = I(.003, f, Y(52) + .006 * ((g.z - Z(252)) / .055)**2 + (Z(252) - g.z) * .08 - g.y, g.y - Y(1473))
    f = cut(.003, f, U(.002, g.box((0, Y(1100), Z(72)), (.0085, .30, .012), .003)))                     # the groove the bolt lies in
    shape('Stock', g, f, WOOD, 3400)
    g2 = Grid((-.040, Y(995), Z(240)), (.040, Y(1310), Z(140)), .0034); top, bot = smooth(g2.y, [Y(x) for x in (1000, 1030, 1290, 1302)], [Z(x) for x in (170, 148, 148, 158)]), smooth(g2.y, [Y(x) for x in (1000, 1030, 1120, 1235, 1275, 1302)], [Z(x) for x in (212, 234, 228, 211, 226, 208)]); c, h = (top + bot) / 2, (top - bot) / 2
    e = ((g2.ax / .0290)**3.0 + (np.abs(g2.z - c) / h)**3.0)**(1 / 3.0); f2 = I(.004, g2.dist((e - 1) * .02), Y(1003) - g2.y, g2.y - Y(1300)); shape('Hold', g2, f2, HOLD, 900)
    for k in (1, -1):
        for i, (pts, w_, m) in enumerate([([(90, 330), (180, 292), (290, 252)], .0028, WOODD), ([(120, 176), (210, 168), (300, 158)], .0026, WOODD), ([(110, 236), (230, 214), (330, 196)], .0022, WOODD), ([(480, 160), (540, 112), (640, 92)], .0024, WOODD), ([(480, 160), (540, 178), (640, 180)], .0024, WOODD), ([(720, 160), (800, 163), (890, 158)], .0022, WOODD), ([(1000, 104), (1150, 108), (1330, 104)], .0020, WOODD), ([(720, 98), (800, 100), (900, 97)], .0020, WOODD), ([(90, 162), (190, 152), (300, 142)], .0068, WOODL), ([(500, 122), (560, 100), (630, 86)], .0052, WOODL)]): stroke(f'Grain{i}{k}', g, f, [P(x, z, k * .04) for x, z in pts], w_, m, .0008, 14)
        for i, (pts, w_, m) in enumerate([([(1030, 176), (1150, 172), (1280, 176)], .0022, WOODD), ([(1050, 204), (1140, 206), (1220, 194)], .0022, WOODD), ([(1040, 160), (1150, 157), (1280, 160)], .0055, HOLDL)]): stroke(f'HoldGrain{i}{k}', g2, f2, [P(x, z, k * .05) for x, z in pts], w_, m, .0008, 14)
        for i, (a, b) in enumerate(((694, 914), (970, 1258))): plate(f'glow{i}{k}', [(a, 120), (b, 120), (b, 128), (a, 128)], k * .0236, k * .0252, GL); plate(f'Slot{i}{k}', [(a, 114), (b, 114), (b, 134), (a, 134)], k * .0225, k * .0243, DARK)
def fittings():
    for i, (a, b, t, bt, w) in enumerate(((651, 690, 58, 204, .0262), (917, 966, 58, 206, .0262), (1400, 1453, 56, 198, .0270))):
        g = Grid((-.036, Y(a) - .008, Z(bt) - .010), (.036, Y(b) + .008, Z(t) + .010), .0032); f = g.box((0, Y((a + b) / 2), Z((t + bt) / 2)), (w, (b - a) / 2 / S, (bt - t) / 2 / S), .010); f = cut(.0015, f, g.box((0, Y((a + b) / 2), Z(t)), (.0078, .05, .008), .002)); shape(f'Band{i}', g, f, ST, 420)
        for k in (1, -1):
            for j, v in enumerate(((104, 160), (118,), (168,))[i]): rivet(f'Rivet{i}{j}{k}', (a + b) / 2, v, k * w)
            plate(f'BandShine{i}{k}', [(a + 6, t + 10), (a + 13, t + 8), (a + 13, bt - 14), (a + 6, bt - 12)], k * (w + .0002), k * (w + .0010), STL)
    for k in (1, -1): plate(f'Rail{k}', [(692, 71), (1472, 71), (1472, 83), (692, 83)], k * .0085, k * .0130, ST); plate(f'RailEdge{k}', [(692, 83), (1472, 83), (1472, 87), (692, 87)], k * .0225, k * .0236, STD)
    g = Grid((-.030, Y(1466), Z(170)), (.030, Y(1494), Z(74)), .0030); shape('Nose', g, g.box((0, Y(1478), Z(122)), (.0185, .0045, .0225), .008), ST, 260)
    g = Grid((-.034, Y(26), Z(372)), (.034, Y(80), Z(136)), .0036); bx = Y(52) + .006 * ((g.z - Z(252)) / .055)**2; shape('Butt', g, I(.004, g.ax - np.interp(g.z, [Z(362), Z(340), Z(170), Z(146)], [.0225, .0262, .0262, .0225]), np.abs(g.y - bx - (Z(252) - g.z) * .08) - .0068, g.z - Z(145), Z(362) - g.z), ST, 500)
    tube('Guard', [P(490, 200), P(512, 212), P(522, 236), P(545, 256), P(578, 262), P(612, 254), P(632, 232), P(638, 208), P(662, 200)], [.0030, .0034, .0036, .0040, .0042, .0040, .0036, .0034, .0030], ST, 7, 2); tube('Trigger', [P(560, 200), P(558, 216), P(566, 230), P(572, 243)], [.0036, .0034, .0028, .0016], STL, 6, 2)
    plate('Tang', [(512, 90), (560, 66), (580, 58), (652, 56), (652, 72), (600, 76), (560, 88)], -.0095, .0095, ST); plate('Latch', [(526, 74), (530, 58), (540, 60), (542, 72), (556, 74), (548, 86), (522, 90)], -.0050, .0050, STD); plate('Hook', [(690, 72), (694, 48), (706, 44), (712, 56), (712, 74)], -.0060, .0060, STD)
    lathe('TangPin', [(.0040, 0), (.0036, .003), (0, .004)], STL, frame(P(604, 60), (1, 0, 0), (0, 1, 0)), 8)
def bolt():
    lathe('Shaft', [(0, 0), (.0042, 0), (.0042, .405), (0, .405)], BAM, along(P(708, 61), P(1480, 61)), 8); lathe('ShaftTie', [(.0052, 0), (.0056, .004), (.0052, .009)], BIND, along(P(884, 61), P(910, 61)), 8); lathe('Nock', [(.0050, 0), (.0056, .006), (.0046, .012)], BIND, along(P(706, 61), P(740, 61)), 8)
    M = along(P(1470, 61), P(1553, 61)); V = [M @ Vector(p) for p in ((0, 0, .044), (.0085, 0, .012), (0, .0050, .010), (-.0085, 0, .012), (0, -.0050, .010), (.0045, 0, .0), (0, .0040, .0), (-.0045, 0, .0), (0, -.0040, 0))]
    ob = fix(make('Tip', [tuple(v) for v in V], [(0, 1, 2), (0, 2, 3), (0, 3, 4), (0, 4, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 8, 4), (4, 8, 5, 1), (5, 8, 7, 6)], STL))
    for p in ob.data.polygons: p.use_smooth = False
    F_ = [(744, 4), (738, 24), (752, 26), (756, 20), (762, 28), (790, 30), (795, 23), (801, 30), (820, 28), (850, 17), (876, 6), (880, 4)]
    for k in (1, -1):                                                                                     # two vanes, up and out
        for s in (0, 1):
            V = [(k * (h * .55 / S * 1.25 + (s - .5) * .0014), Y(u), Z(61) + h * .84 / S * 1.25) for u, h in F_]; ob = fix(make(f'Vane{k}{s}', V, [tuple(range(len(V)))], FEA)); ob.data.polygons[0].use_smooth = False
            if s != (k > 0): ob.data.flip_normals()
            ob.data.normals_split_custom_set([tuple(unit((-k * .5, 0, .85)))] * len(ob.data.loops))
        for j, (u, h) in enumerate(((770, 24), (800, 25), (826, 22))): tube(f'VaneLine{k}{j}', [(k * (6 * .55 / S * 1.25 + .001), Y(u + 14), Z(61) + 6 * .84 / S * 1.25), (k * (h * .55 / S * 1.25 + .0014), Y(u), Z(61) + h * .84 / S * 1.25)], .0009, FEAD, 4)
def bow_pt(t):
    """a pole from the body to its tip: (out, picture u)"""
    return tuple(np.interp(t, [0, .22, .48, .78, 1], c) for c in ([26, 85, 165, 240, 302], [1432, 1420, 1392, 1352, 1318]))
def bow():
    for k in (1, -1):
        pts = [bow_pt(t) for t in np.linspace(0, 1, 11)]; W = [(k * o / S, Y(u), Z(118)) for o, u in pts]
        tube(f'Pole{k}', W, list(np.linspace(.0108, .0074, 11)), BAM, 9, 1); tube(f'PoleLight{k}', [(x, y, z + .0030) for x, y, z in W[1:-1]], list(np.linspace(.0088, .0052, 9)), BAML, 7, 1); lathe(f'PoleEnd{k}', [(.0076, 0), (.0062, .0016), (0, .002)], BAML, along(W[-1], tuple(2 * Vector(W[-1]) - Vector(W[-2]))), 9)
        for j, t in enumerate((.10, .14, .18, .24, .28, .84, .875, .91)): a, b = bow_pt(t - .02), bow_pt(t + .02); A, B = Vector((k * a[0] / S, Y(a[1]), Z(118))), Vector((k * b[0] / S, Y(b[1]), Z(118))); r = np.interp(t, [0, 1], [.0112, .0078]); lathe(f'Tie{j}{k}', [(r, 0), (r + .0026, .002), (r + .0026, .005), (r, .007)], BIND, along(tuple(A), tuple(B)), 10)
        o, u = bow_pt(.88); tube(f'String{k}', [(k * o / S, Y(u), Z(114)), (k * .003, Y(716), Z(60))], .0021, LINE, 5)
def spool():
    M = frame(P(716, 180, -.0225), (0, 1, 0), (0, 0, -1)) if frame((0, 0, 0), (0, 1, 0), (0, 0, -1)).col[2][0] < 0 else frame(P(716, 180, -.0225), (0, 1, 0), (0, 0, 1))
    lathe('Axle', [(.0070, 0), (.0070, .058), (.0045, .060), (0, .060)], STD, M, 10)
    for j, z in enumerate((.010, .046)): lathe(f'Flange{j}', [(.006, z), (.0330, z), (.0345, z + .0012), (.0345, z + .0050), (.0330, z + .0062), (.006, z + .0062)], HOLD, M, 22)
    for j in range(8): r = .0225 if j % 2 else .0212; lathe(f'Wound{j}', [(r - .003, .0162 + j * .0037), (r, .0172 + j * .0037), (r, .0188 + j * .0037), (r - .003, .0199 + j * .0037)], LINE, M, 18)
    lathe('Hub', [(.0110, .0522), (.0105, .0555), (0, .056)], ST, M, 12); 
    for j, a in enumerate((.4, 2.4, 4.5)): tube(f'Ring{j}', [tuple(M @ Vector((math.cos(a + t) * .024, math.sin(a + t) * .024, .0524))) for t in (0, .35, .7)], .0008, WOODD, 4)
    tube('Loose', [tuple(M @ Vector((.0205, .004, .034))), P(676, 196, -.056), P(660, 226, -.060), P(664, 250, -.058)], .0022, LINE, 5, 2)
def cloth():
    for k in (1, -1):
        n, m = 15, 9; G = []
        for j in range(m):
            v = j / (m - 1)
            for i in range(n):
                q = i / (n - 1); o, u = bow_pt(.27 + .56 * q); torn = 1 - (.20 * max(0, 1 - abs(q - .34) / .07) + .13 * max(0, 1 - abs(q - .80) / .06) + .05 * math.sin(q * 9)); d = v * torn; sag = math.sin(math.pi * q); belly = math.sin(math.pi * min(v * .9, 1))
                G.append((k * (o + (8 - 16 * q) * d) / S, Y(u - (118 + 34 * (1 - q)) * d), Z(118 + 6 + (104 - 20 * sag) * d) + .004 * belly * math.sin(q * 11)))
        N = np.array([0, -.75, .66]); idx = lambda i, j: j * n + i
        for s in (1, -1):
            cols = [[], [], []]
            for j in range(m - 1):
                for i in range(n - 1): c = 0 if i < 5 + j // 2 else 1 if j < 5 or i > 10 else 2; q = (idx(i, j), idx(i + 1, j), idx(i + 1, j + 1), idx(i, j + 1)); cols[c].append(q)
            for c, Q in enumerate(cols):
                ob = make(f'Cloth{k}{s}{c}', [tuple(V3(p) + N * s * .0014) for p in G], Q, CL[c]); me = ob.data
                import bmesh
                bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS'); tot = sum((V3(f.normal) for f in bm.faces), np.zeros(3))
                if tot @ N * s < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
                bm.to_mesh(me); bm.free()
        at = lambda q, v, s=1, l=.0026: tuple(np.array([np.interp(v * (m - 1), range(m), [np.interp(q * (n - 1), range(n), [G[idx(i, j)][c] for i in range(n)]) for j in range(m)]) for c in range(3)]) + N * s * l)
        tube(f'Hem{k}', [G[idx(i, m - 1)] for i in range(n)], .0021, EDGE, 5); tube(f'SideA{k}', [G[idx(0, j)] for j in range(m)], .0018, EDGE, 5); tube(f'SideB{k}', [G[idx(n - 1, j)] for j in range(m)], .0018, EDGE, 5)
        for s in (1, -1):
            for e, (a, b) in enumerate((((.88, .10), (.56, .50)), ((.12, .14), (.56, .50)), ((.56, .50), (.60, .90)))):
                tube(f'Seam{k}{s}{e}', [at(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, s, .0020) for t in np.linspace(0, 1, 7)], .0009, THREAD, 4); L = 8 if e < 2 else 5
                for i in range(L):
                    t = (i + .5) / L; c, d = V3(at(a[0] + (b[0] - a[0]) * (t - .03), a[1] + (b[1] - a[1]) * (t - .03), s, .0032)), V3(at(a[0] + (b[0] - a[0]) * (t + .03), a[1] + (b[1] - a[1]) * (t + .03), s, .0032)); w = unit(np.cross(unit(d - c), N)); mid = (c + d) / 2; tube(f'Stitch{k}{s}{e}{i}', [tuple(mid - w * .0050 + unit(d - c) * .0012), tuple(mid + w * .0050 - unit(d - c) * .0012)], .0009, GL, 4)
            for e, (q0, v0, w, h) in enumerate(((.80, .58, .09, .17), (.24, .60, .08, .13))):
                R = [(q0 - w, v0 - h), (q0 + w, v0 - h * .8), (q0 + w * .9, v0 + h), (q0 - w * .9, v0 + h * .9)]; ob = make(f'Patch{k}{s}{e}', [at(a, b, s, .0030) for a, b in R], [(0, 1, 2, 3)], PA)
                if V3(ob.data.polygons[0].normal) @ N * s < 0: ob.data.flip_normals()
                for i in range(4):
                    a, b = R[i], R[(i + 1) % 4]
                    for t in (.2, .5, .8): c = (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t); o = ((c[0] - q0) * .16, (c[1] - v0) * .16); tube(f'Sew{k}{s}{e}{i}{t}', [at(c[0] - o[0], c[1] - o[1], s, .0036), at(c[0] + o[0], c[1] + o[1], s, .0030)], .0007, THREAD, 3)
finish('morra_thrower', dict(stock=stock, fittings=fittings, bolt=bolt, bow=bow, spool=spool, cloth=cloth))
