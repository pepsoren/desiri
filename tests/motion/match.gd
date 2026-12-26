extends Node
## A real, hosted bot match, looked at closely. Needs a window:
##   tests/motion/window.sh 90 <log> --fixed-fps 60 res://tests/motion/match.tscn -- --out=<folder> --who=ines,koshen [--own] [--seconds=6] [--after=8]
##     films each of them in turn as 30 pictures a second, 1920x1080; with --own through the eyes of the first
##   tests/motion/window.sh 60 <log> res://tests/motion/match.tscn -- --smooth [--fps=144]
##     draws 144 pictures a second and counts those in which someone who moves stood still

const MAIN := preload("res://main/main.tscn")
const Brain := preload("res://bots/brain.gd")

var main: Node3D
var screen: SubViewport
var opts := {"seconds": "6", "after": "8", "who": "sunday", "fps": "144", "port": "8802"}
var brain: RefCounted
var camera := Camera3D.new()
var stars: Array = []
var _on := false
var _t := 0.0
var _shot := 0
var _at := Vector3.INF
var _frame := 0


func _ready() -> void:
	process_priority = 1000 # after everybody has been drawn where they are
	for a in OS.get_cmdline_user_args():
		opts[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1) if "=" in a else "1"
	seed(int(opts.get("seed", "7")))
	screen = SubViewport.new()
	screen.size = Vector2i(1920, 1080)
	screen.msaa_3d = Viewport.MSAA_4X
	screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(screen)
	Session._root.reparent(screen)
	AudioServer.set_bus_mute(0, true)
	main = MAIN.instantiate()
	var who: PackedStringArray = opts.who.split(",")
	var mine: String = who[0] if opts.has("own") or opts.has("smooth") else "ines"
	main.options = {"map": opts.get("map", "city"), "scripted": "1", "name": "You", "hero": mine, "test": "1", "skip-vote": "1"}
	screen.add_child(main)
	await get_tree().create_timer(1.0).timeout
	main.ui.play(int(opts.port))
	while not Session.local or not Session.server:
		await get_tree().process_frame
	brain = Brain.new()
	brain.nav = main.game.bots.nav
	brain.others = func() -> Array: return Session.players.values()
	Session.local_brain = func(p: Node, c: RefCounted) -> void:
		if not main.game.bots.brains.has(p.id):
			brain.goal = p.global_position
			main.game.bots.brains[p.id] = brain
		brain.think(p, c)
	Session.local.brain = Session.local_brain # they are here already
	await get_tree().create_timer(float(opts.after)).timeout
	if opts.has("smooth"):
		_smooth()
		return
	if opts.has("cost"):
		_cost()
		return
	DirAccess.make_dir_recursive_absolute(opts.out)
	if not opts.has("own"):
		screen.add_child(camera)
		camera.fov = 48
		main.ui.hide()
	for key in who:
		var star := _find(key)
		if not star and not opts.has("own"):
			print("nobody plays ", key)
			continue
		stars = [star]
		_shot = 0
		_at = Vector3.INF
		_t = 0.0
		opts.name = key
		_on = true
		while _on:
			await get_tree().process_frame
	Session.leave()
	get_tree().quit()


## What a picture costs in a running match: the card, drawing on the processor, and everything else.
func _cost() -> void:
	var view := screen.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	var gpu: Array[float] = []
	var cpu: Array[float] = []
	var frame: Array[float] = []
	var end := Time.get_ticks_msec() + int(float(opts.seconds) * 1000)
	var last := Time.get_ticks_usec()
	while Time.get_ticks_msec() < end:
		await RenderingServer.frame_post_draw
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(view))
		cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(view) + RenderingServer.get_frame_setup_time_cpu())
		frame.append((Time.get_ticks_usec() - last) / 1000.0)
		last = Time.get_ticks_usec()
	for row: Array in [["card", gpu], ["drawing", cpu], ["whole frame", frame]]:
		row[1].sort()
		var n: int = row[1].size()
		print("%s: half under %.1f ms, 99 of 100 under %.1f, worst %.1f (%d frames)" % [row[0], row[1][n / 2], row[1][n * 99 / 100], row[1][-1], n])
	Session.leave()
	get_tree().quit()


## Someone else with this hero, nearest to the other crew: there is most to see.
func _find(key: String) -> Node:
	var best: Node = null
	var near := INF
	for p: Node in Session.players.values():
		if p.is_local or p.hero.key != key or not p.alive:
			continue
		for q: Node in Session.players.values():
			var d: float = p.global_position.distance_to(q.global_position)
			if q.crew != p.crew and q.alive and d < near:
				near = d
				best = p
		if best == null:
			best = p
	return best


func _process(dt: float) -> void:
	if not _on:
		return
	_frame += 1
	_t += dt
	if not opts.has("own"):
		_follow(stars[0], dt)
	if _frame % 2 == 0:
		_save()
	if _t > float(opts.seconds):
		_on = false


func _save() -> void:
	var path: String = opts.out.path_join("%s%s-%04d.jpg" % ["own-" if opts.has("own") else "", opts.name, _shot])
	_shot += 1
	await RenderingServer.frame_post_draw
	screen.get_texture().get_image().save_jpg(path, 0.92)


## From where there is a clear view of them, never closer than two and a half metres.
const SIDES := [2.3, -2.3, 1.5, -1.5, 3.0, 0.7, -0.7]
var _side := 0


func _follow(p: Node, dt: float) -> void:
	var mid: Vector3 = p.view.global_position + Vector3(0, p.hero.body_height * 0.5, 0)
	var first := _at == Vector3.INF
	_at = mid if first else _at.lerp(mid, 1.0 - exp(-9.0 * dt))
	var want := _spot(p, _side)
	if want == Vector3.INF:
		for i in SIDES.size():
			want = _spot(p, i)
			if want != Vector3.INF:
				_side = i
				break
	if want == Vector3.INF:
		want = camera.global_position
	camera.global_position = want if first else camera.global_position.lerp(want, 1.0 - exp(-2.6 * dt))
	var off := camera.global_position - _at
	if off.length() < 2.5:
		camera.global_position = _at + off.normalized() * 2.5
	var wall := screen.find_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(_at, camera.global_position, 1))
	if wall: # cut to where they can be seen
		camera.global_position = want if want != camera.global_position else wall.position.lerp(_at, 0.1)
	camera.look_at(_at)
	camera.current = true


func _spot(p: Node, side: int) -> Vector3:
	var turn: float = p.view.rotation.y + SIDES[side] + 0.3 * sin(_t * 0.6)
	var want := _at + Basis(Vector3.UP, turn) * Vector3(0, 0.9, 5.2)
	var hit := screen.find_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(_at, want, 1))
	if not hit:
		return want
	var room: float = _at.distance_to(hit.position) - 0.3
	return _at.lerp(want, room / _at.distance_to(want)) if room > 3.2 else Vector3.INF


## Everybody's place and hand, frame by frame. A picture in which a runner has not moved is a stutter.
func _smooth() -> void:
	Engine.max_fps = int(opts.fps)
	var was := {}
	var out := {}
	var lengths: Array[float] = []
	var last := Time.get_ticks_usec()
	for i in 60 + int(float(opts.fps) * 12.0):
		await get_tree().process_frame
		await RenderingServer.frame_pre_draw
		var now := Time.get_ticks_usec()
		var dt := (now - last) / 1e6
		last = now
		if i < 60:
			continue
		lengths.append(dt)
		for p: Node in Session.players.values():
			var look: Node = p.look_node()
			var body: Node = look.get("_body") if look else null
			if not body or not body.get("figure") or not p.alive:
				was.erase(p.id)
				continue
			var hand: Vector3 = body.figure.mark("handR").global_position
			var eye: Node3D = p.head if p.is_local else p.view
			var place := eye.global_position
			var of_eye: Vector3 = eye.global_transform.affine_inverse() * hand
			if was.has(p.id):
				var w: Array = was[p.id]
				var speed: float = place.distance_to(w[0]) / dt
				var kind := "own" if p.is_local else "others"
				if not out.has(kind):
					out[kind] = [0, 0, 0, 0, 0]
				if speed > 4.0 or w[3] > 4.0: # running now, or in the picture before
					out[kind][0] += 1
					out[kind][1] += int(place.distance_to(w[0]) < 0.0004)
					if not p.is_local and body.figure.mover.waits(): # far off or behind the eyes, on purpose
						out[kind][4] += 1
					else:
						out[kind][3] += 1
						out[kind][2] += int(of_eye.distance_to(w[1]) < 0.00002)
				w[3] = speed
				w[0] = place
				w[1] = of_eye
			else:
				was[p.id] = [place, of_eye, 0, 0.0]
	lengths.sort()
	print("SMOOTH %d pictures, %.0f a second in the middle, longest %.1f ms" % [lengths.size(), 1.0 / lengths[lengths.size() / 2], lengths[-1] * 1000.0])
	for kind: String in out:
		print("SMOOTH %s: %d pictures of someone running, %d with the body standing still, %d of %d with the arms standing still; %d left out, far off or behind the eyes" % [kind, out[kind][0], out[kind][1], out[kind][2], out[kind][3], out[kind][4]])
	Session.leave()
	get_tree().quit()
