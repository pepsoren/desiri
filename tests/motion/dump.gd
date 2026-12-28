extends RefCounted
## Writes what a headless run would draw to a file that see.py turns into pictures without a graphics card.
## Meshes once, then per picture: where each is, or how its bones stand.

var _file: FileAccess
var _meshes := {} # mesh and skeleton -> number
var pictures := 0


func _init(path: String) -> void:
	_file = FileAccess.open(path, FileAccess.WRITE)


func _line(d: Dictionary, blobs: Array = []) -> void:
	d["sizes"] = blobs.map(func(b: PackedByteArray) -> int: return b.size())
	_file.store_line(JSON.stringify(d))
	for b: PackedByteArray in blobs:
		_file.store_buffer(b)


static func _floats(list: Array) -> PackedByteArray:
	var out := PackedFloat32Array()
	for t: Transform3D in list:
		for c: Vector3 in [t.basis.x, t.basis.y, t.basis.z, t.origin]:
			out.append_array([c.x, c.y, c.z])
	return out.to_byte_array()


func _mesh(mesh: Mesh, mi: GeometryInstance3D) -> int:
	if _meshes.has(mesh):
		return _meshes[mesh]
	_meshes[mesh] = _meshes.size()
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var color := Color(0.6, 0.6, 0.6)
		var glow := false
		var m: Material = (mi as MeshInstance3D).get_active_material(s) if mi is MeshInstance3D else mi.material_override
		if m is ShaderMaterial:
			var base: Variant = m.get_shader_parameter("base")
			if base is Color:
				color = base
			var shine: Variant = m.get_shader_parameter("glow")
			if shine is Color:
				color = shine
				glow = true
		elif m is BaseMaterial3D:
			color = m.albedo_color
			glow = m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED
		var tint := PackedFloat32Array()
		if a[Mesh.ARRAY_COLOR] != null:
			for c: Color in a[Mesh.ARRAY_COLOR]:
				tint.append_array([c.r, c.g, c.b])
		var index: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		var bones := PackedInt32Array()
		var weights := PackedFloat32Array()
		if a[Mesh.ARRAY_BONES] != null:
			bones = a[Mesh.ARRAY_BONES]
			weights = PackedFloat32Array(a[Mesh.ARRAY_WEIGHTS])
		_line({"mesh": _meshes[mesh], "color": [color.r, color.g, color.b], "glow": glow, "verts": v.size()},
				[v.to_byte_array(), PackedVector3Array(a[Mesh.ARRAY_NORMAL]).to_byte_array(), index.to_byte_array(), tint.to_byte_array(), bones.to_byte_array(), weights.to_byte_array()])
	return _meshes[mesh]


## Everything visible under `root`, and the cameras: name -> Transform3D and fov.
func picture(root: Node3D, move: String, cameras: Dictionary, mark := "") -> void:
	var items := []
	var blobs := []
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if not mi.is_visible_in_tree() or mi.mesh == null or mi.transparency > 0.9:
			continue
		var m := mi.get_active_material(0) if mi.mesh.get_surface_count() else null
		if m is BaseMaterial3D and m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		var n := _mesh(mi.mesh, mi)
		if mi.skin and mi.get_node_or_null(mi.skeleton) is Skeleton3D:
			var sk: Skeleton3D = mi.get_node(mi.skeleton)
			var list := []
			for i in mi.skin.get_bind_count():
				var bone := mi.skin.get_bind_bone(i)
				if bone < 0:
					bone = sk.find_bone(mi.skin.get_bind_name(i))
				list.append(sk.global_transform * sk.get_bone_global_pose(bone) * mi.skin.get_bind_pose(i))
			items.append([n, "skin"])
			blobs.append(_floats(list))
		else:
			items.append([n, "one"])
			blobs.append(_floats([mi.global_transform]))
	for mi: MultiMeshInstance3D in root.find_children("*", "MultiMeshInstance3D", true, false):
		if not mi.is_visible_in_tree() or mi.multimesh == null or mi.name == &"Under": # the soft shadow: a box that only its shader makes one
			continue
		var many := mi.multimesh
		var list := []
		for i in (many.visible_instance_count if many.visible_instance_count >= 0 else many.instance_count):
			list.append(mi.global_transform * (many.get_meta("at")[i] if many.has_meta("at") else many.get_instance_transform(i)))
		if list:
			items.append([_mesh(many.mesh, mi), "many"])
			blobs.append(_floats(list))
	var cams := {}
	for k: String in cameras:
		var t: Transform3D = cameras[k][0]
		cams[k] = {"fov": cameras[k][1], "at": [t.basis.x.x, t.basis.x.y, t.basis.x.z, t.basis.y.x, t.basis.y.y, t.basis.y.z, t.basis.z.x, t.basis.z.y, t.basis.z.z, t.origin.x, t.origin.y, t.origin.z]}
	_line({"picture": move, "items": items, "cameras": cams, "mark": mark}, blobs)
	pictures += 1


func close() -> void:
	_file.close()
