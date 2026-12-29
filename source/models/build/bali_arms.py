"""Bali's own arms, for his own eyes: the right one bare, the left one in the quilted sleeve and the bracer. -> out/bali_arms.glb
They hang on exactly the skeleton of bali_rigged.glb (same bones, same places, same clips), so every clip and every pose of bali_grips.json fits both files.
Run: $B -b -t 1 --factory-startup -P build/bali_arms.py      after ./rigs.sh bali. Writes out/bali/hands_own.npz for build/bali_arms_check.py too."""
import sys, os, json, struct, copy; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fingered import *
bpy.ops.wm.read_factory_settings(use_empty=True)
import bali as BA
OUT = os.path.join(HERE, '..', 'out'); FAR = .30                       # the upper arm goes on this far behind the eyes
SHR, ELR, WRR = BA.SHR, BA.ELR, BA.WRR; d_, s_ = unit(BA.HDR), V3(BA.HSR); s_ = unit(s_ - d_ * (s_ @ d_)); n_ = np.cross(s_, d_); n_ = n_ if n_[0] > 0 else -n_
# ---------- the bones and weights of the model itself (build/bali_rig.py)
raw = open(os.path.join(OUT, 'bali_rigged.glb'), 'rb').read(); k = struct.unpack('<I', raw[12:16])[0]; GL = json.loads(raw[20:20 + k]); BIN = raw[28 + k:]
names = [GL['nodes'][i]['name'] for i in GL['skins'][0]['joints']]; V = Vector; I_ = {n: i for i, n in enumerate(names)}
env = dict(math=math, np=np, V=V, Vector=Vector, ss=ss, J={q: tuple(V(v) for v in (SHR, ELR, WRR, d_, s_, n_)) for q in 'RL'}, B={'hand' + q: (V((0, 0, 0)), V((0, 0, 1)), None) for q in 'RL'}, I=I_, zero=lambda P: np.zeros((len(P), len(names))), C=dict(HIP=(0, 0, 0)))
exec(compile(open(os.path.join(HERE, 'bali_rig.py')).read().split('def bali_who')[0], 'bali_rig', 'exec'), env)
HK, HA, FJ, TJ = (env[q] for q in ('HK', 'HA', 'FJ', 'TJ'))
def w_skin(s):
    """bare skin: the hand as on the model, above it elbow and upper arm"""
    f, g = env['bhand'](s), env['barm'](s)
    def h(P): W = f(P); a = g(P); e = a[:, I_['forearm' + s]] + a[:, I_['hand' + s]]; w = W[:, I_['forearm' + s]].copy(); W[:, I_['forearm' + s]] = w * e; W[:, I_['upperarm' + s]] += w * (1 - e); return W
    return h
def w_cloth(s):
    g = env['barm'](s, True)
    def h(P): W = g(P); W[:, I_['upperarm' + s]] += W[:, I_['chest']]; W[:, I_['chest']] = 0; return W
    return h
# ---------- the hand: the joints of the model's own hand, in the finer form of the other heroes' first-person hands
K = .74; W0 = WRR - unit(WRR - ELR) * .004; m_ = lambda p: V3((p[0], p[1] * HA, p[2])) * HK / K
FING = [[m_(p) for p in A] for A in FJ]; THUMB = [m_(p) for p in TJ]; q_ = HK / K; TH = float(os.environ.get('THICK', 1))
RAD = [tuple(r * q_ * k * TH for k in (1.03, .98, .90, .76)) for r in (.0100, .0103, .0099, .0090)]; TRAD = tuple(r * q_ * TH for r in (.0150, .0120, .0107, .0086))
A = Arm(SHR, ELR, W0, d_, s_, K, FING, RAD, THUMB, TRAD); assert np.allclose(np.stack([A.d, A.s, A.n]), np.stack([d_, s_, n_]), atol=1e-6)
def world(g):
    """the same grid, read in the world's axes"""
    w = copy.copy(g); w.x, w.y, w.z = (A.WR[i] + A.R3[i, 0] * g.x + A.R3[i, 1] * g.y + A.R3[i, 2] * g.z for i in range(3)); w.x, w.y, w.z = (v.astype(F) for v in (w.x, w.y, w.z)); w.ax = np.abs(w.x); return w
def armf(g, up=0.0):
    """his arm as in build/bali.py, without the ball of the shoulder, and longer"""
    sh, el, wr = SHR, ELR, WRR; P2 = BA.P2; q = lambda p, o: tuple(V3(p) + V3(o)); path = BA.armpath(sh, el, wr); path[0] = sh + unit(sh - el) * up
    f = BA.sweep(g, path, [.0500, .0525, .0535, .0460, .0420, .0485, .0475, .0360, .0285, .0275], 1.06)
    f = U(.018, f, g.cone(q(P2(sh, el, .42), (-.004, .021, 0)), q(P2(sh, el, .70), (-.003, .020, 0)), .0400, .0290)); f = U(.018, f, g.cone(q(P2(sh, el, .34), (.007, -.024, 0)), q(P2(sh, el, .62), (.005, -.021, 0)), .0375, .0300))
    f = U(.016, f, g.cone(q(P2(el, wr, .02), (.010, .008, 0)), q(P2(el, wr, .40), (.004, .006, 0)), .0360, .0310)); return f
PARTS = []                                                              # (points at his right, normals, triangles, colour, weights for side s, which side)
def take(o, who, only=None, own=True):
    A.parts = []; A.take(o, frame=own, how=lambda P: P); p, n, t, c, _, _, _ = A.parts[0]; PARTS.append((p, n, t, c, who, only)); return o
def news(f): before = set(bpy.data.objects); f(); return [o for o in bpy.data.objects if o not in before]
CAVITY[0] = .8
box = [A.L(p) for p in (SHR, ELR)]; lo, hi = np.minimum.reduce(box + [V3((-.02, -.105, -.085))]), np.maximum.reduce(box + [V3((.250, .115, .060))])
STEP = float(os.environ.get('STEP', .0030)); g = Grid(np.minimum(lo - .066, (9, -.105, -.085)), np.maximum(hi + V3((-.1, .066, .066)), (.236, .105, .060)), STEP); print('grid', g.n, flush=True); assert np.prod(g.n) < 9e6; gw = world(g)
arm_ = armf(gw, .06); f = A.hand(g, U(.016, blur(arm_, 2), gw.cone(BA.P2(ELR, WRR, .84), W0 + d_ * .010, .0300, .0255)), palm=.92)
own_ = BA.round_hand(gw, W0, d_, s_, n_, HK); own_ = U(.016, own_, arm_); axis = np.interp(g.x, [.098, .140, .167, .190], [.002, -.002, -.0105, -.022]); inner = ss(.010, -.002, g.z - axis)
f = I(.0030, f, own_ - .0050 * (1 - inner) - .0060 * ss(.030, .010, g.x)); f = f.astype(F)                  # the side that holds the shaft is that of the model's hand: its grips are measured
print('field done', flush=True)
soft = blur(f, 3); inside = inner * ss(.125, .100, g.x); soft = soft * (1 - inside) + blur(f, 9) * inside; W8 = .55 + .35 * inside            # the hollow of the palm is lit as one soft form
RIGHT = shape('SkinR', g, f, BA.SKIN, 15000, (soft, W8)); take(RIGHT, w_skin, 'R')
fa = unit(-A.e_); cut_ = -(g.x * fa[0] + g.y * fa[1] + g.z * fa[2]) - .050; LEFT = shape('SkinL', g, I(.001, f, cut_), BA.SKIN, 11500, (soft, W8)); take(LEFT, w_skin, 'L')
for o in A.nails(g, f, mat('nail', 'a87a68'), 110): take(o, w_skin)
# the lines of his bare arm, as on the model
b = Grid((.16, -.15, .93), (.48, .13, 1.52), .0045); e = armf(b, .06); fr = lambda pts, d=1: [(x, (BA.reach(b, e, x, z, d) or 0) + .001 * d, z) for x, z in pts]; W_ = lambda n, pts, ws, m, d=1: BA.wedge(n, b, e, fr(pts, d), ws, m, .0010, 24)
for o in (W_('ArmBend2', [(.298, 1.190), (.303, 1.160), (.312, 1.128), (.330, 1.094)], (.0005, .0058, .0052, .0005), BA.SKINL), W_('ArmBack', [(.292, 1.226), (.310, 1.206), (.310, 1.176)], (.0005, .0090, .0005), BA.SKINL, -1), W_('ArmBack2', [(.330, 1.214), (.342, 1.184), (.356, 1.130)], (.0005, .0060, .0005), BA.SKINL, -1)): take(o, w_skin, 'R', False)
# ---------- the left arm: sleeve and bracer, built where they are on the model
def sleeve():
    a, b = BA.SHL, BA.ELL; d = unit(b - a); L = float(np.linalg.norm(b - a)); a0 = a - d * FAR; g = Grid(np.minimum(a0, b) - .10, np.maximum(a0, b) + .10, .0056); u = V3((0, 1, 0)); u = unit(u - d * (u @ d)); v = np.cross(d, u); s1 = L - .004; N, H = 6, .098
    f = BA.sweep(g, [a0 - d * .06, a, a + d * L * .15, a + d * L * .45, a + d * L * .80, b, b + d * L * .12], [.060, .061, .0630, .0660, .0690, .0670, .064], 1.14)
    def groove(s, t): return -.0036 * max(math.exp(-((abs(k - round(k)) * H * .62) / .0075)**2) for k in (t / (2 * math.pi) * N + q * s / H for q in (1, -1)))
    BA.loft('Sleeve', g, f, [a + d * x for x in np.linspace(-FAR, s1, 62)], 60, BA.QUILT, .12, lambda s, t: groove(s - FAR, t), .012, f, lambda t: .010 * max(0, t * 4 - 3)); n = 0
    at = lambda t, s, r=.080: a + d * s + (u * math.cos(t) * 1.2 + v * math.sin(t)) * r
    for q in (1, -1):
        for i in range(N): stroke(f'SleeveSeam{n}', g, f, [hug(g, f, at((i - q * x / H) * 2 * math.pi / N, x), 0) for x in np.linspace(-FAR, s1 - .004, 60)], .0036, BA.QUILTD, .0005, 90, 0, 1); n += 1
    BA.pipe('ElbowRoll', g, f, [at(t, s1 + .003 + .010 * math.sin(t), .085) for t in np.linspace(0, 2 * math.pi, 31)[:-1]], .0082, BA.PIPE, lift=-.001, smooth=0, n=9)
def flipped(o): o.matrix_world = Matrix.Diagonal((-1, 1, 1, 1)) @ o.matrix_world; bpy.context.view_layer.update(); return o
import pickle, hashlib, inspect; key = hashlib.md5((inspect.getsource(BA) + inspect.getsource(sleeve)).encode()).hexdigest(); cache = os.path.join(OUT, 'bali', 'own_cloth.pickle'); got = pickle.load(open(cache, 'rb')) if os.path.exists(cache) else {}
if got.get('key') == key: PARTS += [q + (w_cloth, 'L') for q in got['parts']]
else:
    k0 = len(PARTS)
    for o in news(sleeve) + news(BA.bracer): take(flipped(o), w_cloth, 'L', False)
    pickle.dump(dict(key=key, parts=[q[:4] for q in PARTS[k0:]]), open(cache, 'wb'))
# ---------- writing: the model's file with this mesh in place of his
Vx, Nx, Tx, Cx, Wx, base = [], [], [], [], [], 0; dump = {}
for s, m in (('R', 1), ('L', -1)):
    for i, (p, n, t, c, who, only) in enumerate(PARTS):
        if only and only != s: continue
        p, n = p * (m, 1, 1), n * (m, 1, 1); w = who(s)(p); Vx.append(p); Nx.append(rows(n)); Tx.append((t if m > 0 else t[:, ::-1]) + base); Cx.append(c[:, :3]); Wx.append(w); base += len(p)
        if i == 'RL'.index(s) and who is w_skin:                       # the hand, for the check of the grips
            FB = ['hand' + s] + [f'fingers{s}{i}{k}' for i in range(1, 5) for k in 'abc'] + [f'thumb{s}{k}' for k in 'abc']; ix = [I_[q] for q in FB]; z = np.flatnonzero(w[:, ix].sum(1) > .02); R3 = np.stack([d_, s_, n_], 1); inv = np.full(len(p), -1); inv[z] = np.arange(len(z)); T = inv[t]; bh = lambda q, e_: (V3(env['B'][q][e_]) * (m, 1, 1) - W0) @ R3
            hd = {'P': (p[z] * (m, 1, 1) - W0) @ R3, 'W': w[z][:, ix], 'X': 1 - w[z][:, ix].sum(1), 'F': 0 * z, 'T': T[(T >= 0).all(1)], 'H': np.array([bh(q, 0) if q[:4] != 'hand' else V3((0, 0, 0)) for q in FB]), 'E': np.array([bh(q, 1) for q in FB])}; dump.update({k + s: v for k, v in hd.items()})
np.savez(os.path.join(OUT, 'bali', 'hands_own.npz'), **dump)
Vx, Nx, Tx, Cx, Wx = (np.concatenate(x) for x in (Vx, Nx, Tx, Cx, Wx)); o4 = np.argsort(-Wx, 1)[:, :4]; w4 = np.take_along_axis(Wx, o4, 1); w4[w4 < .004] = 0; o4[w4 == 0] = 0; w4 /= w4.sum(1, keepdims=True); up = lambda a: np.stack([a[:, 0], a[:, 2], -a[:, 1]], 1)
old = GL['accessors']; views, acc, blob = [], [], b''; SZ = {5121: 1, 5123: 2, 5125: 4, 5126: 4}; NC = dict(SCALAR=1, VEC2=2, VEC3=3, VEC4=4, MAT4=16)
def put(data, **a):
    global blob; blob += b'\0' * (-len(blob) % 4); views.append(dict(buffer=0, byteOffset=len(blob), byteLength=len(data))); blob += data; acc.append(dict(bufferView=len(views) - 1, **a)); return len(acc) - 1
seen = {}
def keep(i):
    if i not in seen: a = dict(old[i]); v = GL['bufferViews'][a.pop('bufferView')]; o_ = v.get('byteOffset', 0) + a.pop('byteOffset', 0); assert 'byteStride' not in v; seen[i] = put(BIN[o_:o_ + a['count'] * NC[a['type']] * SZ[a['componentType']]], **a)
    return seen[i]
P_ = up(Vx).astype('<f4'); n = len(P_); at_ = dict(POSITION=put(P_.tobytes(), componentType=5126, count=n, type='VEC3', min=P_.min(0).tolist(), max=P_.max(0).tolist()), NORMAL=put(up(Nx).astype('<f4').tobytes(), componentType=5126, count=n, type='VEC3'), COLOR_0=put(np.clip(Cx, 0, 1).astype('<f4').tobytes(), componentType=5126, count=n, type='VEC3'),
    JOINTS_0=put(o4.astype('u1').tobytes(), componentType=5121, count=n, type='VEC4'), WEIGHTS_0=put(w4.astype('<f4').tobytes(), componentType=5126, count=n, type='VEC4')); ix = put(Tx.astype('<u4').tobytes(), componentType=5125, count=Tx.size, type='SCALAR')
GL['meshes'] = [dict(name='arms', primitives=[dict(attributes=at_, indices=ix, material=0)])]; next(q for q in GL['nodes'] if 'mesh' in q)['name'] = 'arms'
for q in GL['skins']: q['inverseBindMatrices'] = keep(q['inverseBindMatrices'])
for a in GL['animations']:
    for q in a['samplers']: q['input'], q['output'] = keep(q['input']), keep(q['output'])
GL.update(accessors=acc, bufferViews=views, buffers=[dict(byteLength=len(blob))]); js = json.dumps(GL).encode(); js += b' ' * (-len(js) % 4); blob += b'\0' * (-len(blob) % 4)
open(os.path.join(OUT, 'bali_arms.glb'), 'wb').write(struct.pack('<4sII', b'glTF', 2, 28 + len(js) + len(blob)) + struct.pack('<I4s', len(js), b'JSON') + js + struct.pack('<I4s', len(blob), b'BIN\0') + blob); print('ARMS triangles', len(Tx), 'points', n, 'largest', P_.max(0), P_.min(0))
