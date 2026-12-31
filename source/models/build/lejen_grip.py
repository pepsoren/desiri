"""Closes Lejen's hands round the pistol and poses what he sees. Reads out/lejen_arms/*.npz and out/lejen_gun/gun.glb.
  solve : finds how the hand sits and how far each joint bends -> out/lejen_arms/grips.json (rotation vectors in the hand's frame L, as in bali_grips.json) and where the gun is in L
  pose  : out/lejen_fp/<view>/all.glb, arms and guns as he sees them (eye at the origin, y forward), and out/lejen_grip_<hand>/all.glb, one hand on the gun, for looking at it
Run: $B -b -t 1 --factory-startup -P build/lejen_grip.py -- solve third|own      ... -- pose"""
import sys, os, json, math, numpy as np, bpy; from mathutils import Vector, Matrix; from mathutils.bvhtree import BVHTree
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(HERE, '..', 'out'); DIR = os.path.join(OUT, 'lejen_arms'); V3 = lambda p: np.array(p, float)
def unit(v): return V3(v) / max(np.linalg.norm(v), 1e-9)
def rotv(v):
    v = V3(v); a = np.linalg.norm(v)
    if a < 1e-9: return np.eye(3)
    k = v / a; K = np.array([[0, -k[2], k[1]], [k[2], 0, -k[0]], [-k[1], k[0], 0]]); return np.eye(3) + math.sin(a) * K + (1 - math.cos(a)) * K @ K
class Hand:
    def __init__(s, which):
        q = np.load(os.path.join(DIR, which + '.npz')); s.__dict__.update({k: q[k] for k in q.files}); s.K = float(s.K); s.which = which; s.axes = []
        for A in list(s.FM) + [s.TM]:
            r = []
            for i in range(3): t = unit(A[i + 1] - A[i]); u = V3((0, -.55, .84)) if A is s.TM or len(s.axes) == 4 else V3((0, 0, 1)); u = unit(u - t * (t @ u)); r.append((np.cross(u, t), u, t))
            s.axes.append(r)
        s.R_ = list(s.RAD) + [s.TRAD]; s.J_ = list(s.FM) + [s.TM]
    def flex(s, f, b, spread=0.0, extra=None):
        """bends in radians -> rotation vectors"""
        r = [s.axes[f][i][0] * b[i] for i in range(3)]
        if f < 4: r[0] = r[0] + s.axes[f][0][1] * spread
        elif extra is not None: r[0] = V3(extra)
        return r
    def fk(s, f, rv):
        """joints of a finger after the turns, and the turn of each piece"""
        A = s.J_[f]; R = np.eye(3); p = A[0]; P = [p]; Rs = []
        for i in range(3): R = R @ rotv(rv[i]); p = p + R @ (A[i + 1] - A[i]); P.append(p); Rs.append(R)
        return np.array(P), Rs
def gun_field():
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=os.path.join(OUT, 'lejen_gun', 'gun.glb')); T = []
    skip = ('Mark', 'Screw', 'Flute')
    for o in bpy.data.objects:
        if o.type != 'MESH' or o.name.startswith(skip): continue
        me = o.data; T.append((o.name, BVHTree.FromPolygons([o.matrix_world @ v.co for v in me.vertices], [tuple(p.vertices) for p in me.polygons])))
    lo, hi, h = V3((-.075, -.115, -.125)), V3((.075, .180, .135)), .003; n = np.ceil((hi - lo) / h).astype(int) + 1; F = np.full(n, 9.0, np.float32)
    for name, t in T:
        for i in range(n[0]):
            for j in range(n[1]):
                for k in range(n[2]):
                    p = Vector(lo + h * V3((i, j, k))); co, no, _, d = t.find_nearest(p, .05)
                    if co is None: continue
                    F[i, j, k] = min(F[i, j, k], -d if (p - co).dot(no) < 0 else d)
    F[F > 1] = .05; return lo, h, F
def sampler(lo, h, F):
    n = V3(F.shape) - 1.001
    def f(P):
        q = np.clip((P - lo) / h, 0, n); i = q.astype(int); t = q - i; r = 0
        for a in (0, 1):
            for b in (0, 1):
                for c in (0, 1): r = r + F[i[..., 0] + a, i[..., 1] + b, i[..., 2] + c] * (t[..., 0] if a else 1 - t[..., 0]) * (t[..., 1] if b else 1 - t[..., 1]) * (t[..., 2] if c else 1 - t[..., 2])
        return r
    return f
def solve(which, again=False):
    H = Hand(which); K = H.K; sd = sampler(*gun_field()); rnd = np.random.RandomState(3); up = unit((0, .378, .926)); tt = np.linspace(.12, 1, 6)[:, None]
    def frame(q):
        """hand -> gun. q: place of the grip's middle in L (d, s, n), turn about the grip (yaw), tilt, roll"""
        d = unit(V3((0, .926, -.378))); s = up; n = V3((1, 0, 0)); R = np.stack([d, s, n], 1) @ rotv((0, 0, q[4])) @ rotv((0, q[3], 0)) @ rotv((q[5], 0, 0)); return R, V3((0, -.032, -.004)) - R @ V3(q[:3])
    def clear(R, t, P, r0, r1): X = P[0] * (1 - tt) + P[1] * tt; return sd(X @ R.T + t) - (r0 + (r1 - r0) * tt[:, 0])
    palm = []
    for x in np.linspace(.020, .128, 7):
        for y in np.linspace(-.050, .046, 6): palm.append((x * K, y * K, -.0245 * K))
    palm = np.array(palm)
    SC = np.radians(np.arange(-6, 106, 3.0))
    def close(R, t, f):
        b = [0, 0, 0]; pen = 0; gaps = []
        for i, top in enumerate((88, 104, 72)):
            best = 0
            for a in SC:
                if a > math.radians(top): break
                b[i] = a; P, _ = H.fk(f, H.flex(f, b)); c = clear(R, t, P[i:i + 2], H.R_[f][i], H.R_[f][i + 1]).min()
                if c < -.0010: break
                best = a
            b[i] = best; P, _ = H.fk(f, H.flex(f, b)); gaps.append(clear(R, t, P[i:i + 2], H.R_[f][i], H.R_[f][i + 1]).min())
        return b, gaps
    def cost(q, full=False):
        R, t = frame(q); c = sd(palm @ R.T + t); pen = np.minimum(c + .0010, 0); e = 400 * (-pen).sum() + 14 * np.abs(np.sort(c)[:14]).sum(); B = {}
        # the web of the thumb sits high behind the grip, under the hammer
        w = R @ (V3((.060, .060, -.020)) * K) + t; e += 9 * np.linalg.norm(w[1:] - V3((-.046 - .16 * (K - .68), .040))); kn = R @ H.TM[1] + t; e += 14 * max(0, kn[1] + .022) + 12 * abs(w[0] - .010); hl = R @ (V3((.020, -.020, -.024)) * K) + t; e += 7 * abs(hl[0] - .020)
        for f in (1, 2, 3): b, g = close(R, t, f); B[f] = b; e += 40 * sum(max(0, -v - .0012) for v in g) + 9 * sum(max(v, 0) for v in g) + (.25 if b[1] < .5 else 0) + .02 * abs(b[0] - .9)
        root = R @ H.FM[0][0] + t; e += 5 * max(0, .024 - root[2]) + 5 * max(0, root[2] - .052)
        e += .15 * abs(q[4]) + .08 * abs(q[5]); return (e, B, R, t) if full else e
    if again: g_ = json.load(open(os.path.join(DIR, f'grip_{which}.json'))); R, t, J = V3(g_['R']), V3(g_['t']), {i: V3(v) for i, v in enumerate(g_['joints'])}
    lo_, hi_ = V3((.050, -.030, -.066, -.85, -.35, -.3)), V3((.112, .026, -.028, .85, .35, .3)); best = None
    P0 = [V3((.082, -.004, -.042, y, 0, 0)) for y in (.2, .4, .6, -.2, -.4, -.6)] + [lo_ + (hi_ - lo_) * rnd.rand(6) for _ in range(30)]; sc = sorted(((0 if again else cost(q), tuple(q)) for q in P0)); cand = [V3(q) for _, q in sc[:3]]
    for q in cand if not again else []:
        e = cost(q); st = V3((.006, .006, .004, .12, .08, .08))
        for i in range(90):
            z = np.clip(q + st * rnd.randn(6), lo_, hi_); v = cost(z)
            if v < e: q, e = z, v
            if i % 28 == 27: st = st * .55
        if best is None or e < best[0]: best = (e, q)
    if not again: e, B, R, t = cost(best[1], True); J = {f: H.flex(f, b) for f, b in B.items()}; print('GRIP', which, 'cost', round(e, 4), 'q', best[1].round(3), 'palm', (sd(palm @ R.T + t) * 1000).round(1).min(), {f: np.degrees(b).round().tolist() for f, b in B.items()})
    def search(f, mk, x0, st, fn, n=1800):
        x = V3(x0); e = fn(mk(x)); s0 = V3(st)
        for i in range(n):
            z = x + s0 * (1 - .9 * i / n) * rnd.randn(len(x)); v = fn(mk(z), z) if fn.__code__.co_argcount > 1 else fn(mk(z))
            if v < e: x, e = z, v
        return mk(x), e, x
    # ---- the trigger finger: along the frame, its last piece across the front of the trigger
    r3 = H.R_[0][3]; goal = V3((-.003, .0565 + r3 * .95, .0115))
    def f_i(rv, z=(0, 0, 0, 0)):
        P, _ = H.fk(0, rv); W = P @ R.T + t; pad = W[3] * .62 + W[2] * .38; c = np.concatenate([clear(R, t, P[i:i + 2], H.R_[0][i], H.R_[0][i + 1]) for i in range(3)]); lim = sum(max(0, lo - v) + max(0, v - hi) for v, lo, hi in zip(z, (-.15, .05, .02, -.30), (1.5, 1.7, 1.2, .30)))
        return 30 * np.linalg.norm(pad - goal) + 260 * np.maximum(-c - .0008, 0).sum() + 3 * lim + .02 * abs(z[3])
    if not again: J[0], ei, xi = min((search(0, lambda x: H.flex(0, x[:3], x[3]), x0, (.3, .3, .3, .1), f_i) for x0 in ((.3, .6, .4, 0), (.1, .9, .6, .1), (.6, .3, .2, -.1))), key=lambda v: v[1]); P, _ = H.fk(0, J[0]); print('GRIP index', round(ei, 4), np.degrees(xi).round().tolist(), 'tip', ((P[3] @ R.T + t) * 1000).round(1), 'wants', (goal * 1000).round(1))
    # ---- the thumb, as the designer holds his controller (31 December): over the top of the grip, then forward and DOWN on the other side, its tip resting just above the middle finger, the nail outwards
    rt = H.R_[4]; gt, gm = V3((-.0150 - rt[3], .020, .0135)), V3((-.0165 - rt[2] * 1.05, -.010, .036)); Ax = H.axes[4]; others = []
    for f in (0, 1, 2): P, _ = H.fk(f, J[f]); others += [(P[k] @ R.T + t, P[k + 1] @ R.T + t, H.R_[f][k], H.R_[f][k + 1]) for k in range(3)]
    def apart(X, r):
        """how far points with radii r are from the other fingers"""
        m = 1.
        for a, b, ra, rb in others: q = b - a; k = np.clip(((X - a) @ q) / (q @ q), 0, 1); m = min(m, (np.linalg.norm(X - a - k[:, None] * q, axis=1) - ra - (rb - ra) * k - r).min())
        return m
    def mk(x): return [V3(x[:3]), Ax[1][0] * x[3] + Ax[1][1] * x[5] + Ax[1][2] * x[7], Ax[2][0] * x[4] + Ax[2][1] * x[6]]
    def f_t(rv, z):
        P, Rs = H.fk(4, rv); W = P @ R.T + t; c = np.concatenate([clear(R, t, P[i:i + 2], rt[i], rt[i + 1]) for i in (1, 2)]); c0 = clear(R, t, P[0:2], rt[0], rt[1])[2:]
        sk = np.concatenate([W[k] * (1 - tt) + W[k + 1] * tt for k in (1, 2)]); near = apart(sk, np.r_[np.linspace(rt[1], rt[2], 6), np.linspace(rt[2], rt[3], 6)]); nail = (R @ Rs[2] @ Ax[2][1]) @ unit((-.85, .1, .5))
        return 18 * np.linalg.norm(W[3] - gt) + 12 * np.linalg.norm(W[2] - gm) + 240 * np.maximum(-c - .0010, 0).sum() + 120 * np.maximum(-c0 - .004, 0).sum() + 60 * max(0, -near - .001) + .25 * max(0, .75 - nail) + 2 * (max(0, -.15 - z[3]) + max(0, z[3] - .9) + max(0, -.1 - z[4]) + max(0, z[4] - 1.1) + sum(max(0, abs(v) - .6) for v in (z[5], z[6], z[7]))) + .05 * sum(v * v for v in z[5:]) + .08 * (z[:3] @ z[:3]) + .35 * (z[:3] @ Ax[0][2])**2 + 1.5 * max(0, np.linalg.norm(z[:3]) - 1.35)
    best = (9e9, None)
    for x0 in ((0, .3, 0, .2, .2), (-.6, .3, .3, .2, .2), (.5, .5, -.4, .2, .2), (.2, 1., .2, .5, .5)):
        for sg in (1, -1):
            x = V3(tuple(x0) + (.3 * sg, .2 * sg, 0)); e = f_t(mk(x), x)
            for i in range(1100):
                z = x + V3((.35, .35, .35, .25, .25, .25, .2, .2)) * (1 - .9 * i / 1100) * rnd.randn(8); v = f_t(mk(z), z)
                if v < e: x, e = z, v
            if e < best[0]: best = (e, x)
    J[4] = mk(best[1]); P, _ = H.fk(4, J[4]); W = P @ R.T + t; print('GRIP thumb', round(best[0], 4), 'root', (W[0] * 1000).round().tolist(), 'knuckle', (W[1] * 1000).round().tolist(), best[1].round(2).tolist(), 'joint', (W[2] * 1000).round(1), 'wants', (gm * 1000).round(1), 'tip', (W[3] * 1000).round(1), 'wants', (gt * 1000).round(1))
    # how deep the real skin goes into the gun
    X = skin(H, J) @ R.T + t; X = X[H.W[:, 2:].sum(1) > .9]; d = sd(X); print('GRIP skin deepest', round(float(d.min()) * 1000, 1), 'mm,', int((d < -.002).sum()), 'of', len(d), 'points deeper than 2 mm')
    p = os.path.join(DIR, f'grip_{which}.json'); json.dump(dict(R=R.tolist(), t=t.tolist(), joints=[[list(map(float, v)) for v in J[f]] for f in range(5)]), open(p, 'w'), indent=1); print('GRIP saved', which)
def skin(H, J, arm=None):
    """the points of the arm in L after the turns. arm: (turn, place) of forearm and upper arm, each as (R, t) in L"""
    B = [arm[1], arm[0], (np.eye(3), np.zeros(3))] if arm else [(np.eye(3), np.zeros(3))] * 3
    for f in range(5): P, Rs = H.fk(f, J[f]); B += [(Rs[i], P[i] - Rs[i] @ H.J_[f][i]) for i in range(3)]
    X = np.zeros_like(H.P); N = np.zeros_like(H.N)
    for j, (R, t) in enumerate(B):
        w = H.W[:, j]; k = w > 1e-4
        X[k] += w[k, None] * (H.P[k] @ R.T + t); N[k] += w[k, None] * (H.N[k] @ R.T)
    s = H.W.sum(1)[:, None]; X /= s; N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9); H.N2 = N; return X

def between(a, b):
    a, b = unit(a), unit(b); v = np.cross(a, b); return rotv(unit(v) * math.atan2(np.linalg.norm(v), a @ b)) if np.linalg.norm(v) > 1e-7 else np.eye(3)
def arm_to(H, Rh, th, S, pole):
    """elbow and shoulder for a hand that stands at (Rh, th): the turns of forearm and upper arm, in L"""
    a, b = np.linalg.norm(H.s - H.e), np.linalg.norm(H.e); S = V3(S); L = th - S; D = np.linalg.norm(L); far = (a + b) * .998
    if D > far: S = th - unit(L) * far; D = far
    u = unit(th - S); x = (a * a - b * b + D * D) / (2 * D); y = math.sqrt(max(a * a - x * x, 0)); p = V3(pole); p = unit(p - u * (p @ u)); E = S + u * x + p * y
    e2, s2 = Rh.T @ (E - th), Rh.T @ (S - th); Rf = between(H.e, e2); Ru = between(Rf @ (H.s - H.e), s2 - e2) @ Rf; return (Rf, np.zeros(3)), (Ru, e2 - Ru @ H.e)
def put(name, H, J, Rh, th, arm, mirror=False, only_hand=False):
    X = skin(H, J, arm) @ Rh.T + th; N = H.N2 @ Rh.T; T = H.T; C = H.C
    if only_hand: k = (H.P[:, 0] > -.10); T = T[k[T].all(1)]
    if mirror: X, N, T = X * (-1, 1, 1), N * (-1, 1, 1), T[:, ::-1]
    me = bpy.data.meshes.new(name); me.from_pydata(X.tolist(), [], T.tolist()); ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob); mt = bpy.data.materials.get('paint')
    if not mt: mt = bpy.data.materials.new('paint'); mt.use_nodes = True; b = mt.node_tree.nodes['Principled BSDF']; b.inputs['Roughness'].default_value = 1; a = mt.node_tree.nodes.new('ShaderNodeVertexColor'); a.layer_name = 'Color'; mt.node_tree.links.new(a.outputs['Color'], b.inputs['Base Color'])
    me.materials.append(mt); me.polygons.foreach_set('use_smooth', np.ones(len(me.polygons), bool)); ca = me.color_attributes.new('Color', 'FLOAT_COLOR', 'POINT'); ca.data.foreach_set('color', C.ravel()); me.color_attributes.active_color = ca; me.normals_split_custom_set_from_vertices(N.tolist())
def gun_at(R, p):
    old = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=os.path.join(OUT, 'lejen_gun', 'gun.glb')); M = Matrix([[*R[i], p[i]] for i in range(3)] + [[0, 0, 0, 1]])
    for o in set(bpy.data.objects) - old:
        if o.parent is None: o.matrix_world = M @ o.matrix_world
def aimed(along, up): a = unit(along); u = V3(up); u = unit(u - a * (u @ a)); return np.stack([np.cross(a, u), a, u], 1)
def new(): bpy.ops.wm.read_factory_settings(use_empty=True)
def write(folder):
    d = os.path.join(OUT, folder); os.makedirs(d, exist_ok=True); bpy.ops.export_scene.gltf(filepath=os.path.join(d, 'all.glb'), export_format='GLB', export_yup=True, export_vertex_color='ACTIVE', export_all_vertex_colors=False); print('GRIP wrote', folder)
def hold(H, G, Rg, p, S, pole, mirror=False, gun=True):
    """a hand on a gun that stands at (Rg, p); mirrored: the same on his other side, everything given as for the right"""
    Rh, th = Rg @ V3(G['R']), Rg @ V3(G['t']) + p; put('arm', H, G['joints'], Rh, th, arm_to(H, Rh, th, S, pole), mirror)
    if gun: gun_at(Rg if not mirror else np.diag((-1, 1, 1)) @ Rg @ np.diag((-1, 1, 1)), p * (-1, 1, 1) if mirror else p)
def pinch(H):
    """thumb and two fingers round something small: their joints, and where it is in L"""
    J = {f: H.flex(f, np.radians(b)) for f, b in enumerate(((30, 42, 22), (38, 48, 24), (52, 58, 34), (58, 60, 36)))}; a, b = H.fk(0, J[0])[0][3], H.fk(1, J[1])[0][3]; at = a * .6 + b * .4 + V3((.000, .000, -.0175)); rnd = np.random.RandomState(1); best = (9, None)
    mk = lambda x: [V3(x[:3]), H.axes[4][1][0] * x[3] + H.axes[4][1][1] * x[5], H.axes[4][2][0] * x[4] + H.axes[4][2][1] * x[6]]
    for go in range(4):
        x = rnd.randn(7) * .2; fn = lambda x: 20 * np.linalg.norm(H.fk(4, mk(x))[0][3] - (at + V3((-.002, .002, -.010)))) + .10 * (x[:3] @ x[:3]) + .9 * (x[:3] @ H.axes[4][0][2])**2 + .06 * (x[3:] @ x[3:]); e = fn(x)
        for i in range(1500):
            z = x + .3 * (1 - .9 * i / 1500) * rnd.randn(7); v = fn(z)
            if v < e: x, e = z, v
        if e < best[0]: best = (e, x)
    J[4] = mk(best[1]); print('GRIP pinch', round(best[0], 3)); return J, at
def cartridge(p, d):
    """a brass one with a dull lead nose, from its middle along d"""
    d = Vector(unit(d)); q = Vector((0, 0, 1)).rotation_difference(d).to_matrix().to_4x4()
    for r, a, b, r2, col, nm in ((.0062, -.017, .010, .0060, (.42, .27, .09, 1), 'brass'), (.0072, -.0185, -.0165, .0072, (.36, .22, .07, 1), 'rim'), (.0056, .010, .021, .0022, (.13, .13, .15, 1), 'lead')):
        bpy.ops.mesh.primitive_cone_add(vertices=14, radius1=r, radius2=r2, depth=b - a); o = bpy.context.object; o.matrix_world = Matrix.Translation(Vector(p)) @ q @ Matrix.Translation((0, 0, (a + b) / 2)); m = bpy.data.materials.new('cart_' + nm); m.use_nodes = True; m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = col; o.data.materials.append(m)
if __name__ == '__main__':
    a = sys.argv[sys.argv.index('--') + 1:]
    if a[0] == 'solve': solve(a[1], 'again' in a)
    HA = {w: Hand(w) for w in ('third', 'own')}; GR = {w: json.load(open(os.path.join(DIR, f'grip_{w}.json'))) for w in HA}
    if a[0] == 'solve': w = a[1]; new(); H, G = HA[w], GR[w]; put('hand', H, G['joints'], V3(G['R']), V3(G['t']), None, only_hand=True); gun_at(np.eye(3), np.zeros(3)); write('lejen_grip_' + w)
    if a[0] == 'pose':
        S3, SR = V3((.34, -.12, -.44)), V3((.24, -.14, -.30)); low = (.7, -.2, -.8)
        new(); hold(HA['third'], GR['third'], aimed((-.012, 1, .025), (0, 0, 1)), V3((.150, .42, -.172)), S3, low); write('lejen_fp_one')
        new(); hold(HA['third'], GR['third'], aimed((-.004, 1, .035), (0, 0, 1)), V3((.030, .46, -.200)), V3((.17, -.10, -.52)), low)
        for m in (False, True): hold(HA['own'], GR['own'], aimed((-.015, 1, .02), (.10, 0, 1)), V3((.265, .43, -.205)), SR, low, m)
        write('lejen_fp_all')
        new(); Rg, p = aimed((-.16, 1, .16), (-.45, 0, 1)), V3((.165, .42, -.165)); hold(HA['third'], GR['third'], Rg, p, S3, low); H = HA['own']; J, at = pinch(H)
        d = unit((-.62, .52, .50)); n = V3((.62, -.45, .62)); n = unit(n - d * (n @ d)); Rh = np.stack([d, np.cross(n, d), n], 1); goal = Rg @ V3((-.034, .012, .080)) + p; th = goal * (-1, 1, 1) - Rh @ at
        put('arm', H, J, Rh, th, arm_to(H, Rh, th, V3((.20, -.10, -.50)), (.6, -.3, -.9)), True); cartridge(goal, Rg @ V3((.25, 1, -.12))); write('lejen_fp_load')
