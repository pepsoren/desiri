extends SceneTree
## Cuts Bali's right leg out of his body, for the kicks he sees with his own eyes: art/bali_leg.res. Once more whenever
## art/bali_rigged.glb is a new one.
##   tools/gate.sh timeout 60 godot --headless --path . --script res://tests/motion/bali_leg.gd


func _initialize() -> void:
	var body: Node = (load("res://art/bali_rigged.glb") as PackedScene).instantiate()
	var mi: MeshInstance3D = body.find_children("*", "MeshInstance3D", true, false)[0]
	var sk: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
	var a := mi.mesh.surface_get_arrays(0)
	var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / at.size()
	var its := {}
	for n in mi.skin.get_bind_count():
		var b := mi.skin.get_bind_bone(n)
		var called := String(mi.skin.get_bind_name(n)) if b < 0 else sk.get_bone_name(b)
		if called in ["thighR", "shinR", "footR", "toesR", "toeR"]:
			its[n] = called
	print("bones ", its, "  ", at.size(), " points")
	var keep := PackedInt32Array()
	keep.resize(at.size())
	keep.fill(-1)
	var is_leg := func(v: int) -> bool:
		var share := 0.0
		for k in per:
			if its.has(bones[v * per + k]):
				share += weights[v * per + k]
		return share > 0.5
	var leg := []
	for v in at.size():
		leg.append(is_leg.call(v))
	var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var out_index := PackedInt32Array()
	var from := PackedInt32Array()
	for t in range(0, index.size(), 3):
		if leg[index[t]] and leg[index[t + 1]] and leg[index[t + 2]]:
			for k in 3:
				var v := index[t + k]
				if keep[v] < 0:
					keep[v] = from.size()
					from.append(v)
				out_index.append(keep[v])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	for kind in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
		if a[kind] == null:
			continue
		var was: Variant = a[kind]
		var now: Variant = was.duplicate()
		now.resize(from.size())
		for n in from.size():
			now[n] = was[from[n]]
		out[kind] = now
	var b2 := PackedInt32Array()
	var w2 := PackedFloat32Array()
	for v in from:
		for k in per:
			b2.append(bones[v * per + k])
			w2.append(weights[v * per + k])
	out[Mesh.ARRAY_BONES] = b2
	out[Mesh.ARRAY_WEIGHTS] = w2
	out[Mesh.ARRAY_INDEX] = out_index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out, [], {}, (mi.mesh as ArrayMesh).surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	mesh.set_meta("skin", mi.skin.duplicate())
	print("albedo ", (mi.mesh.surface_get_material(0) as BaseMaterial3D).albedo_color, " box ", mesh.get_aabb())
	print("saved ", ResourceSaver.save(mesh, "res://art/bali_leg.res", ResourceSaver.FLAG_COMPRESS), "  ", from.size(), " points, ", out_index.size() / 3, " faces")
	body.free()
	quit()
