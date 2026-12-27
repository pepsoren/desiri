extends "res://tests/net/ability_test.gd"
## The solid cart over a bad connection, on the real map: the server or one scripted client, started by net.py.
## The server hauls it, stops it, has it stolen and rolled back; people ride it, lean on it, stand in its way
## and shoot past it.

const Cart := preload("res://sim/cart.gd")
const STEEPEST := {city = 2, hill = 1} # route; the city's has a corner after the ramp
const SHARES := {city = [0.04, 0.29], hill = [0.04, 0.2]} # share of it; the second with --ramp, at the foot of one
const PLACES := {rider = Vector3(0.4, 2.15, 0.6), rider2 = Vector3(-0.4, 2.15, -0.9), leaner = Vector3(2.4, 0.3, 0), front = Vector3(0.6, 0.3, -3.6),
	wedge = Vector3(0, 0.3, -3.2), gunner = Vector3(0, 0.3, 7), gunner2 = Vector3(1.0, 0.3, -8)}

var where := "city"
var rules: RoundRules
var places := {} # tick -> where the cart was, as this machine had it when it counted
var turns := [0, 0] # times it was stolen, times it stopped
var _start := -1


func _build() -> void:
	where = args.get("map", "city")
	MapData.use(where)
	var map: Node3D = preload("res://map/terrain_map.gd").new() if MapData.terrain else preload("res://map/map.tscn").instantiate()
	if MapData.terrain:
		map.terrain = MapData.terrain
	add_child(map)
	map.doors_open = true


func _start_server() -> void:
	super._start_server()
	if args.has("late"):
		Session.cart.notice = 0
	rules = RoundRules.new(1)
	rules.debug_skip_vote()
	rules.routes = [STEEPEST[where], STEEPEST[where]] as Array[int]
	rules.debug_set_cart(0, SHARES[where][int(args.has("ramp"))])
	Session.spawn_point = func(p: Node) -> Transform3D:
		if not roles.has(p.id):
			var order: PackedStringArray = args.order.split(",")
			roles[p.id] = order[roles.size() % order.size()]
			printerr("JOINED ", roles[p.id], " ", p.id)
		var pose: Transform3D = Session.cart.at(NetworkTime.tick) if Session.cart.is_here() else MapData.cart_pose(rules._path(0), rules.cart_s)
		return Transform3D(Basis.IDENTITY, pose * ((PLACES[roles[p.id]] as Vector3) + Vector3((p.slot - 2.5) * 0.6 if roles[p.id] == "wedge" else 0.0, 0, 0)))
	NetworkTime.on_tick.connect(_drive)


## Ten seconds over and over: five out, half a one standing, stolen, two back, stolen again, two out.
func _drive(_dt: float, tick: int) -> void:
	if _start < 0:
		_start = tick
	var t := (tick - _start) % 600
	if t == 330 or t == 480:
		rules._take(1 - rules.holder)
		turns[0] += 1
	turns[1] += int(t == 300)
	rules.time_left = 100.0
	var rolls := t < 300 or t > 350 and t < 480 or t > 480
	rules.step(1.0 / 60.0, [{id = 1, crew = rules.holder, pos = rules.cart_pos, alive = true}] if rolls else [])
	Session.cart.follow(rules, tick)
	if tick > 60 + _start:
		places[tick - 30] = _flat(Session.cart.at(tick - 30))
	for p: Node in Session.players.values(): # whoever fell behind comes back to it
		if p.alive and p.global_position.distance_to(Session.cart.at(tick).origin) > 16.0:
			Session.server.damage(p, 9999)


static func _flat(pose: Transform3D) -> Array:
	return [snappedf(pose.origin.x, 0.001), snappedf(pose.origin.y, 0.001), snappedf(pose.origin.z, 0.001), snappedf(pose.basis.z.x, 0.001)]


func _think(p: Node, c: Command) -> void:
	if Session.cart.is_here() and p.alive:
		var pose: Transform3D = Session.cart.at(p._tick)
		phase = "ride" if Cart.carries(p.global_position, pose) else "touch" if Cart.close_to(p.global_position, pose) and _reach(p.global_position, pose) < 0.03 else "near"
	super._think(p, c)
	if not Session.cart.is_here():
		return
	if measuring:
		places[c.tick] = _flat(Session.cart.at(c.tick))
		result.inside = result.get("inside", 0) + int(Cart.press(p.global_position, Session.cart.at(p._tick))[0] > 0.01)


## Metres to it.
static func _reach(at: Vector3, pose: Transform3D) -> float:
	return minf(Cart._gap(at, pose, Cart.BOXES[0])[0], Cart._gap(at, pose, Cart.BOXES[1])[0])


## Every role ends up here, see ability_test.gd.
func _cheat(p: Node, c: Command) -> void:
	if not Session.cart.is_here():
		return
	var pose: Transform3D = Session.cart.at(c.tick)
	var here := pose.affine_inverse() * (p.global_position as Vector3)
	var walk := Vector3.ZERO
	match role:
		"rider", "rider2":
			if phase == "ride" and here.y > 1.9: # about on the load, now and then a hop
				var beat: int = c.tick / 45 + p.slot * 3
				walk = pose.basis * Vector3(sin(beat * 2.1) * 0.8 - here.x, 0, cos(beat * 1.3) * 1.4 - here.z) if beat % 3 else Vector3.ZERO
				if walk.length() < 0.15:
					walk = Vector3.ZERO
				if c.tick % 200 == p.slot * 40:
					c.buttons |= Command.JUMP
			else: # back up
				walk = pose.origin - p.global_position
				if c.tick % 50 < 4:
					c.buttons |= Command.JUMP
		"leaner": # against its side, then along it, then round to the other side
			match c.tick / 80 % 4:
				0, 1:
					walk = pose.basis * Vector3(-signf(here.x), 0, 0)
				2:
					walk = pose.basis * Vector3(-signf(here.x) * 0.5, 0, -1 if here.z > 0 else 1)
				3:
					walk = pose.basis * Vector3(signf(here.x) if absf(here.x) < 2.4 else 0.0, 0, 1 if here.z < 0 else -1)
		"front": # stands in its way, walks at it, stands behind it when it comes back
			var ahead := pose * Vector3(sin(c.tick * 0.01) * 1.4, 0, -4.5 if c.tick / 300 % 2 else 4.5)
			walk = pose.origin - p.global_position if c.tick / 60 % 3 == 0 else ahead - p.global_position if c.tick / 60 % 3 == 1 else Vector3.ZERO
		"wedge": # walks at it from the front, slipping to and fro, all the way
			walk = pose.basis * Vector3(sin(c.tick * 0.02 + p.slot) * 0.8 - here.x * 0.5 + (p.slot - 2.5) * 0.3, 0, 1.0 if here.z < -2.0 else -2.0)
			if absf(here.x) > 2.3 and here.z > -2.6:
				walk = pose.basis * Vector3(0, 0, -1)
		_: # walks round it at a distance
			var angle: float = c.tick * 0.012 + p.slot * 2.0
			walk = pose * Vector3(sin(angle) * 3.6, 0, cos(angle) * 6.0) - p.global_position
	walk.y = 0
	var target := _enemy_near(p, c.tick / 50) if role != "wedge" else null
	if target:
		var at: Vector3 = target.global_position + Vector3(0, 0.3 + (c.tick / 7 % 5) * 0.35, 0)
		if c.tick / 50 % 4 > 1: # just past a corner of it
			at = Session.cart.at_time(Cart.picture(c)) * Vector3(1.8 if c.tick % 2 else -1.8, 0.4 + c.tick % 3 * 0.5, 2.3 if c.tick / 3 % 2 else -2.3)
		c.aim_at(p.eye(p.drawn_frac), at)
		c.buttons |= Command.FIRE
	if walk.length() > 0.15:
		c.set_direction(Vector2(walk.x, walk.z).normalized().rotated(c.yaw))


func _enemy_near(p: Node, pick: int) -> Node:
	var all: Array = Session.players.values().filter(func(q: Node) -> bool: return q.crew != p.crew and q.alive)
	return all[pick % all.size()] if all else null


func _finish() -> void:
	result.places = places
	result.turns = turns
	super._finish()
