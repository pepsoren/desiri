extends Node3D
## Grey box built from MapData. World collision is layer 1.

const SHADER := preload("res://map/grid.gdshader")
const COLORS := {
	"floor": Color("8d9095"), "wall": Color("6c7076"), "block": Color("a3a6ab"),
	"pillar": Color("b9bcc0"), "cover": Color("c6c8cb"), "prop": Color("9b8a72"), "screen": Color("6c7076"),
	"tiles": Color("8a5a48"), "coping": Color("8a5a48"), "tower": Color("a3a6ab"), "rib": Color("b9bcc0"),
	"roof": Color("94795e"), "post": Color("77624c"), "room_floor": Color("7d828c"), "inner": Color("646a78"), "trail": Color("8c7747"), "frame": Color("2b2e34"), "raised": Color("b99a72"),
	"ramp": Color("c2a47c"), "parapet": Color("8f7456"), "water": Color("4f8f98"), "point": Color("a9aba6"),
	"door": Color("4b4f57"), "amber": Color("ffab12"),
}
const HAS_GRID := ["floor", "raised", "ramp", "water", "point", "room_floor"]
const OWN_DOOR := Color(0.24, 0.55, 0.99, 0.08) ## Enough to say whose it is; the frame says it from far off.
const OWN_FRAME := Color(0.30, 0.62, 1.0) ## Round the inside of a door that is open to you.
const SHUT_DOOR := Color("3f5f8c")
const ENEMY_DOOR := Color("e83a30")

var doors_open := false:
	set = set_doors_open

var _materials := {}
var _doors: Array[StaticBody3D] = []
var _panes: Array[MeshInstance3D] = [] # tunnel door barriers, in the order of MapData.barriers()
var _bands: Array[MeshInstance3D] = [] # the stripes that keep a red one reading as a door
var _frames: Array[Node3D] = [] # the bright frame of an open one
var _mark: Node3D # the bright lamp over the best door
var _trails := {} # [home, room, door] -> the strips on the floor that lead to it
var _glow := StandardMaterial3D.new()
var _pane_own := StandardMaterial3D.new()
var _pane_shut := StandardMaterial3D.new()
var _pane_enemy := StandardMaterial3D.new()


func _ready() -> void:
	var world := _body("World")
	for item in MapData.solid_items():
		_add_box(world, item.kind, item.box)
	var ramps := MapData.ramps()
	for i in ramps.size():
		_add_hull(world, "ramp", MapData.ramp_points(ramps[i]))
		_add_stripes(ramps[i])
	for h in MapData.hulls():
		_add_hull(world, h.kind, h.points)
	for b in MapData.water_areas():
		_add_flat("water", b.position.x, b.end.x, b.position.z, b.end.z, 0.01)
	_add_point_edge()
	for d in MapData.doors():
		var door := _body("Door%d" % _doors.size())
		_add_box(door, "door", d.box)
		var band: AABB = d.box # amber band so a shut exit reads as a door
		band.position += Vector3(-0.02, 1.6, 0.1)
		band.size = Vector3(band.size.x + 0.04, 0.25, band.size.z - 0.2)
		_add_mesh_box("amber", band, door)
		_doors.append(door)
	_add_tunnel_doors()
	_add_rooms()
	_add_sky()
	if DisplayServer.get_name() != "headless":
		load("res://desiri_look/scenery.gd").dress(self)
	set_doors_open(doors_open)
	set_viewer(0)


## The colour of a door that is shut against you, see the settings.
func set_enemy_color(color: Color) -> void:
	_pane_enemy.albedo_color = color


## Colours the tunnel doors for someone on `crew`: see-through blue if they can use it, solid blue while
## theirs are `shut`, else solid red.
func set_viewer(crew: int, shut := false) -> void:
	var list := MapData.barriers()
	for i in _panes.size():
		var mine: bool = list[i].home_crew != crew
		_panes[i].material_override = _pane_enemy if not mine else _pane_shut if shut else _pane_own
		_bands[i].visible = not mine or shut
		if i < _frames.size(): # map/terrain_map.gd makes its own doors
			_frames[i].visible = mine and not shut
	if has_meta("leaves"):
		load("res://desiri_look/scenery.gd").viewer(self)


## Lights up one door of a room on `home_crew`'s half, seen from inside. Door -1: none.
func mark_door(home_crew: int, room: int, door: int) -> void:
	if _mark == null: # not in the tree yet
		return
	_mark.visible = door >= 0
	if door < 0:
		for key: Array in _trails:
			for strip: MeshInstance3D in _trails[key]:
				strip.material_override = _material("trail")
		return
	for key: Array in _trails:
		var lit: bool = key == [home_crew, room, door]
		for strip: MeshInstance3D in _trails[key]:
			strip.material_override = _glow if lit else _material("trail")
			strip.position.y = strip.get_meta("y") + (0.01 if lit else 0.0) # the lit one on top where they share the floor
	var d := MapData.room_doors(home_crew, room)[door]
	_mark.position = d.lamp


## The barriers: each stops the crew of the half it is on, and every shot.
func _add_tunnel_doors() -> void:
	_pane_own.albedo_color = OWN_DOOR
	_pane_own.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_pane_enemy.albedo_color = ENEMY_DOOR
	_pane_shut.albedo_color = SHUT_DOOR
	for m: StandardMaterial3D in [_pane_own, _pane_shut, _pane_enemy]:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_pane_own.cull_mode = BaseMaterial3D.CULL_BACK # one layer of it, not two
	var bright := StandardMaterial3D.new()
	bright.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bright.albedo_color = OWN_FRAME
	var bodies: Array[StaticBody3D] = []
	for home in 2:
		var body := _body("Barriers%d" % home)
		body.collision_layer = MapData.barrier_layer(home)
		bodies.append(body)
	for b in MapData.barriers():
		var box: AABB = b.box
		_add_collision(bodies[b.home_crew], box)
		var across := 0 if box.size.x > box.size.z else 2 # the axis the doorway runs along
		var thin := 2 - across
		var pane := MeshInstance3D.new()
		var shape := BoxMesh.new()
		var size := box.size
		size[thin] = 0.04
		shape.size = size
		pane.mesh = shape
		pane.position = box.get_center()
		pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(pane)
		_panes.append(pane)
		# handle height stripe, shown on the red side
		var band := MeshInstance3D.new()
		var strip := BoxMesh.new()
		size.y = 0.16
		size[across] -= 0.3
		size[thin] = 0.08
		strip.size = size
		band.mesh = strip
		band.material_override = _material("frame")
		band.position = Vector3(box.get_center().x, box.position.y + 1.15, box.get_center().z)
		add_child(band)
		_bands.append(band)
		var frame := Node3D.new()
		for side in 3:
			var bar := box
			if side < 2:
				bar.size[across] = 0.07
				bar.position[across] = box.position[across] if side == 0 else box.end[across] - 0.07
				bar.size.y -= 0.14
			else:
				bar.size.y = 0.07
				bar.position.y = box.end.y - 0.21
			bar.position[thin] -= 0.02
			bar.size[thin] += 0.04
			var mesh := MeshInstance3D.new()
			var solid := BoxMesh.new()
			solid.size = bar.size
			mesh.mesh = solid
			mesh.position = bar.get_center()
			mesh.material_override = bright
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			frame.add_child(mesh)
		add_child(frame)
		_frames.append(frame)
		# a dark frame and an amber lintel, so it reads as a door from far off
		for end: float in [box.position[across] - 0.09, box.end[across] - 0.03]:
			var post := box
			post.position[across] = end
			post.size[across] = 0.12
			post.position[thin] -= 0.04
			post.size[thin] += 0.08
			_add_mesh_box("frame", post)
		var top := box
		top.position.y = box.end.y - 0.14
		top.size.y = 0.14
		top.position[thin] -= 0.05
		top.size[thin] += 0.1
		_add_mesh_box("amber", top)
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow.albedo_color = Color("ffe27a")
	_add_trails()
	_add_mark()


## The bright lamp that hangs over the marked door.
func _add_mark() -> void:
	var mark := Node3D.new()
	var lamp := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = Vector3(0.45, 0.08, 0.45)
	lamp.mesh = shape
	lamp.material_override = _glow
	mark.add_child(lamp)
	var light := OmniLight3D.new()
	light.light_color = Color("ffe28a")
	light.light_energy = 1.2
	light.omni_range = 4.5
	light.position.y = -0.3
	mark.add_child(light)
	mark.visible = false
	add_child(mark)
	_mark = mark


func _add_trails() -> void:
	for home in 2:
		for room in 2:
			var doors := MapData.room_doors(home, room)
			for i in doors.size():
				var trail: PackedVector3Array = doors[i].trail
				var strips: Array[MeshInstance3D] = []
				for k in trail.size() - 1:
					var strip := MeshInstance3D.new()
					var shape := BoxMesh.new()
					shape.size = Vector3(0.16, 0.01 + 0.0005 * i, trail[k].distance_to(trail[k + 1]) + 0.16)
					strip.mesh = shape
					strip.material_override = _material("trail")
					strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					var mid := (trail[k] + trail[k + 1]) / 2 + Vector3(0, 0.065, 0)
					strip.transform = Transform3D(Basis.looking_at(trail[k + 1] - trail[k]), mid)
					strip.set_meta("y", mid.y)
					add_child(strip)
					strips.append(strip)
				_trails[[home, room, i]] = strips


## Floors and lamps, so the tunnel rooms are not dark holes.
func _add_rooms() -> void:
	for home in 2:
		for room in 2:
			var spots := MapData.tunnel_spots(home, room)
			var middle := Vector3.ZERO
			for p in spots:
				middle += p / spots.size()
			var z := Vector2(-13.9, -5.6) if room == MapData.Room.NORTH else Vector2(5.6, 13.9)
			var x := Vector2(-56.4, -42.6)
			if home == 1:
				x = Vector2(-x.y, -x.x)
				z = Vector2(-z.y, -z.x)
			_add_flat("room_floor", x.x, x.y, z.x, z.y, 0.015)
			var light := OmniLight3D.new()
			light.light_color = Color("cfe0ff")
			light.light_energy = 0.7
			light.omni_range = 9.0
			light.shadow_enabled = true
			light.position = middle + Vector3(0, 2.2, 0)
			add_child(light)


func set_doors_open(open: bool) -> void:
	doors_open = open
	for door in _doors:
		door.visible = not open
		door.collision_layer = 0 if open else 1


func _body(node_name: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	return body


func _material(kind: String) -> ShaderMaterial:
	if not _materials.has(kind):
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("color", COLORS[kind])
		m.set_shader_parameter("grid", 1.0 if kind in HAS_GRID else 0.0)
		_materials[kind] = m
	return _materials[kind]


func _add_mesh_box(kind: String, b: AABB, parent: Node = self) -> void:
	var mesh := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = b.size
	mesh.mesh = shape
	mesh.material_override = _material(kind)
	mesh.position = b.get_center()
	if kind == "roof":
		mesh.add_to_group("map_roof")
	parent.add_child(mesh)


func _add_box(body: StaticBody3D, kind: String, b: AABB) -> void:
	_add_collision(body, b)
	_add_mesh_box(kind, b, body)


func _add_collision(body: StaticBody3D, b: AABB) -> void:
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = b.size
	collision.shape = shape
	collision.position = b.get_center()
	body.add_child(collision)


func _add_hull(body: StaticBody3D, kind: String, points: PackedVector3Array) -> void:
	var collision := CollisionShape3D.new()
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	collision.shape = shape
	body.add_child(collision)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var centre := Vector3.ZERO
	for p in points:
		centre += p / points.size()
	var faces := MapData.hull_faces(points)
	if kind == "point": # its bottom face is left off
		faces = faces.filter(func(f: Array) -> bool: return f != [1, 3, 7, 5])
	for face: Array in faces:
		var mid := Vector3.ZERO
		for i: int in face:
			mid += points[i] / face.size()
		var normal := (points[face[1]] - points[face[0]]).cross(points[face[2]] - points[face[0]]).normalized()
		if normal.dot(mid - centre) < 0:
			normal = -normal
		for k in range(1, face.size() - 1):
			var tri: Array[Vector3] = [points[face[0]], points[face[k]], points[face[k + 1]]]
			if (tri[1] - tri[0]).cross(tri[2] - tri[0]).dot(normal) > 0: # front faces are clockwise
				tri = [tri[0], tri[2], tri[1]]
			for v in tri:
				st.set_normal(normal)
				st.add_vertex(v)
	var mesh := MeshInstance3D.new()
	mesh.mesh = st.commit()
	mesh.material_override = _material(kind)
	body.add_child(mesh)


## Dark lines across each ramp so its slope reads.
func _add_stripes(ramp: Dictionary) -> void:
	var b: AABB = ramp.box
	var rise: Vector3 = ramp.rise
	var length := absf(b.size.dot(rise.abs()))
	var width := b.size.x if absf(rise.x) < 0.5 else b.size.z
	var slope := atan2(b.size.y, length)
	var count := int(length / 1.2)
	for i in range(1, count + 1):
		var f := float(i) / (count + 1)
		var line := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(width - 0.1, 0.02, 0.12)
		line.mesh = box
		line.material_override = _material("post")
		var pos := b.get_center() + rise * (length * (f - 0.5))
		pos.y = b.position.y + b.size.y * f + 0.012
		line.transform = Transform3D(Basis(Vector3.UP, atan2(-rise.x, -rise.z)) * Basis(Vector3.RIGHT, slope), pos)
		add_child(line)


func _add_flat(kind: String, x0: float, x1: float, z0: float, z1: float, y: float) -> void:
	var mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(x1 - x0, z1 - z0)
	mesh.mesh = plane
	mesh.material_override = _material(kind)
	mesh.position = Vector3((x0 + x1) / 2, y, (z0 + z1) / 2)
	add_child(mesh)


func _add_point_edge() -> void:
	var h := MapData.POINT_HALF
	var y := MapData.POINT_H + 0.012
	_add_flat("amber", -h, h, -h, -h + 0.3, y)
	_add_flat("amber", -h, h, h - 0.3, h, y)
	_add_flat("amber", -h, -h + 0.3, -h + 0.3, h - 0.3, y)
	_add_flat("amber", h - 0.3, h, -h + 0.3, h - 0.3, y)


func _add_sky() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-52, -35, 0)
	sun.light_energy = 1.0
	sun.light_color = Color("fff3e0")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("b9cbd8")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c3d0dc")
	env.ambient_light_energy = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true
	env.fog_light_color = Color("b9cbd8")
	env.fog_density = 0.004
	env.fog_sky_affect = 0.0
	var holder_node := WorldEnvironment.new()
	holder_node.name = "Environment"
	holder_node.environment = env
	add_child(holder_node)
