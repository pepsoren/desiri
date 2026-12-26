extends RefCounted
## Plain shapes and paints for the grey-box drawing of heroes and what they throw.


static func paint(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	return m


## Shines by itself.
static func light(color: Color) -> StandardMaterial3D:
	var m := paint(color)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


## See-through, from both sides.
static func clear(color: Color, alpha: float) -> StandardMaterial3D:
	var m := light(Color(color, alpha))
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func add(parent: Node, mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = material
	m.position = at
	parent.add_child(m)
	return m


static func box(parent: Node, size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return add(parent, mesh, at, material)


static func ball(parent: Node, radius: float, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	return add(parent, mesh, at, material)


static func capsule(parent: Node, radius: float, height: float, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	return add(parent, mesh, at, material)


## A flat-lying hoop; `radius` is its middle line.
static func torus(parent: Node, radius: float, thick: float, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - thick
	mesh.outer_radius = radius + thick
	mesh.rings = 48
	return add(parent, mesh, at, material)


static func disc(parent: Node, radius: float, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = 0.02
	return add(parent, mesh, at, material)


## A flat piece of a circle straight ahead.
static func fan(parent: Node, radius: float, half_angle: float, material: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 14:
		var a := lerpf(-half_angle, half_angle, i / 14.0)
		var b := lerpf(-half_angle, half_angle, (i + 1) / 14.0)
		var near := 0.55
		var corners := [Vector3(sin(a), 0, -cos(a)) * radius * near, Vector3(sin(a), 0, -cos(a)) * radius,
				Vector3(sin(b), 0, -cos(b)) * radius, Vector3(sin(b), 0, -cos(b)) * radius * near]
		for k: int in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(corners[k])
	return add(parent, st.commit(), Vector3.ZERO, material)


## A bell standing on its mouth, its foot at the node's place. Outside radius and height as given.
static func bell(parent: Node, radius: float, height: float, metal: Material, band: Material) -> Node3D:
	var node := Node3D.new()
	parent.add_child(node)
	# from the mouth up: [share of the height, share of the radius]
	var outline := [[0.0, 1.0], [0.06, 0.99], [0.16, 0.88], [0.35, 0.78], [0.62, 0.7], [0.8, 0.6], [0.92, 0.38], [0.98, 0.14]]
	for i in outline.size() - 1:
		var mesh := CylinderMesh.new()
		mesh.bottom_radius = outline[i][1] * radius
		mesh.top_radius = outline[i + 1][1] * radius
		mesh.height = (outline[i + 1][0] - outline[i][0]) * height
		mesh.cap_top = false
		mesh.cap_bottom = false
		mesh.radial_segments = 32
		mesh.rings = 1
		add(node, mesh, Vector3(0, (outline[i + 1][0] + outline[i][0]) / 2.0 * height, 0), band if i == 1 else metal)
	torus(node, 0.11 * radius, 0.035 * radius, Vector3(0, height, 0), metal).rotation_degrees.x = 90
	return node
