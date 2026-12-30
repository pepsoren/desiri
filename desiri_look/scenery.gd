extends RefCounted
## Puts the finished map over the grey one: the grey boxes stay for collision and throw the shadows, unseen.
## Not on a headless server.

const Look := preload("res://desiri_look/look.gd")
const Dress := preload("res://desiri_look/skin.gd")
const City := preload("res://map/city/look.gd")
const PIECES := {
	"cart": preload("res://art/cart.glb"), "door": preload("res://art/door.glb"), "lantern": preload("res://art/lantern.glb"),
	"tower_a": preload("res://art/tower_a.glb"), "tower_b": preload("res://art/tower_b.glb"),
	"arch": preload("res://art/arch.glb"), "cliff": preload("res://art/cliff.glb"),
	"cart_ring": preload("res://art/cart_ring.glb"), "cart_valla": preload("res://art/cart_valla.glb"),
}
## The carts that belong to one map (the wagon stuck out there); every other map has the wagon. All are as big
## as sim/cart.gd says. Made by work/env/build/carts.py. shade: the colour of their dark side; lamps: where their light hangs in a glow.
const CARTS := {
	"ring": {"piece": "cart_ring", "shade": Color("8b9496"), "light": Vector3(0.2, 3.5, 0.4), "lamps": [Vector3(0.44, 1.92, 0.42)]},
	"valla": {"piece": "cart_valla", "shade": Color("94857a"), "light": Vector3(0, 3.6, 0), "lamps": [Vector3(0.90, 1.78, -1.90), Vector3(-0.90, 1.78, 1.96)]},
}
const CART_HALO := 1.5
const HIDDEN := ["floor", "raised", "ramp", "point", "wall", "block", "pillar", "cover", "roof", "inner", "parapet",
	"screen", "prop", "tiles", "coping", "tower", "rib"]
const NO_OWN_SHADOW := 2 # render layer of what must not shade its own light
const TRAIL_LIT := Color("d8fff2")
## Beyond the outer walls: [model, x, z, turn, scale, air in front]. The other side is the same turned half round, as the map is.
const FAR := [["tower_a", -24.0, -56.0, 8.0, 1.5, 0.48], ["tower_b", 16.0, -62.0, -12.0, 1.4, 0.52],
	["tower_b", -62.0, -60.0, 20.0, 1.3, 0.52], ["tower_a", 54.0, -58.0, 186.0, 1.4, 0.50],
	["arch", -43.0, -42.0, 4.0, 1.4, 0.46], ["arch", 34.0, -43.0, -6.0, 1.4, 0.46],
	["tower_a", -130.0, -34.0, 84.0, 3.0, 0.48], ["tower_b", -128.0, 33.0, 97.0, 2.7, 0.46], ["arch", -122.0, 1.0, 90.0, 2.5, 0.52],
	["tower_a", -190.0, -14.0, 70.0, 2.6, 0.76], ["tower_b", -196.0, 12.0, 40.0, 2.2, 0.78],
	["cliff", -10.0, -104.0, 0.0, 2.3, 0.76], ["cliff", -86.0, -98.0, 170.0, 2.4, 0.76], ["cliff", 66.0, -106.0, 12.0, 2.3, 0.78],
	["cliff", -176.0, 52.0, 84.0, 3.0, 0.74], ["cliff", -178.0, -54.0, 74.0, 3.2, 0.74]]

static var _paints := {}
static var _map: Node3D


## `map` runs map/map.gd and is in the tree.
static func dress(map: Node3D) -> void:
	_map = map
	var old: Dictionary = map.get("_materials")
	var kind_of := {}
	for k: String in old:
		kind_of[old[k]] = k
	var caster := Look.make("caster", {})
	var grey: Array = map.find_children("*", "MeshInstance3D", true, false)
	for mi: MeshInstance3D in grey:
		var kind: String = kind_of.get(mi.material_override, "")
		mi.set_meta("kind", kind)
		if kind in HIDDEN:
			mi.material_override = caster
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	Dress.map(map, MapData)
	for mi: MeshInstance3D in grey:
		if mi.get_meta("kind") in ["amber", "post", "room_floor"]:
			mi.visible = false
	old["trail"] = Look.mat("trail") # map.gd hands these out later
	(map.get("_glow") as StandardMaterial3D).albedo_color = TRAIL_LIT
	for light: OmniLight3D in map.find_children("*", "OmniLight3D", true, false):
		if light.get_parent() != map:
			light.light_color = TRAIL_LIT # over the marked door
	City.dress(map)
	map.add_child(_ruins())
	_tunnel_doors(map)
	_gates(map)
	_room_lamps(map)


## A modelled piece in the game's look. `air`: far ruins, this much air in front of them.
static func piece(name: String, air := 0.0) -> Node3D:
	var root: Node3D = PIECES[name].instantiate()
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			mi.set_surface_override_material(s, _paint(name, mi.mesh.surface_get_material(s).resource_name, air))
		if name.begins_with("cart") or name == "lantern":
			mi.layers = NO_OWN_SHADOW
		if air > 0.0:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


static func _paint(name: String, kind: String, air: float) -> ShaderMaterial:
	var key := [name, kind, air]
	if _paints.has(key):
		return _paints[key]
	var m: ShaderMaterial
	if kind == "glow":
		m = Look.make("glow", {"glow": Color.WHITE, "energy": 3.0})
	else:
		var p := {"base": Color.WHITE, "paint": 1.6, "joints": 0.0, "patch_scale": 0.35, "edge_jitter": 0.06}
		if name.begins_with("cart"):
			p.merge({"shade": CARTS[name.trim_prefix("cart_")].shade if name != "cart" else Color("a08070"), "shade_energy": 0.8, "patch_amount": 0.10, "blot": 0.08, "fog_scale": 0.55, "glint": 1.0 if kind == "metal" else 0.0})
		elif name == "door":
			p.merge({"shade": Look.MAP_SHADE, "shade_energy": Look.MAP_SHADE_ENERGY, "patch_amount": 0.18, "blot": 0.14, "fog_scale": 1.0})
		else:
			p.merge({"shade": Look.MAP_SHADE, "shade_energy": 0.8, "patch_amount": 0.10, "blot": 0.10, "patch_scale": 0.05, "fog_scale": 0.94 if name == "cliff" else 0.86}, true)
		if air > 0.0:
			p.fog_fixed = air
			p.base = Color(0.60, 0.72, 0.76)
		m = Look.make("surface", p)
	_paints[key] = m
	return m


static func _ruins() -> Node3D:
	var root := Node3D.new()
	root.name = "Ruins"
	for half in 2:
		var side := Node3D.new()
		side.rotation.y = PI * half
		root.add_child(side)
		for f: Array in FAR:
			var t := piece(f[0], f[5])
			t.position = Vector3(f[1], -1.0, f[2])
			t.rotation_degrees.y = f[3]
			t.scale = Vector3.ONE * f[4]
			side.add_child(t)
	return root


## A heavy red door in every tunnel doorway; viewer() shows it to those it stops.
static func _tunnel_doors(map: Node3D) -> void:
	var leaves: Array[Node3D] = []
	for pane: MeshInstance3D in map.get("_panes"):
		var size := (pane.mesh as BoxMesh).size
		var leaf := piece("door")
		leaf.position = Vector3(pane.position.x, 0, pane.position.z)
		leaf.rotation.y = 0.0 if size.x > size.z else PI / 2
		leaf.scale.x = maxf(size.x, size.z) / 2.0
		map.add_child(leaf)
		leaves.append(leaf)
	map.set_meta("leaves", leaves)


## After map.gd's set_viewer: shut ones get the red door, open ones keep the pane.
static func viewer(map: Node3D) -> void:
	var leaves: Array = map.get_meta("leaves", [])
	for i in leaves.size():
		var band: MeshInstance3D = map.get("_bands")[i]
		leaves[i].visible = band.visible
		map.get("_panes")[i].visible = not band.visible
		band.visible = false


## The two gates of each yard: the same doors, two leaves wide. They go when the round starts.
static func _gates(map: Node3D) -> void:
	var bodies: Array = map.get("_doors")
	var list := MapData.doors()
	for i in list.size():
		var box: AABB = list[i].box
		for mesh in bodies[i].find_children("*", "MeshInstance3D", true, false):
			mesh.visible = false
		var along := 0 if box.size.x > box.size.z else 2
		for k in 2:
			var leaf := piece("door")
			var at := box.get_center()
			at.y = 0
			at[along] += (k - 0.5) * box.size[along] / 2.0
			leaf.position = at
			leaf.rotation.y = 0.0 if along == 0 else PI / 2
			leaf.scale = Vector3(box.size[along] / 4.0, box.size.y / MapData.ROOM_DOOR_H, 1)
			bodies[i].add_child(leaf)


## A cold lantern where each light of the hidden rooms hangs.
static func _room_lamps(map: Node3D) -> void:
	for l in map.get_children():
		if l is OmniLight3D and l.omni_range == 9.0:
			var high: bool = l.position.x * l.position.z > 0
			l.light_energy = 3.4
			l.light_color = Look.LAMP_LIGHT
			l.omni_attenuation = 1.7
			l.shadow_caster_mask = 0xFFFFFFFF ^ NO_OWN_SHADOW
			var m := piece("lantern")
			m.position = l.position + Vector3(0, 0.1 if high else -0.14, 0)
			map.add_child(m)
			var halo := Look.halo()
			halo.position = m.position
			map.add_child(halo)
			l.position.y -= 0.25 if high else 0.45


# ---- the cart

## The model and its own light: high above it, and the cart throws no shadow in it, so the pool on the ground stays whole.
static func cart() -> Node3D:
	var own: Dictionary = CARTS.get(MapData.key, {})
	var root := piece(own.get("piece", "cart"))
	var l := Look.cart_light()
	l.position = own.get("light", Vector3(0, 3.7, 0.3))
	l.omni_range = 11.0
	l.light_energy = 7.5
	l.shadow_caster_mask = 0xFFFFFFFF ^ NO_OWN_SHADOW
	root.add_child(l)
	for at: Vector3 in own.get("lamps", []):
		var h := Look.halo(CART_HALO, Look.CART_COLOUR)
		h.position = at
		root.add_child(h)
	return root


## For its reflection in the water.
static func cart_moved(at: Vector3) -> void:
	if is_instance_valid(_map):
		Dress.cart_moved(_map, at)
