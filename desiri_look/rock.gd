extends RefCounted
## Lumps of rubble: a few hard-edged stones, different by seed, about `size` across.

const Look := preload("res://desiri_look/look.gd")
const STONE := [Color("a39c92"), Color("b8b0a2"), Color("8b8684")]


static func make(parent: Node3D, size: float, own := false, seed_ := 3) -> Node3D:
	var node := Node3D.new()
	parent.add_child(node)
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	for i in 3:
		var mi := MeshInstance3D.new()
		mi.mesh = _stone(r, size * (0.5 if i == 0 else 0.3))
		mi.material_override = Look.own(STONE[i], Color("7d79a4")) if own else Look.other(STONE[i], Color.BLACK)
		if not own:
			mi.material_override.next_pass = null
		else:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3.ZERO if i == 0 else Vector3(r.randf_range(-1, 1), r.randf_range(0.1, 0.8), r.randf_range(-1, 1)).normalized() * size * 0.42
		node.add_child(mi)
	return node


## The hull of random points on a ball, cut into flat faces.
static func _stone(r: RandomNumberGenerator, radius: float) -> ArrayMesh:
	var points := PackedVector3Array()
	for i in 14:
		var y := 1.0 - 2.0 * (i + 0.5) / 14.0
		var a := i * 2.399963
		points.append(Vector3(cos(a) * sqrt(1 - y * y), y * 0.8, sin(a) * sqrt(1 - y * y)) * radius * r.randf_range(0.75, 1.1))
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for i in points.size(): # every three points with all the others on one side make a face
		for j in range(i + 1, points.size()):
			for k in range(j + 1, points.size()):
				var plane := Plane(points[i], points[j], points[k])
				var over := 0
				var under := 0
				for q in points.size():
					if q != i and q != j and q != k:
						if plane.distance_to(points[q]) > 0.0:
							over += 1
						else:
							under += 1
				if over == 0:
					for v: int in [i, j, k]:
						st.add_vertex(points[v])
				elif under == 0:
					for v: int in [i, k, j]:
						st.add_vertex(points[v])
	st.generate_normals()
	return st.commit()
