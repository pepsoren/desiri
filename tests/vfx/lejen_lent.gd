extends Node3D
## A plain figure lent to Lejen by tests/vfx/lejen_shots.gd until heroes/lejen_look.gd is there: a coat, a hat, guns.

const Desiri := preload("res://desiri_look/look.gd")
const State := preload("res://abilities/lejen_state.gd")

var player: Node
var _figure := Node3D.new()
var _guns: Array[Node3D] = []


func _ready() -> void:
	_figure.name = "Figure"
	add_child(_figure)
	if not player.is_local:
		for part: Array in [[0.24, 0.44, 0.85, 1.05, "3b4258"], [0.14, 0.15, 0.75, 0.38, "4a3a33"], [0.12, 0.13, 0.30, 1.60, "8a6248"], [0.14, 0.50, 0.06, 1.80, "d9cc9a"], [0.12, 0.17, 0.16, 1.90, "d9cc9a"]]:
			var c := CylinderMesh.new()
			c.top_radius = part[0]
			c.bottom_radius = part[1]
			c.height = part[2]
			_add(_figure, c, Vector3(0, part[3], 0), Color(part[4]))
	for i in 3:
		var gun := Node3D.new()
		var barrel := BoxMesh.new()
		barrel.size = Vector3(0.03, 0.035, 0.34)
		_add(gun, barrel, Vector3(0, 0, -0.17), Color("8f93a0"))
		var drum := BoxMesh.new()
		drum.size = Vector3(0.06, 0.08, 0.10)
		_add(gun, drum, Vector3(0, -0.01, 0.0), Color("6b7080"))
		if player.is_local:
			player.camera.add_child(gun)
			gun.position = [Vector3(0.24, -0.20, -0.55), Vector3(-0.28, -0.20, -0.55), Vector3(0.0, -0.24, -0.50)][i]
		else:
			_figure.add_child(gun)
			gun.position = [Vector3(0.30, 1.28, -0.55), Vector3(-0.34, 1.28, -0.55), Vector3(0.0, 1.05, -0.60)][i]
		_guns.append(gun)


func _exit_tree() -> void:
	for g in _guns:
		g.queue_free()


func _add(to: Node3D, mesh: Mesh, at: Vector3, color: Color) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position = at
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	m.material_override = paint
	to.add_child(m)


func _process(_dt: float) -> void:
	for i in [1, 2]:
		_guns[i].visible = State.bits_of(player) & State.HANDS != 0


func set_crew(color: Color) -> void:
	if not player.is_local:
		(func() -> void: Desiri.dress(_figure, color == player.BLUE)).call_deferred()


func show_act(_act: int, _at: float) -> void:
	pass


func muzzle() -> Vector3:
	return _guns[0].global_transform * Vector3(0, 0, -0.36)


func muzzles() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for g in _guns:
		if g.visible:
			out.append(g.global_transform * Vector3(0, 0, -0.36))
	return out
