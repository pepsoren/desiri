extends SceneTree
## One sheet of the hands in a hero's own view, at the moments that matter: quick, for posing them. Needs a window:
##   tests/motion/window.sh 40 <log> --script res://tests/motion/hands.gd -- <out.jpg> <hero> [fov=70] [size=640x360] [cols=4] [move:seconds,move:seconds]
## A move is one of film.gd's. Nothing is drawn between the moments, so a sheet takes a few seconds.

const Film := preload("res://tests/motion/film.gd")
const DT := 1.0 / 60.0

var film: Film


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	await process_frame
	var key := args[1]
	var opts := {"fov": "70", "size": "640x360", "cols": "4", "pitch": "0"}
	var asked := "idle:0.1,idle:1.2,run:0.5,run:0.7,weapon:0.05,weapon:0.1,weapon:0.17,weapon:0.35,alt:0.15,alt:0.42,alt:0.55,alt:0.75,one:0.13,one:0.25,one:0.45,one:0.65,ult:0.35,ult:0.8,ult:1.1,ult:1.8"
	for a in args.slice(2):
		if "=" in a:
			opts[a.get_slice("=", 0)] = a.get_slice("=", 1)
		else:
			asked = a
	var size := Vector2i(int(opts.size.get_slice("x", 0)), int(opts.size.get_slice("x", 1)))
	film = Film.new()
	var hero: RefCounted = load("res://heroes/%s.gd" % key).make()
	hero.ready(0)
	film._abilities(hero)
	var view := SubViewport.new()
	view.size = size
	view.msaa_3d = Viewport.MSAA_4X
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	var world := Node3D.new()
	view.add_child(world)
	var camera := Camera3D.new()
	camera.fov = float(opts.fov)
	view.add_child(camera)
	film._room(world, false)
	var shots: Array[Image] = []
	for shot in asked.split(","):
		var p := Film.Stub.new()
		p.is_local = true
		p.hero = hero
		p.view = Node3D.new()
		p.add_child(p.view)
		p.view.add_child(p.head)
		p.head.position.y = hero.eye
		p.head.rotation.x = float(opts.pitch)
		world.add_child(p)
		var body: Node3D = load("res://heroes/%s_body.gd" % key).new()
		body.player = p
		p.view.add_child(body)
		body.set_rim(load("res://desiri_look/look.gd").rim(true))
		var at := float(shot.get_slice(":", 1))
		var gone := 0.0
		for part: Array in [[1.0, {}]] + film.moves[shot.get_slice(":", 0)]:
			var how: Dictionary = part[1]
			var lead: bool = gone == 0.0 and part[0] == 1.0 and how.is_empty()
			for f in roundi(part[0] * 60.0):
				if not lead and gone >= at + 0.3: # film's moves wait 0.3 s before they begin
					break
				var want: Vector2 = how.get("move", Vector2.ZERO)
				p.velocity = p.velocity.move_toward(Vector3(want.x, 0, -want.y) * 7.0, 70.0 * DT)
				for state: String in ["out", "dashing", "rushing", "floating", "filling", "winding"]:
					if state in body:
						body.set(state, how.get(state, false))
				if key == "korda":
					Film.side_of_tape(body, how, f)
				if how.has("bumped") and f == 0:
					body.bump()
				body.show_act(how.get("slot", -1), how.get("phase", 0), f * DT, DT)
				if not lead:
					gone += DT
		camera.global_transform = p.head.global_transform
		view.render_target_update_mode = SubViewport.UPDATE_ONCE
		await process_frame
		await RenderingServer.frame_post_draw
		shots.append(view.get_texture().get_image())
		p.queue_free()
		await process_frame
	var cols := int(opts.cols)
	var sheet := Image.create(size.x * cols, size.y * ceili(shots.size() / float(cols)), false, shots[0].get_format())
	for i in shots.size():
		sheet.blit_rect(shots[i], Rect2i(Vector2i.ZERO, size), Vector2i(i % cols * size.x, i / cols * size.y))
	sheet.save_jpg(args[0], 0.92)
	print("saved ", args[0])
	film.free()
	quit()
