"""What Lejen's own view and his pistol need in the game, from out/lejen_arms (build/lejen_arms.py, lejen_grip.py) and out/lejen_gun.
  lejen_arms.glb        his two ordinary arms        lejen_third_arms.glb   the third one, as the right arm of a skeleton of its own
  lejen_gun.glb         the pistol: Gun, Cylinder (about its own axis), origin at the grip      lejen_grips.json   how the hands close and where the pistol is in them
Run: $B -b -t 1 --factory-startup -P build/lejen_game.py -- <checkout>/art        (after rigs.sh lejen_game)"""
import sys, os, json; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lejen_arms as LA; from fingered import *; import bpy
from lejen_grip import Hand, pinch, rotv
OUT_ = os.path.join(HERE, '..', 'out'); TO = sys.argv[-1]; done = os.path.join(OUT_, 'lejen_game_rigged.glb'); C = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], float)      # right, ahead, up -> right, up, back
def quat(M):
    q = Matrix(M.tolist()).to_quaternion(); return [q.x, q.y, q.z, q.w]
# ---------- the hands' holds
G = {}
for w in ('third', 'own'):
    H = Hand(w); A = LA.make_arm(w == 'third'); g = json.load(open(os.path.join(OUT_, 'lejen_arms', f'grip_{w}.json'))); R, t = V3(g['R']), V3(g['t'])
    assert np.linalg.det(A.R3) > .99
    q = lambda J: [[quat(C @ A.R3 @ rotv(V3(v)) @ A.R3.T @ C.T) for v in f] for f in J]
    G[w] = dict(wrist=(C @ t).tolist(), turn=quat(C @ R @ A.R3.T @ C.T), fingers=q(g['joints']), rest=(C @ A.R3).T.tolist())
    if w == 'own': J, at = pinch(H); G['pinch'] = dict(at=(C @ A.R3 @ V3(at)).tolist(), fingers=q([J[i] for i in range(5)]))
json.dump(G, open(os.path.join(TO, 'lejen_grips.json'), 'w'))
# ---------- the arms
for w, name in (('own', 'lejen_arms'), ('third', 'lejen_third_arms')):
    A = LA.make_arm(w == 'third'); z = np.load(os.path.join(OUT_, 'lejen_arms', w + '.npz')); A.parts = [(A.WR + z['P'] @ A.R3.T, z['N'] @ A.R3.T, z['T'], z['C'], z['W'], 0, 'R' if w == 'third' else None)]
    A.save('arms', done, os.path.join(TO, name + '.glb'), past=.40, root=True, same=True)
# ---------- the pistol
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
bpy.ops.import_scene.gltf(filepath=os.path.join(OUT_, 'lejen_gun', 'gun.glb')); bag = {'Gun': [], 'Cylinder': []}
for o in [o for o in bpy.data.objects if o.type == 'MESH']:
    me = o.data; me.calc_loop_triangles(); M = o.matrix_world; N3 = M.to_3x3().inverted().transposed()
    P = np.array([M @ v.co for v in me.vertices]); lv = np.empty(len(me.loops), int); me.loops.foreach_get('vertex_index', lv); cn = np.array([(N3 @ q.vector).normalized() for q in me.corner_normals]); T = np.array([q.loops for q in me.loop_triangles])
    tint = np.ones((len(lv), 4))
    if me.color_attributes: c = me.color_attributes[0]; v = np.empty(len(c.data) * 4); c.data.foreach_get('color', v); v = v.reshape(-1, 4); tint = v if c.domain == 'CORNER' else v[lv]; tint[:, 3] = 1
    bag['Cylinder' if o.name.startswith(('Cylinder', 'Flute')) else 'Gun'].append((P[lv], cn, T, lin_of(me.materials[0]) * tint))
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
AXIS = V3((0, 0, .074))
mt = bpy.data.materials.new('paint'); mt.use_nodes = True; b = mt.node_tree.nodes['Principled BSDF']; b.inputs['Roughness'].default_value = 1; b.inputs['Base Color'].default_value = (1, 1, 1, 1)
a = mt.node_tree.nodes.new('ShaderNodeVertexColor'); a.layer_name = 'Color'; mt.node_tree.links.new(a.outputs['Color'], b.inputs['Base Color'])
for name, L in bag.items():
    o0 = AXIS if name == 'Cylinder' else V3((0, 0, 0)); P = np.concatenate([p for p, *_ in L]) - o0; N = np.concatenate([n for _, n, *_ in L]); off = np.cumsum([0] + [len(p) for p, *_ in L]); T = np.concatenate([t + k for (_, _, t, _), k in zip(L, off)]); C_ = np.concatenate([c for *_, c in L])
    key = np.c_[(P * 20000).round(), (N * 100).round(), (C_ * 200).round()]; _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); inv = inv.ravel(); P, N, C_, T = P[first], N[first], C_[first], inv[T]
    me = bpy.data.meshes.new(name); me.from_pydata(P.tolist(), [], T.tolist()); ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob); ob.location = Vector(o0); me.materials.append(mt); me.polygons.foreach_set('use_smooth', np.ones(len(me.polygons), bool))
    ca = me.color_attributes.new('Color', 'FLOAT_COLOR', 'POINT'); ca.data.foreach_set('color', C_.ravel()); me.normals_split_custom_set_from_vertices(N.tolist()); print('ARMS gun', name, len(T), 'triangles')
bpy.ops.export_scene.gltf(filepath=os.path.join(TO, 'lejen_gun.glb'), export_format='GLB', export_animations=False, export_yup=True, export_vertex_color='ACTIVE', export_all_vertex_colors=False)
print('ARMS saved')
