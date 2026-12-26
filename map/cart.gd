extends Node3D
## The amber cart, looks only: exactly the two boxes that are solid (sim/cart.gd), and the shafts, which are not.
## Its transform is Session.cart.at_time().


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		add_child(load("res://desiri_look/scenery.gd").cart())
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


func _part(size: Vector3, at: Vector3, material: Material) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = material
	mesh.position = at
	add_child(mesh)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		load("res://desiri_look/scenery.gd").cart_moved(global_position)
