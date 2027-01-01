extends Node3D
## Sunday's clapper on its chain, stretched from a hand to a spot. Works in the world, wherever it hangs in the tree.

const SCENE := preload("res://art/sunday_clapper.glb")
const Figure := preload("res://desiri_look/figure.gd")
const Springs := preload("res://motion/springs.gd")
const TAIL := 0.17 # metres
const LINK := 0.058 # metres of chain per link
const MOST := 90
const SIZE := 1.25

var own := false
var player: Node ## Whose it is. Set it before it is added.
var _links := MultiMeshInstance3D.new()
var _tail := MultiMeshInstance3D.new() # the few links that hang out of the other side of the fist
var _tail_end := Springs.Spring.new(2.3, 0.30)
var _tail_from := Vector3.INF
var _head := MeshInstance3D.new()
var _cap := MeshInstance3D.new()


func _ready() -> void:
	top_level = true
	var parts := (load(Figure.worn(SCENE.resource_path, player)) as PackedScene).instantiate()
	var iron: Mesh = null
	for mi: MeshInstance3D in parts.find_children("*", "MeshInstance3D", true, false):
		if mi.name.begins_with("ClapperHead"):
			_head.mesh = mi.mesh
		elif iron == null:
			iron = mi.mesh
	parts.free()
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = iron
	many.instance_count = MOST
	_links.multimesh = many
	add_child(_links)
	var few := many.duplicate() as MultiMesh
	few.instance_count = 4
	few.visible_instance_count = 0
	_tail.multimesh = few
	_tail.custom_aabb = AABB(Vector3.ONE * -1, Vector3.ONE * 2)
	add_child(_tail)
	add_child(_head)
	var cap := CylinderMesh.new() # the collar the chain goes into
	cap.top_radius = 0.040
	cap.bottom_radius = 0.054
	cap.height = 0.05
	cap.radial_segments = 8
	cap.rings = 0
	_cap.mesh = cap
	_cap.position.y = -0.532
	_head.add_child(_cap)
	_links.custom_aabb = AABB(Vector3.ONE * -7, Vector3.ONE * 14)
	if own:
		for m: GeometryInstance3D in [_links, _tail, _head, _cap]:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func set_rim(color: Color) -> void:
	if not is_node_ready():
		await ready
	var base := (_head.mesh.surface_get_material(0) as BaseMaterial3D).albedo_color.lightened(0.18)
	_head.material_override = Figure.paint("clapper", base, color, own)
	_links.material_override = _head.material_override
	_cap.material_override = _head.material_override
	_tail.material_override = _head.material_override


## `hand` and `to` in the world; `to` is the middle of the iron. `sag`: how loose the chain hangs.
func stretch(hand: Vector3, to: Vector3, sag := 0.0) -> void:
	global_transform = Transform3D(Basis.IDENTITY, hand)
	var line := to - hand
	var far := maxf(0.05, line.length())
	var way := line / far
	var side := way.cross(Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT).normalized()
	var basis_ := Basis(side, -way, side.cross(-way))
	_head.transform = Transform3D(basis_.scaled_local(Vector3.ONE * SIZE), way * (far - 0.755 * SIZE))
	var top := maxf(0.02, far - 0.25 * SIZE)
	var count := clampi(ceili(top / LINK), 1, MOST)
	_links.multimesh.visible_instance_count = count
	for i in count:
		var f := (i + 0.5) / count
		var at := way * (top * f) + Vector3.DOWN * sag * 4.0 * f * (1.0 - f)
		var b := basis_ if i % 2 == 0 else basis_.rotated(way, PI / 2)
		_links.multimesh.set_instance_transform(i, Transform3D(b.scaled_local(Vector3(1.15, top / count / LINK, 1.15)), at + b.y * 0.03))


## Along a chain as it hangs: from the hand (first) to the middle of the iron (last), in the world. `way`: how the iron points.
## `fist`: where it runs inside the hand before that, from the middle of the fist.
func lay(at: PackedVector3Array, way: Vector3, fist := PackedVector3Array()) -> void:
	var hand := at[0]
	global_transform = Transform3D(Basis.IDENTITY, hand)
	var side := way.cross(Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT).normalized()
	var turn := Basis(side, -way, side.cross(-way))
	var middle := at[at.size() - 1] - hand
	_head.transform = Transform3D(turn.scaled_local(Vector3.ONE * SIZE), middle - way * 0.755 * SIZE)
	var points := PackedVector3Array()
	for p in fist:
		points.append(p - hand)
	for i in at.size() - 1:
		points.append(at[i] - hand)
	points.append(middle - way * 0.25 * SIZE) # the ring at its top
	_string(_links.multimesh, points, side, 1.15)


## The end of the chain out of the little finger's side of the fist: `out` is that way.
func trail(from: Vector3, out: Vector3, dt: float) -> void:
	if _tail_from == Vector3.INF or _tail_from.distance_squared_to(from) > 4.0:
		_tail_end.x = from + Vector3.DOWN * TAIL
		_tail_end.v = Vector3.ZERO
	else:
		_tail_end.x += (from - _tail_from) * 0.7
	_tail_from = from
	var end := _tail_end.step(from + Vector3.DOWN * TAIL + out * 0.03, dt)
	var line := (end - from).limit_length(TAIL)
	var here := global_position
	var bend := out * TAIL * 0.35
	var points := PackedVector3Array([from - here - out * 0.03])
	for i in 4:
		var f := i / 3.0
		points.append(from - here + bend * 2.0 * f * (1.0 - f) + line * f)
	_string(_tail.multimesh, points, out.cross(Vector3.UP) if absf(out.y) < 0.95 else Vector3.RIGHT, 1.0)


func _string(many: MultiMesh, points: PackedVector3Array, side: Vector3, thick: float) -> void:
	var long := 0.0
	for i in points.size() - 1:
		long += points[i].distance_to(points[i + 1])
	var count := clampi(ceili(long / LINK), 1, many.instance_count)
	var part := long / count
	many.visible_instance_count = count
	var k := 0
	var done := 0.0
	var here := points[0].distance_to(points[1])
	var spots := []
	for i in count:
		var want := (i + 0.5) * part
		while want > done + here and k < points.size() - 2:
			done += here
			k += 1
			here = points[k].distance_to(points[k + 1])
		var along := (points[k + 1] - points[k]) / maxf(here, 0.0001)
		if here < 0.0001:
			along = Vector3.DOWN
		var over := along.cross(side)
		over = over.normalized() if over.length_squared() > 0.001 else along.cross(Vector3.FORWARD).normalized()
		var b := Basis(over.cross(along) * -1.0, -along, over)
		b = b if i % 2 == 0 else b.rotated(along, PI / 2)
		var t := Transform3D(b.scaled_local(Vector3(thick, part / LINK, thick)), points[k] + along * (want - done) + b.y * 0.03)
		many.set_instance_transform(i, t)
		if headless:
			spots.append(t)
	if headless:
		many.set_meta("at", spots) # for tests/motion, which has no graphics card to ask


static var headless := DisplayServer.get_name() == "headless"
