"""quick picture without the graphics card: look.py -- file.glb out.png  az,el,dist,tx,ty,tz[;...]  size"""
import bpy, sys, math; from mathutils import Vector
f, out, cams, size = sys.argv[sys.argv.index('--') + 1:][:4]
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
for q in f.split(','): bpy.ops.import_scene.gltf(filepath=q)
sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = 12; sc.cycles.use_denoising = False; sc.cycles.max_bounces = 2; sc.render.threads_mode = 'FIXED'; sc.render.threads = 3; sc.view_settings.view_transform = 'Standard'
for m in bpy.data.materials:
    if m.use_nodes:
        for n in m.node_tree.nodes:
            if n.type == 'BSDF_PRINCIPLED': n.inputs['Roughness'].default_value = 1; n.inputs['Specular IOR Level'].default_value = 0
w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.35, .42, .5, 1); w.node_tree.nodes['Background'].inputs[1].default_value = .8
l = bpy.data.lights.new('s', 'SUN'); l.energy = 3.2; l.color = (1, .9, .75); lo = bpy.data.objects.new('s', l); lo.rotation_euler = (math.radians(48), 0, math.radians(150)); bpy.context.collection.objects.link(lo)
bpy.ops.mesh.primitive_plane_add(size=30, location=(0, 0, 0)) if 'floor' in sys.argv else None
c = bpy.data.cameras.new('c'); c.lens = 50; co = bpy.data.objects.new('c', c); bpy.context.collection.objects.link(co); sc.camera = co; W, Hh = (int(v) for v in size.split('x')); sc.render.resolution_x, sc.render.resolution_y = W, Hh
for i, cam in enumerate(cams.split(';')):
    az, el, d, x, y, z = (float(v) for v in cam.split(',')); az, el = math.radians(az), math.radians(el); t = Vector((x, y, z)); p = t + Vector((math.sin(az) * math.cos(el), math.cos(az) * math.cos(el), math.sin(el))) * d
    co.location = p; co.rotation_euler = (t - p).to_track_quat('-Z', 'Y').to_euler(); sc.render.image_settings.file_format = 'PNG'; sc.render.filepath = out.replace('.png', f'-{i}.png'); bpy.ops.render.render(write_still=True)
