"""The man asleep in a hammock in Danton (the designer's easter egg, spot 18). No story yet: his hat hides his face, so any will fit.
The room as the street sees it. x: to the right, y: into the room, z: up from its floor; 0 is the middle of its open side. Metres.
He lies on his back, head to the left. `swing` hangs from the two hooks and sways, `room` stays."""
import sys, os; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from kit import *
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
Y0, HOOK, RING = .52, 1.98, 1.44                  # how far in it hangs, how high the hooks are, where the cords meet
SKIN = mat('skin', 'a5765c'); BEARD = mat('beard', '3b2c26'); HAIR = mat('hair', '35272a'); SHIRT = mat('shirt', 'cfc5ae'); FOLD = mat('shirt_fold', '94897c'); BRACE = mat('braces', '5a3d31')
TROUS = mat('trousers', '4d5d6b'); TROUSD = mat('trousers_fold', '313c49'); BOOT = mat('boot', '553a2c'); SOLE = mat('sole', '2a2022'); SOCK = mat('sock', '9a8f80'); STRAW = mat('straw', 'bda57c'); STRAWD = mat('straw_line', '8a7354'); RIBBON = mat('ribbon', '6d3532')
TEAL = mat('cloth_teal', '3f7f79'); CREAM = mat('cloth_cream', 'd3c7a9'); RUST = mat('cloth_rust', '96503f'); ROPE = mat('rope', 'a8946f'); IRON = mat('iron', '4b4a50'); WOOD = mat('wood', '6d5038'); WOODD = mat('wood_dark', '45321f'); GLOW = mat('glow_mint', '7ff0c4', True); MUG = mat('mug', 'b9c3b8'); BOOKA = mat('book', '7a4238'); BOOKB = mat('book_b', '44606b'); PAGE = mat('page', 'cfc4a6'); PACK = mat('pack', '66694a')
zc = lambda x: .80 + .50 * (np.abs(x) / 1.05) ** 2.1                 # how the cloth sags along its middle
R = dict(hip=(-.02, .41, .955), knee=(.33, .115, 1.00), ank=(.395, .035, .585), toe=(.455, -.135, .47))      # his right leg, over the edge
L = dict(hip=(-.02, .60, .955), knee=(.285, .635, 1.285), ank=(.675, .60, 1.11), toe=(.835, .625, 1.31))     # his left, drawn up
SR, SL = V3((-.52, .33, 1.125)), V3((-.545, .70, 1.145)); ER, WR = V3((-.50, .075, 1.00)), V3((-.455, .035, .755)); EL, WL = V3((-.735, .865, 1.33)), V3((-.90, .66, 1.24))
HEAD = V3((-.80, .50, 1.285)); FD = unit((.36, -.16, .92)); TOP = V3((-1, 0, .30)); TOP = unit(TOP - FD * (TOP @ FD)); SIDE = np.cross(TOP, FD)                    # where his face looks, where the top of his head is
at = lambda s, f, t: HEAD + SIDE * s + FD * f + TOP * t
def field(): return Grid((-1.08, -.24, .30), (1.0, 1.02, 1.62), .0085)
def torso(g):
    n = (-.18, 0, .98); f = U(.10, g.cone((-.03, .505, .965), (-.20, .505, .985), .150, .150, flat=.74, axis=n), g.cone((-.24, .51, 1.005), (-.47, .515, 1.10), .160, .178, flat=.72, axis=n), g.cone(tuple(SR + V3((.02, .03, 0))), tuple(SL - V3((-.02, .03, 0))), .078, .078))
    return U(.03, f, g.cone((-.56, .515, 1.15), (-.63, .512, 1.19), .070, .062))
def sleeves(g): return U(.03, g.cone(tuple(SR), tuple(SR * .25 + ER * .75), .074, .060), g.cone(tuple(SL), tuple(SL * .22 + EL * .78), .074, .062))
def shirt_(g):
    f = U(.045, torso(g), sleeves(g)); w = .0035 * np.sin(34 * g.x + 9 * g.y + 5 * np.sin(11 * g.y)) * np.clip(1 - np.abs(g.x + .12) / .16, 0, 1); return f + w
def legs_(g):
    pel = g.cone((-.03, .43, .955), (-.03, .58, .955), .108, .108); hp = lambda q: g.cone(q['hip'], q['knee'], .092, .066)
    f = U(.06, pel, hp(R), hp(L)); f = U(.030, f, g.cone(R['knee'], tuple(V3(R['knee']) * .32 + V3(R['ank']) * .68), .066, .060)); f = U(.030, f, g.cone(L['knee'], tuple(V3(L['knee']) * .28 + V3(L['ank']) * .72), .066, .060))
    return f + .003 * np.sin(60 * g.z + 20 * g.x) * np.clip(1 - np.sqrt((g.x - R['knee'][0])**2 + (g.y - R['knee'][1])**2 + (g.z - R['knee'][2])**2) / .16, 0, 1)
def rests(g):
    """what of him lies in the cloth"""
    foot = unit(V3(L['toe']) - V3(L['ank'])); sh = unit(V3(L['ank']) - V3(L['knee'])); h = V3(L['ank']) + sh * .062 - foot * .035
    return U(0, torso(g), g.cone(tuple(SR), tuple(SR * .5 + ER * .5), .074, .066), g.cone(tuple(SL), tuple(EL), .076, .06), g.cone((-.03, .43, .955), (-.03, .58, .955), .110, .110), g.cone(R['hip'], tuple(V3(R['hip']) * .3 + V3(R['knee']) * .7), .094, .074), g.cone(L['hip'], tuple(V3(L['hip']) * .5 + V3(L['knee']) * .5), .094, .08), g.cone(tuple(h), tuple(V3(L['toe']) + sh * .035), .058, .054))
def boot(n, q, up):
    a, t = V3(q['ank']), V3(q['toe']); k = V3(q['knee']); sh = unit(a - k); fw = unit(t - a); heel = a + sh * .062 - fw * .035; lo, hi = np.minimum(np.minimum(a - sh * .15, t), heel) - .11, np.maximum(np.maximum(a - sh * .15, t), heel) + .11
    g = Grid(tuple(lo), tuple(hi), .006); toe = t + sh * .035; under = unit(np.cross(np.cross(fw, sh), toe - heel)); under = under if under @ sh > 0 else -under
    f = U(.035, g.cone(tuple(a - sh * .115), tuple(a + sh * .01), .058, .052), g.cone(tuple(heel), tuple(heel + (toe - heel) * .55), .046, .047), g.cone(tuple(heel + (toe - heel) * .5), tuple(toe), .048, .043)); f = I(.008, f, g.plane(tuple(heel + under * .030), tuple(under))); shape('Boot' + n, g, I(.004, f, g.plane(tuple(a - sh * .125), tuple(-sh))), BOOT, 900)
    s = I(.004, f - .007, -g.plane(tuple(heel + under * .014), tuple(under)), g.plane(tuple(heel + under * .034), tuple(under))); shape('Sole' + n, g, s, SOLE, 420)
    c = U(0, g.cone(tuple(a - sh * .105), tuple(a - sh * .118), .063, .063)); shape('Cuff' + n, g, I(.004, c, g.plane(tuple(a - sh * .092), tuple(sh)), g.plane(tuple(a - sh * .135), tuple(-sh))), SOCK, 260)
    for i in range(3): p = a - sh * (.075 - .034 * i) ; r = np.cross(sh, fw); d = .050 + .004 * i; tube(f'Lace{n}{i}', [p + fw * d * .92 - r * .026, p + fw * (d + .008), p + fw * d * .92 + r * .026], .0042, SOLE, 5, 1)
def man(g):
    b, l = shirt_(g), legs_(g); shape('Trousers', g, I(.006, l, -(g.x + .115)), TROUS, 3400); sh = I(.006, b, g.x + .035 - .02 * np.sin(8 * g.y)); neck = g.ball(tuple(V3((-.655, .505, 1.265))), (.085, .062, .070)); shape('Shirt', g, cut(.006, sh, neck), SHIRT, 4600)
    for q in ([(-.10, .43, 1.12), (-.20, .435, 1.14), (-.36, .44, 1.20), (-.50, .43, 1.23)], [(-.10, .60, 1.12), (-.20, .60, 1.14), (-.36, .60, 1.21), (-.50, .60, 1.24)]): band('Brace', g, sh, q, .030, .004, BRACE)
    for q, w in (([(-.06, .37, 1.03), (-.13, .345, 1.05), (-.22, .35, 1.06)], .016), ([(-.05, .46, 1.10), (-.12, .50, 1.12), (-.16, .56, 1.12)], .013), ([(-.40, .345, 1.10), (-.47, .30, 1.10), (-.50, .24, 1.09)], .016), ([(-.44, .40, 1.18), (-.47, .34, 1.17), (-.48, .28, 1.13)], .012), ([(-.52, .20, 1.09), (-.505, .17, 1.05), (-.48, .15, 1.02)], .012), ([(-.24, .52, 1.13), (-.32, .52, 1.17), (-.44, .515, 1.22)], .006)): stroke('FoldS', g, sh, q, w, FOLD)
    for q, w in (([(.02, .33, 1.02), (.10, .28, 1.05), (.18, .25, 1.05)], .016), ([(.27, .10, 1.05), (.32, .06, 1.00), (.35, .05, .94)], .015), ([(.28, .16, 1.07), (.34, .10, 1.06), (.39, .08, 1.0)], .012), ([(.36, .0, .86), (.35, -.02, .79), (.34, -.01, .72)], .012), ([(.02, .60, 1.06), (.10, .60, 1.16), (.17, .61, 1.24)], .015), ([(.22, .60, 1.33), (.29, .57, 1.35), (.35, .57, 1.31)], .014), ([(.42, .55, 1.24), (.48, .54, 1.20), (.54, .55, 1.17)], .012)): stroke('FoldT', g, l, q, w, TROUSD)
    bl = lambda a, b, t: tuple(V3(a) * (1 - t) + V3(b) * t)
    for n, s, e, w in (('R', SR, ER, WR), ('L', SL, EL, WL)):
        c = g.cone(bl(s, e, .66), bl(s, e, .84), .071, .069); u = tuple(unit(e - s)); shape('Roll' + n, g, I(.006, c, g.plane(bl(s, e, .92), u), -g.plane(bl(s, e, .66), u)), SHIRT, 420)
    h = Grid((-.66, -.16, .42), (-.30, .28, 1.12), .0055); arm = U(.02, h.cone(bl(SR, ER, .5), tuple(ER), .045, .042), h.cone(tuple(ER), bl(ER, WR, .35), .043, .045), h.cone(bl(ER, WR, .35), tuple(WR), .045, .029)); shape('ArmR', h, U(.016, arm, hand(h, tuple(WR - V3((0, 0, -.010))), (.10, -.10, -1), (1, -.25, .08), .66, 1.0)), SKIN, 2000)
    h = Grid((-1.03, .50, 1.05), (-.55, 1.0, 1.46), .007); arm = U(.02, h.cone(bl(SL, EL, .5), tuple(EL), .045, .042), h.cone(tuple(EL), bl(EL, WL, .35), .043, .045), h.cone(bl(EL, WL, .35), tuple(WL), .045, .031), h.cone(tuple(WL), tuple(WL + V3((-.02, -.13, -.02))), .036, .030)); shape('ArmL', h, arm, SKIN, 800)
def head():
    """what one sees of it under the hat: jaw, beard, ears, hair"""
    g = Grid(tuple(HEAD - .20), tuple(HEAD + .20), .0055); B = np.stack([SIDE, FD, TOP], 1).astype(F); q = lambda *a: tuple(at(*a))
    skull = U(.05, g.ball(q(0, -.005, .035), (.077, .098, .090), rot=B), g.cone(q(0, .030, -.045), q(0, .062, -.088), .056, .034), g.ball(q(0, .02, -.02), (.068, .078, .085), rot=B)); neck = g.cone(q(0, -.035, -.06), (-.60, .51, 1.17), .056, .062)
    ears = U(0, *[g.ball(q(s * .079, -.012, -.002), (.012, .021, .031), rot=B) for s in (-1, 1)]); shape('Head', g, U(.012, U(.02, skull, neck), ears), SKIN, 1500)
    s, f, t = ((g.x - HEAD[0]) * v[0] + (g.y - HEAD[1]) * v[1] + (g.z - HEAD[2]) * v[2] for v in (SIDE, FD, TOP))
    shape('Beard', g, I(.008, U(.02, skull - .010, g.cone(q(0, .066, -.085), q(0, .068, -.118), .036, .020)), t + .030 + .35 * np.clip(-f, 0, 1), -(f + .012)), BEARD, 900); shape('Hair', g, I(.010, skull - .013, f - .012 - .3 * np.clip(t, 0, 1), -(t + .040)), HAIR, 900)
def hat():
    c = at(.004, .098, .012); d = unit(FD + TOP * .16 + SIDE * .05); M = along(c, c + d); br = lambda a: .012 * math.sin(2 * a + .6) - .016 * math.cos(a)
    for nm, mt, prof in (('Hat', STRAW, [(0, .108), (.040, .114), (.072, .108), (.088, .090), (.094, .050), (.098, .008), (.130, .004), (.196, -.006), (.200, -.012), (.196, -.014), (.130, -.004), (.094, -.002)]), ('Ribbon', RIBBON, [(.0955, .042), (.0985, .040), (.1015, .012), (.099, .009)]), ('Line1', STRAWD, [(.150, .0045), (.153, .0045)]), ('Line2', STRAWD, [(.175, .0006), (.178, .0006)])):
        ob = lathe(nm, prof, mt, Matrix(), 40)
        for v in ob.data.vertices:
            r = math.hypot(v.co.x, v.co.y); a = math.atan2(v.co.y, v.co.x)
            if r > .099: v.co.z += br(a) * (r - .099) / .1
            elif v.co.z > .06: v.co.z -= .016 * math.exp(-(v.co.x / .030) ** 2) * (v.co.z - .06) / .05             # the pinch in its crown
        ob.data.transform(M); fix(ob)
def cloth(b):
    """b: (grid, field) of what lies on it: it gives way under him"""
    n, m = 84, 40; U_, W = np.linspace(-1, 1, n), np.linspace(-1, 1, m + 1); P = np.zeros((n, m + 1, 3)); g, f = b
    for i, u in enumerate(U_):
        x = 1.05 * u; w = .47 * (1 - .46 * abs(u) ** 3.2)
        for j, v in enumerate(W):
            w_ = w if v > 0 else w - .135 * math.exp(-((x - .35) / .17) ** 2) - .085 * math.exp(-((x + .49) / .11) ** 2)       # its near edge is drawn in where his leg and arm hang over it
            z = zc(x) + (.19 * v * v if v > 0 else .045 * v * v) * (1 - .5 * abs(u) ** 4) + .022 * abs(u) ** 5 * math.sin(6.5 * math.pi * v) + .004 * math.sin(9 * v + 5 * u); P[i, j] = (x, Y0 + w_ * v, z)
    for _ in range(26):                                                            # pressed down wherever he lies in it, and drawn smooth again
        q = P.reshape(-1, 3); inn = np.all((q > g.lo + .02) & (q < g.lo + g.step * (np.array(g.n) - 1) - .02), axis=1); d = np.full(len(q), 1.); d[inn] = sample(g, f, q[inn]); P[..., 2] -= np.clip(.011 - d, 0, .03).reshape(n, m + 1) * .9
        k = P[..., 2].copy(); k[1:-1, 1:-1] = (P[:-2, 1:-1, 2] + P[2:, 1:-1, 2] + P[1:-1, :-2, 2] + P[1:-1, 2:, 2] + 4 * P[1:-1, 1:-1, 2]) / 8; k[1:-1, 0] = (P[:-2, 0, 2] + P[2:, 0, 2] + 2 * P[1:-1, 0, 2]) / 4; k[1:-1, -1] = (P[:-2, -1, 2] + P[2:, -1, 2] + 2 * P[1:-1, -1, 2]) / 4; P[..., 2] = k if _ < 22 else np.minimum(k, P[..., 2])
    N = np.cross(np.gradient(P, axis=0), np.gradient(P, axis=1)); N /= np.linalg.norm(N, axis=2, keepdims=True); N *= np.sign(N[..., 2:].mean())
    kinds = [TEAL, TEAL, TEAL, CREAM, CREAM, RUST, CREAM, CREAM, TEAL, TEAL] * 4; run = 0
    while run < m:
        end = run
        while end < m and kinds[end] is kinds[run]: end += 1
        for s in (1, -1):
            V = (P + N * .004 * s)[:, run:end + 1].reshape(-1, 3); k = end - run + 1; Q = [(i*k+j, (i+1)*k+j, (i+1)*k+j+1, i*k+j+1) for i in range(n - 1) for j in range(k - 1)]; ob = make('Cloth', V, Q, kinds[run]); nn = (N * s)[:, run:end + 1].reshape(-1, 3); p = ob.data.polygons[len(Q) // 2]
            if V3(p.normal) @ nn[p.vertices[0]] < 0: ob.data.flip_normals()
            ob.data.normals_split_custom_set_from_vertices(nn.tolist())
        run = end
    r = np.random.default_rng(4)
    for j, o in ((0, -1), (m, 1)):
        hem = P[:, j] + N[:, j] * .001; tube('Hem', hem[::3], .0075, CREAM, 6)
        for i in range(3, n - 3, 2 if j == 0 else 4):                               # tassels along the edge
            p = P[i, j]; l = r.uniform(.055, .085); e = p + V3((r.uniform(-.008, .008), o * .012, -l)); tube('Tassel', [p, (p + e) / 2 + V3((0, o * .006, 0)), e], [.0045, .0065, .0075], CREAM if i % 4 else TEAL, 5)
    for s, i in ((-1, 0), (1, n - 1)):
        ring = V3((s * RING, Y0, 1.76)); hook = V3((s * 1.60, Y0, HOOK)); tube('Bar', [P[i, 0], *P[i, 4:-2:6], P[i, -1]], .010, ROPE, 7)
        for j in range(0, m + 1, 4): a = P[i, j]; c = (a + ring) / 2 - V3((0, 0, .022)); tube('Cord', [a, c, ring], .0052, ROPE, 5, 1)
        tube('Loop', [ring + V3((math.cos(t) * .028 * s, 0, math.sin(t) * .028)) for t in np.linspace(0, 2 * math.pi, 13)[:-1]], .0065, IRON, 6, 0, True); d = unit(hook - ring); tube('Rope', [ring + d * .026, hook], .0095, ROPE, 7); tube('Knot', [ring + d * .03, ring + d * .10], [.017, .014], ROPE, 8)
def swing():
    g = field(); man(g); boot('R', R, 0); boot('L', L, 1); head(); hat(); cloth((g, rests(g)))
def box(name, c, h, mt, turn=0): 
    M = Matrix.Translation(c) @ Matrix.Rotation(math.radians(turn), 4, 'Z'); V = [M @ Vector((x * h[0], y * h[1], z * h[2])) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]; ob = make(name, [tuple(v) for v in V], [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)], mt); fix(ob)
    for p in ob.data.polygons: p.use_smooth = False
    return ob
def room():
    for s in (-1, 1): p = V3((s * 1.60, Y0, HOOK)); lathe('Plate', [(0, .016), (.034, .014), (.038, 0)], IRON, along((s * 1.665, Y0, HOOK + .01), (s * 1.5, Y0, HOOK + .01)), 14); tube('Hook', [(s * 1.665, Y0, HOOK + .02), (s * 1.615, Y0, HOOK + .03), (s * 1.585, Y0, HOOK + .004), (s * 1.60, Y0, HOOK - .018), (s * 1.625, Y0, HOOK - .006)], .0085, IRON, 7, 2)
    x, y, z = 1.36, .24, 1.58; tube('Arm', [(1.68, y, z + .30), (1.50, y, z + .33), (x, y, z + .285)], .009, IRON, 7, 2); tube('Wire', [(x, y, z + .285), (x, y, z + .16)], .004, IRON, 5)                     # his lamp
    M = Matrix.Translation((x, y, z)); lathe('LampTop', [(0, .165), (.018, .160), (.024, .135), (.070, .105), (.074, .094), (0, .090)], IRON, M, 18); lathe('LampGlow', [(0, .092), (.040, .090), (.047, .050), (.040, .008), (0, .004)], GLOW, M, 16); lathe('LampFoot', [(0, .010), (.052, .008), (.056, -.010), (.046, -.022), (0, -.024)], IRON, M, 18)
    for i in range(4): a = math.pi / 2 * i + .4; tube('LampRib', [(x + .055 * math.cos(a), y + .055 * math.sin(a), z), (x + .060 * math.cos(a), y + .060 * math.sin(a), z + .10)], .0045, IRON, 5)
    cx, cy, h = .86, 1.10, .40                                                      # a crate for a table
    for sx in (-1, 1):
        for sy in (-1, 1): box('CratePost', (cx + sx * .235, cy + sy * .175, h / 2), (.018, .018, h / 2), WOODD)
    for i in range(3):
        zz = .065 + i * .135; [box('CrateSlat', (cx, cy + sy * .195, zz), (.262, .010, .050), WOOD) for sy in (-1, 1)]; [box('CrateSlat', (cx + sx * .255, cy, zz), (.010, .196, .050), WOOD) for sx in (-1, 1)]
    for i in range(4): box('CrateTop', (cx - .19 + i * .127, cy, h + .010), (.059, .212, .010), WOOD)
    t = h + .02; lathe('Mug', [(0, .006), (.034, .006), (.036, .012), (.038, .085), (.041, .088), (.034, .086), (.032, .02), (0, .018)], MUG, Matrix.Translation((cx - .15, cy - .09, t)), 18); tube('MugEar', [(cx - .190, cy - .09, t + .072), (cx - .222, cy - .095, t + .066), (cx - .222, cy - .095, t + .034), (cx - .188, cy - .09, t + .024)], .006, MUG, 6, 1)
    for i, (mt, a) in enumerate(((BOOKB, 12), (BOOKA, -8))): zz = t + .018 + i * .036; box('BookPages', (cx + .08, cy + .01, zz), (.066, .092, .012), PAGE, a); box('BookTop', (cx + .08, cy + .01, zz + .014), (.072, .098, .0028), mt, a); box('BookLow', (cx + .08, cy + .01, zz - .014), (.072, .098, .0028), mt, a)
    g = Grid((-1.25, 1.35, -.02), (-.55, 1.95, .66), .010); f = U(.05, g.box((-.90, 1.66, .23), (.20, .13, .23), .09), g.box((-.90, 1.52, .16), (.13, .06, .11), .05)); shape('Pack', g, I(.01, f, -g.z), PACK, 900); shape('PackRoll', g, g.cone((-1.12, 1.66, .53), (-.68, 1.66, .53), .075), RUST, 420)
    for xx in (-1.02, -.78): tube('PackStrap', [(xx, 1.52, .42), (xx, 1.545, .52), (xx, 1.60, .60), (xx, 1.69, .605)], .010, BRACE, 6, 2)
finish('sleeper', dict(swing=swing, room=room))
