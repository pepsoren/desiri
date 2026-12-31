extends Node
## How pings look in a match: each kind near and far, one at the edge, one behind a wall, one against the sky
## and one dead on the crosshair. Needs a window:
##   tests/motion/window.sh 90 <log> res://tests/main/ping_shots.tscn -- --map=ring --out=<folder>

const Main := preload("res://main/main.gd")
const Command := preload("res://net/command.gd")
const Player := preload("res://player/player.gd")
const Pings := preload("res://main/pings.gd")
const Gun := preload("res://player/gun.gd")
const Heroes := preload("res://main/heroes_link.gd")

var main: Main
var screen: SubViewport
var out := "res://screens/pings/"
var map := "ring"
var me: Player
var mate: Player
var foe: Player
var yaw := 0.0
var pitch := 0.0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.get_slice("=", 1).trim_suffix("/") + "/"
		if a.begins_with("--map="):
			map = a.get_slice("=", 1)
	screen = SubViewport.new()
	screen.size = Vector2i(1920, 1080)
	screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(screen)
	Session._root.reparent(screen)
	AudioServer.set_bus_mute(0, true)
	Session.local_brain = func(p: Player, c: Command) -> void:
		c.yaw = yaw
		c.pitch = pitch
		p.look = Vector2(yaw, pitch)
	main = Main.new()
	main.options = {"scripted": "1", "map": map, "name": "Vex"}
	screen.add_child(main)
	main.ui.settings.keep = false
	await _wait(1.0)
	main.ui.practice()
	await _wait(1.0)
	main.game.test = {"skip_vote": true}
	while main.game.state.get("phase", -1) != RoundRules.Phase.PLAY:
		await _wait(0.5)
	await _wait(3.0)
	me = Session.local
	for p: Player in Session.players.values():
		if p == me:
			continue
		p.brain = Callable()
		if p.crew == me.crew and not mate:
			mate = p
		elif p.crew != me.crew and not foe:
			foe = p
	Session.server.auto_respawn = false
	for p: Player in Session.players.values():
		Session.server.respawn(p)
	await _wait(0.5)
	await _shots()
	get_tree().quit()


func _shots() -> void:
	var cart: Vector3 = Session.cart.at(main.game.now).origin
	var stand := _floor(_stand(cart) + Vector3(0.13, 0, 0.07)) # off the seams of the ground's triangles
	var far := _long(stand)
	var ahead := Vector3(-sin(far[0]), 0, -cos(far[0]))
	var long: float = minf(far[1], 45.0)
	print("map %s: stand %s, open %.0f m" % [map, stand, far[1]])
	_crowd(stand, ahead)

	await _place(me, stand, far[0])
	await _ping(me, _floor(stand + ahead * 7.0))
	await _save("place_near", 0.16)
	await _save("place_crosshair", 0.0, true)
	await _ping(me, _floor(stand + ahead * (long - 3.0)))
	await _save("place_far", 0.22)

	foe.place(_floor(stand + ahead * 8.0), far[0] + PI)
	await _wait(0.4)
	await _ping(me, foe.center())
	await _save("enemy_near", 0.22)
	foe.place(_floor(stand + ahead * (long - 5.0)), far[0] + PI)
	await _wait(0.4)
	await _ping(me, foe.center())
	await _save("enemy_far", 0.14)
	await _save("enemy_off_screen", 2.3)
	foe.place(_home(foe), 0)

	# somebody else's, so that it carries their face
	mate.place(_floor(stand + ahead * 4.0 + ahead.cross(Vector3.UP) * 3.0), far[0])
	await _wait(0.4)
	await _ping(mate, _floor(stand + ahead * 18.0), "place")
	await _ping(me, _floor(stand + ahead * 14.0 - ahead.cross(Vector3.UP) * 4.0))
	await _save("two_of_the_crew", 0.0, false, far[0])

	var seen := _floor(stand + ahead * 14.0)
	await _ping(me, seen)
	var hid := _hidden_from(seen, cart)
	if hid != Vector3.INF:
		await _place(me, hid, _yaw_to(hid, seen) + 0.12)
		pitch = 0.0
		await _save("place_behind_wall", 0.0, false, yaw)
	else:
		print("FAIL no wall found")

	await _place(me, stand, far[0])
	main.game.pings.reset()
	main.game.pings.live[mate.id] = {"kind": Pings.ENEMY, "at": stand + ahead * 30.0 - ahead.cross(Vector3.UP) * 8.0 + Vector3(0, 36, 0), "age": 0.0}
	main.game.pings.live[me.id] = {"kind": Pings.PLACE, "at": stand + ahead * 30.0 + ahead.cross(Vector3.UP) * 8.0 + Vector3(0, 32, 0), "age": 0.0}
	yaw = far[0] + 0.05
	pitch = 0.82
	await _wait(0.5)
	await _grab("against_the_sky")

	for metres: float in [8.0, 34.0]:
		main.game.pings.reset()
		var spot := _near_cart(cart, metres)
		await _place(me, spot, _yaw_to(spot, cart))
		await _ping(me, cart + Vector3(0, 0.8, 0))
		await _save("cart_%s" % ("near" if metres < 20 else "far"), 0.18)
	await _save("cart_off_screen", 2.0)


## Level ground with room round it, some way from the cart.
func _stand(cart: Vector3) -> Vector3:
	var best := Vector3.ZERO
	var room := 0.0
	for i in 96:
		var spot := _floor(cart + Vector3(sin(i * TAU / 24), 0, cos(i * TAU / 24)) * (12.0 + 8.0 * (i / 24)))
		if absf(spot.y - cart.y) > 3.0 or not _solid(spot):
			continue
		var open: float = _long(spot)[1]
		if open > room:
			room = open
			best = spot
	return best


## [yaw, metres] of the longest clear look from `spot` along level ground.
func _long(spot: Vector3) -> Array:
	var best := [0.0, 0.0]
	var space := me.get_world_3d().direct_space_state
	for i in 72:
		var a := i * TAU / 72
		var way := Vector3(-sin(a), 0, -cos(a))
		var to_cart: Vector3 = Session.cart.at(main.game.now).origin - spot
		if way.angle_to(Vector3(to_cart.x, 0, to_cart.z)) < 0.7: # not with the cart in the way
			continue
		var clear := 0.0
		for metres in range(3, 61, 3):
			var there := _floor(spot + way * metres)
			var query := PhysicsRayQueryParameters3D.create(spot + Vector3(0, 1.6, 0), there + Vector3(0, 1.0, 0), Gun.WORLD_LAYER | MapData.ALL_BARRIERS)
			if absf(there.y - spot.y) > 4.0 or not _solid(there) or space.intersect_ray(query):
				break
			clear = metres
		if clear > best[1]:
			best = [a, clear]
	return best


func _floor(at: Vector3) -> Vector3:
	var space := me.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(at + Vector3(0, 4.0, 0), at + Vector3(0, -30.0, 0), Gun.WORLD_LAYER)
	var hit := space.intersect_ray(query)
	return hit.position if hit else at


## Whether there is ground under `spot`, not a drop.
func _solid(spot: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(spot + Vector3(0, 0.5, 0), spot + Vector3(0, -0.5, 0), Gun.WORLD_LAYER)
	return not me.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Somewhere 10 to 30 m off from which something solid stands before `seen`.
func _hidden_from(seen: Vector3, cart: Vector3) -> Vector3:
	var space := me.get_world_3d().direct_space_state
	for metres: float in [14.0, 18.0, 22.0, 11.0, 28.0]:
		for i in 36:
			var spot := _floor(seen + Vector3(sin(i * TAU / 36), 0, cos(i * TAU / 36)) * metres)
			var eye := spot + Vector3(0, 1.6, 0)
			var query := PhysicsRayQueryParameters3D.create(eye, seen + Vector3(0, 0.6, 0), Gun.WORLD_LAYER)
			var hit := space.intersect_ray(query)
			# a wall well before the eye, not one against the nose, and floor under the feet
			if absf(spot.y - cart.y) < 4.0 and _solid(spot) and hit and eye.distance_to(hit.position) > 4.0 and eye.distance_to(hit.position) < metres - 2.0:
				return spot
	return Vector3.INF


func _near_cart(cart: Vector3, metres: float) -> Vector3:
	var space := me.get_world_3d().direct_space_state
	for slack: float in [1.0, 0.8, 0.65, 0.5]:
		for i in 48:
			var spot := _floor(cart + Vector3(sin(i * TAU / 48), 0, cos(i * TAU / 48)) * metres * slack)
			var query := PhysicsRayQueryParameters3D.create(spot + Vector3(0, 1.6, 0), cart + Vector3(0, 1.0, 0), Gun.WORLD_LAYER)
			if absf(spot.y - cart.y) < 4.0 and _solid(spot) and not space.intersect_ray(query):
				return spot
	return cart + Vector3(0, 0, metres)


func _yaw_to(from: Vector3, to: Vector3) -> float:
	return atan2(from.x - to.x, from.z - to.z)


## Everyone else out of the picture: at home.
func _crowd(stand: Vector3, ahead: Vector3) -> void:
	for p: Player in Session.players.values():
		if p != me and p != mate:
			p.place(_home(p), 0)
	mate.place(_floor(stand - ahead * 6.0), 0)


func _home(p: Player) -> Vector3:
	return MapData.base_spawns(p.crew)[p.slot % 5] + Vector3(0, 0.05, 0)


func _place(p: Player, spot: Vector3, facing: float) -> void:
	yaw = facing
	pitch = -0.05
	p.place(spot + Vector3(0, 0.05, 0), facing)
	await _wait(0.6)


## `who` looks at `point` and presses.
func _ping(who: Player, point: Vector3, _what := "") -> void:
	if who == me:
		main.game.pings._asked.erase(me.id)
	var d := point - who.eye()
	var aim := Vector2(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
	if who == me:
		yaw = aim.x
		pitch = aim.y
		await _wait(0.2)
	main.game.pings._times.erase(who.id)
	main.game.pings._decide(who, aim.x, aim.y, float(Session.server.now()))
	var got: Dictionary = main.game.pings.live.get(who.id, {})
	print("ping by %s: %s" % ["me" if who == me else "mate", got])


## Looks a little past the mark (`turn` radians), as anyone does after pinging, and takes the picture.
func _save(what: String, turn: float, on := false, facing := INF) -> void:
	if facing != INF:
		yaw = facing
		pitch = -0.04
	elif not on:
		yaw += turn
		pitch = clampf(pitch, -0.12, 0.2)
	await _wait(0.45)
	await _grab(what)
	if facing == INF and not on:
		yaw -= turn


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _grab(what: String) -> void:
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	screen.get_texture().get_image().save_png(out + map + "_" + what + ".png")
	print("saved ", what)
