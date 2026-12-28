extends "res://tests/motion/film.gd"
## Single big pictures of the heroes in the middle of a move, on a plain ground: references for painters.
##   tests/motion/window.sh 60 <log> --script res://tests/look/poses.gd -- <shots.json> <folder> [names]
## A shot: {name, hero, move, t (seconds into it), cam, at (from the hero's feet, x to their left as you face them, z towards
## where they look), fov, pitch, bend: {bone: [x, y, z] degrees on top}, props: [{file, bone or at, turn, size}],
## shots: Ines's, as the game draws them: [{at, size, way (flying there: with its torn tail), tail}, ...]}

const Draw := preload("res://vfx/kit.gd")
const Ink := preload("res://vfx/ink.gd")

var ink: Draw


## The same shapes as in heroes/ines_effects.gd.
func _shots(list: Array, eye: Vector3) -> void:
	for i in list.size():
		var g: Dictionary = list[i]
		var at := _v(g.at)
		var size: float = g.get("size", 1.0)
		var turn := fmod(i * 0.37, 1.0)
		if g.has("way"):
			var way := _v(g.way).normalized()
			var tail: float = g.get("tail", 2.0)
			ink.cord(at - way * tail, at, Vector2(0.02, 0.24) * size, Ink.INES_PALE, 0.2, Draw.TORN, 0.0, 0.0, 0.3 + i * 0.13)
			ink.cord((at - way * tail * 0.45).move_toward(eye, 0.04), at.move_toward(eye, 0.04), Vector2(0.02, 0.17) * size, Ink.INES, 1.0, Draw.SOLID)
		else:
			ink.still(Draw.RING, at, 0.74 * size, Ink.INES_PALE, 0.15, turn, 0.34)
		ink.still(Draw.STAR, at.move_toward(eye, 0.08), 0.86 * size, Ink.INES, 0.85, turn)
		for k in 5: # it drips light
			var a := (k + turn) * TAU / 5.0
			var off := Vector3(cos(a), sin(a) - 0.3, 0) * size * (0.75 + 0.25 * fmod(k * 0.61, 1.0))
			ink.still(Draw.SHARD, at + off, 0.09 * size, Ink.INES, 0.8, fmod(turn + k * 0.23, 1.0))


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	await process_frame
	var shots: Array = JSON.parse_string(FileAccess.get_file_as_string(a[0]))
	DirAccess.make_dir_recursive_absolute(a[1])
	var view := SubViewport.new()
	view.size = Vector2i(1920, 1080)
	view.msaa_3d = Viewport.MSAA_8X
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var world := Node3D.new()
	view.add_child(world)
	_room(world, false)
	for c in world.get_children():
		if c is MeshInstance3D:
			c.hide()
		elif c is DirectionalLight3D: # from the front, and white: the painter must see everything
			c.rotation_degrees = Vector3(-38, 150, 0)
			c.light_color = Color("fff6ea")
			c.light_energy = 1.0
			c.directional_shadow_max_distance = 12
	ink = Draw.new()
	world.add_child(ink)
	var camera := Camera3D.new()
	view.add_child(camera)
	camera.current = true
	for s: Dictionary in shots:
		if a.size() > 2 and not s.name in a and not s.hero in a:
			continue
		await _pose(s, world, camera, view, a[1])
	quit()


func _pose(s: Dictionary, world: Node3D, camera: Camera3D, view: SubViewport, folder: String) -> void:
	seed(4)
	var hero: RefCounted = load("res://heroes/%s.gd" % s.hero).make()
	hero.ready(0)
	_abilities(hero)
	var p := Stub.new()
	p.hero = hero
	p.view = Node3D.new()
	p.add_child(p.view)
	p.view.add_child(p.head)
	p.head.position.y = hero.eye
	world.add_child(p)
	var body: Node3D = load("res://heroes/%s_body.gd" % s.hero).new()
	body.player = p
	p.view.add_child(body)
	var time := 0.0
	for part: Array in [[0.5, {}]] + moves[s.move]:
		var how: Dictionary = part[1]
		for f in roundi(part[0] * 60.0):
			if time >= 0.5 + s.t:
				break
			p.head.rotation.x = s.get("pitch", 0.0)
			var flat := Vector3(how.move.x, 0, -how.move.y) * 7.0 if how.has("move") else Vector3.ZERO
			p.velocity = flat
			p.grounded = not how.has("fly") and not s.get("air", false)
			var slot: int = how.get("slot", -1)
			var act: int = ((slot + 1) | int(how.phase) << 3 if slot >= 0 else 0) | how.get("flags", 0)
			p.kit.now = act
			p.track.act = act
			if how.has("shoot") and f == 0:
				p.shot.emit(p.head.global_position, p.head.global_position - p.head.global_basis.z * 20.0)
			if how.has("racked"):
				body.racked = int(how.racked)
			if s.hero == "koshen":
				body.show_act(slot, how.get("phase", 0), f * DT, DT, false)
			else:
				body.show_act(slot, how.get("phase", 0), f * DT, DT)
			time += DT
			await process_frame
	var sk: Skeleton3D = body.figure.skeleton
	for bone: String in s.get("bend", {}):
		var i := sk.find_bone(bone)
		var d: Array = s.bend[bone]
		if i >= 0:
			sk.set_bone_pose_rotation(i, sk.get_bone_pose_rotation(i) * Quaternion.from_euler(Vector3(d[0], d[1], d[2]) * PI / 180.0))
		else:
			print("no bone ", bone)
	if s.has("hips"): # moved in metres
		var i := sk.find_bone("hips")
		sk.set_bone_pose_position(i, sk.get_bone_pose_position(i) + sk.global_basis.inverse() * _v(s.hips))
	for l: Array in s.get("lean", []): # as turns, but before the limbs find their places
		_turn(sk, l[0], Quaternion.from_euler(Vector3(l[1], l[2], l[3]) * PI / 180.0))
	for l: Array in s.get("limbs", []): # [upper, lower, end, where the end goes, which way the joint sticks out]
		_limb(sk, l)
	for l: Array in s.get("aims", []): # [bone, its child, which way, turned about that by degrees]
		_aim(sk, l[0], _bone(sk, l[0]) + _v(l[2]) * 5.0, l[1])
		if l.size() > 3:
			_turn(sk, l[0], Quaternion(_v(l[2]).normalized(), deg_to_rad(l[3])))
	for l: Array in s.get("turns", []): # [bone, degrees round x (up tips back), y, z of the world]
		_turn(sk, l[0], Quaternion.from_euler(Vector3(l[1], l[2], l[3]) * PI / 180.0))
	if s.get("bones", false):
		for i in sk.get_bone_count():
			var at := _bone(sk, sk.get_bone_name(i))
			print("%s %s %.2f %.2f %.2f" % [s.name, sk.get_bone_name(i), at.x, at.y, -at.z])
	if s.has("hole"):
		_hole(p, s.hole)
	for prop: Dictionary in s.get("props", []):
		var n: Node3D = load(prop.file).instantiate()
		p.add_child(n)
		_dress(n)
		n.position = _v(prop.at)
		n.rotation_degrees = _v(prop.get("turn", [0, 0, 0]))
		n.scale = Vector3.ONE * float(prop.get("size", 1.0))
	for h: Dictionary in s.get("hangs", []): # from a hand, straight down
		var n: Node3D = load(h.file).instantiate()
		p.add_child(n)
		_dress(n)
		n.scale = Vector3.ONE * float(h.get("size", 1.0))
		n.position = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(h.bone)).origin + _v(h.get("off", [0, 0, 0]))
	if s.has("line"):
		var one: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(s.line[0])).origin
		var two := _v(s.line[1])
		var rope := MeshInstance3D.new()
		var tube := CylinderMesh.new()
		tube.top_radius = 0.008
		tube.bottom_radius = 0.008
		tube.height = one.distance_to(two)
		rope.mesh = tube
		var plain := StandardMaterial3D.new()
		plain.albedo_color = Color("d8c9a8")
		plain.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rope.material_override = plain
		p.add_child(rope)
		rope.position = (one + two) / 2.0
		rope.quaternion = Quaternion(Vector3.UP, (two - one).normalized())
	_flat_look(p)
	for c in world.get_children():
		if c is DirectionalLight3D:
			var way: Array = s.get("sun", [-38, 150])
			c.rotation_degrees = Vector3(way[0], way[1], 0)
	var from := _v(s.cam)
	camera.fov = s.get("fov", 35.0)
	camera.look_at_from_position(from, _v(s.at))
	camera.rotate_object_local(Vector3.BACK, deg_to_rad(s.get("roll", 0.0)))
	for i in 4:
		await process_frame
		_shots(s.get("shots", []), from)
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png(folder.path_join(s.name + ".png"))
	print("saved ", s.name)
	p.queue_free()
	await process_frame


static func _bone(sk: Skeleton3D, bone: String) -> Vector3:
	return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(bone)).origin


static func _turn(sk: Skeleton3D, bone: String, by: Quaternion) -> void:
	var i := sk.find_bone(bone)
	var up := sk.global_basis.get_rotation_quaternion() * sk.get_bone_global_pose(sk.get_bone_parent(i)).basis.get_rotation_quaternion()
	sk.set_bone_pose_rotation(i, up.inverse() * by * up * sk.get_bone_pose_rotation(i))


static func _aim(sk: Skeleton3D, bone: String, at: Vector3, child: String) -> void:
	var from := _bone(sk, bone)
	_turn(sk, bone, Quaternion((_bone(sk, child) - from).normalized(), (at - from).normalized()))


static func _limb(sk: Skeleton3D, l: Array) -> void:
	var a := _bone(sk, l[0])
	var one := a.distance_to(_bone(sk, l[1]))
	var two := _bone(sk, l[1]).distance_to(_bone(sk, l[2]))
	var goal := _v(l[3])
	var way := (goal - a).normalized()
	var far := clampf(a.distance_to(goal), absf(one - two) + 0.01, (one + two) * 0.995)
	var along := (one * one - two * two + far * far) / (2.0 * far)
	var pole := _v(l[4])
	pole = (pole - way * pole.dot(way)).normalized()
	_aim(sk, l[0], a + way * along + pole * sqrt(maxf(0.0, one * one - along * along)), l[1])
	_aim(sk, l[1], a + way * far, l[2])


## Broken ground round an opening with violet light in it. {at, size, seed, front (how low the plates nearest us lie)}
static func _hole(p: Node3D, h: Dictionary) -> void:
	var Look: GDScript = load("res://desiri_look/look.gd")
	var r := RandomNumberGenerator.new()
	r.seed = int(h.get("seed", 3))
	var node := Node3D.new()
	p.add_child(node)
	node.position = _v(h.at)
	var size: float = h.get("size", 1.0)
	var many := 11
	var inner := []
	for i in many:
		inner.append(Vector3(cos((i + r.randf_range(-0.25, 0.25)) * TAU / many), 0, sin((i + r.randf_range(-0.25, 0.25)) * TAU / many)) * size * r.randf_range(0.8, 1.15))
	for i in many:
		var a: Vector3 = inner[i]
		var b: Vector3 = inner[(i + 1) % many]
		var plate := Node3D.new()
		node.add_child(plate)
		plate.position.y = r.randf_range(-0.07, 0.03)
		var tip := (a + b).normalized().cross(Vector3.UP).normalized()
		plate.basis = Basis(tip, r.randf_range(-0.02, 0.07))
		var gap := (b - a).normalized() * 0.02
		var ring := [a + gap, b - gap]
		var far := [a.normalized() * 6.0 + gap, b.normalized() * 6.0 - gap]
		var mid := [a.normalized() * (size * r.randf_range(1.6, 2.0)) + gap, b.normalized() * (size * r.randf_range(1.6, 2.0)) - gap]
		_plate(plate, [ring[0], ring[1], mid[1], mid[0]], 0.28, Look.other(Color("5d5f6b").lightened(r.randf_range(-0.05, 0.06)), Color.BLACK))
		var rest := Node3D.new()
		node.add_child(rest)
		rest.position.y = r.randf_range(-0.05, 0.0)
		_plate(rest, [mid[0] * 1.015, mid[1] * 1.015, far[1], far[0]], 0.28, Look.other(Color("555763").lightened(r.randf_range(-0.04, 0.04)), Color.BLACK))
	var under := MeshInstance3D.new() # the light in the deep
	under.mesh = CylinderMesh.new()
	under.mesh.top_radius = 6.0
	under.mesh.bottom_radius = 6.0
	under.mesh.height = 0.02
	under.material_override = Look.glow(Color("9a6cf0"), 1.1)
	node.add_child(under)
	under.position.y = -0.75
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("a070ff")
	lamp.light_energy = h.get("lamp", 3.0)
	lamp.omni_range = 2.2
	node.add_child(lamp)
	lamp.position = Vector3(0, -0.45, -0.2)
	lamp.shadow_enabled = true


static func _plate(to: Node3D, ring: Array, thick: float, m: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var low := ring.map(func(v: Vector3) -> Vector3: return v + Vector3.DOWN * thick)
	var faces := [[ring[0], ring[1], ring[2], ring[3]], [low[3], low[2], low[1], low[0]]]
	for i in 4:
		faces.append([ring[i], low[i], low[(i + 1) % 4], ring[(i + 1) % 4]])
	for f: Array in faces:
		for t: Array in [[0, 1, 2], [0, 2, 3]]:
			for k: int in t:
				st.add_vertex(f[k])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	if m is ShaderMaterial:
		m.next_pass = null
	mi.material_override = m
	to.add_child(mi)


static func _dress(n: Node3D) -> void:
	var Look: GDScript = load("res://desiri_look/look.gd")
	Look.dress(n, true)
	_flat_look(n)


## No coloured rim: that is the game telling friend from foe.
static func _flat_look(n: Node3D) -> void:
	for g: GeometryInstance3D in n.find_children("*", "GeometryInstance3D", true, false):
		g.material_overlay = null
		if g.material_override and g.material_override.next_pass:
			g.material_override = g.material_override.duplicate()
			g.material_override.next_pass = null
		if g is MeshInstance3D and g.mesh:
			for i in g.mesh.get_surface_count():
				var m: Material = g.get_active_material(i)
				if m and m.next_pass:
					m = m.duplicate()
					m.next_pass = null
					g.set_surface_override_material(i, m)


## z ahead of the hero, x to the right of the picture when they face you.
static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], -a[2])
