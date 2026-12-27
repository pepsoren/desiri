"""Sella, three rough ideas: a child and the mushroom that lived off her, now one. blender -b -P build/sella_rough.py -- a|b|c   x: her right, y: forward, z: up. About 1.3 m with the cap"""
import sys, os; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from kit import *
import face
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
K = sys.argv[-1]; T = Matrix.Translation; D = lambda *s: Matrix.Diagonal((*s, 1))
CAP, CAPD, SPOT, GILL, SMOCK, SMOCKD, SKIN_ = {'a': ('d97f8c', 'a9525f', 'f4e4d2', 'f0c4b4', 'b5a688', '8c7d64', 'e2c3a4'), 'b': ('c9b48e', '8d7455', 'f0e6cc', 'e8d6ae', '5b4a50', '41343b', 'd9c6ae'), 'c': ('ead9a8', 'b89f6c', 'fff4d4', '6b3f55', '8a4a5e', '6b3446', 'dccfae')}[K]
CM, CD, SP, GI, SM, SMD, SK = mat('cap', CAP), mat('cap_dark', CAPD), mat('spot', SPOT), mat('gill', GILL), mat('smock', SMOCK), mat('smock_dark', SMOCKD), mat('skin', SKIN_)
FL = mat('flesh', {'a': 'ead8c0', 'b': 'e6dcc6', 'c': 'e9e0c4'}[K]); BOOT = mat('boot', '4a3c38'); DARK = mat('dark', '221c24'); HR = mat('hair', {'a': '5a3a34', 'b': 'ece4d4', 'c': '3a2a30'}[K]); HOT = mat('glow_spore', {'a': 'ffe3c4', 'b': 'fff0b8', 'c': 'fff0b8'}[K], True)
CHIN = (0, .012, .800); KH = 1.06
SHR, ELR, WRR = V3((.108, -.004, .742)), V3((.205, -.012, .590)), V3((.268, .060, .455)); DD = unit(WRR - ELR); SS = (-.35, .92, 0)
def sdf(name, lo, hi, step, fn, mt, tris, M=Matrix()): g = Grid(lo, hi, step); o = shape(name, g, fn(g), mt, tris); o.matrix_world = M; return o
def axes(o, d, up):
    z = Vector(d).normalized(); y = Vector(up); y = (y - z * y.dot(z)).normalized(); x = y.cross(z); return Matrix(((x.x, y.x, z.x, o[0]), (x.y, y.y, z.y, o[1]), (x.z, y.z, z.z, o[2]), (0, 0, 0, 1)))
def dome(name, M, R, H, mt, gm, lip=.035, n=40, gills=30, hang=0.0, flat=.0):
    """a mushroom cap whose rim lies at z 0 of M; gills under it"""
    prof = [(R * math.sin(a), H * math.cos(a)**(1 + flat) - hang * math.sin(a)**6) for a in np.linspace(0, math.pi / 2, 16)] + [(R * .985, -lip * .7 - hang), (R * .93, -lip - hang), (R * .88, -lip * .55 - hang)]
    lathe(name, prof, mt, M, n); lathe(name + 'In', [(R * .90, -lip * .55 - hang), (R * .60, H * .20 - hang * .3), (R * .20, H * .30), (0, H * .30)], gm, M, n)
    for i in range(gills):
        a = 2 * math.pi * i / gills; c, s = math.cos(a), math.sin(a); w = .0035; V = []
        for r, z in ((R * .22, H * .29), (R * .60, H * .20 - hang * .3), (R * .89, -lip * .55 - hang), (R * .60, H * .03 - hang * .4), (R * .24, H * .08)):
            for u in (-1, 1): V.append(tuple(M @ Vector((r * c - u * w * s, r * s + u * w * c, z))))
        k = 5; Q = [tuple(j * 2 for j in range(k)), tuple(j * 2 + 1 for j in range(k))[::-1]] + [(j * 2, ((j + 1) % k) * 2, ((j + 1) % k) * 2 + 1, j * 2 + 1) for j in range(k)]; o = fix(make(f'{name}G{i}', V, Q, mat('gill_dark', CAPD) if i % 2 else gm)); [setattr(p, 'use_smooth', False) for p in o.data.polygons]
def spots(name, M, R, H, where, mt, hang=0.0):
    f = lambda t, b: Vector((R * math.sin(t) * math.sin(b), R * math.sin(t) * math.cos(b), H * max(math.cos(t), 0) - hang * math.sin(t)**6)) * 1.006
    for i, (az, el, r) in enumerate(where):
        a, e = math.radians(az), math.radians(el); m, k = 18, 4; V = [tuple(M @ f(e, a))]
        for j in range(1, k + 1):
            for u in range(m): q = 2 * math.pi * u / m; rr = r * j / k * (1 + .08 * math.sin(2 * q + i)); V.append(tuple(M @ f(min(e + rr * math.cos(q), 1.45), a + rr * math.sin(q) / max(math.sin(e), .25))))
        Q = [(0, 1 + (u + 1) % m, 1 + u) for u in range(m)] + [(1 + j*m + u, 1 + j*m + (u + 1) % m, 1 + (j+1)*m + (u + 1) % m, 1 + (j+1)*m + u) for j in range(k - 1) for u in range(m)]; o = make(f'{name}{i}', V, Q, mt); fix(o)
        if V3(o.data.polygons[0].normal) @ V3(M.to_3x3() @ f(e, a)) < 0: o.data.flip_normals()
def toad(name, p, d, h, r, mt=None, bend=.0, stem=None):
    """a small mushroom growing from p along d"""
    d = Vector(d).normalized(); p = Vector(p); t = p + d * h; tube(name + 'S', [p - d * .02, p + d * h * .5 + Vector((0, 0, bend * h)), t], [r * .42, r * .30, r * .26], stem or FL, 9, 2); M = axes(t - d * r * .10, d, (0, 1, .1)); lathe(name, [(r * math.sin(a), r * .72 * math.cos(a)) for a in np.linspace(0, 1.57, 9)] + [(r * .86, -r * .14), (r * .3, r * .06), (0, r * .06)], mt or CM, M, 18)
def shelf(name, p, out, r, mt, up=(0, 0, 1)):
    """bracket fungus: a half plate standing out from a surface"""
    M = axes(p, up, out); lathe(name, [(0, .012), (r * .55, .014), (r * .92, .006), (r, -.004), (r * .90, -.013), (0, -.020)], mt, M, 20); lathe(name + 'R', [(r * .90, .0078), (r * .935, .0095), (r * 1.012, -.004), (r * .96, -.008)], SP, M, 20)
def smock(g, hem=.34, wide=.205, low=.80):
    t = np.clip((low - g.z) / (low - hem), 0, 1); w, d = .062 + (wide - .062) * t**.55, .056 + (wide * .84 - .056) * t**.55; a = np.arctan2(g.x, g.y); return g.dist((np.sqrt((g.x / w)**2 + (g.y / d)**2) - 1) * np.minimum(w, d)) + t * .009 * np.sin(a * 7)
def arms(mt, r=(.040, .036, .050), hm=None, k=.50, left=True, cuff=.86):
    for m, n in ((1, 'R'), (-1, 'L')):
        if n == 'L' and not left: continue
        f3 = lambda p: V3(p) * V3((m, 1, 1)); g = Grid(tuple(np.minimum(f3(SHR), f3(WRR)) - .085), tuple(np.maximum(f3(SHR), f3(WRR)) + .085), .0045); e = ELR + (WRR - ELR) * cuff
        f = U(.018, g.cone(f3(SHR), f3(ELR), r[0], r[1]), g.cone(f3(ELR), f3(e), r[1], r[2])); q = (g.z - .6) + g.ax * .5; shape('Sleeve' + n, g, f + .002 * np.sin(q * 90), mt, 1300)
        g = Grid(tuple(f3(WRR) - V3((.10, .10, .16))), tuple(f3(WRR) + V3((.12, .13, .07))), .0036); shape('Hand' + n, g, U(.010, hand(g, f3(WRR), f3(DD), f3(SS), k, 1.05, .006), g.cone(f3(ELR + (WRR - ELR) * .6), f3(WRR), .021, .020)), hm or SK, 1400)
def legs(mt, boot, x=.070, foot=1.0, hip=.44):
    for m, n in ((1, 'R'), (-1, 'L')):
        sdf('Leg' + n, (m * x - .08, -.10, .05), (m * x + .08, .10, hip + .02), .005, lambda g: g.cone((m * x, 0, hip), (m * x * 1.08, 0, .08), .046, .036), mt, 700)
        sdf('Boot' + n, (m * x - .10, -.12, -.005), (m * x + .10, .20, .24), .0052, lambda g: I(.004, U(.025, g.ball((m * x * 1.12, .055 * foot, .046), (.056, .098 * foot, .052)), g.cone((m * x * 1.08, -.008, .20), (m * x * 1.10, -.008, .06), .053, .050)), -g.z), boot, 1100); lathe('BootTop' + n, [(.045, -.014), (.063, -.012), (.064, .012), (.045, .016)], SMD, T((m * x * 1.08, -.008, .205)), 18)
def kid(obs):
    """a child's face: short below the eyes, full cheeks, a small chin"""
    for o in obs:
        for v in o.data.vertices:
            x, y, z = v.co; below = max(0, .100 - z); k = min(1, max(0, 1 - abs(z - .062) / .055)); fr = min(1, max(0, y / .06)); v.co.z = z + below * .30; v.co.x = x * (1 + .13 * k); v.co.y = y - .010 * fr * max(0, 1 - abs(z - .012) / .05) + .004 * k * min(1, abs(x) / .03) * fr
def ring(x, z, a, b, n=16): return [(x + a * math.cos(t), z + b * math.sin(t)) for t in np.linspace(0, 2 * math.pi, n + 1)[:-1]]
def head(eyes='dark', left='dark'):
    """a simple child's head: round, full cheeks, big eyes set low"""
    g = Grid((-.13, -.13, -.07), (.13, .15, .27), .0036); f = U(.035, g.ball((0, .000, .142), (.100, .106, .112)), g.ball((.034, .046, .058), (.046, .048, .042), True), g.ball((0, .052, .022), (.036, .036, .028))); f = U(.012, f, g.ball((0, .104, .074), (.0115, .012, .0095))); f = U(.012, f, g.cone((0, -.012, -.07), (0, -.004, .06), .042, .040)); f = U(.006, f, g.ball((.102, -.006, .100), (.010, .018, .024), True))
    obs = [shape('Head', g, f, SK, 2600)]; P = lambda n, poly, mt, lift, both=False: obs.append(on_face(n, g, f, poly, mt, lift, .004, 260, .02, both)); INK = mat('ink', '241a22')
    for m, kind in ((1, eyes), (-1, left)):
        if kind == 'dark': P(f'Eye{m}', ring(m * .041, .102, .0165, .0235, 20), INK, .0016); P(f'Glint{m}', ring(m * .041 + .006, .111, .0048, .0060, 10), mat('glint', 'fff6e4'), .0028)
        if kind == 'glow': P(f'Eye{m}', ring(m * .041, .102, .0190, .0250, 20), HOT, .0022)
        obs.append(stroke(f'Brow{m}', g, f, [(m * .024, .100, .146), (m * .042, .094, .152), (m * .060, .080, .146)], .0065, HR, .0014, 14))
    obs.append(stroke('Mouth', g, f, [(-.017, .100, .043), (0, .102, .038), (.018, .100, .044)], .0052, mat('mouth_line', '6a3a3c'), .0012, 16)); return obs, g, f

def child():
    """A: still a child, wearing the mushroom that grew on her head. One side of her face is its"""
    obs, g, f = head(left='')
    # its half: a smooth pale growth over her left cheek and eye, and its own eye in it
    edge = g.x + .010 - .007 * np.sin(g.z * 62) + .10 * np.clip(.045 - g.z, 0, .06); obs.append(shape('Growth', g, I(.004, f - .0060, edge, -.02 - g.y, .012 - g.z), CM, 1700))
    obs.append(on_face('GrowRing', g, f, ring(-.042, .102, .0275, .0330, 24), SP, .0075, .004, 420, .02, False)); obs.append(on_face('GrowEye', g, f, ring(-.042, .102, .0190, .0245, 22), HOT, .0092, .004, 420, .02, False))
    for i, (x, z, r) in enumerate(((-.066, .050, .0085), (-.046, .034, .0060), (-.078, .072, .0060))): obs.append(on_face(f'GrowDot{i}', g, f, ring(x, z, r, r, 12), SP, .0072, .004, 120, .0, False))
    hg = Grid((-.13, -.15, -.03), (.13, .15, .28), .0045); sk = U(.03, hg.ball((0, .000, .150), (.110, .117, .116)), hg.ball((0, -.030, .080), (.104, .078, .090))); line = smooth(hg.z, [-.03, .02, .08, .13, .16, .19, .28], [-.01, .012, .030, .050, .078, .104, .13]); obs.append(shape('Hair', hg, I(.004, sk + .003 * np.sin(np.arctan2(hg.x, hg.y) * 14), hg.y - line, .010 + .010 * np.sin(np.arctan2(hg.x, hg.y) * 9) - hg.z), HR, 2200))
    for i, (x, w) in enumerate(((.052, .026), (.020, .024), (-.030, .024))): obs.append(lock(f'Fringe{i}', [(x * .6, .060, .250), (x, .112, .205), (x * 1.15, .124, .172), (x * 1.3, .121, .146)], w, .011, (1, 0, 0), HR))
    for s in (1, -1): obs.append(lock(f'Side{s}', [(s * .060, .040, .225), (s * .096, .062, .150), (s * .092, .066, .080), (s * .082, .064, .020)], .026, .013, (.25, 1, 0), HR))
    place(obs, KH, CHIN); M = T((.012, -.050, 1.058)) @ Matrix.Rotation(.20, 4, 'X') @ Matrix.Rotation(-.14, 4, 'Y'); dome('Cap', M, .335, .235, CM, GI, .034); spots('Spot', M, .335, .235, ((20, 52, .22), (-40, 60, .16), (75, 64, .19), (130, 48, .24), (200, 62, .20), (-95, 58, .22), (-150, 40, .17), (-8, 20, .15), (45, 78, .10), (-65, 78, .09), (0, 78, .10), (165, 78, .10)), SP)
    g = Grid((-.27, -.24, .30), (.27, .24, .84), .0062); s = smock(g); shape('Smock', g, I(.005, s, .335 + .012 * np.sin(np.arctan2(g.x, g.y) * 5) - g.z, g.z - .800), SM, 3200); shape('Hem', g, I(.003, s - .004, .352 - g.z, g.z - .378), SMD, 900)
    shape('Bib', g, I(.003, s - .005, g.ax - .070, np.abs(g.z - .585) - .055, .02 - g.y), SMD, 500)
    arms(SM); legs(DARK, BOOT); lathe('Collar', [(.050, -.018), (.082, -.020), (.086, .004), (.060, .020)], CM, T((0, .004, .800)), 24)
    for i, (x, y, z, r) in enumerate(((-.120, .000, .775, .060), (-.150, -.030, .715, .052), (-.118, .040, .720, .040))): shelf(f'Shelf{i}', (x, y, z), (-1, .4 * (i - .5), .1), r, CM, (-.25, 0, 1))
    toad('ToadA', (.050, -.12, .700), (.35, -.9, .8), .10, .052); toad('ToadB', (-.030, -.13, .640), (-.2, -1, .7), .075, .040); toad('ToadC', (.232, -.020, .520), (.8, -.3, .6), .045, .028)

def stalks():
    """B: the kind that grows out through its host. Thin stalks stand up from her head and back like antlers, white threads for hair"""
    obs, g, f = head('glow', 'glow')
    hg = Grid((-.13, -.15, -.03), (.13, .15, .28), .0045); sk = U(.03, hg.ball((0, .000, .150), (.109, .116, .115)), hg.ball((0, -.030, .090), (.102, .076, .086))); line = smooth(hg.z, [-.03, .02, .08, .13, .16, .19, .28], [-.03, -.012, .012, .036, .066, .096, .13]); obs.append(shape('Hair', hg, I(.004, sk + .003 * np.sin(np.arctan2(hg.x, hg.z - .13) * 14), hg.y - line, .020 - hg.z), HR, 2200))
    for i, (x, zt, w) in enumerate(((.045, .150, .024), (.012, .158, .022), (-.026, .150, .024), (-.056, .140, .020))): obs.append(lock(f'Fringe{i}', [(x * .5, .055, .254), (x, .110, .212), (x * 1.2, .124, .180), (x * 1.35, .119, zt)], w, .010, (1, 0, 0), HR))
    for s in (1, -1):
        for j, (y, l) in enumerate(((.055, -.10), (.020, -.16), (-.025, -.21))): obs.append(lock(f'Long{s}{j}', [(s * .070, y * .8, .200), (s * .100, y, .110), (s * .098, y + .01, .0), (s * (.112 + .01 * j), y + .025, l)], .022, .012, (.25, 1, 0), HR))
    place(obs, KH, CHIN); X = [((.040, .020, 1.055), (.35, .10, 1), .30, .042), ((-.045, .020, 1.050), (-.55, .15, 1), .22, .036), ((.010, -.020, 1.065), (-.05, -.10, 1), .37, .048), ((.075, -.030, 1.020), (.95, -.1, .8), .20, .034), ((-.080, -.020, 1.010), (-1, -.15, .7), .23, .038), ((-.030, -.070, 1.050), (-.35, -.7, 1), .26, .036), ((.040, -.080, 1.035), (.45, -.8, .9), .20, .030)]
    for i, (p, d, h, r) in enumerate(X):
        d = Vector(d).normalized(); p = Vector(p); e = p + d * h * .55 + Vector((0, 0, h * .50)); tube(f'Stalk{i}', [p - d * .03, p + d * h * .35, p + d * h * .55 + Vector((0, 0, h * .20)), e], [.015, .012, .010, .010], CM, 9, 2); sdf(f'Tip{i}', tuple(e - Vector((.07,) * 3)), tuple(e + Vector((.07, .07, .09))), .0045, lambda q: q.ball((e.x, e.y, e.z + .012), (r * .62, r * .62, r)), HOT if i % 3 == 0 else CD, 420)
    g = Grid((-.27, -.24, .26), (.27, .24, .84), .0062); s = smock(g, .30, .190); shape('Coat', g, I(.005, s, .300 + .05 * np.abs(np.sin(np.arctan2(g.x, g.y) * 3.5)) - g.z, g.z - .795), SM, 3400)
    sdf('Cowl', (-.17, -.17, .72), (.17, .17, .88), .005, lambda q: (np.sqrt(((np.hypot(q.x, q.y - .002) - .098) / .034)**2 + ((q.z - .795 + .25 * q.y) / .034)**2) - 1) * .034, SMD, 1600)
    arms(SM, left=False); legs(DARK, BOOT)
    # her left arm is no longer hers: a stalk with a cap for a hand
    m = V3((-1, 1, 1)); tube('StemArm', [tuple(p * m) for p in (SHR, SHR * .5 + ELR * .5 + V3((.02, 0, 0)), ELR + V3((.03, -.02, 0)), WRR + V3((.02, 0, .03)))], [.040, .044, .050, .060], FL, 12, 2)
    for i, (dx, dy, l, r) in enumerate(((0, .03, .10, .042), (-.035, -.01, .085, .036), (.030, -.01, .080, .034), (-.01, -.040, .06, .028))): toad(f'Fing{i}', tuple(WRR * m + V3((-.02 + dx, dy, .02))), (dx * 6 - .25, dy * 6 + .25, -1), l, r, CD)
    for i, (x, y, z, r) in enumerate(((-.112, .010, .772, .058), (-.150, -.020, .720, .048), (.02, -.150, .640, .070), (-.04, -.170, .560, .060), (.05, -.185, .500, .050))): shelf(f'Shelf{i}', (x, y, z), (-1, 0, .1) if i < 2 else (.2 * (x > 0), -1, 0), r, CM, (-.2, 0, 1) if i < 2 else (0, 0, 1))

def creature():
    """C: more mushroom than child. A bell of a cap with two lights under it, and the jumper she was wearing that day"""
    M = T((0, -.040, 1.000)) @ Matrix.Rotation(.24, 4, 'X') @ Matrix.Rotation(.07, 4, 'Y'); dome('Cap', M, .285, .330, CM, GI, .030, hang=.075, gills=34, flat=.0); spots('Spot', M, .285, .330, ((30, 46, .20), (-50, 52, .16), (100, 50, .22), (170, 44, .20), (-120, 40, .20), (0, 16, .16), (-15, 66, .12), (62, 68, .11), (-85, 70, .13), (135, 70, .12), (-160, 68, .12)), CD, .075)
    sdf('Face', (-.16, -.15, .70), (.16, .16, 1.12), .0055, lambda q: U(.03, q.ball((0, .0, .930), (.112, .112, .125)), q.cone((0, 0, .90), (0, 0, .70), .085, .070)), mat('inside', '3a2632'), 1800)
    for s in (1, -1): sdf(f'Eye{s}', (s * .045 - .05, .05, .84), (s * .045 + .05, .16, .95), .0036, lambda q: q.ball((s * .043, .098, .892), (.027, .020, .031)), HOT, 420)
    tube('Smile', [(-.026, .1075, .846), (0, .111, .838), (.026, .1075, .846)], [.002, .0042, .002], HOT, 6, 2)
    # the ring of its veil, round her neck like a ruff
    V, Q = [], []; n, R = 44, [(.070, .800), (.130, .806), (.185, .770), (.215, .715)]
    for i in range(n):
        a = 2 * math.pi * i / n
        for j, (r, z) in enumerate(R): k = 1 + (.05 * j) * math.sin(a * 9); V.append((r * k * math.sin(a), r * k * math.cos(a), z + .010 * j * math.cos(a * 9)))
    for i in range(n):
        for j in range(3): Q.append((i*4+j, ((i+1) % n)*4+j, ((i+1) % n)*4+j+1, i*4+j+1))
    o = make('Veil', V, Q, FL); md = o.modifiers.new('s', 'SOLIDIFY'); md.thickness = .010; me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); o.modifiers.clear(); o.data = me; fix(o)
    g = Grid((-.22, -.20, .34), (.22, .20, .83), .0056); t = np.clip((.80 - g.z) / .42, 0, 1); w, d = .066 + .090 * t**.5, .060 + .078 * t**.5; s = g.dist((np.sqrt((g.x / w)**2 + (g.y / d)**2) - 1) * np.minimum(w, d)); jump = I(.006, s, .400 - g.z, g.z - .800); shape('Jumper', g, jump, SM, 2600)
    for i, z in enumerate((.690, .610, .530)): shape(f'Band{i}', g, I(.002, s - .0035, np.abs(g.z - z) - .017), CM, 900)
    shape('Welt', g, I(.004, s - .007, np.abs(g.z - .412) - .022), SMD, 900); arms(SM, (.040, .036, .040), FL, .52, cuff=.70)
    legs(FL, BOOT, hip=.42); sdf('RootFoot', (-.19, -.13, -.005), (.02, .21, .26), .0052, lambda q: I(.004, U(.016, q.cone((-.075, -.005, .24), (-.080, 0, .05), .054, .050), *[q.cone((-.080, 0, .040), (-.080 + .125 * math.sin(a), .150 * math.cos(a) * .9, .012), .034, .010) for a in (-1.2, -.45, .25, .95)]), -q.z), FL, 1400)
    for n_ in ('BootL', 'BootTopL'): bpy.data.objects.remove(bpy.data.objects[n_])
    toad('ToadA', (.105, .02, .755), (.7, .1, .9), .055, .036, CM); toad('ToadB', (-.02, -.12, .640), (-.1, -1, .8), .095, .050); toad('ToadC', (.060, -.13, .560), (.4, -1, .5), .065, .038); toad('ToadD', (-.150, .02, .22), (-1, .2, .6), .04, .024)

{'a': child, 'b': stalks, 'c': creature}[K]()
out = os.path.join(HERE, '..', 'out', 'sella_' + K); os.makedirs(out, exist_ok=True); bpy.ops.export_scene.gltf(filepath=os.path.join(out, 'all.glb'), export_format='GLB', export_yup=True, export_animations=False, export_vertex_color='ACTIVE'); print('done', K)
