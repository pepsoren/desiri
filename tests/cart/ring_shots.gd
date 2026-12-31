extends "res://tests/main/shots.gd"
## The ring round the cart in the real game: on the flat, on the steepest slope and under a roof, from just
## inside, just outside and 25 m off, in every state; then what it costs the card. Needs a window:
##   tests/motion/window.sh 110 <log> --audio-driver Dummy res://tests/cart/ring_shots.tscn -- --height=1080 --map=ring --out=<folder>
## With --only=flat,far that spot and view only; --route=1 the other way home.

var out := ""
var way := -1
var only: PackedStringArray = []
var _frac := 0.0


func _init() -> void:
	where = OS.get_environment("MAP") if OS.get_environment("MAP") else "hill"


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.get_slice("=", 1) + "/"
		elif a.begins_with("--only="):
			only = a.get_slice("=", 1).split(",")
		elif a.begins_with("--route="):
			way = int(a.get_slice("=", 1))
	folder = out
	DirAccess.make_dir_recursive_absolute(out)
	await _wait(1.0)
	main.ui.play(8747)
	await _wait(2.0)
	var me: Player = Session.local
	var rules: RoundRules = main.game.rules
	main.ui.lock_hero(Built.find("sunday"))
	rules.debug_skip_vote()
	if way >= 0:
		rules.routes[me.crew] = way
	await _wait(1.0)
	for p: Player in Session.players.values():
		if p != me:
			p.brain = Callable() # they stand where they are put and hold fire
	var mine := _others(me.crew)
	var theirs := _others(1 - me.crew)
	var spots := _spots(me.crew, rules.routes[me.crew])
	for spot: String in spots:
		if only and spot not in only:
			continue
		_frac = spots[spot]
		var path := MapData.route_path(me.crew, rules.routes[me.crew])
		var s := _frac * MapData.path_length(path)
		for view: Array in [["far", 25.0, ["nobody", "ours", "theirs", "both"]], ["out", 6.3, ["nobody", "theirs", "both"]], ["in", 4.4, ["ours", "both"]],
				["edge", 3.3, ["ours", "both"]]]:
			if only and only.size() > 1 and view[0] not in only:
				continue
			for state: String in view[2]:
				rules.debug_set_cart(me.crew, _frac)
				await _wait(0.25)
				var cart: Vector3 = rules.cart_pos
				for p: Player in mine + theirs:
					_put(p, MapData.base_spawns(p.crew)[p.slot % 5], Vector3.ZERO)
				var along: Vector3 = -(Session.cart.at(main.game.now).basis.z)
				var side := Vector3(-along.z, 0, along.x).normalized()
				if state in ["ours", "both"] and view[0] not in ["in", "edge"]:
					_put(mine[0], _floor(cart + side * 3.2 + along * 1.0, cart), cart)
				if state in ["theirs", "both"]:
					_put(theirs[0], _floor(cart - side * 3.2 + along * 1.0, cart), cart)
				var at := _floor(MapData.path_point(path, maxf(s - view[1], 0.0)), cart)
				face = cart
				if view[0] == "far":
					at = _clear_view(path, s, cart)
					face = cart + Vector3(0, 0.6, 0)
				elif view[0] == "edge": # inside, turned to the line behind: what counts you
					face = _floor(cart + (at - cart).normalized() * 5.4, cart)
				_put(me, at, face)
				await _wait(0.45)
				await _save("%s_%s_%s_%s" % [where, spot, view[0], state])
	await _cost(me, rules)
	print("done")
	get_tree().quit()


## A place about 25 m off along the way from which the cart is in sight.
func _clear_view(path: PackedVector3Array, s: float, cart: Vector3) -> Vector3:
	var space: PhysicsDirectSpaceState3D = main.map.get_world_3d().direct_space_state
	for off: float in [25.0, -25.0, 22.0, -22.0, 19.0, -19.0, 16.0, -16.0, 13.0, -13.0]:
		for aside: float in [0.0, 2.0, -2.0]:
			var on := MapData.path_point(path, clampf(s - off, 0.0, MapData.path_length(path)))
			var along := MapData.path_point(path, clampf(s - off + 1.0, 0.0, MapData.path_length(path))) - on
			var at := _floor(on + Vector3(-along.z, 0, along.x).normalized() * aside, cart)
			if at.distance_to(cart) > 12.0 and space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.62, 0), cart + Vector3(0, 0.5, 0), 1)).is_empty() \
					and space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.62, 0), cart + Vector3(0, 2.4, 0), 1)).is_empty():
				return at
	return _floor(MapData.path_point(path, maxf(s - 14.0, 0.0)), cart)


## The floor at `at`, or where the cart stands if there is none near.
func _floor(at: Vector3, cart: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(Vector3(at.x, cart.y + 2.4, at.z), Vector3(at.x, cart.y - 6.0, at.z), 1)
	var hit: Dictionary = main.map.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.position if hit else at


## Shares of the route: the flattest open place, the steepest, and the one with most roof over it.
func _spots(crew: int, route: int) -> Dictionary:
	var path := MapData.route_path(crew, route)
	var length := MapData.path_length(path)
	var space: PhysicsDirectSpaceState3D = main.map.get_world_3d().direct_space_state
	var out_ := {}
	var flattest := INF
	var steepest := -1.0
	var roofed := 0
	var s := 12.0
	while s < length - 14.0:
		var lean := 0.0
		var roof := 0
		for i in range(-5, 6):
			var p := MapData.path_point(path, s + i)
			lean = maxf(lean, absf(MapData.path_point(path, s + i + 0.5).y - p.y) * 2.0)
			roof += int(not space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.5, 0), p + Vector3(0, 9.0, 0), 1)).is_empty())
		if lean < flattest - 0.001 and roof == 0:
			flattest = lean
			out_.flat = s / length
		if lean > steepest and roof < 6:
			steepest = lean
			out_.slope = s / length
		if roof > roofed:
			roofed = roof
			out_.roof = s / length
		s += 1.0
	print("%s: flat %.2f, slope %.0f%% at %.2f, roof %d/11 at %.2f" % [where, out_.get("flat", -1.0), steepest * 100, out_.get("slope", -1.0), roofed, out_.get("roof", -1.0)])
	return out_


## The card's time for a frame with the ring and without, standing inside it, where it covers most.
func _cost(me: Player, rules: RoundRules) -> void:
	var ring: Node3D
	for c in main.view.get_children():
		if c.get_script() and (c.get_script() as Script).resource_path.ends_with("cart_ring.gd"):
			ring = c
	rules.debug_set_cart(me.crew, _frac)
	await _wait(0.3)
	var cart: Vector3 = rules.cart_pos
	_put(me, _floor(cart + Vector3(0, 0, 4.4), cart), cart)
	face = cart
	await _wait(0.5)
	var rid := screen.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var sums := [0.0, 0.0]
	for lap in 6:
		var on := lap % 2
		ring.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
		ring.visible = on == 1
		rules.debug_set_cart(me.crew, _frac)
		for i in 20:
			await get_tree().process_frame
		for i in 60:
			await RenderingServer.frame_post_draw
			sums[on] += RenderingServer.viewport_get_measured_render_time_gpu(rid)
	print("card: %.2f ms a frame without the ring, %.2f ms with it (180 frames each)" % [sums[0] / 180.0, sums[1] / 180.0])
