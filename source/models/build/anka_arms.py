"""Anka's own arms, for her own eyes: the right one in leather and steel, the left one cut stone with light in its cracks, with a joint for
every finger. The arms are those of anka.py (out/anka/armR.glb, armL.glb); the hands are made anew.   build/own_arms.sh anka <checkout>
Also works out how her fingers lie round the pole of the hammer, and prints it for heroes/anka_own.gd."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fingered import *
bpy.ops.wm.read_factory_settings(use_empty=True)
SH, EL, WR = V3((.245, -.012, 1.560)), V3((.372, -.022, 1.292)), V3((.486, .048, 1.050)); HD = V3((.10, .10, -.99)); HS = (-.35, .93, .05); K = .84
CURL = (6, 13, 12)
FING = [chain((.134, .0600, .005), .080, (.0735, .0480, .0365), CURL), chain((.141, .0190, .009), .015, (.0810, .0540, .0385), CURL), chain((.135, -.0220, .007), -.050, (.0755, .0495, .0370), CURL), chain((.120, -.0600, .000), -.125, (.0600, .0400, .0325), CURL)]
RAD = [(.0212, .0198, .0176, .0146), (.0218, .0202, .0180, .0148), (.0210, .0194, .0174, .0144), (.0188, .0172, .0154, .0130)]
THUMB = [(.022, .042, -.016), (.082, .090, -.036), (.133, .124, -.047), (.180, .142, -.055)]; TRAD = (.0300, .0226, .0204, .0164)
A = Arm(SH, EL, WR, HD, HS, K, FING, RAD, THUMB, TRAD); L, wm = A.L, A.wm; fa = unit(-A.e_)
exec(open(os.path.join(HERE, 'anka.py')).read().split('def cut_stone')[1].join(('def cut_stone', '')).split('\ndef rows')[0])
COL = dict(HIDE='6b4a3a', HIDED='4c342b', STEEL='b3b5b0', STEELL='dcdcd4', STONE='a9ada6', STONED='7f847f'); HIDE, HIDED, STEEL, STEELL, STONE, STONED = (mat(k.lower(), v) for k, v in COL.items()); RIFT = mat('glow_vein', '63dfa8', True)
def firm(b):
    """what is steel or stone goes with one bone and never bends"""
    def f(P): w = np.zeros((len(P), len(A.BONES))); w[:, A.BI[b]] = 1; return w
    return f
# ---------- both arms to the wrist, as they are on the model
def old(part, only, how, skip=()):
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=os.path.join(HERE, '..', 'out', 'anka', part + '.glb'))
    for o in [o for o in bpy.data.objects if o not in before]:
        if o.type != 'MESH' or any(o.name.startswith(s) for s in skip): continue
        if only == 'L': o.matrix_world = Matrix.Diagonal((-1, 1, 1, 1)) @ o.matrix_world
        bpy.context.view_layer.update(); hot = o.name.startswith('Rift') and not o.name.rstrip('L.0123').endswith('D'); A.take(o, frame=False, glow=hot, how=how(o.name), only=only); print('took', o.name, len(o.data.polygons), hot)
def right(n): return A.weights if n.startswith('Skin') else A.sleeve if 'Sleeve' in n else firm('upperarm') if n.startswith(('Cuff', 'ElbowStrap')) else firm('forearm')
def sharp(P): w = np.zeros((len(P), len(A.BONES))); e, _ = A.limb(P, .5); w[:, 1] = e; w[:, 0] = 1 - e; return w
old('armR', 'R', right); old('armL', 'L', lambda n: sharp)
# ---------- the right hand: a leather glove, steel over its back and over every finger
g = Grid((-.075, -.115, -.090), (.262, .150, .070), .0022); fore = g.cone(tuple(-fa * .06), tuple(fa * .004), .0405, .0375); f = A.hand(g, fore, palm=1.06, bone=False)
A.take(shape('Glove', g, f, HIDE, 9500), only='R')
def plate(n, g, f, inside, out, th, rim, bone, mt=STEEL, tris=700, only='R'):
    """steel `out` over the form, where `inside` < 0, with a worn bright edge"""
    p = f - out; ob = shape(n, g, I(.0022, p, -(p + th), inside), mt, tris); A.take(ob, how=firm(bone), only=only)
    ob = shape(n + 'Rim', g, I(.0012, p - .0016, -(p + th + .001), inside - .0004, -(inside + rim)), STEELL, tris); A.take(ob, how=firm(bone), only=only)
gb = Grid((-.012, -.090, -.010), (.135, .090, .075), .0021); fb = A.hand(gb, gb.cone(tuple(-fa * .06), tuple(fa * .004), .0405, .0375), palm=1.06, bone=False)
edge = gb.x - (.112 * K + .010 * np.cos(gb.y * 38)); box = I(.010, .006 - gb.x, edge, np.abs(gb.y + .002) - (.066 + .10 * gb.x) * K, .004 - gb.z); plate('Back', gb, fb, box, .0060, .0046, .0050, 'hand', tris=1700)
gk = Grid((.080, -.080, .005), (.140, .080, .050), .0018)                                                                      # a knuckle bar over the four
bar = None
for P, r in zip(FING, RAD): b_ = gk.ball(wm(P[0] + V3((-.002, 0, .006))), (.0205 * K, r[0] * 1.06 * K, .0215 * K)); bar = b_ if bar is None else U(.004, bar, b_)
A.take(shape('Knuckles', gk, I(.002, bar - .004, .010 - gk.z), STEELL, 1400), how=firm('hand'), only='R')
def bone_grid(P, i, r, extra=.012): a, b = V3(wm(P[i])), V3(wm(P[i + 1])); lo, hi = np.minimum(a, b) - r - extra, np.maximum(a, b) + r + extra; return Grid(tuple(lo), tuple(hi), .0014), a, b
def finger_plates(P, R_, name, who, steps):
    for j, (t0, t1, up) in enumerate(steps):
        r0, r1 = R_[j] * K, R_[j + 1] * K; q, a, b = bone_grid(P, j, r0); t = unit(b - a); u = A.back(P, j); s_ = np.cross(u, t); LL = np.linalg.norm(b - a)
        X = [q.x - a[0], q.y - a[1], q.z - a[2]]; al, h, w = (sum(X[k] * v[k] for k in range(3)) for v in (t, u, s_)); body = q.cone(tuple(a), tuple(b), r0 * 1.02, r1 * 1.02)
        ins = I(.004, t0 * LL - al, al - t1 * LL, -h - r0 * up); plate(f'{name}{j}', q, body, ins, .0036, .0034, .0034, who + 'abc'[j], tris=420)
for i, (P, r) in enumerate(zip(FING, RAD)): finger_plates(P, r, f'Finger{i}', f'fingers{i+1}', ((.20, .92, .05), (.10, .90, .05), (.10, 1.10, .05)))
finger_plates(A.THUMB, TRAD, 'Thumb', 'thumb', ((.45, .95, -.05), (.10, .90, .0), (.10, 1.08, .0)))
o = lathe('Wrist', [(.0405, -.016), (.0440, -.013), (.0440, .013), (.0405, .016)], HIDED, along(V3((0, 0, 0)) - fa * .004, fa), 22); A.take(o, how=firm('hand'), only='R')
# ---------- the left hand: blocks of stone, one for every bone, a crack of light on its back
def block(n, field, g, bone, tris, seed, flat=11, edge=.0014):
    o = cut_stone(shape(n, g, field, STONE, tris), flat, edge, seed, .06); A.take(o, how=firm(bone), only='L'); return o
kk = K * 1.10
gp = Grid((-.040, -.110, -.075), (.165, .125, .062), .0032); q = gp.box((.062 * kk, .000, -.003), (.062 * kk, .080 * kk, .034 * kk), .012); q = U(.012, q, gp.cone((.020, .050, -.022), (.075, .066, -.026), .032, .027)); q = U(.012, q, gp.cone((-.030, 0, 0), (.02, 0, 0), .050, .046))
for P in FING: q = U(.006, q, gp.ball(wm(P[0] + V3((-.008, 0, .000))), .0215 * K * 1.15))
wave = .0022 * np.sin(gp.x * 90 + 1.1) * np.sin(gp.y * 80 + .4); q = I(.008, q + wave, np.abs(gp.y + .004) - .092 * kk + .0 * gp.x) if False else q + wave; palm_ob = block('Palm', q, gp, 'hand', 520, 4, 13, .0020)
for i, (P, r) in enumerate(zip(FING, RAD)):
    for j in range(3):
        r0, r1 = r[j] * K * 1.18, r[j + 1] * K * 1.18; G_, a, b = bone_grid(P, j, r0, .014); t = unit(b - a); u = A.back(P, j); s_ = np.cross(u, t); LL = np.linalg.norm(b - a); X = [G_.x - (a[0] + b[0]) / 2, G_.y - (a[1] + b[1]) / 2, G_.z - (a[2] + b[2]) / 2]
        al, h, w = (sum(X[k] * v[k] for k in range(3)) for v in (t, u, s_)); rr = r0 + (r1 - r0) * (al / LL + .5); ln = LL / 2 + (r0 * .52 if j < 2 else r0 * .62); fld = I(.0045, np.abs(h) - rr * .98, np.abs(w) - rr * .94, np.abs(al) - ln, (np.abs(h) + np.abs(w)) / 1.4142 - rr * 1.10, (np.abs(al) + np.abs(h)) / 1.4142 - (ln + rr * .62) / 1.4142 * 1.06); block(f'Stone{i}{j}', fld + .0008 * np.sin(al * 300 + i), G_, f'fingers{i+1}' + 'abc'[j], 150, 10 * i + j)
for j in range(3):
    P = A.THUMB; r0, r1 = TRAD[j] * K * 1.12, TRAD[j + 1] * K * 1.12; G_, a, b = bone_grid(P, j, r0, .014); t = unit(b - a); u = A.back(P, j); s_ = np.cross(u, t); LL = np.linalg.norm(b - a); X = [G_.x - (a[0] + b[0]) / 2, G_.y - (a[1] + b[1]) / 2, G_.z - (a[2] + b[2]) / 2]
    al, h, w = (sum(X[k] * v[k] for k in range(3)) for v in (t, u, s_)); rr = r0 + (r1 - r0) * (al / LL + .5); ln = LL / 2 + r0 * .55; block(f'StoneT{j}', I(.0045, np.abs(h) - rr * .95, np.abs(w) - rr, np.abs(al) - ln, (np.abs(h) + np.abs(w)) / 1.4142 - rr * 1.10), G_, 'thumb' + 'abc'[j], 150, 50 + j)
from mathutils.bvhtree import BVHTree
tree = BVHTree.FromPolygons([v.co[:] for v in palm_ob.data.vertices], [p.vertices[:] for p in palm_ob.data.polygons])
def crack(n, pts, w):
    C_ = []
    for a, b in zip(pts, pts[1:]): C_ += [V3(a) + (V3(b) - V3(a)) * t for t in np.linspace(0, 1, 6)[:-1]]
    C_.append(V3(pts[-1])); hit = [tree.ray_cast(Vector((p[0], p[1], .12)), Vector((0, 0, -1))) for p in C_]; C_ = [(V3(h[0]), V3(h[1])) for h in hit if h[0] is not None]; m_ = len(C_)
    for nm, ww, mt, up in ((n + 'D', w * 1.9, STONED, .0009), (n, w, RIFT, .0018)):
        V, Q = [], []
        for i_, (p, nn) in enumerate(C_):
            t = unit(C_[min(i_ + 1, m_ - 1)][0] - C_[max(i_ - 1, 0)][0]); sd = unit(np.cross(nn, t)); h_ = ww / 2 * (.35 + .65 * min(1, 4 * min(i_ + .3, m_ - .7 - i_) / m_)) * (1 + .16 * math.sin(i_ * 2.4)); V += [tuple(p + nn * up + sd * h_ * v) for v in (-1, 0, 1)]
        for i_ in range(m_ - 1): Q += [(3 * i_ + k, 3 * i_ + k + 1, 3 * i_ + k + 4, 3 * i_ + k + 3) for k in (0, 1)]
        ob = make(nm, V, Q, mt)
        if V3(ob.data.polygons[0].normal)[2] < 0: ob.data.flip_normals()
        A.take(ob, glow=mt is RIFT, how=firm('hand'), only='L')
crack('CrackA', [(-.030, .010), (.004, .016), (.030, .002), (.052, .010), (.078, -.006), (.104, .004)], .0062); crack('CrackB', [(.030, .002), (.046, -.022), (.070, -.032), (.090, -.050)], .0048); crack('CrackC', [(.052, .010), (.066, .030), (.088, .040)], .0042)
# ---------- how the fingers lie round the pole: the pole crosses the palm, each finger bends until it lies on it
def bend(P, a, b):
    """a finger with its knuckle bent by a, its middle joint by b and its last by .55 b more, in the plane it bends in; from its joints as they stand"""
    way = unit(P[1] - P[0]); on = np.cross(way, unit(V3((0, -1, 0)) - way * (V3((0, -1, 0)) @ way))); ax_ = unit(np.cross(way, V3((0, 0, -1))))
    def turn_(v, q): c, s = math.cos(q), math.sin(q); return v * c + np.cross(ax_, v) * s + ax_ * (ax_ @ v) * (1 - c)
    q = [math.radians(a), math.radians(a + b), math.radians(a + b * 1.55)]; out = [V3(P[0])]
    for k in range(3): out.append(out[-1] + turn_(P[k + 1] - P[k], q[k]))
    return out
def far(p, c, d): v = p - c; return np.linalg.norm(v - d * (v @ d))
for name, r_pole, fat in (('RIGHT', .0315, 1.0), ('LEFT', .0315, 1.18)):
    tilt = math.radians(8); d = unit(V3((math.sin(tilt), math.cos(tilt), 0))); c = V3((.094 * K, 0, -(.0290 * K * fat + r_pole - .001))); table = []
    for P, r in zip(A.FM, RAD):
        best = None
        for a in range(10, 90, 2):
            for b in range(20, 100, 2):
                J = bend(P, a, b); e = 0
                for k in range(3):
                    for t in (.35, .65, 1.0):
                        p = J[k] * (1 - t) + J[k + 1] * t; gap = far(p, c, d) - r_pole - (r[k] * (1 - t) + r[k + 1] * t) * K * fat; e += (gap * 1000)**2 * (6 if gap < 0 else 1) * (1.0 if k else .4)
                if best is None or e < best[0]: best = (e, a, b)
        table += [best[1], best[2]]; print('ARMS', name, 'finger', best)
    print('ARMS HOLD', name, table, 'pole at', c.round(4), 'along', d.round(3))
A.save('arms', os.path.join(HERE, '..', 'done', 'anka_rigged.glb'), os.path.join(sys.argv[-1], 'anka_arms.glb'), glowcol='63dfa8', past=.34)
