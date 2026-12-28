extends "res://abilities/ability.gd"
## A blow that lands once, on everyone in reach at that moment. Rewound like a shot.

const Gun := preload("res://player/gun.gd")
const Kit := preload("res://abilities/kit.gd")
const Ground := preload("res://abilities/ground.gd")
const Shape := preload("res://abilities/shape.gd")
const Cart := preload("res://sim/cart.gd")

var reach := 0.0 # metres from the eye to the nearest part of them
var half_angle := 0.0 # radians to each side
var damage := 0
var to_built := 1 # times that to bells, screens and whatever else was put there


func _init() -> void:
	needs_view = true


## Everyone the blow meets, [player, ...], with others where they were at server tick `seen`.
func struck(session: Node, p: Node, c: RefCounted, eye: Vector3, seen: float) -> Array:
	var out := []
	var aim: Vector3 = c.look_direction()
	for q: Node in session.players.values():
		if q.crew == p.crew or not q.alive or q.protected or not q.track.sample(seen) or not q.track.alive or q.track.life != q.life and session.server:
			continue
		if Kit.absent(q.track.act): # below ground, or nowhere we know
			continue
		var feet: Vector3 = q.track.pos
		var r: float = q.hero.body_radius
		var near := Geometry3D.get_closest_points_between_segments(eye, eye + aim * reach,
				feet + Vector3(0, r, 0), feet + Vector3(0, q.hero.body_height - r, 0))[1]
		if _meets(eye, aim, near, r) and _open(session, p, c, eye, near):
			out.append(q)
	return out


## The bells the blow hurts. Their own crew can only crack one from inside.
func bells(session: Node, p: Node, c: RefCounted, eye: Vector3) -> Array:
	var out := []
	var around = session.things.over(p.global_position, c.tick)
	var aim: Vector3 = c.look_direction()
	for t in session.things.walls(c.tick):
		if t.crew == p.crew and t != around:
			continue
		var d := Shape.cross_bell(eye, eye + aim * reach, t.pos, t.ability.thing_radius, t.ability.thing_height)
		var at := eye + aim * d
		if d < 0.0: # beside the line but still in the sweep
			var middle: Vector3 = t.pos + Vector3(0, clampf(eye.y - t.pos.y, 0.0, t.ability.thing_height), 0)
			if not _meets(eye, aim, middle, t.ability.thing_radius):
				continue
			at = middle.move_toward(eye, t.ability.thing_radius)
		if Ground.ray(p.get_world_3d().direct_space_state, eye, at, true) or session.cart.blocks(eye, at, Cart.picture(c)) >= 0.0: # a wall, a tunnel door or the cart between
			continue
		out.append(t)
	return out


## The screens of the other crew that the blow meets: along the middle of it, or to one side.
func screens(session: Node, p: Node, c: RefCounted, eye: Vector3) -> Array:
	var out := []
	var aim: Vector3 = c.look_direction()
	for side: float in [0.0, -0.7, 0.7]:
		var way := aim.rotated(Vector3.UP, side * half_angle)
		var met: Array = session.things.screen(p.crew, eye, eye + way * reach, c.tick, Cart.picture(c))
		if met[1] and not met[1] in out:
			var at := eye + way * float(met[0])
			if not Ground.ray(p.get_world_3d().direct_space_state, eye, at, true) and session.cart.blocks(eye, at, Cart.picture(c)) < 0.0:
				out.append(met[1])
	return out


## The things of the other crew that can be shot and that the blow meets. Where they were at `seen`.
func broken(session: Node, p: Node, c: RefCounted, eye: Vector3, seen: float) -> Array:
	var out := []
	var aim: Vector3 = c.look_direction()
	for t in session.things.targets(p.crew, c.tick):
		var s: Dictionary = t.ability.thing_shape(t, seen)
		if s.is_empty():
			continue
		var r: float = s.radius
		var half: float = maxf(0.0, s.height / 2.0 - r)
		var near := Geometry3D.get_closest_points_between_segments(eye, eye + aim * reach, s.centre - Vector3(0, half, 0), s.centre + Vector3(0, half, 0))[1]
		if _meets(eye, aim, near, r) and _open(session, p, c, eye, near):
			out.append(t)
	return out


func _meets(eye: Vector3, aim: Vector3, at: Vector3, radius: float) -> bool:
	var to := at - eye
	var far := to.length()
	if far - radius > reach:
		return false
	return far < radius or aim.angle_to(to) <= half_angle + asin(minf(1.0, radius / far))


## No wall, no bell, no screen and not the cart in between.
func _open(session: Node, p: Node, c: RefCounted, eye: Vector3, at: Vector3) -> bool:
	if Ground.ray(p.get_world_3d().direct_space_state, eye, at, true) or session.cart.blocks(eye, at, Cart.picture(c)) >= 0.0:
		return false
	for t in session.things.walls(c.tick):
		if Shape.cross_bell(eye, at, t.pos, t.ability.thing_radius, t.ability.thing_height) >= 0.0:
			return false
	return session.things.screen(p.crew, eye, at, c.tick, Cart.picture(c))[1] == null


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, eye: Vector3) -> void:
	if moment != Moment.LAND:
		return
	var seen: float = server.seen_by(p, c)
	var hit := struck(server.session(), p, c, eye, seen)
	var ids := hit.map(func(q: Node) -> int: return q.id)
	for q: Node in hit:
		server.damage(q, damage, p.id, false, true)
	var cracked := bells(server.session(), p, c, eye)
	for t in cracked:
		server.hurt_thing(t, damage * to_built, p)
	var walls := screens(server.session(), p, c, eye)
	for t in walls:
		server.hurt_thing(t, damage * to_built, p)
	var things := broken(server.session(), p, c, eye, seen)
	for t in things:
		server.hurt_thing(t, damage * to_built, p)
	landed(server, p, c, eye, hit.size(), cracked.size() + walls.size() + things.size())
	server.acted.emit({ability = "swing", player = p.id, tick = c.tick, asked = c.view, used = seen, hit = ids, bells = cracked.size(), things = things.size(), screens = walls.size()})


## Server: the blow has met so many people and so many things.
func landed(_server: RefCounted, _p: Node, _c: RefCounted, _eye: Vector3, _people: int, _things: int) -> void:
	pass


func on_client(session: Node, p: Node, c: RefCounted, moment: Moment, eye: Vector3) -> bool:
	return moment == Moment.LAND and not (struck(session, p, c, eye, c.view).is_empty() and bells(session, p, c, eye).is_empty() \
			and broken(session, p, c, eye, c.view).is_empty() and screens(session, p, c, eye).is_empty())
