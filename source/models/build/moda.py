"""Moda, from the rough the designer picked (concepts/round-6/moda-pick-C.png): his right arm is the gun"""
import sys, os, inspect; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
src = open(os.path.join(HERE, 'sunday.py')).read().split("PARTS = dict(")[0].replace("    face_f = f\n", "    face_f = f; globals().update(FACE=f, FG=g)\n"); exec(compile(src, 'sunday', 'exec'))
from mathutils import Matrix, Vector, Euler
K = 'c'
MAIN, DARKER, LIGHT, SK, HAIR = {'a': ('2f7340', '1f5032', '4c9556', 'b98363', '2a2326'), 'b': ('b4502a', '7c3322', 'd0713f', 'e0ac86', '7a3a22'), 'c': ('858c38', '5b6230', 'a5aa52', '8a5c46', '1e1a20')}[K]
M_, MD, ML = mat('main', MAIN), mat('main_dark', DARKER), mat('main_light', LIGHT)
SKIN = mat('skin_moda', SK); IR = mat('iron_dark', '4a4e5a'); ST = mat('steel_pale', '8d919c'); BL = mat('black', '15151b'); SHIRT = mat('shirt', '26262e'); HR = mat('hair', HAIR); LIME = mat('glow_lime', 'd6f27a', True)
T = Matrix.Translation; D = lambda *s: Matrix.Diagonal((*s, 1))
def keep(f, M=Matrix(), only=None):
    """run a builder and move everything it made"""
    old = set(bpy.data.objects); f()
    for o in set(bpy.data.objects) - old:
        if only and not only(o): bpy.data.objects.remove(o); continue
        o.matrix_world = M @ Matrix.Diagonal((*o.scale, 1))
def sdf(name, lo, hi, step, fn, mt, tris, M=Matrix()):
    g = Grid(lo, hi, step); o = shape(name, g, fn(g), mt, tris); o.matrix_world = M; return o
def axes(o, d, up):
    """z along d, y as near to up as it can be"""
    z = Vector(d).normalized(); y = Vector(up); y = (y - z * y.dot(z)).normalized(); x = y.cross(z); return Matrix(((x.x, y.x, z.x, o[0]), (x.y, y.y, z.y, o[1]), (x.z, y.z, z.z, o[2]), (0, 0, 0, 1)))
def disc(name, r, h, mt, M, b=.012, n=28): return lathe(name, [(0, 0), (r - b, 0), (r, b), (r, h - b), (r - b, h), (0, h)], mt, M, n)
def pipe(name, r, ri, z0, z1, mt, M, n=16, flare=0):
    lathe(name, [(ri, z0), (r, z0), (r, z1 - .16), (r + flare, z1 - .02), (r + flare, z1), (ri + flare, z1), (ri + flare * .6, z1 - .12)], mt, M, n); lathe(name + 'Hole', [(0, z1 - .05), (ri + flare * .8, z1 - .05)], BL, M, n)
SHR, ELR, GD = (.55, 0, 1.56), (.80, -.03, 1.20), (.28, .58, -.72); GK = 1.08
def gunframe(): return axes(ELR, GD, (0, .3, 1)) @ Matrix.Scale(GK, 4)
def gunarm():
    """shoulder, upper arm, motor at the elbow, housing, and the shotgun underneath"""
    sh, el, q = Vector(SHR), Vector(ELR), GK; A = axes(sh, el - sh, (0, 1, 0)); L = (el - sh).length
    lathe('ShoulderBall', [(.205*q*math.sin(math.pi*i/12), -.205*q*math.cos(math.pi*i/12)) for i in range(13)], IR, A, 28)
    lathe('Upper', [(.105*q, .08), (.105*q, L)], ST, A, 18); lathe('UpperRing', [(.10*q, L*.52), (.15*q, L*.52), (.15*q, L*.68), (.10*q, L*.68)], IR, A, 22)
    G = gunframe(); X = G @ Euler((0, math.pi / 2, 0)).to_matrix().to_4x4()
    lathe('Motor', [(0, -.20), (.13, -.20), (.15, -.18), (.205, -.17), (.225, -.15), (.225, .15), (.205, .17), (.15, .18), (.13, .20), (0, .20)], M_, X, 30)
    lathe('MotorBand', [(.22, -.045), (.238, -.045), (.238, .045), (.22, .045)], IR, X, 30)
    for s in (1, -1): lathe('Hub', [(0, s*.225), (.075, s*.225), (.095, s*.20)], IR, X, 20); lathe('HubGlow', [(0, s*.230), (.042, s*.230), (.042, s*.22)], LIME, X, 16)
    lathe('Housing', [(0, .10), (.165, .12), (.205, .22), (.205, .46), (.185, .50), (0, .50)], M_, G, 28); lathe('HousingBand', [(.19, .42), (.225, .42), (.225, .49), (.19, .49)], IR, G, 28)
    S = G @ T((0, -.265, 0)); pipe('Shotgun', .088, .064, .18, .86, ST, S, 22, .036); lathe('ShotBack', [(0, .15), (.060, .155), (.088, .185)], ST, S, 22); lathe('ShotBand', [(.085, .30), (.104, .30), (.104, .40), (.085, .40)], M_, S, 22)
    sdf('Bracket', (-.08, -.30, .20), (.08, -.10, .48), .010, lambda g: g.box((0, -.2, .35), (.05, .08, .09), .02), IR, 300, G)
def barrels():
    G = gunframe(); R = .108
    for i in range(6):
        a = 2 * math.pi * i / 6 + .26; pipe(f'Barrel{i}', .046, .030, .48, 1.16, IR, G @ T((R * math.cos(a), R * math.sin(a), 0)), 12)
    lathe('Core', [(.052, .48), (.052, 1.06), (0, 1.09)], BL, G, 12)
    for z in (.74, 1.02): lathe(f'Clamp{z}', [(.10, z), (.172, z), (.180, z + .012), (.180, z + .058), (.172, z + .07), (.10, z + .07)], ST, G, 28)
def left_arm(M): keep(arm, M, lambda o: o.name.startswith('ArmL'))
def face(M, wear):
    keep(lambda: (head(), wear(FG, FACE)), M)
def beard(low, full=.030):
    def f(g, h):
        line = np.interp(g.ax, [0, .022, .040, .060, .078, .1, .16], [1.822, 1.826, 1.858, 1.868, 1.890, 1.915, 1.915]).astype(F); zone = I(.006, h - full * np.clip((line - g.z) / .07 + .15, 0, 1), g.z - line, .035 - g.y - .4 * np.clip(1.90 - g.z, 0, .1), low - g.z)
        shape('Beard', g, U(.02, zone, I(.01, g.cone((0, .130, 1.805), (0, .185, 1.690), .078, .030, flat=.75, axis=(0, 1, 0)), g.z - 1.812)), HR, 1500)
        shape('Tache', g, I(.004, h - .012, g.box((.024, .185, 1.862), (.034, .05, .011), .008, rot(0, 22, 0), True)), HR, 400)
    return f
def eye(g, h):
    A = axes((.040, .150, 1.930), (.18, 1, 0), (0, 0, 1)); lathe('EyeRing', [(.036, 0), (.036, .038), (.030, .044), (.020, .040)], IR, A, 18); lathe('EyeGlow', [(0, .040), (.021, .040)], LIME, A, 14)
def trousers(M): keep(legs, M); [o.data.materials.__setitem__(0, SHIRT) for o in bpy.data.objects if o.name.startswith(('Trousers', 'Boot'))]
def rivets(pts, r, mt):
    for i, (p, n) in enumerate(pts): lathe(f'Rivet{i}', [(0, r * .8), (r * .6, r * .6), (r, 0)], mt, axes(p, n, (0.1, .2, 1)), 10)

ZT = [.80, .90, 1.02, 1.18, 1.35, 1.50, 1.62, 1.72, 1.80, 1.86]
def body_(g): return U(.05, profile_body(g, ZT, [.300, .350, .405, .440, .445, .435, .410, .330, .21, .13], [.22, .30, .370, .405, .390, .350, .310, .25, .17, .10], [-.200, -.23, -.25, -.265, -.275, -.285, -.28, -.24, -.18, -.12], 2.3))
HOSE = [(.30, -.72, 1.98), (.52, -.66, 2.10), (.82, -.46, 1.98), (.98, -.20, 1.62), (.98, .02, 1.28)]
def body():
    sdf('Torso', (-.54, -.42, .78), (.54, .50, 1.88), .010, body_, SHIRT, 5000)
    yl = lambda g: I(.006, body_(g) - .018, np.abs(g.ax - .245 - .10 * np.clip(g.z - 1.3, 0, 1)) - .042, 1.25 - g.z); sdf('Harness', (-.54, -.42, 1.2), (.54, .50, 1.88), .010, yl, mat('belt', '4e3d33'), 1800)
def lid():
    H = axes((0, .330, 1.215), (0, 1, .10), (0, 0, 1)); lathe('Lid', [(0, .150), (.16, .140), (.17, .125), (.19, .125), (.20, .132), (.265, .100), (.335, .040), (.345, .0), (.34, -.03)], M_, H, 44); lathe('LidRim', [(.330, -.03), (.365, -.03), (.365, .025), (.335, .045)], MD, H, 44); lathe('LidKnob', [(0, .205), (.045, .200), (.055, .18), (.04, .14)], IR, H, 20)
def drum():
    X = T((0, -.60, 1.56)) @ Euler((0, math.pi / 2, 0)).to_matrix().to_4x4(); R = .42
    lathe('Drum', [(0, -.40), (R - .10, -.40), (R - .08, -.37), (R - .03, -.37), (R, -.40), (R + .012, -.38), (R, -.35), (R, .35), (R + .012, .38), (R, .40), (R - .03, .37), (R - .08, .37), (R - .10, .40), (0, .40)], M_, X, 44)
    for z in (-.15, .15): lathe(f'Hoop{z}', [(R - .01, z - .03), (R + .02, z - .03), (R + .02, z + .03), (R - .01, z + .03)], MD, X, 44)
    for s in (-1, 1): lathe(f'Cap{s}', [(0, s * .45), (.10, s * .45), (.13, s * .40)], IR, X, 24)
    hose = HOSE; pts = [Vector(p) for p in hose]
    lathe('HosePort', [(0, -.03), (.10, -.03), (.10, .07), (.06, .09)], IR, axes(hose[0], Vector((.52, -.66, 2.10)) - Vector(hose[0]), (0, 1, 0)), 18)
def hose():
    hose = HOSE; pts = [Vector(p) for p in hose]
    for _ in range(3): pts = [pts[0]] + [v for a, b in zip(pts, pts[1:]) for v in (a * .75 + b * .25, a * .25 + b * .75)] + [pts[-1]]
    tube('Hose', pts, .062, BL, 12); d = np.r_[0, np.cumsum([(b - a).length for a, b in zip(pts, pts[1:])])]; at = lambda t: Vector([np.interp(t, d, [p[i] for p in pts]) for i in range(3)])
    for i in range(13): t = d[-1] * (i + .5) / 13; lathe(f'Rib{i}', [(.05, -.026), (.084, -.026), (.084, .026), (.05, .026)], ST, axes(at(t), at(t + .02) - at(t - .02), (.3, .2, 1)), 16)
def legs():
    g = Grid((-.46, -.32, .54), (.46, .34, 1.00), .010); f = U(.05, g.box((0, 0, .86), (.34, .23, .10), .09), g.cone((.19, 0, .84), (.232, .01, .62), .165, .142, True)); shape('Shorts', g, I(.02, f, .60 - g.z), SHIRT, 1500)
    for s, n in ((1, 'R'), (-1, 'L')):
        a, k, b = Vector((s * .230, .01, .64)), Vector((s * .245, .02, .485)), Vector((s * .285, -.02, .14)); A, C_ = axes(a, k - a, (0, 1, 0)), axes(k, b - k, (0, 1, 0)); L = (b - k).length
        lathe('ThighCuff' + n, [(.10, -.05), (.166, -.05), (.166, .05), (.10, .07)], IR, A, 24); lathe('ThighRod' + n, [(.080, 0), (.080, .17)], ST, A, 16)
        lathe('KneeBall' + n, [(.105 * math.sin(math.pi * i / 8), -.105 * math.cos(math.pi * i / 8)) for i in range(9)], IR, C_, 18); lathe('ShinRod' + n, [(.075, 0), (.075, L)], ST, C_, 16); lathe('ShinSleeve' + n, [(.07, .09), (.122, .11), (.135, L - .09), (.09, L - .05)], IR, C_, 20)
        lathe('KneeCap' + n, [(0, .062), (.05, .056), (.095, .034), (.118, .0), (.122, -.05), (.10, -.06)], M_, axes((s * .252, .100, .490), (s * .10, 1, .06), (0, 0, 1)), 28)
        sdf('Foot' + n, (s * .30 - .20, -.24, -.01), (s * .30 + .20, .34, .24), .009, lambda g: I(.012, U(.04, g.box((s * .30, .045, .055), (.135, .215, .062), .035), g.ball((s * .29, -.02, .13), (.115, .12, .075))), -g.z), IR, 1200)
def hands(): left_arm(T((-.055, .02, .0)))
def helm():
    old = set(bpy.data.objects); head(); hh, gg = FACE, FG
    for o in list(set(bpy.data.objects) - old):
        if not o.name.startswith('Head'): bpy.data.objects.remove(o)
    U_ = T((0, .085, .005)); [setattr(o, 'matrix_world', T((0, .060, .0))) for o in set(bpy.data.objects) - old]
    def mask_(g):
        w = smooth(g.z, [1.70, 1.76, 1.85, 1.95, 2.03, 2.06], [.070, .105, .128, .134, .126, .10]); r = np.sqrt((g.x / w)**2 + ((g.y - .02) / (w * 1.58))**2); f = g.dist((r - 1) * .13); return I(.012, f, 1.715 - g.z, 2.052 - g.z if False else g.z - 2.052, .035 - g.y - .10 * np.clip(g.z - 1.95, 0, .1))
    sdf('Mask', (-.19, -.06, 1.68), (.19, .27, 2.09), .006, lambda g: cut(.006, mask_(g), g.box((0, .26, 1.945), (.088, .10, .030), .010)), M_, 2600, U_)
    sdf('Pane', (-.12, .06, 1.89), (.12, .24, 2.0), .005, lambda g: I(.002, mask_(g) + .008, np.abs(g.z - 1.945) - .033, g.ax - .092, .08 - g.y), LIME, 400, U_)
    for s in (-1, 1): lathe(f'Pivot{s}', [(0, .035), (.030, .030), (.036, 0)], IR, U_ @ axes((s * .118, .045, 1.955), (s, 0, 0), (0, 0, 1)), 18)
_src = open(__file__).read()
def finish_(parts):
    import sys; out = os.path.join(HERE, '..', 'out', 'moda'); os.makedirs(out, exist_ok=True)
    for n in (sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else list(parts)):
        for o in list(bpy.data.objects): bpy.data.objects.remove(o)
        parts[n](); print('PART', n, sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in bpy.data.objects if o.type == 'MESH')); bpy.ops.export_scene.gltf(filepath=os.path.join(out, n + '.glb'), export_format='GLB', export_yup=True, export_animations=False, export_vertex_color='ACTIVE')
finish_(dict(body=body, lid=lid, drum=drum, hose=hose, gunarm=gunarm, barrels=barrels, legs=legs, hands=hands, helm=helm))
