"""Korda's own arms, for their own eyes: the bare arms of korda.py at a finer grain, every finger with joints of its own,
the tape wound round them as there; and what the far side adds: burning edges on that tape and a loose end off each wrist.
  blender -b -t 1 --factory-startup -P build/korda_arms.py      -> work/join/out/korda_arms.glb
Joins the skeleton of done/korda_rigged.glb, so own.gd and rig.gd read it as they do the others'. New bones, per hand s:
fingers<s><1..4><a,b,c> (index to little finger; knuckle, middle, tip), thumb<s><a,b,c>, tail<s><1..4> (the loose end)."""
import sys, os; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from kit import *
DONE = os.path.join(HERE, '..', 'done', 'korda_rigged.glb'); PARTS = os.path.join(HERE, '..', 'out', 'korda'); OUT = os.path.join(HERE, '..', '..', 'join', 'out', 'korda_arms.glb')
bpy.ops.wm.read_factory_settings(use_empty=True)
SKIN = mat('skin', 'cebb96'); NAIL = mat('nail', 'dcd3b4'); WIND = mat('wound', '2b2220'); HOT = mat('glow_tape', 'ff2fb0', True)   # the skin is d3a184 once the light of their own view has fallen on it
SH, EL, WR = V3((.200, -.012, 1.475)), V3((.415, -.032, 1.270)), V3((.615, .045, 1.080)); HS = (-.25, .95, .05); HD = unit(V3((.60, .22, -.77))); K = .74
d, s, n = hand_axes(HD, HS)                                     # along the fingers, to the thumb, out of the back of the hand
R3 = np.stack([d, s, n], 1)                                     # hand -> world
def W(p): return WR + R3 @ (V3(p) * K)                          # a point of the hand, in its own measure
def L(p): return R3.T @ (V3(p) - WR)                            # world -> metres along d, s, n from the wrist
# ---------- the bones of the hand, in the hand's own measure (x .74 m)
def chain(root, ang, lens, curl, roll=0.0):
    """joints of a finger: ang: how far it leans to the thumb, curl: degrees each joint is bent in already"""
    P = [V3(root)]; c = 0
    for l, q in zip(lens, curl):
        c += math.radians(q); P.append(P[-1] + V3((math.cos(c) * math.cos(ang), math.sin(ang) * math.cos(c), -math.sin(c))) * l)
    return P
CURL = (7, 15, 11)
FING = [chain((.134, .0545, .006), .075, (.0700, .0455, .0340), CURL), chain((.140, .0165, .010), .012, (.0770, .0505, .0360), CURL),
        chain((.134, -.0205, .008), -.050, (.0720, .0470, .0345), CURL), chain((.121, -.0550, .001), -.125, (.0560, .0370, .0305), CURL)]
RAD = [(.0200, .0186, .0164, .0132), (.0206, .0190, .0168, .0134), (.0198, .0182, .0160, .0128), (.0174, .0160, .0142, .0114)]
THUMB = [V3((.022, .040, -.016)), V3((.082, .083, -.036)), V3((.131, .112, -.047)), V3((.174, .127, -.055))]; TRAD = (.0290, .0212, .0190, .0148)
def bone_up(P, i):      # which way a joint's back faces: up from the finger, in its own plane
    t = unit(P[i + 1] - P[i]); u = V3((0, 0, 1)) - t * t[2]; return unit(u)
def wm(p): return tuple(L(W(p)))                                # hand measure -> metres in the hand's frame
g = Grid((-.345, -.090, -.085), (.262, .118, .062), .0021)      # x along d, y to the thumb, z out of the back; the forearm runs back along -x
CO = lambda a, b, ra, rb, **k: g.cone(wm(a), wm(b), ra * K, rb * K, **k)
def ell(p, r, q=None): return g.ball(wm(p), tuple(v * K for v in r), rot=None if q is None else np.array(q, F))
def fields():
    e, sh = L(EL), L(SH); ax = unit(-e)
    fl = lambda t: e + ax * t                                   # along the forearm from the elbow
    # the forearm: the model's, thinner across at the wrist than wide, the muscle on both sides of it below the elbow
    f = g.cone(tuple(e), (0, 0, 0), .045, .029); w = V3((0, 1, 0))
    f = U(.02, f, g.cone(tuple(fl(.02) + w * .012 + V3((0, 0, .006))), tuple(fl(.17) + w * .004), .042, .030)); f = U(.02, f, g.cone(tuple(fl(.01) - w * .014), tuple(fl(.19) - w * .005), .040, .029))
    f = U(.014, f, g.cone(tuple(fl(.235) + w * .009), (.012, .011, .0), .0235, .0225), g.cone(tuple(fl(.235) - w * .009), (.012, -.011, .0), .0235, .0225))
    f = U(.006, f, g.ball((-.010, -.020, .019), .0085))         # the bone at the wrist, on the little finger's side
    ua = unit(sh - e); f = U(.03, f, g.cone(tuple(e + ua * .001), tuple(e + ua * .11), .044, .046)); fore = f
    # the palm: four long bones fanned out from the wrist, filled between
    p = None
    for (P, r) in zip(FING, RAD):
        root = P[0]; c = CO((.000, root[1] * .42, -.001), root - V3((.006, 0, .007)), .0250, r[0] * 1.10); p = c if p is None else U(.030 * K, p, c)
    p = U(.022 * K, p, ell((.082, .000, -.006), (.072, .060, .0235)))
    p = U(.026 * K, p, ell((.066, .050, -.024), (.050, .024, .024), rot(0, 0, 32)))                 # the ball of the thumb
    p = U(.024 * K, p, ell((.058, -.040, -.018), (.056, .022, .022), rot(0, 0, -4)))                # and the heel of the hand
    p = U(.016 * K, p, CO((.112, .046, -.016), (.106, -.046, -.018), .0150, .0140))                 # the pads under the knuckles
    p = I(.020 * K, p, -ell((.076, .004, -.058), (.040, .030, .024)))                               # hollow
    f = U(.030 * K, fore, p)
    # the thumb and the skin between it and the hand
    t = U(.008 * K, CO(THUMB[0], THUMB[1], TRAD[0], TRAD[1]), CO(THUMB[1], THUMB[2], TRAD[1] * .97, TRAD[2]), CO(THUMB[2], THUMB[3] - V3((.002, 0, 0)), TRAD[2], TRAD[3]))
    t = U(.006 * K, t, ell(THUMB[2], (.0196, .0192, .0186)), ell(THUMB[1] + V3((0, .002, .002)), (.0225, .0222, .0212)), ell(THUMB[2] * .42 + THUMB[3] * .58 + V3((0, 0, -.004)), (.0200, .0172, .0148)))
    f = U(.020 * K, f, t); f = U(.022 * K, f, CO((.060, .062, -.024), (.098, .066, -.020), .0110, .0085))
    # fingers: each its own, held together only by a little skin at the roots
    fs = []
    for P, r in zip(FING, RAD):
        q = U(.004 * K, CO(P[0] - V3((.020, 0, .004)), P[1], r[0], r[1] * .97), CO(P[1], P[2], r[1] * .97, r[2] * .97), CO(P[2], P[3] - unit(P[3] - P[2]) * r[3] * .5, r[2] * .97, r[3]))
        u1, u2 = bone_up(P, 0), bone_up(P, 1)
        q = U(.006 * K, q, g.ball(wm(P[1] + u1 * .0022), r[1] * 1.03 * K), g.ball(wm(P[2] + u2 * .0012), r[2] * 1.03 * K))          # joints
        mid = P[0] * .52 + P[1] * .48; q = U(.013 * K, q, CO(P[0] * .75 + P[1] * .25 - u1 * .0022, P[0] * .35 + P[1] * .65 - u1 * .0022, r[0] * .93, r[1] * .90), g.ball(wm(P[1] * .5 + P[2] * .5 - u2 * .0018), r[2] * .98 * K), g.ball(wm(P[2] * .45 + P[3] * .55 - bone_up(P, 2) * .0022), r[3] * 1.05 * K))   # pads
        fs.append(q)
    a = fs[0]
    for q in fs[1:]: a = U(.0028 * K, a, q)
    f = U(.011 * K, f, a)
    for P, r in zip(FING, RAD):                                 # knuckles, and the sinews that run to them
        k = P[0] + V3((-.003, 0, .006)); f = U(.012 * K, f, ell(k, (.0190, .0150, .0165)))
        f = U(.012 * K, f, CO((.040, P[0][1] * .55, .0195), k + V3((-.012, 0, .0090)), .0040, .0040))
    return f, fore
f, fore = fields()
def turn_out(o):
    """from the hand's frame into the model's"""
    M = Matrix([list(R3[0]) + [WR[0]], list(R3[1]) + [WR[1]], list(R3[2]) + [WR[2]], [0, 0, 0, 1]]); o.matrix_world = M; return o
arm = shape('Arm', g, f, SKIN, 11500)
# nails: a thin plate let into the back of each last joint
NC = []
def nail(name, P, r, wide=.74):
    a, b = P[2], P[3]; t = unit(b - a); u = bone_up(P, 2); side = np.cross(u, t); c = a * .30 + b * .70 + u * r[3] * .75; M = np.stack([t, side, u], 1); lo, hi = V3(wm(c)) - .016, V3(wm(c)) + .016
    q = Grid(lo, hi, .0009); F_ = U(.004 * K, *[q.cone(wm(P[2]), wm(P[3] - t * r[3] * .5), r[2] * .97 * K, r[3] * K)]); X = [(q.x - wm(c)[0]), (q.y - wm(c)[1]), (q.z - wm(c)[2])]; l = [sum(X[i] * M[i, j] for i in range(3)) for j in range(3)]
    A, B_ = r[3] * .92 * K, r[3] * wide * K; out = (((np.abs(l[0]) / A)**3 + (np.abs(l[1]) / B_)**3)**(1 / 3) - 1) * B_
    cg = np.sqrt((l[1] / (r[3] * 1.0 * K))**2 + ((l[2] + r[3] * .74 * K) / (r[3] * 1.0 * K))**2); body = (cg - 1) * r[3] * K
    fld = sample(g, f, np.stack([q.x.ravel(), q.y.ravel(), q.z.ravel()], 1)).reshape(q.x.shape).astype(F)
    return shape(name, q, I(.0006, fld - .0009, -fld - .0025, out, -l[2] - r[3] * .2 * K), NAIL, 130)
nails = [nail(f'Nail{i}', P, r) for i, (P, r) in enumerate(zip(FING, RAD))]
TU = V3((0, -.55, .84))                                         # the thumb's back does not face the way the fingers' do
_b = bone_up; bone_up = lambda P, i, _b=_b: unit(TU - unit(P[i + 1] - P[i]) * (TU @ unit(P[i + 1] - P[i]))) if P is THUMB else _b(P, i)
nails.append(nail('Nail4', THUMB, TRAD, .80))
# ---------- the tape, along the model's own turns
e_ = L(EL); ax = unit(-e_); LN = np.linalg.norm(e_); w1 = unit(np.cross(ax, L(WR + np.array((0, 1, 0))))); w1 = L(WR + unit(np.cross(unit(WR - EL), (0, 1, 0)))); w2 = np.cross(ax, w1)
def wound(j, t0, t1, turns, ph, off=0):
    N = int(abs(turns) * 26); return [e_ + ax * (t0 + (t1 - t0) * t + off) + (w1 * math.cos(ph + 2 * math.pi * turns * t) + w2 * math.sin(ph + 2 * math.pi * turns * t)) * .05 for t in np.linspace(0, 1, N)]
WINDS = [('Wound0', wound(0, -.02, LN - .035, 2.6, .4), .030, .0032, False, 0, .0014), ('Wound1', wound(1, LN - .058, .012 + LN * 0 + .03, -1.6, 1.2), .026, .0032, False, 0, .0046)]
WINDS.append(('WoundWrist', [ax * -.010 + (w1 * math.cos(a) + w2 * math.sin(a)) * .036 for a in np.linspace(0, 2 * math.pi, 41)[:-1]], .026, .0036, True, 0, .0024))
PALM = [(.012, -.020, .05), (.045, .026, .05), (.076, .066, .036), (.094, .082, .010), (.098, .066, -.036), (.094, .024, -.050), (.080, -.032, -.050), (.064, -.078, -.018), (.040, -.056, .030)]
PALM = [(.014, -.022, .05), (.050, .020, .05), (.083, .052, .040), (.104, .078, .004), (.104, .050, -.040), (.094, .010, -.050), (.080, -.036, -.045), (.066, -.074, -.010), (.038, -.052, .034)]
WINDS.append(('WoundPalm', [wm(p) for p in PALM], .021, .0028, True, 3, .0010))
fg = g; bands, hots = [], []
def edge(name, pts, w, th, closed, sm, lift, side):
    """the burning edge of a turn of tape: a thin strip along one side of it"""
    o = band(name, fg, FB, pts, w, th, HOT, closed, sm, lift); me = o.data; V = np.array([v.co for v in me.vertices]).reshape(-1, 6, 3); a, b = (V[:, 1], V[:, 4]) if side > 0 else (V[:, 4], V[:, 1]); q = V.copy()
    nrm = unit_rows(V[:, 2] - V[:, 0] - (V[:, 5] - V[:, 0]) * np.sum((V[:, 2] - V[:, 0]) * (V[:, 5] - V[:, 0]), 1, keepdims=True) / np.maximum(np.sum((V[:, 5] - V[:, 0])**2, 1, keepdims=True), 1e-12)); c = V.mean(1, keepdims=True); d_ = unit_rows(b - a)
    m0 = (V[:, 0] + V[:, 5]) / 2; half = np.linalg.norm(V[:, 5] - V[:, 0], axis=1, keepdims=True) / 2; ce = m0 + d_ * half * .90; hw = .0024
    for k, (u, h) in enumerate(((-1, -.3), (-1, .9), (-.6, 1.25), (.6, 1.25), (1, .9), (1, -.3))): q[:, k] = ce + d_ * u * hw * side + nrm * (h * th * 1.05)
    if side < 0: q = q[:, ::-1].copy() if False else q
    me.vertices.foreach_set('co', q.ravel()); me.update(); return o
def unit_rows(a): return a / np.maximum(np.linalg.norm(a, axis=1, keepdims=True), 1e-9)
FB = blur(f, 2)                                                 # tape lies over hollows, not in them
for nm, pts, w, th, cl, sm, li in WINDS:
    bands.append(band(nm, g, FB, pts, w, th, WIND, cl, sm, li)); hots.append(edge(nm + 'Hot', pts, w, th, cl, sm, li, 1))
for o in bands + hots: fix(o); o.data.set_sharp_from_angle(angle=math.radians(50))
# ---------- the loose end: off the outside of the wrist, back, down and up again in a curl; one edge of it burns
TAIL = [(-.020, -.010, .029), (.012, -.034, .080), (-.004, -.078, .142), (-.060, -.108, .182), (-.128, -.096, .178), (-.166, -.052, .140), (-.156, -.018, .098)]
from korda_whips import curve
TC = curve(TAIL, 46)
def tail():
    Vv, E, Q = [], [], []; m = len(TC); ref = unit((.15, .25, 1)); prev = None
    for i, c in enumerate(TC):
        t = unit(TC[min(i + 1, m - 1)] - TC[max(i - 1, 0)]); a = unit(np.cross(t, ref)); b = np.cross(a, t); th = .25 + 1.0 * i / m; w = unit(b * math.cos(th) + a * math.sin(th)); no = np.cross(t, w); u = i / (m - 1); h = .0125 * (.9 + .25 * math.sin(math.pi * min(1, u * 1.2))) * (1 if u < .84 else max(.05, (1 - u) / .16))
        for x, y in ((-1, .0010), (0, .0018), (1, .0010), (1, -.0010), (0, -.0004), (-1, -.0010)): Vv.append(tuple(c + w * h * x + no * y))
        for x, y in ((.80, .0018), (.98, .0022), (1.16, .0018), (1.16, -.0018), (.98, -.0022), (.80, -.0018)): E.append(tuple(c + w * h * x + no * y))
    for i in range(m - 1):
        for k in range(6): Q.append((i*6+k, i*6+(k+1) % 6, (i+1)*6+(k+1) % 6, (i+1)*6+k))
    Q += [tuple(range(6))[::-1], tuple((m-1)*6 + k for k in range(6))]
    r = [fix(make('Tail', Vv, list(Q), WIND)), fix(make('TailHot', E, list(Q), HOT))]
    for o in r: o.data.set_sharp_from_angle(angle=math.radians(40))
    return r
tails = tail()
# ---------- what follows which bone: worked out in the hand's frame, in metres
def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def seg(P, a, b, ra, rb):
    a, b = V3(a), V3(b); q = b - a; t = np.clip(((P - a) @ q) / (q @ q), 0, 1); return np.linalg.norm(P - a - t[:, None] * q, axis=1) - (ra + (rb - ra) * t)
FM = [[V3(wm(p)) for p in P] for P in FING]; TM = [V3(wm(p)) for p in THUMB]
BONES = ['upperarm', 'forearm', 'hand'] + [f'fingers{i}{q}' for i in range(1, 5) for q in 'abc'] + ['thumba', 'thumbb', 'thumbc'] + [f'tail{i}' for i in range(1, 5)]; BI = {b: i for i, b in enumerate(BONES)}
def weights(P):
    w = np.zeros((len(P), len(BONES))); sh = L(SH); at = lambda p, a, b, h: ss(-h, h, (P - p) @ unit(unit(a) + unit(b)))
    e = at(e_, e_ - sh, -e_, .045); h = at(V3((0, 0, 0)), -e_, V3((1, 0, 0)), .030)
    D = [np.minimum.reduce([seg(P, A[0], A[1], r[0]*K, r[1]*K), seg(P, A[1], A[2], r[1]*K, r[2]*K), seg(P, A[2], A[3], r[2]*K, r[3]*K)]) for A, r in zip(FM, RAD)]
    dt = np.minimum(seg(P, TM[1] * .6 + TM[0] * .4, TM[2], TRAD[1]*K, TRAD[2]*K), seg(P, TM[2], TM[3], TRAD[2]*K, TRAD[3]*K)); dp = np.minimum(*[seg(P, V3(wm((.0, y * .4, 0))), V3(wm((.120, y, -.004))), .024 * K, .022 * K) for y in (.040, -.040)])
    S = np.stack(D, 1); S = np.exp(-(S - S.min(1, keepdims=True)) / .0016); S /= S.sum(1, keepdims=True)
    th = ss(-.007, .009, np.minimum(dp, S @ np.zeros(4) + np.stack(D, 1).min(1)) - dt) * ss(0, .030, (P - TM[0]) @ unit(TM[1] - TM[0])); H = h
    fing = np.zeros(len(P))
    for i, (A, r) in enumerate(zip(FM, RAD)):
        j = [ss(-r[q] * K * m, r[q] * K * m, (P - A[q]) @ unit((A[q] - (A[q-1] if q else V3(wm(FING[i][0] - V3((.1, 0, 0)))))) / np.linalg.norm(A[q] - (A[q-1] if q else V3(wm(FING[i][0] - V3((.1, 0, 0)))))) + unit(A[q+1] - A[q]))) for q, m in ((0, 1.0), (1, .80), (2, .80))]
        a = S[:, i] * j[0] * (1 - th); w[:, BI[f'fingers{i+1}a']] = a * (1 - j[1]) * H; w[:, BI[f'fingers{i+1}b']] = a * j[1] * (1 - j[2]) * H; w[:, BI[f'fingers{i+1}c']] = a * j[1] * j[2] * H; fing += a
    j1 = ss(-.013, .013, (P - TM[1]) @ unit(unit(TM[1] - TM[0]) + unit(TM[2] - TM[1]))); j2 = ss(-.011, .011, (P - TM[2]) @ unit(unit(TM[2] - TM[1]) + unit(TM[3] - TM[2])))
    w[:, BI['thumba']] = th * (1 - j1) * H; w[:, BI['thumbb']] = th * j1 * (1 - j2) * H; w[:, BI['thumbc']] = th * j1 * j2 * H
    w[:, BI['hand']] = np.maximum(0, 1 - th - fing) * H; w[:, BI['forearm']] = e * (1 - h); w[:, BI['upperarm']] = 1 - e
    w[:, BI['forearm']] += np.maximum(0, 1 - w.sum(1)); return w
def tail_weights(P):
    w = np.zeros((len(P), len(BONES))); t = np.argmin(np.linalg.norm(P[:, None] - TC[None], axis=2), 1) / (len(TC) - 1) * 4 - .5
    for i in range(4): w[:, BI[f'tail{i+1}']] = np.clip(1 - np.abs(np.clip(t, 0, 3) - i), 0, 1)
    return w
QT = [TC[int(round(i * (len(TC) - 1) / 4))] for i in range(5)]
# ---------- sleeves: the strips of tape on the upper arm and the black under them, straight from the model's parts
def lin(m):
    b = next(x for x in m.node_tree.nodes if x.type == 'BSDF_PRINCIPLED'); i = b.inputs['Base Color']; c = np.array(i.default_value)
    if i.is_linked:
        for nd in m.node_tree.nodes:
            if nd.type == 'MIX':
                for q in nd.inputs:
                    if q.type == 'RGBA' and not q.is_linked and tuple(q.default_value)[:3] != (.5, .5, .5): c = np.array(q.default_value)
    return c
mine = [o for o in bpy.data.objects]; got = []
for part in ('sleeves', 'hands'):
    old = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=os.path.join(PARTS, part + '.glb'))
    for o in [o for o in bpy.data.objects if o not in old]:
        if o.type == 'MESH' and (o.name.startswith('Sleeve') or o.name.startswith('Upper')) and sum((o.matrix_world @ v.co).x for v in o.data.vertices) > 0: got.append(o)
def take(o, frame):
    """points, normals, triangles and colours of one part"""
    me = o.data; M = o.matrix_world; flip = M.determinant() < 0; me.calc_loop_triangles(); P = np.array([M @ v.co for v in me.vertices]); N3 = M.to_3x3().inverted().transposed(); lv = np.empty(len(me.loops), int); me.loops.foreach_get('vertex_index', lv); cn = np.array([(N3 @ q.vector).normalized() for q in me.corner_normals])
    T = np.array([t.loops for t in me.loop_triangles]); T = T[:, ::-1] if flip else T; key = np.c_[lv, (cn * 200).round()]; _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); inv = inv.ravel()
    tint = np.ones((len(lv), 4))
    if me.color_attributes:
        a = me.color_attributes[0]; q = np.empty(len(a.data) * 4); a.data.foreach_get('color', q); q = q.reshape(-1, 4); tint = q if a.domain == 'CORNER' else q[lv]; tint[:, 3] = 1
    pw = P[lv[first]]; nw = cn[first]
    if frame:
        hp = pw; pw = WR + hp @ R3.T; nw = nw @ R3.T; T = T[:, ::-1] if np.linalg.det(R3) < 0 else T
    else: hp = (pw - WR) @ R3
    return pw, nw, inv[T], (lin(me.materials[0]) * tint)[first], hp
def go_on(P, N, T, C, _):
    """the field ends at the elbow with an open rim: from there the skin goes on up inside the sleeve, past the shoulder"""
    _, inv = np.unique((P * 10000).round().astype(int), axis=0, return_inverse=True); inv = inv.ravel(); E = np.concatenate([T[:, [k, (k + 1) % 3]] for k in range(3)]); w = inv[E]; w = w[:, 0] * (len(P) + 1) + w[:, 1]; back = inv[E][:, 1] * (len(P) + 1) + inv[E][:, 0]
    rim = E[~np.isin(w, back)]; u = unit(SH - EL); ln = np.linalg.norm(SH - EL); ids = np.unique(rim); at_ = np.full(len(P), -1); at_[ids] = np.arange(len(ids)); t = (P[ids] - EL) @ u / ln; out = P[ids] - EL - np.outer(t * ln, u)
    rings = [P]; norms = [N]; cols = [C]; T = [T]; last = ids; base = len(P)
    for to, thin in ((.40, .90), (.70, .84), (1.05, .80)):
        rings.append(EL + np.outer((to + (t - t.max()) * .3 * (1.05 - to)) * ln, u) + out * thin); norms.append(unit_rows(out)); cols.append(C[ids]); here = np.arange(len(ids)) + base; base += len(ids); a, b = at_[rim[:, 0]], at_[rim[:, 1]]
        T += [np.stack([last[b], last[a], here[a]], 1), np.stack([last[b], here[a], here[b]], 1)]; last = here
    P = np.concatenate(rings); return P, np.concatenate(norms), np.concatenate(T), np.concatenate(cols), (P - WR) @ R3
groups = {'arms': [], 'far': []}
for o in [arm] + nails + bands: p = take(o, True); p = go_on(*p) if o is arm else p; groups['arms'].append(p + (weights(p[4]), 0))
for o in got:
    p = take(o, False); groups['arms'].append(p + (weights(p[4]), 0))
for o in hots: p = take(o, True); groups['far'].append(p + (weights(p[4]), 1))
for o in tails: p = take(o, True); groups['far'].append(p + (tail_weights(p[4]), int(o.name.startswith('TailHot'))))
hotcol = lin(HOT).tolist()
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
# ---------- the skeleton of the model, with the new bones
bpy.ops.import_scene.gltf(filepath=DONE); rig = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
for o in [o for o in bpy.data.objects if o is not rig]: bpy.data.objects.remove(o)
for m in list(bpy.data.materials): bpy.data.materials.remove(m)
bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode='EDIT'); eb = rig.data.edit_bones
for sd, m in (('R', 1), ('L', -1)):
    G = lambda p: Vector((WR + R3 @ V3(p)) * V3((m, 1, 1)))
    def add(nm, a, b, up): x = eb.new(nm); x.head, x.tail = G(a), G(b); x.parent = eb[up]; x.use_deform = True
    for i, A in enumerate(FM):
        up = 'hand' + sd
        for q in range(3): add(f'fingers{sd}{i+1}{"abc"[q]}', A[q], A[q+1], up); up = f'fingers{sd}{i+1}{"abc"[q]}'
    up = 'hand' + sd
    for q in range(3): add(f'thumb{sd}{"abc"[q]}', TM[q], TM[q+1], up); up = f'thumb{sd}{"abc"[q]}'
    up = 'hand' + sd
    for q in range(4): add(f'tail{sd}{q+1}', QT[q], QT[q+1], up); up = f'tail{sd}{q+1}'
bpy.ops.object.mode_set(mode='OBJECT')
def name_of(b, sd): return b + sd if b in ('upperarm', 'forearm', 'hand') else b[:7] + sd + b[7:] if b.startswith('fingers') else b[:5] + sd + b[5:] if b.startswith('thumb') else b[:4] + sd + b[4:]
def run_on(P):   # the upper arm goes on 14 cm past the shoulder, behind the eyes: its end never swings into sight
    u = unit(SH - EL); return P + np.outer(.14 * ss(.45, 1.0, (P - EL) @ u / np.linalg.norm(SH - EL)), u)
for gn, parts in groups.items():
    V_, N_, T_, C_, W_, G_ = [], [], [], [], [], []; base = 0
    for sd, m in (('R', 1), ('L', -1)):
        for P, N, T, C, _, w, hot in parts:
            V_.append(run_on(P) * (m, 1, 1)); N_.append(N * (m, 1, 1)); T_.append((T if m > 0 else T[:, ::-1]) + base); base += len(P); C_.append(C); G_.append(np.full(len(T), hot)); z = np.zeros((len(P), 2 * len(BONES))); z[:, (0 if m > 0 else len(BONES)):][:, :len(BONES)] = w; W_.append(z)
    Va, Na, Ta, Ca, Wa, Ga = (np.concatenate(x) for x in (V_, N_, T_, C_, W_, G_)); me = bpy.data.meshes.new(gn); me.from_pydata(Va.tolist(), [], Ta.tolist()); ob = bpy.data.objects.new(gn, me); bpy.context.collection.objects.link(ob)
    for q in ['paint', 'glow_tape'][:Ga.max() + 1]:
        mt = bpy.data.materials.get(q) or bpy.data.materials.new(q); mt.use_nodes = True; b = mt.node_tree.nodes['Principled BSDF']; b.inputs['Roughness'].default_value = 1; b.inputs['Base Color'].default_value = (1, 1, 1, 1) if q == 'paint' else hotcol
        if q == 'paint' and not mt.node_tree.nodes.get('vc'): a = mt.node_tree.nodes.new('ShaderNodeVertexColor'); a.name = 'vc'; a.layer_name = 'Color'; mt.node_tree.links.new(a.outputs['Color'], b.inputs['Base Color'])
        me.materials.append(mt)
    me.polygons.foreach_set('material_index', Ga.astype(np.int32)); me.polygons.foreach_set('use_smooth', np.ones(len(Ta), bool)); ca = me.color_attributes.new('Color', 'FLOAT_COLOR', 'POINT'); ca.data.foreach_set('color', Ca.ravel()); me.color_attributes.active_color = ca; me.normals_split_custom_set_from_vertices(Na.tolist())
    order = np.argsort(-Wa, 1); 
    for i in range(len(Wa)): Wa[i, order[i, 4:]] = 0
    Wa /= np.maximum(Wa.sum(1, keepdims=True), 1e-6)
    for j, nm in enumerate([name_of(b, 'R') for b in BONES] + [name_of(b, 'L') for b in BONES]):
        idx = np.nonzero(Wa[:, j] > .004)[0]
        if len(idx):
            vg = ob.vertex_groups.new(name=nm)
            for i in idx: vg.add([int(i)], float(Wa[i, j]), 'REPLACE')
    ob.parent = rig; ob.modifiers.new('a', 'ARMATURE').object = rig; print('ARMS', gn, len(Ta), 'triangles', len(Va), 'points')
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_animations=True, export_animation_mode='ACTIONS', export_yup=True, export_vertex_color='ACTIVE', export_all_vertex_colors=False)
print('ARMS handed', round(float(np.linalg.det(R3)), 3)); print('saved', OUT)
