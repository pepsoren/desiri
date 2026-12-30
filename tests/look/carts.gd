extends Node3D
## Pictures of a cart standing on its way in the real map: a cart's look is judged where it is played.
##   tests/motion/window.sh 90 <log> res://tests/look/carts.tscn -- --map=ring --out=<folder> "--models=now;<a.glb>" "--shots=route,part,side,away,up;..."
## Every model at every shot. The cart stands `part` (0 to 1) of the way along that route; the eye is `away` metres off,
## `side` degrees round from its front, `up` above the ground. part -1: on the point.
const Settings := preload("res://ui/settings.gd")
const Apply := preload("res://ui/apply.gd")
const TerrainMap := preload("res://map/terrain_map.gd")
const Scenery := preload("res://desiri_look/scenery.gd")
const Look := preload("res://desiri_look/look.gd")
const CITY := preload("res://map/map.tscn")
const CART := preload("res://map/cart.tscn")

var args := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1]
	MapData.use(args.map)
	var settings := Settings.new()
	settings.keep = false
	settings.load_file()
	var apply := Apply.new()
	apply.settings = settings
	add_child(apply)
	var map: Node3D
	if MapData.key == "city":
		map = CITY.instantiate()
	else:
		map = TerrainMap.new()
		map.terrain = MapData.ground(MapData.key)
	map.name = "Map"
	map.doors_open = true
	add_child(map)
	apply.all()
	var camera := Camera3D.new()
	camera.fov = Apply.vertical(settings.view)
	add_child(camera)
	camera.make_current()
	DirAccess.make_dir_recursive_absolute(args.out)
	for model: String in str(args.models).split(";", false):
		var cart := CART.instantiate() if model == "now" else _model(model)
		add_child(cart)
		var n := 0
		for shot in str(args.shots).split(";", false):
			var v := shot.split_floats(",")
			var pose := Transform3D(Basis.looking_at(Vector3.LEFT), Vector3(0, MapData.point_y(), 0))
			if v[1] >= 0.0:
				var way := MapData.route_path(0, int(v[0]))
				pose = MapData.cart_pose(way, MapData.path_length(way) * v[1])
			cart.global_transform = pose
			var out := (pose.basis * Vector3.FORWARD).rotated(Vector3.UP, deg_to_rad(v[2]))
			camera.global_position = pose.origin + Vector3(out.x, 0, out.z).normalized() * v[3] + Vector3.UP * v[4]
			camera.look_at(pose.origin + Vector3.UP * 1.2)
			for i in 24:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_jpg("%s/%s_%d.jpg" % [args.out, model.get_file().get_basename(), n], 0.92)
			n += 1
		cart.queue_free()
	get_tree().quit()


static func _model(path: String) -> Node3D:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_file(path, state)
	var root: Node3D = doc.generate_scene(state)
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var kind := str(mi.name).get_slice("_", mi.name.get_slice_count("_") - 1)
		var m: ShaderMaterial
		if kind == "glow":
			m = Look.make("glow", {"glow": Color.WHITE, "energy": 3.0})
		else:
			m = Look.make("surface", {"base": Color.WHITE, "paint": 1.6, "joints": 0.0, "patch_scale": 0.35, "edge_jitter": 0.06, "shade": Color("8b9496"),
				"shade_energy": 0.8, "patch_amount": 0.10, "blot": 0.08, "fog_scale": 0.55, "glint": 1.0 if kind == "metal" else 0.0})
		mi.set_surface_override_material(0, m)
		mi.layers = Scenery.NO_OWN_SHADOW
	var l := Look.cart_light()
	l.position = Vector3(0, 3.7, 0.3)
	l.omni_range = 11.0
	l.light_energy = 7.5
	l.shadow_caster_mask = 0xFFFFFFFF ^ Scenery.NO_OWN_SHADOW
	root.add_child(l)
	return root
