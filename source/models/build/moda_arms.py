"""Moda's own arms, for his own eyes: the gun as it is on the model, and his left arm, the arm of sunday.py in Moda's skin, at a finer grain and with
joints for every finger.   build/own_arms.sh moda <checkout>      -> <checkout>/art/moda_arms.glb"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from brawn import *
OUT = os.path.join(sys.argv[-1], 'moda_arms.glb'); DONE = os.path.join(HERE, '..', 'done', 'moda_rigged.glb')
A = brawn((-.055, .020, 0), '8a5c46', 'a57a62', only='L')
A.save('arms', DONE, OUT)
# ---------- and the gun: what of the model hangs on the bones of the right arm
rig = next(o for o in bpy.data.objects if o.type == 'ARMATURE'); mine = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=DONE)
new = [o for o in bpy.data.objects if o not in mine]; gun = next(o for o in new if o.type == 'MESH' and len(o.data.polygons) > 5000); names = {g.index: g.name for g in gun.vertex_groups}
keep = np.array([max(((g.weight, names[g.group]) for g in v.groups), default=(0, ''))[1] in ('shoulderR', 'upperarmR', 'forearmR', 'barrels') for v in gun.data.vertices])
bm = bmesh.new(); bm.from_mesh(gun.data); bm.verts.ensure_lookup_table(); bmesh.ops.delete(bm, geom=[v for v in bm.verts if not keep[v.index]], context='VERTS'); bm.to_mesh(gun.data); bm.free()
M = gun.matrix_world.copy(); gun.parent = rig; gun.matrix_world = M
for m in gun.modifiers:
    if m.type == 'ARMATURE': m.object = rig
for o in new:
    if o is not gun: bpy.data.objects.remove(o)
print('ARMS gun', len(gun.data.polygons), 'polygons')
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_animations=True, export_animation_mode='ACTIONS', export_yup=True, export_vertex_color='ACTIVE', export_all_vertex_colors=False); print('saved', OUT)
