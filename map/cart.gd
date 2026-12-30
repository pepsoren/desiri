extends Node3D
## The amber cart, looks only: exactly the two boxes that are solid (sim/cart.gd), and the shafts, which are not.
## Some maps have one of their own: dress() after a change of map.
## Its transform is Session.cart.at_time(). The wheels turn by however far it was moved, either way.

const JUMP := 1.0 # metres at once that are a new place, not a way rolled

var _axles: Array[Node3D] = []
var _was: Vector3
var _model: Node3D
var _map := ""


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		dress()
		_was = global_position
		set_notify_transform(true)
		return
	var bed := Tuning.CART_BED
	var load_size := Tuning.CART_LOAD
	var amber := StandardMaterial3D.new()
	amber.albedo_color = Color("ffab12")
	amber.emission_enabled = true
	amber.emission = Color("ffab12")
	amber.emission_energy_multiplier = 0.25
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("2c2e33")
	_part(Vector3(bed.x, bed.y - 0.5, bed.z), Vector3(0, (bed.y + 0.5) / 2, 0), amber)
	_part(Vector3(bed.x - 0.1, 0.5, bed.z - 0.1), Vector3(0, 0.25, 0), dark)
	_part(Vector3(load_size.x, load_size.y - bed.y, load_size.z), Vector3(0, (load_size.y + bed.y) / 2, 0), amber)
	for x: float in [-1.0, 1.0]:
		_part(Vector3(0.12, 0.12, 1.5), Vector3(x * 0.6, 0.8, -bed.z / 2 - 0.75), dark)


func dress() -> void:
	if DisplayServer.get_name() == "headless" or _map == MapData.key:
		return
	_map = MapData.key
	if _model:
		_model.queue_free()
	_model = load("res://desiri_look/scenery.gd").cart()
	add_child(_model)
	_axles.clear()
	for axle: String in ["axle_front", "axle_back"]:
		_axles.append(_model.get_node(axle))


func _part(size: Vector3, at: Vector3, material: Material) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = material
	mesh.position = at
	add_child(mesh)


func _notification(what: int) -> void:
	if what != NOTIFICATION_TRANSFORM_CHANGED:
		return
	var on := (_was - global_position).dot(global_basis.z) # forward is -z
	_was = global_position
	if absf(on) < JUMP:
		for axle in _axles:
			axle.rotation.x = wrapf(axle.rotation.x - on / axle.position.y, -PI, PI) # its height is the wheels' radius
