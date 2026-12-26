"""Reva, rough, from the middle figure of concepts/round-6/reva-gemini-pick-middle.png, in the game's own shapes"""
import sys, os; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from kit import *
import face
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
SKIN = mat('skin', 'dba47e'); BLK = mat('cloth_black', '2b2c36'); WRAP = mat('wrap', 'c9b28a'); WRAPD = mat('wrap_dark', '857558'); HAIR = mat('hair', '33282c'); HAIRL = mat('hair_light', '54444a'); BOOT = mat('boots', '25242c')
GRIP = mat('grip', '4e3d33'); STEEL = mat('steel', '8a96a4'); EDGE = mat('edge', 'dfe8ee')
TONES = [mat('mirror_%d' % i, h) for i, h in enumerate(('f1f6f8', 'c2d2da', '8fa9b4', '5f7f8c', '3b5a68'))]; SHINE = mat('glow_pane', 'e6eef5', True)
T = Matrix.Translation; K = 1.14; CHIN = (0, .022, 1.602)
SH, EL, WR = V3((.208, -.012, 1.475)), V3((.392, -.035, 1.222)), V3((.505, .060, .985))
def wound(q, pitch, lo=.007, hi=.016):
    """thickness of cloth wound round: each broad turn laps over the one before"""
    p = q / pitch; p = p - np.floor(p); return lo + (hi - lo) * np.minimum(p / .78, (1 - p) / .22)
ZT = [.88, .96, 1.04, 1.14, 1.26, 1.38, 1.47, 1.53, 1.575, 1.60]
def torso(g):
    f = profile_body(g, ZT, [.158, .168, .156, .146, .166, .200, .208, .165, .095, .06], [.100, .108, .104, .108, .128, .142, .122, .088, .068, .055], [-.105, -.112, -.098, -.090, -.108, -.125, -.118, -.095, -.07, -.05], 2.4)
    f = U(.02, f, g.ball((.080, .080, 1.385), (.088, .068, .058), True)); return I(.01, f, g.z - 1.60)
def body():
    g = Grid((-.27, -.20, .86), (.27, .22, 1.66), .0050); f = torso(g); neck = g.cone((0, -.008, 1.50), (0, .010, 1.66), .056, .052); f = U(.02, f, neck)
    shape('Top', g, f, BLK, 4200); a = np.arctan2(g.x, g.y)
    q = g.z - 1.035 - .030 * np.sin(a) ; w = I(.003, f - wound(q, .062), -(f + .004), -q, q - .186); shape('Waist', g, w, WRAP, 7000)
    def sash(s, t):                                                               # from one shoulder down to the other side of the waist
        d = (g.x * s) * .74 + (g.z - 1.385) * -.67; return I(.003, f - t, -(f + .004), np.abs(d) - .044, 1.19 - g.z)
    shape('SashA', g, sash(-1, .013), WRAP, 1700); shape('SashB', g, sash(1, .021), WRAP, 1700)
    r = np.hypot(g.x, g.y - .012); hood = [(np.sqrt(((r - R) / .020)**2 + ((g.z - z - .10 * (g.y - .0) * -.6) / .034)**2) - 1) * .020 for R, z in ((.082, 1.545), (.071, 1.583))]; shape('Cowl', g, U(.004, *hood), WRAP, 1600)
    n = [1, .97, .99, .93, .98, .90, .96, .92, 1, .95, .97, .91, .96]
    sheetcloth('End', [((.120, .134, 1.075), (.034, -.016, .004)), ((.134, .164, .98), (.036, -.016, .004)), ((.150, .176, .86), (.040, -.010, .006)), ((.162, .172, .72), (.044, -.006, .008)), ((.172, .155, .58), (.048, 0, .012))], WRAP, n)
def arms():
    ax = unit(WR - EL); u = unit(EL - SH)
    def arm(g):
        f = U(.02, g.cone(SH, EL, .058, .043), g.ball(tuple(SH + u * .035 + V3((.012, 0, .012))), .070), g.cone(tuple(SH + u * .10 + V3((-.004, .020, 0))), tuple(SH + u * .22 + V3((0, .016, 0))), .044, .034), g.cone(tuple(SH + u * .09 + V3((.004, -.024, 0))), tuple(SH + u * .22 + V3((.004, -.014, 0))), .042, .034))
        return U(.015, f, g.cone(EL, WR, .044, .029), g.cone(tuple(EL + ax * .03 + V3((.010, .006, 0))), tuple(EL + ax * .15), .042, .030))
    lo, hi = (.12, -.13, .88), (.58, .14, 1.58); g = Grid(lo, hi, .0042); f = arm(g); q = (g.x - EL[0]) * ax[0] + (g.y - EL[1]) * ax[1] + (g.z - EL[2]) * ax[2]; L = np.linalg.norm(WR - EL)
    skin = I(.004, f, q - L + .01); wr = I(.003, f - wound(q - .075 + .12 * (g.y - .02), .055, .006, .014), -(f + .004), .062 - q, q - L - .012); cut_ = lambda h: I(.004, h, -(torso(g) + .010))
    for s, n in ((1, 'R'), (-1, 'L')):
        for nm, h, m, t in (('Arm', skin, SKIN, 3000), ('ArmWrap', wr, WRAP, 4200)):
            o = shape(nm + n, g, h, m, t)
            if s < 0: o.scale.x = -1
    D = unit(V3((.10, .10, -.99)) * .5 + ax * .5); g = Grid((.44, -.04, .74), (.64, .20, 1.03), .0040); h = hand(g, WR + D * .002, D, (-.35, .92, 0), .66, .95, .010); h = U(.012, h, g.cone(tuple(WR - ax * .02), tuple(WR + D * .03), .029, .028)); o = shape('HandL', g, h, SKIN, 2400); o.scale.x = -1
    # the right hand closes on the grip: local z along the grip (thumb side), y towards the fingers, x the back of the hand
    z = unit((.62, .50, -.42)); y = unit(ax - z * (ax @ z)); x = np.cross(y, z); c = WR + ax * .082 - x * .006; M = Matrix(((x[0], y[0], z[0], c[0]), (x[1], y[1], z[1], c[1]), (x[2], y[2], z[2], c[2]), (0, 0, 0, 1)))
    g = Grid((-.075, -.13, -.075), (.085, .085, .085), .0034); w = np.array(M.inverted() @ Vector(WR)); e = np.array(M.inverted() @ Vector(WR - ax * .03))
    f = U(.02, g.box((.030, -.012, -.002), (.017, .050, .045), .015), g.cone(e, w, .028, .028), g.cone(w, (.026, -.040, 0), .029, .030))
    for i, (zz, r) in enumerate(((.034, .0125), (.011, .0132), (-.012, .0128), (-.034, .0115))):
        p = [(.034, .030, zz), (.014, .050, zz), (-.018, .042, zz), (-.036, .014, zz), (-.026, -.010, zz)]; fin = U(.003, *[g.cone(a, b, r, r * .95) for a, b in zip(p, p[1:])]); f = U(.007 if i == 0 else .002, f, fin)
    f = U(.008, f, U(.004, g.cone((.024, -.040, .030), (-.004, -.040, .052), .016, .0145), g.cone((-.004, -.040, .052), (-.034, -.016, .050), .0145, .012))); o = shape('HandR', g, f, SKIN, 2600); o.matrix_world = M
    blade(M)
def blade(M):
    """the boomerang: a bound grip, one bend, one long blade. Runs out along the grip, then turns down"""
    z = M.to_3x3() @ Vector((0, 0, 1)); o = M.translation; down = Vector((.10, -.05, -1)); down = (down - z * down.dot(z)).normalized(); n = z.cross(down); W = Matrix(((z.x, down.x, n.x, o.x), (z.y, down.y, n.y, o.y), (z.z, down.z, n.z, o.z), (0, 0, 0, 1)))
    lathe('Grip', [(0, -.17), (.022, -.165), (.024, -.13), (.019, -.12), (.018, .14), (.024, .15), (.024, .175), (.016, .18)], GRIP, W @ Euler_y(), 14)
    # stations: outer edge, ridge, inner edge
    S = [((.165, -.030), (.165, .002), (.165, .030)), ((.30, -.055), (.30, .000), (.285, .052)), ((.440, -.050), (.415, .035), (.360, .095)), ((.505, .030), (.455, .085), (.385, .150)), ((.560, .30), (.500, .32), (.425, .335)), ((.565, .56), (.515, .57), (.445, .575)), ((.530, .76), (.505, .75), (.462, .735)), ((.462, .905), (.460, .90), (.455, .89))]
    V = []; t = .015; h = [1, 1.1, 1.3, 1.3, 1.15, 1, .8, .1]
    for (a, b, c), k in zip(S, h): V += [W @ Vector((*a, 0)), W @ Vector((*b, t * k)), W @ Vector((*c, t * .55 * k)), W @ Vector((*c, -t * .55 * k)), W @ Vector((*b, -t * k))]
    E_, B_ = [], []
    for i in range(len(S) - 1):
        p, q = i * 5, i * 5 + 5
        for j in range(5): (E_ if j in (0, 4) else B_).append((p + j, p + (j + 1) % 5, q + (j + 1) % 5, q + j))
    B_.append((0, 1, 2, 3, 4))
    me = bpy.data.meshes.new('Blade'); me.from_pydata([tuple(v) for v in V], [], E_ + B_); me.materials.append(EDGE); me.materials.append(STEEL); ob = bpy.data.objects.new('Blade', me); bpy.context.collection.objects.link(ob); fix(ob)
    for i, p in enumerate(me.polygons): p.material_index = 0 if i < len(E_) else 1; p.use_smooth = False
    C = [(.205, .001), (.262, .000)]
    for i, (a, b) in enumerate(C): 
        g = Grid((-.03, -.07, -.03), (.03, .07, .03), .0045); o_ = shape(f'Bind{i}', g, g.box((0, 0, 0), (.017, .049 + .004 * i, .023), .008), WRAP, 300); o_.matrix_world = W @ T((a, b, 0))
def Euler_y(): return Matrix(((0, 0, 1, 0), (1, 0, 0, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
def legs():
    g = Grid((-.25, -.16, .06), (.25, .17, 1.02), .0052); hip = I(.02, profile_body(g, [.80, .88, .96, 1.02], [.160, .170, .168, .158], [.100, .106, .108, .104], [-.112, -.116, -.112, -.10], 2.5), .815 - g.z)
    f = U(.03, hip, g.cone((.092, 0, .86), (.128, .012, .52), .086, .053, True)); f = U(.02, f, g.cone((.128, .012, .52), (.146, -.020, .10), .053, .034, True), g.ball((.138, -.030, .37), (.049, .055, .100), True), g.ball((.128, .028, .515), (.046, .044, .055), True)); shape('Trousers', g, f, BLK, 5200)
    side = np.sign(g.x); q = g.z - .600 + .10 * (g.ax - .11) + .05 * g.y; shape('ThighWrap', g, I(.003, f - wound(-q, .052), -(f + .004), -q, q - .118, .012 - g.ax), WRAP, 5000)
    q = g.z - .150 + .08 * g.y; shape('ShinWrap', g, I(.003, f - wound(-q, .068, .006, .015), -(f + .004), -q, q - .272), WRAP, 7000)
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
    side = [((i, (i + 1) % 10, 14 + (i + 1) % 10, 14 + i), 3) for i in range(10)]; me = bpy.data.meshes.new('Mask'); me.from_pydata(V, [], [q for q, _ in Q + side]); [me.materials.append(m) for m in TONES + [SHINE]]; ob = bpy.data.objects.new('Mask', me); bpy.context.collection.objects.link(ob); fix(ob)
    for p, (_, m) in zip(me.polygons, Q + side): p.material_index = 5 if m is None else m; p.use_smooth = False
    mk.append(ob)
    g = Grid((-.110, -.130, .015), (.110, .135, .290), .0032); skull = U(.03, g.ball((0, .008, .165), (.0880, .108, .1020)), g.ball((0, -.034, .110), (.072, .066, .088)))
    line = smooth(g.z, [.030, .070, .100, .150, .190, .215, .26], [-.040, -.018, .012, .034, .060, .092, .13]); mk.append(shape('Hair', g, I(.004, skull, g.y - line, .034 - g.z), HAIR, 2200))
    import random; R = random.Random(4); n = 0                                     # thick locks, swept up and to his left, falling over the edge of the mask
    for el, cnt, L, w, off in ((84, 3, .070, .030, 0), (58, 8, .078, .030, .2), (30, 10, .066, .030, .0), (4, 9, .060, .027, .3), (-22, 7, .050, .024, .1)):
        for i in range(cnt):
            az = (i + off) / cnt * 2 * math.pi; e = math.radians(el); d = V3((math.sin(az) * math.cos(e), math.cos(az) * math.cos(e), math.sin(e))); front = d[1]
            if el < 45 and front > .62: continue
            if el < 15 and front > .22: continue
            b = V3((0, .006, .160)) + d * V3((.080, .098, .094)); sweep = V3((.45, .10, .15)) if el > 45 else V3((.05 * np.sign(d[0]), -.15, -1.0)); t = unit(d * (.75 if el > 45 else .42) + sweep + V3((R.uniform(-.2, .2), R.uniform(-.1, .2), R.uniform(-.1, .15)))); l = L * R.uniform(.85, 1.2)
            p = [b - t * .022 - d * .012, b + d * .016 + t * l * .25, b + d * .020 + t * l * .7, b + d * .004 + t * l * 1.12]; mk.append(lock(f'Lock{n}', p, w, .011, np.cross(t, d), HAIRL if n % 7 == 3 else HAIR)); n += 1
    for i, (p, w) in enumerate([(((-.030, .070, .235), (-.036, .128, .252), (-.052, .150, .214), (-.064, .134, .176)), .017), (((.008, .076, .240), (.012, .140, .262), (-.012, .160, .226), (-.026, .150, .194)), .017), (((.044, .066, .228), (.058, .118, .244), (.064, .128, .206), (.054, .126, .176)), .016), (((.070, .036, .200), (.092, .068, .196), (.094, .076, .140), (.084, .070, .092)), .015), (((-.072, .036, .196), (-.094, .066, .190), (-.096, .072, .130), (-.086, .064, .080)), .015)]): mk.append(lock(f'Fringe{i}', p, w, .009, (1, .2, 0) if i < 3 else (.3, 1, 0), HAIRL if i == 1 else HAIR))
    place(mk, K, CHIN)
from mathutils import Euler
for f in (body, arms, legs, head): f()
out = os.path.join(HERE, '..', 'out', 'reva_a'); os.makedirs(out, exist_ok=True); bpy.ops.export_scene.gltf(filepath=os.path.join(out, 'all.glb'), export_format='GLB', export_yup=True, export_animations=False, export_vertex_color='ACTIVE'); print('done reva')
