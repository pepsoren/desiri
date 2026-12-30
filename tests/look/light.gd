extends Node3D
## How a map is lit: the same places every time, with people standing in sun and in shade, and what each costs the card.
##   tests/motion/window.sh 60 <log> --audio-driver Dummy res://tests/look/light.tscn -- --map=city|hill --out=<folder> [--only=a,b] [--wide=1600] [--shadows=off|low] [--empty=yes: nobody, no cart, no blimps]
const Terrain := preload("res://map/terrain_map.gd")
const Look := preload("res://desiri_look/look.gd")
const Film := preload("res://tests/motion/film.gd")
const VIEWS := { # eye, looking at, field of view, then who stands where: [hero, feet x, z, turn, ours]
	"city": {
		"hall": [Vector3(-13.6, 1.75, 1.2), Vector3(4, 1.6, -2.5), 75, [["sella", -7.5, -0.5, 40, true], ["merjensy", -6.0, 3.6, 70, false]]],
		"street": [Vector3(-19.6, 1.75, 17.5), Vector3(-17.6, 1.9, -6), 75, [["reva", -19.4, 11.5, 10, false], ["azza", -16.8, 9.0, -20, true]]],
		"arcade": [Vector3(-60.5, 1.75, 1.6), Vector3(-25, 1.7, -0.6), 75, [["moda", -54.5, 2.6, 80, false], ["ines", -52.0, -2.0, 100, true]]],
		"canal": [Vector3(-60, 1.75, -18.4), Vector3(-25, 1.7, -20.4), 75, [["koshen", -54.5, -18.0, 90, false]]],
		"roofs": [Vector3(-53.5, 4.9, 23.5), Vector3(-26, 3.2, 12.5), 75, []],
		"sunward": [Vector3(56, 1.75, -1.6), Vector3(25, 3.4, 5.0), 75, [["sunday", 49.5, 0.4, -90, false], ["sella", 50.5, -2.6, -100, true]]],
		"shade": [Vector3(70, 1.75, -20.5), Vector3(69.0, 1.6, -8.0), 75, [["koshen", 69.0, -14.5, 170, false], ["reva", 70.6, -13.0, 170, false]]],
		"room": [Vector3(-52, 1.7, -7.2), Vector3(-44, 1.3, -10.5), 75, [["morra", -47.6, -9.2, 110, false]]],
	},
	"ring": {
		"gate": [Vector3(-74.0, 2.05, -2.0), Vector3(-52.0, 2.4, -7.0), 72, [["sunday", -66.0, -3.0, 0, false]]],
		"terrace": [Vector3(-41.0, 4.9, -22.0), Vector3(-10.0, 2.6, -30.0), 72, []],
		"middle": [Vector3(-9.0, 2.05, -5.0), Vector3(6.0, 2.4, 3.0), 72, [["sella", -5.6, -5.4, 45, true]]],
		"basin": [Vector3(-14.0, -0.6, -11.0), Vector3(2.0, 1.0, 12.0), 72, []],
		"road": [Vector3(-27.0, 2.05, -3.0), Vector3(-17.0, 2.4, -24.0), 72, []],
		"station": [Vector3(-43.0, 0.8, 26.4), Vector3(-55.0, -0.6, 12.0), 72, []],
		"tracks": [Vector3(-40.0, -0.3, 18.0), Vector3(-60.0, 0.4, 16.0), 72, []],
		"alley": [Vector3(-34.0, 2.05, 6.0), Vector3(-52.0, 2.6, 1.0), 72, []],
	},
	"valla": {
		"gate": [Vector3(-77.0, 3.15, 3.0), Vector3(-60.0, 3.6, 12.0), 74, [["sunday", -68.0, 6.4, 0, false]]],
		"bridge": [Vector3(-51.0, 4.25, 15.0), Vector3(-34.0, 3.2, -10.0), 74, []],
		"gorge": [Vector3(-39.0, -0.65, 11.0), Vector3(-50.0, 1.2, -14.0), 74, []],
		"cones": [Vector3(-49.0, -0.65, -14.5), Vector3(-57.0, 1.4, -28.0), 74, []],
		"trees": [Vector3(-27.0, 1.65, -12.5), Vector3(-22.0, 2.2, -28.0), 74, []],
		"middle": [Vector3(-13.0, 1.65, -8.5), Vector3(6.0, 3.6, 4.0), 74, [["sella", -6.0, -6.0, 45, true]]],
		"village": [Vector3(-21.0, -0.65, 18.0), Vector3(-29.0, 1.6, 31.0), 74, []],
		"garden": [Vector3(-47.5, 4.25, 18.0), Vector3(-57.0, 4.4, 27.0), 74, []],
	},
	"hill": {
		"gate": [Vector3(-69.6, -6.4, 11.5), Vector3(-63.5, 0.5, -14.0), 58, [["sunday", -66.6, 5.4, 20, false]]],
		"street": [Vector3(-57.5, -4.1, -20.5), Vector3(-34.0, 0.0, -30.0), 58, [["reva", -52.0, -23.6, 100, false], ["azza", -50.5, -21.4, 80, true]]],
		"top": [Vector3(-12.0, 3.9, -11.5), Vector3(1.0, 2.8, 1.0), 62, [["sella", -7.6, -8.4, 45, true], ["merjensy", -5.2, -4.2, 60, false]]],
		"gorge": [Vector3(-45.0, -6.4, 19.2), Vector3(-17.0, 1.5, 8.5), 60, [["ines", -39.6, 17.8, 100, true], ["koshen", -37.4, 15.0, 90, false]]],
		"quarry": [Vector3(-53.4, -6.5, 29.6), Vector3(-57.0, -3.6, 10.0), 64, [["moda", -54.8, 23.0, 0, false]]],
		"sunward": [Vector3(-10.5, 2.0, 7.5), Vector3(-22.0, 3.6, -16.0), 64, [["morra", -13.2, 1.6, 180, false]]],
		"cellar": [Vector3(-41.4, -4.6, -20.1), Vector3(-35.0, -5.2, -25.5), 65, [["morra", -38.4, -22.4, 60, false]]],
	},
}
var args := {}
var people: Array[Node3D] = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1]
	DirAccess.make_dir_recursive_absolute(args.out)
	MapData.use(args.map)
	var view := SubViewport.new()
	var wide := int(args.get("wide", "1600"))
	view.size = Vector2i(wide, wide * 9 / 16)
	view.msaa_3d = Viewport.MSAA_4X
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	get_viewport().disable_3d = true
	var map: Node3D = load("res://map/map.tscn").instantiate() if args.map == "city" else Terrain.new()
	if args.map != "city":
		map.terrain = MapData.ground(args.map)
	view.add_child(map)
	map.doors_open = true
	var cart: Node3D = load("res://map/cart.tscn").instantiate()
	view.add_child(cart)
	cart.transform = Transform3D(Basis.looking_at(Vector3.LEFT), Vector3(0, MapData.point_y(), 0))
	if args.has("empty"):
		cart.hide()
		for b in view.find_children("Blimps", "", true, false):
			b.queue_free()
	var cam := Camera3D.new()
	cam.far = 1200
	view.add_child(cam)
	cam.current = true
	for i in 4:
		await get_tree().physics_frame
	if args.has("shadows"): # as ui/apply.gd does it when the settings change
		var chosen := preload("res://ui/apply.gd").new()
		chosen.settings = preload("res://ui/settings.gd").new()
		chosen.settings.shadows = args.shadows
		for light: Node in view.find_children("*", "Light3D", true, false):
			chosen._light(light)
		chosen.free()
	var space := view.world_3d.direct_space_state if view.world_3d else map.get_world_3d().direct_space_state
	RenderingServer.viewport_set_measure_render_time(view.get_viewport_rid(), true)
	var only: PackedStringArray = args.get("only", "").split(",", false)
	var views: Dictionary = VIEWS[args.map]
	if args.has("free"): # --free=x,y,z,yaw,pitch;... : on foot, anywhere; 72 degrees wide, eyes at y
		views = {}
		for one: String in args.free.split(";"):
			var f := one.split_floats(",")
			var eye := Vector3(f[0], f[1], f[2])
			views["free%02d" % views.size()] = [eye, eye + Vector3(0, 0, -1).rotated(Vector3.RIGHT, deg_to_rad(f[4])).rotated(Vector3.UP, deg_to_rad(f[3])), 72, []]
	for n: String in views:
		if only.size() and not n in only:
			continue
		var v: Array = views[n]
		cam.fov = v[2]
		cam.look_at_from_position(v[0], v[1])
		for who: Array in ([] if args.has("empty") else v[3]):
			await _stand(view, space, who, v[0].y)
		var ms := 0.0
		for i in 40:
			await RenderingServer.frame_post_draw
			ms += RenderingServer.viewport_get_measured_render_time_gpu(view.get_viewport_rid()) / 25.0 if i >= 15 else 0.0
		view.get_texture().get_image().save_png("%s/%s_%s.png" % [args.out, args.map, n])
		print("%s %s: %.2f ms on the card" % [args.map, n, ms])
		for p in people:
			p.queue_free()
		people.clear()
	get_tree().quit()


func _stand(view: SubViewport, space: PhysicsDirectSpaceState3D, who: Array, eye: float) -> void:
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(who[1], eye + 0.4, who[2]), Vector3(who[1], eye - 9.0, who[2]), 1))
	var hero: RefCounted = load("res://heroes/%s.gd" % who[0]).make()
	hero.ready(0)
	var p := Film.Stub.new()
	p.hero = hero
	p.friendly = who[4]
	p.view = Node3D.new()
	p.add_child(p.view)
	p.view.add_child(p.head)
	p.head.position.y = hero.eye
	view.add_child(p)
	p.position = hit.get("position", Vector3(who[1], eye - 1.7, who[2]))
	p.rotation_degrees.y = who[3]
	var body: Node3D = load("res://heroes/%s_body.gd" % who[0]).new()
	body.player = p
	p.view.add_child(body)
	if body.has_method("set_rim"):
		body.set_rim(Look.rim(who[4]))
	people.append(p)
	for i in 30:
		body.show_act(-1, 0, 0.0, 1.0 / 60.0)
		await get_tree().process_frame
