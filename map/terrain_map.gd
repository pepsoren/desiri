extends "res://map/map.gd"
## A map of free ground, built from the files of map/<key>/ (see map/terrain.gd): what is solid, its unseen edge,
## the base doors and the tunnel doors. To the game it is a map like map.gd's.
##
## How it looks is not in here. If map/<key>/look.gd is there, and this machine draws, its
##   static func dress(map: Node3D) -> void
## is called once at the end of _ready(): add what is seen as children of `map`. Without it the ground is grey.
## `map.terrain` has the plan; the signals below tell what changes; `map.ground` is the grey mesh, if any is made.

signal doors_changed(open: bool) ## The base doors.
signal viewer_changed(crew: int, shut: bool) ## Whose eyes the tunnel doors are coloured for, see set_viewer().
signal door_marked(home_crew: int, room: int, door: int) ## Door -1: none.

const RING := 24 # pieces of the unseen wall round a base while its doors are shut
const RING_TALL := 24.0
const OWN_CLEAR := 0.03 # how much of your own doors' blue lies over what is behind them: one sees who stands outside
const RIM := 0.06 # the bright edge that still tells them from afar

var terrain: Terrain
var ground: MeshInstance3D

var _rings: Array[StaticBody3D] = []
var _rims: Array[MeshInstance3D] = [] # in the order of MapData.barriers()


func _enter_tree() -> void:
	terrain.space = get_world_3d().direct_space_state


func _ready() -> void:
	var folder := Terrain.folder(terrain.key)
	var solid := Terrain.triangles(folder + "solid.bin")
	_add_triangles(_body("World"), solid)
	var edge := _body("Fence")
	edge.collision_layer = MapData.FENCE
	_add_triangles(edge, Terrain.triangles(folder + "fence.bin"))
	for d in terrain.doors():
		_doors.append(_add_gate(d))
	for crew in 2:
		_rings.append(_add_ring(crew))
	_add_tunnel_doors()
	if DisplayServer.get_name() != "headless":
		if ResourceLoader.exists(folder + "look.gd"):
			load(folder + "look.gd").dress(self)
		else:
			_add_sky()
			_add_grey(solid)
	set_doors_open(doors_open)
	set_viewer(0)


func set_doors_open(open: bool) -> void:
	super(open)
	for r in _rings:
		r.collision_layer = 0 if open else MapData.FENCE
	doors_changed.emit(open)


func set_viewer(crew: int, shut := false) -> void:
	super(crew, shut)
	var list := MapData.barriers()
	for i in _rims.size():
		_rims[i].visible = list[i].home_crew != crew and not shut
	viewer_changed.emit(crew, shut)


func mark_door(home_crew: int, room: int, door: int) -> void:
	super(home_crew, room, door)
	door_marked.emit(home_crew, room, door)


static func _add_triangles(body: StaticBody3D, points: PackedVector3Array) -> void:
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(points)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)


## A flat box on the floor in a doorway, `size` wide, high and thick.
func _add_panel(parent: Node, kind: String, pose: Transform3D, size: Vector3) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	mesh.mesh = shape
	mesh.material_override = _material(kind)
	mesh.transform = pose.translated_local(Vector3(0, size.y / 2, 0))
	parent.add_child(mesh)
	return mesh


func _add_block(body: StaticBody3D, pose: Transform3D, size: Vector3) -> void:
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	collision.transform = pose.translated_local(Vector3(0, size.y / 2, 0))
	body.add_child(collision)


func _add_gate(d: Dictionary) -> StaticBody3D:
	var door := _body("Door%d" % _doors.size())
	var pose: Transform3D = d.pose
	var size: Vector3 = d.size
	var deep := Vector3(0, 0.6, 0) # the ground under it is not level
	_add_block(door, pose.translated(-deep), size + deep)
	_add_panel(door, "door", pose.translated(-deep), size + deep)
	_add_panel(door, "amber", pose.translated(Vector3(0, 1.6, 0)), Vector3(size.x - 0.2, 0.25, size.z + 0.04))
	return door


## While the doors are shut nobody leaves over the wall either.
func _add_ring(crew: int) -> StaticBody3D:
	var ring := _body("Ring%d" % crew)
	var middle := terrain.base_middle[crew]
	var r := terrain.base_radius + 0.3
	var wide := 2.0 * (r + 0.5) * tan(PI / RING)
	for i in RING:
		var pose := Transform3D(Basis(Vector3.UP, TAU * i / RING), middle)
		_add_block(ring, pose.translated_local(Vector3(0, -2.0, -r - 0.25)), Vector3(wide, RING_TALL, 0.5))
	return ring


## The barriers: each stops the crew of the half it is on, and every shot.
func _add_tunnel_doors() -> void:
	_pane_own.albedo_color = Color(OWN_DOOR, OWN_CLEAR)
	_pane_own.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_pane_enemy.albedo_color = ENEMY_DOOR
	_pane_shut.albedo_color = SHUT_DOOR
	for m: StandardMaterial3D in [_pane_own, _pane_shut, _pane_enemy]:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var bright := StandardMaterial3D.new()
	bright.albedo_color = Color(OWN_DOOR.lightened(0.12), 1.0)
	bright.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bright.cull_mode = BaseMaterial3D.CULL_DISABLED
	var bodies: Array[StaticBody3D] = []
	for home in 2:
		var body := _body("Barriers%d" % home)
		body.collision_layer = MapData.barrier_layer(home)
		bodies.append(body)
	for b in terrain.barriers():
		var pose: Transform3D = b.pose
		var size: Vector3 = b.size
		_add_block(bodies[b.home_crew], pose, size)
		var pane := _add_panel(self, "frame", pose, Vector3(size.x, size.y, 0.04))
		pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_panes.append(pane)
		var rim := MeshInstance3D.new()
		rim.mesh = _rim(size, terrain.plan.rooms[b.room].doors[b.door].get("arch", []))
		rim.material_override = bright
		rim.transform = pose
		rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(rim)
		_rims.append(rim)
		_bands.append(_add_panel(self, "frame", pose.translated(Vector3(0, 1.07, 0)), Vector3(size.x - 0.3, 0.16, 0.08)))
		for side: float in [-1.0, 1.0]:
			_add_panel(self, "frame", pose.translated_local(Vector3(side * (size.x / 2 + 0.03), 0, 0)), Vector3(0.12, size.y, size.z + 0.08))
		_add_panel(self, "amber", pose.translated(Vector3(0, size.y - 0.14, 0)), Vector3(size.x, 0.14, size.z + 0.1))
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow.albedo_color = Color("ffe27a")
	_add_trails()
	_add_mark()


## A flat band along the inside of a doorway. `arch`: how high it is at its sides, how much more in the middle.
static func _rim(size: Vector3, arch: Array) -> ArrayMesh:
	var half := size.x / 2
	var line := PackedVector2Array([Vector2(-half, 0)])
	if arch:
		var rise: float = arch[1]
		var r := (half * half + rise * rise) / (2 * rise)
		for i in 17:
			var u := -cos(PI * i / 16) * half
			line.append(Vector2(u, arch[0] + sqrt(r * r - u * u) - (r - rise)))
	else:
		line.append_array([Vector2(-half, size.y), Vector2(half, size.y)])
	line.append(Vector2(half, 0))
	var points := PackedVector3Array()
	for i in line.size():
		var before := (line[i] - line[maxi(i - 1, 0)]).normalized()
		var after := (line[mini(i + 1, line.size() - 1)] - line[i]).normalized()
		var on := (before + after).normalized()
		var way := after if after != Vector2.ZERO else before
		var inward := Vector2(on.y, -on.x) * RIM / maxf(on.dot(way), 0.5)
		for z: float in [-0.03, 0.03]:
			points.append(Vector3(line[i].x, line[i].y, z))
			points.append(Vector3(line[i].x + inward.x, line[i].y + inward.y, z))
	var index := PackedInt32Array()
	for i in line.size() - 1:
		for q: Array in [[0, 1], [1, 3], [3, 2]]: # one side, the edge one sees, the other side
			var a: int = i * 4 + q[0]
			var c: int = i * 4 + q[1]
			index.append_array([a, c, c + 4, a, c + 4, a + 4])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## The triangles as they are, until somebody dresses them.
func _add_grey(points: PackedVector3Array) -> void:
	var normals := PackedVector3Array()
	normals.resize(points.size())
	for i in range(0, points.size(), 3):
		var n := (points[i + 2] - points[i]).cross(points[i + 1] - points[i]).normalized()
		if n.y < 0.0:
			n = -n
		normals[i] = n
		normals[i + 1] = n
		normals[i + 2] = n
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = COLORS.block
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.roughness = 1.0
	ground = MeshInstance3D.new()
	ground.mesh = mesh
	ground.material_override = paint
	add_child(ground)
