"""Joins Sunday's parts into one skinned mesh (colours in the vertices) with a skeleton and a few poses."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, math, numpy as np
from mathutils import Vector, Matrix, Euler, Quaternion
here = os.path.dirname(os.path.abspath(__file__)); src = os.path.join(here, '..', 'out', 'sunday')
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
SH, EL, WR = Vector((.385, -.055, 1.60)), Vector((.625, -.045, 1.285)), Vector((.885, .055, 1.045))
D = Vector((.60, .10, -.79)).normalized(); SIDE = Vector((-.36, 1, -.15)); SIDE = (SIDE - D * SIDE.dot(D)).normalized()
def hand(t, s=0, n=0): N = SIDE.cross(D); N = N if N.x > 0 else -N; return WR + D * t + SIDE * s + N * n
BELL = Vector((0, -.50, 1.79))
B = {'hips': ((0, 0, .93), (0, 0, 1.12), None), 'spine': ((0, 0, 1.12), (0, 0, 1.36), 'hips'), 'chest': ((0, 0, 1.36), (0, 0, 1.70), 'spine'),
     'neck': ((0, -.01, 1.70), (0, .02, 1.83), 'chest'), 'head': ((0, .02, 1.83), (0, .05, 2.05), 'neck'), 'bell': (BELL, BELL + Vector((0, -.18, -.68)), 'chest')}
for s, m in (('R', 1), ('L', -1)):
    f = lambda v: Vector((v[0] * m, v[1], v[2]))
    B['shoulder' + s] = (f((.12, -.03, 1.68)), f(SH), 'chest'); B['upperarm' + s] = (f(SH), f(EL), 'shoulder' + s); B['forearm' + s] = (f(EL), f(WR), 'upperarm' + s)
    B['hand' + s] = (f(WR), f(hand(.13)), 'forearm' + s); B['fingers' + s] = (f(hand(.13)), f(hand(.225)), 'hand' + s); B['tips' + s] = (f(hand(.225)), f(hand(.32)), 'fingers' + s)
    B['thumb' + s] = (f(hand(.075, .105, -.028)), f(hand(.21, .15, -.06)), 'hand' + s)
    B['thigh' + s] = (f((.160, 0, .90)), f((.203, .012, .50)), 'hips'); B['shin' + s] = (f((.203, .012, .50)), f((.222, -.025, .12)), 'thigh' + s); B['foot' + s] = (f((.222, -.025, .12)), f((.245, .17, .03)), 'shin' + s)
    B['coatF' + s] = (f((.26, .24, .98)), f((.36, .30, .32)), 'hips'); B['coatB' + s] = (f((.22, -.24, .98)), f((.30, -.28, .36)), 'hips')
arm = bpy.data.armatures.new('Rig'); rig = bpy.data.objects.new('Rig', arm); bpy.context.collection.objects.link(rig); bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode='EDIT')
for n, (h, t, p) in B.items(): e = arm.edit_bones.new(n); e.head, e.tail = h, t; e.parent = arm.edit_bones[p] if p else None; e.use_deform = True
bpy.ops.object.mode_set(mode='OBJECT'); names = list(B); I = {n: i for i, n in enumerate(names)}

def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def chain(P, steps, W):
    """steps: [(bone, start height)], blended upward"""
def trunk(P):
    W = np.zeros((len(P), len(names))); x, y, z = P.T
    c = ss(1.24, 1.46, z); sp = ss(1.02, 1.20, z) * (1 - c); lo = 1 - c - sp; flap = ss(1.0, .55, z) * lo if False else (1 - ss(.55, 1.0, z)) * lo
    r = ss(-.10, .10, x); fr = ss(-.13, .13, y)
    W[:, I['chest']] = c; W[:, I['spine']] = sp; W[:, I['hips']] = lo - flap
    for n, w in (('coatFR', r * fr), ('coatFL', (1 - r) * fr), ('coatBR', r * (1 - fr)), ('coatBL', (1 - r) * (1 - fr))): W[:, I[n]] = flap * w
    return W
def rigid(n): return lambda P: np.eye(len(names))[[I[n]] * len(P)]
def headw(P):
    W = np.zeros((len(P), len(names))); z = P[:, 2]; h = ss(-.020, -.006, z - 1.788 - .16 * (.165 - P[:, 1])); k = ss(1.68, 1.75, z) * (1 - h); W[:, I['head']] = h; W[:, I['neck']] = k; W[:, I['chest']] = 1 - h - k; return W
def legw(P):
    W = np.zeros((len(P), len(names))); x, y, z = P.T; r = ss(-.05, .05, x); up = ss(.76, .95, z); kn = ss(.42, .58, z); an = ss(.09, .18, z)
    W[:, I['hips']] = up
    for s, w in (('R', r), ('L', 1 - r)): W[:, I['thigh' + s]] = (1 - up) * kn * w; W[:, I['shin' + s]] = (1 - kn) * an * w; W[:, I['foot' + s]] = (1 - an) * w
    return W
def armw(s):
    m = 1 if s == 'R' else -1
    def f(P):
        P = P * np.array((m, 1, 1)); W = np.zeros((len(P), len(names))); sh, el, wr, d, sd = (np.array(v) for v in (SH, EL, WR, D, SIDE))
        def cutat(p, a, b, w): n = a / np.linalg.norm(a) + b / np.linalg.norm(b); n /= np.linalg.norm(n); return ss(-w, w, (P - p) @ n)
        e = cutat(el, el - sh, wr - el, .075); h = cutat(wr, wr - el, d, .045); t = (P - wr) @ d; q = (P - wr) @ sd
        th = ss(.095, .125, q) * ss(.055, .095, t); f1 = ss(.115, .155, t) * (1 - th); f2 = ss(.205, .245, t) * (1 - th); f1 = f1 - np.minimum(f1, f2); f2 = np.minimum(f2, 1)
        e = np.maximum(e, 0); W[:, I['upperarm' + s]] = 1 - e; W[:, I['forearm' + s]] = e * (1 - h); r = e * h
        W[:, I['thumb' + s]] = r * th; W[:, I['fingers' + s]] = r * f1; W[:, I['tips' + s]] = r * f2; W[:, I['hand' + s]] = r * (1 - th - f1 - f2); return W
    return f
def tint(me):
    if not me.color_attributes: return 1
    a = me.color_attributes[0]; q = np.empty(len(a.data) * 4); a.data.foreach_get('color', q); q = q.reshape(-1, 4)
    if a.domain == 'CORNER': li = np.array([l.vertex_index for l in me.loops]); o = np.ones((len(me.vertices), 4)); o[li] = q; q = o
    q[:, 3] = 1; return q
WHO = {'head': lambda n: headw if n.startswith('Head') else rigid('head'), 'arm': lambda n: armw('L' if n.startswith('ArmL') else 'R'), 'legs': lambda n: legw, 'bell': lambda n: rigid('bell')}
VS, NS, FS, CS, WS, GL = [], [], [], [], [], []; base = 0
for part in ('head', 'arm', 'coat', 'vest', 'legs', 'straps', 'hooks', 'collar', 'bell'):
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=os.path.join(src, part + '.glb'))
    for o in [o for o in bpy.data.objects if o not in before]:
        if o.type != 'MESH': continue
        me = o.data; M = o.matrix_world; flip = M.determinant() < 0; me.calc_loop_triangles()
        P = np.array([M @ v.co for v in me.vertices]); N3 = M.to_3x3().inverted().transposed(); nl = np.array([(N3 @ c.vector).normalized() for c in me.corner_normals])
        nv = np.zeros_like(P); lv = np.array([l.vertex_index for l in me.loops]); np.add.at(nv, lv, nl); nv /= np.maximum(np.linalg.norm(nv, axis=1, keepdims=True), 1e-9)
        T = np.array([t.vertices for t in me.loop_triangles]); T = T[:, ::-1] if flip else T
        mt = me.materials[0]; b = next(x for x in mt.node_tree.nodes if x.type == 'BSDF_PRINCIPLED'); col = np.array(b.inputs['Base Color'].default_value)
        if b.inputs['Base Color'].is_linked:
            for nd in mt.node_tree.nodes:
                if nd.type == 'MIX':
                    for q in nd.inputs:
                        if q.type == 'RGBA' and not q.is_linked and tuple(q.default_value)[:3] != (.5, .5, .5): col = np.array(q.default_value)
        g = mt.name.startswith('glow')
        VS.append(P); NS.append(nv); FS.append(T + base); base += len(P); CS.append(np.tile(col, (len(P), 1)) * tint(me)); GL.append(np.full(len(T), g)); WS.append(WHO.get(part, lambda n: trunk)(o.name)(P)); bpy.data.objects.remove(o)
V, N, F, C, W, G = (np.concatenate(x) for x in (VS, NS, FS, CS, WS, GL))
me = bpy.data.meshes.new('Sunday'); me.from_pydata(V.tolist(), [], F.tolist()); ob = bpy.data.objects.new('Sunday', me); bpy.context.collection.objects.link(ob)
def simple(n, col, glow=False):
    m = bpy.data.materials.new(n); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = col; b.inputs['Roughness'].default_value = 1
    if not glow: a = m.node_tree.nodes.new('ShaderNodeVertexColor'); a.layer_name = 'Color'; m.node_tree.links.new(a.outputs['Color'], b.inputs['Base Color'])
    return m
me.materials.append(simple('paint', (1, 1, 1, 1))); me.materials.append(simple('glow_crack', C[F[G][0][0]].tolist(), True))
me.polygons.foreach_set('material_index', G.astype(np.int32)); me.polygons.foreach_set('use_smooth', np.ones(len(F), bool))
ca = me.color_attributes.new('Color', 'FLOAT_COLOR', 'POINT'); ca.data.foreach_set('color', C.ravel()); me.normals_split_custom_set_from_vertices(N.tolist())
for i, n in enumerate(names):
    vg = ob.vertex_groups.new(name=n); idx = np.nonzero(W[:, i] > .004)[0]
    for k in idx: vg.add([int(k)], float(W[k, i]), 'REPLACE')
ob.parent = rig; ob.modifiers.new('a', 'ARMATURE').object = rig

# ---------- poses: rotations in world axes about each bone's head, degrees ----------
def pose(P, move=(0, 0, 0)):
    """P: {bone: (x, y, z)} world-axis turns, applied parent first. x+ = lean back / limb forward-up"""
    bpy.context.view_layer.update()
    for pb in rig.pose.bones: pb.rotation_mode = 'QUATERNION'; pb.rotation_quaternion = (1, 0, 0, 0); pb.location = (0, 0, 0)
    for n, r in P.items():
        R = Euler([math.radians(a) for a in r]).to_quaternion(); L = rig.data.bones[n].matrix_local.to_quaternion(); rig.pose.bones[n].rotation_quaternion = L.inverted() @ R @ L
    L = rig.data.bones['hips'].matrix_local.to_3x3(); rig.pose.bones['hips'].location = L.inverted() @ Vector(move)
def key(frame):
    for pb in rig.pose.bones: pb.keyframe_insert('rotation_quaternion', frame=frame)
    rig.pose.bones['hips'].keyframe_insert('location', frame=frame)
def clip(name, keys):
    rig.animation_data_create(); a = bpy.data.actions.new(name); a.use_fake_user = True; rig.animation_data.action = a
    for f, P, mv in keys: pose(P, mv); key(f)
def both(n, x, y=0, z=0): return {n + 'R': (x, y, z), n + 'L': (x, -y, -z)}
# arms hang: turning about y (forward axis) drops the right arm
HANG = {**both('upperarm', 4, 30, 0), **both('forearm', 14, 8, 10), **both('fingers', 0, 22, 0), **both('tips', 0, 30, 0), **both('thumb', 0, 10, 0)}
def stand(b): return {**HANG, 'spine': (-2 - b, 0, 0), 'chest': (-3 + b, 0, 0), 'head': (4, 0, 0), 'upperarmR': (4 + b, 30 - b, 0), 'upperarmL': (4 + b, -30 + b, 0), 'bell': (b, 0, 0)}
clip('idle', [(0, stand(0), (0, 0, 0)), (30, stand(1.6), (0, 0, -.006)), (60, stand(0), (0, 0, 0))])
def stride(p):
    s, c = math.sin(p), math.cos(p); P = dict(HANG)
    for side, k in (('R', 1), ('L', -1)):
        t = s * k; lift = max(0, c * k)
        P['thigh' + side] = (32 * t + 8, 0, 0); P['shin' + side] = (-12 - 62 * lift, 0, 0); P['foot' + side] = (8 * t + 10 * lift, 0, 0)
        P['upperarm' + side] = (-26 * t + 4, 30 * k, 0); P['forearm' + side] = (26 - 12 * t, 8 * k, -8 * k)
        P['coatF' + side] = (max(0, 32 * t + 8) * .85, -5 * k, 0); P['coatB' + side] = (min(0, 32 * t - 6) * .75 - 6, -4 * k, 0)
    P['hips'] = (0, 0, 7 * s); P['spine'] = (-7, 0, -5 * s); P['chest'] = (-6, 3 * c, -8 * s); P['head'] = (9, 0, 6 * s); P['bell'] = (3 * math.cos(2 * p), 7 * c, 0)
    return P, (0, 0, -.045 + .035 * abs(math.cos(p)))
clip('run', [(i * 3, *stride(2 * math.pi * i / 12)) for i in range(13)])
READY = {**HANG, 'hips': (0, 0, -14), 'spine': (-6, 0, -4), 'chest': (-6, 0, -8), 'head': (8, 0, 24), 'thighL': (24, 0, 6), 'shinL': (-24, 0, 0), 'thighR': (-14, 0, -8), 'shinR': (-14, 0, 0), 'footR': (18, 0, 0),
         'coatFL': (20, 4, 0), 'coatBR': (-12, 0, 0), 'upperarmR': (-20, 26, 0), 'forearmR': (30, 4, 0), 'upperarmL': (34, -24, 0), 'forearmL': (46, -10, -10), 'fingersR': (0, 62, 0), 'tipsR': (0, 70, 0), 'thumbR': (0, 30, 20)}
clip('ready', [(0, READY, (0, 0, -.045))])
print('RIG tris', len(F), 'verts', len(V), 'bones', len(names))
bpy.ops.export_scene.gltf(filepath=os.path.join(src, '..', 'sunday_rigged.glb'), export_format='GLB', export_yup=True, export_animation_mode='ACTIONS', export_vertex_color='ACTIVE' , export_all_influences=False)
