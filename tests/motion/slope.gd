extends Node3D
## Pictures of a hero walking along a line on a real map, from the side: do the legs go with the ground?
##   tests/motion/window.sh 60 <log> --audio-driver Dummy res://tests/motion/slope.tscn -- --map=hill --hero=bali --a=10,-18 --b=14,-30 --out=<file.png> [--side=1] [--speed=6.6] [--every=4] [--from=20]
const Terrain := preload("res://map/terrain_map.gd")
const Film := preload("res://tests/motion/film.gd")
const Figure := preload("res://desiri_look/figure.gd")
const COLS := 8
const ROWS := 2
const SIZE := Vector2i(300, 380)
var args := {}


func _ready() -> void:
	for x in OS.get_cmdline_user_args():
		var kv := x.trim_prefix("--").split("=")
		args[kv[0]] = kv[1]
	MapData.use(args.map)
	var view := SubViewport.new()
	view.size = SIZE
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
	var cam := Camera3D.new()
	cam.fov = 38
	view.add_child(cam)
	cam.current = true
	for i in 6:
		await get_tree().physics_frame
	set_physics_process(false)
	var a := _flat(args.a)
	var b := _flat(args.b)
	var way := (b - a).normalized()
	var speed := float(args.get("speed", "6.6"))
	var stub := Film.Stub.new()
	view.add_child(stub)
	var who: Node3D = Figure.make(args.hero)
	who.player = stub
	who.top_level = true
	view.add_child(who)
	var space := view.find_world_3d().direct_space_state
	var at := a
	at.y = _ground(space, Vector3(a.x, float(args.get("y", "3")), a.z))
	var sheet := Image.create(SIZE.x * COLS, SIZE.y * ROWS, false, Image.FORMAT_RGB8)
	var every := int(args.get("every", "4"))
	var from := int(args.get("from", "20"))
	var side := way.cross(Vector3.UP) * float(args.get("side", "1"))
	for tick in from + every * COLS * ROWS:
		var next := at + way * speed / 60.0
		next.y = move_toward(at.y, _ground(space, Vector3(next.x, at.y + 0.6, next.z)), 0.25)
		stub.velocity = (next - at) * 60.0
		at = next
		who.global_transform = Transform3D(Basis(Vector3.UP, atan2(-way.x, -way.z)), at)
		stub.global_position = at
		who.mover.fresh()
		cam.look_at_from_position(at + side * 3.6 + Vector3(0, 1.0, 0), at + Vector3(0, 0.75, 0))
		who.mover.step(0.0, 1.0 / 60.0)
		var n := tick - from
		if n >= 0 and n % every == 0:
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var image := view.get_texture().get_image()
			image.convert(Image.FORMAT_RGB8)
			var k := n / every
			sheet.blit_rect(image, Rect2i(Vector2i.ZERO, SIZE), Vector2i(k % COLS, k / COLS) * SIZE)
	sheet.save_png(args.out)
	print("written ", args.out, " to ", at)
	get_tree().quit()


func _flat(t: String) -> Vector3:
	var p := t.split(",")
	return Vector3(float(p[0]), 0, float(p[1]))


## Where the feet of a round body are over this ground: a little off it where it is steep.
func _ground(space: PhysicsDirectSpaceState3D, from: Vector3) -> float:
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 14.0, 1))
	return hit.position.y + 0.4 * (1.0 / maxf(0.7, hit.normal.y) - 1.0) if hit else from.y
