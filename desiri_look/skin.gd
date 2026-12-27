extends RefCounted
## Re-dresses the game's existing grey box without changing its geometry or collision.

const DesiriLook := preload("look.gd")


## `map` is the node running map/map.gd, after it entered the tree. `map_data` is MapData.
static func map(map_node: Node3D, map_data: Variant) -> void:
	var water := _water(map_data)
	# map.gd keeps one material per kind; find which kind each mesh was given
	var kind_of := {}
	var old: Dictionary = map_node.get("_materials")
	for kind: String in old:
		kind_of[old[kind]] = kind
	for mi: MeshInstance3D in map_node.find_children("*", "MeshInstance3D", true, false):
		var kind: String = kind_of.get(mi.material_override, "")
		if kind == "water":
			mi.material_override = water
		elif kind == "amber": # amber is the cart's alone
			mi.material_override = DesiriLook.mat("mark")
		elif kind != "":
			mi.material_override = DesiriLook.mat(kind)
	var sun := map_node.get_node_or_null("Sun") as DirectionalLight3D
	if sun:
		DesiriLook.tune_sun(sun)
	var holder := map_node.get_node_or_null("Environment") as WorldEnvironment
	if holder:
		holder.environment = DesiriLook.environment()
	map_node.set_meta("desiri_water", water)
	water.set_shader_parameter("cart_on", 0.0) # until cart_moved says where it is
	map_node.set_meta("desiri_wet", map_data.water_areas())


## Call when the cart moves, for its reflection.
static func cart_moved(map_node: Node3D, at: Vector3) -> void:
	var water: ShaderMaterial = map_node.get_meta("desiri_water")
	var far := INF # metres from the cart to the nearest water: on dry ground it is no mirror's business
	for box: AABB in map_node.get_meta("desiri_wet"):
		var to := Vector2(maxf(maxf(box.position.x - at.x, at.x - box.end.x), 0), maxf(maxf(box.position.z - at.z, at.z - box.end.z), 0))
		far = minf(far, to.length())
	water.set_shader_parameter("cart_pos", at + Vector3(0, 1.4, 0))
	water.set_shader_parameter("cart_on", 1.0 - smoothstep(1.0, 4.0, far))


static func _water(map_data: Variant) -> ShaderMaterial:
	var feet: Array[Rect2] = []
	for item: Dictionary in map_data.solid_items():
		var b: AABB = item.box
		if item.kind != "floor" and b.position.y < 0.05 and b.end.y > 0.05:
			feet.append(Rect2(b.position.x, b.position.z, b.size.x, b.size.z))
	var bounds: AABB = map_data.BOUNDS
	var water := DesiriLook.water(Rect2(bounds.position.x - 4, bounds.position.z - 4, bounds.size.x + 8, bounds.size.z + 8), feet)
	for key: String in DesiriLook.MAP_WATER:
		water.set_shader_parameter(key, DesiriLook.MAP_WATER[key])
	return water


## `cart` is the node running map/cart.gd: its amber parts become brass, its dark parts iron,
## and it gets the one amber light.
static func cart(cart_node: Node3D) -> void:
	for mi: MeshInstance3D in cart_node.find_children("*", "MeshInstance3D", true, false):
		var m := mi.material_override as BaseMaterial3D
		if m:
			mi.material_override = DesiriLook.mat("cart_brass" if m.albedo_color.s > 0.5 else "cart_iron")
	# a lit seam down each side so it still reads as the glowing thing
	for x: float in [-1.0, 1.0]:
		var strip := MeshInstance3D.new()
		var shape := BoxMesh.new()
		shape.size = Vector3(0.04, 0.1, 3.6)
		strip.mesh = shape
		strip.material_override = DesiriLook.mat("cart_glow")
		strip.position = Vector3(x * 1.82, 0.95, 0)
		cart_node.add_child(strip)
	var light := DesiriLook.cart_light()
	light.position = Vector3(0, 3.0, 0.6)
	light.omni_range = 10.0
	cart_node.add_child(light)
