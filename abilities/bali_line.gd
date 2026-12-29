extends RefCounted
## What a blow of Bali's meets: one straight line with some width, and only the first thing on it. Walls, shut doors, the
## cart, bells and the other crew's screens stop it; a Ring does not, as with every other blow. The same function gives
## his own guess and the server's verdict: people are where he saw them, at `seen`.

const Gun := preload("res://player/gun.gd")
const Kit := preload("res://abilities/kit.gd")
const Ground := preload("res://abilities/ground.gd")
const Shape := preload("res://abilities/shape.gd")
const Cart := preload("res://sim/cart.gd")
const Things := preload("res://abilities/things.gd")
const Charge := preload("res://abilities/anka_charge.gd")

const PUSH := 2.0 # metres
const PUSH_SPEED := 6.0 # metres a second


## {met: "player", "thing", "bell", "screen", "wall", "cart" or "", who: the player or the Thing, at, d: metres}.
## With `things` false what can be shot is left out.
static func first(session: Node, p: Node, c: RefCounted, from: Vector3, to: Vector3, wide: float, seen: float, things := true) -> Dictionary:
	var out := _stop(session, p, c, from, to)
	var half := wide / 2.0
	var end: Vector3 = out.at
	var nearest: float = out.d
	for q: Node in session.players.values():
		if not there(session, p, q, seen):
			continue
		var feet: Vector3 = q.track.pos
		var r: float = q.hero.body_radius
		var near := Geometry3D.get_closest_points_between_segments(from, end, feet + Vector3(0, r, 0), feet + Vector3(0, q.hero.body_height - r, 0))
		if near[0].distance_to(near[1]) > r + half:
			continue
		var d := from.distance_to(near[0])
		if d < nearest and open(session, p, c, near[0].move_toward(from, 0.05), near[1]):
			nearest = d
			out = {"met": "player", "who": q, "at": near[0], "d": d}
	if things:
		for t: RefCounted in session.things.targets(p.crew, c.tick):
			var s: Dictionary = t.ability.thing_shape(t, t.ability.thing_seen(t, c.tick, seen))
			if s.is_empty():
				continue
			var d := Shape.cylinder(from, end, s.centre, s.radius + half, s.height + wide)
			if d >= 0.0 and d < nearest:
				nearest = d
				out = {"met": "thing", "who": t, "at": from.move_toward(end, d), "d": d}
	return out


## Whether `q` is somebody of the other crew who stood where `p` could meet them at `seen`: then q.track has the place.
static func there(session: Node, p: Node, q: Node, seen: float) -> bool:
	if q.crew == p.crew or not q.alive or q.protected or not q.track.sample(seen) or not q.track.alive or Kit.absent(q.track.act):
		return false
	return not session.server or q.track.life == q.life and not session.server.hidden(p, q)


static func _stop(session: Node, p: Node, c: RefCounted, from: Vector3, to: Vector3) -> Dictionary:
	var out := {"met": "", "who": null, "at": to, "d": from.distance_to(to) + 0.001}
	var hit := Ground.ray(p.get_world_3d().direct_space_state, from, to, true)
	if hit:
		out = {"met": "wall", "who": null, "at": hit.position, "d": from.distance_to(hit.position)}
	var cart: float = session.cart.blocks(from, to, Cart.picture(c))
	if cart >= 0.0 and cart < out.d:
		out = {"met": "cart", "who": null, "at": from.move_toward(to, cart), "d": cart}
	for t: RefCounted in session.things.walls(c.tick):
		var d := Shape.cross_bell(from, to, t.pos, t.ability.thing_radius, t.ability.thing_height)
		if d >= 0.0 and d < out.d:
			out = {"met": "bell", "who": t, "at": from.move_toward(to, d), "d": d}
	var screen: Array = session.things.screen(p.crew, from, to, c.tick, Cart.picture(c))
	if screen[1] and screen[0] < out.d:
		out = {"met": "screen", "who": screen[1], "at": from.move_toward(to, screen[0]), "d": screen[0]}
	return out


static func open(session: Node, p: Node, c: RefCounted, from: Vector3, to: Vector3) -> bool:
	return _stop(session, p, c, from, to).met == ""


## Server: pushed away the way he struck, as far as walls, ledges and rooms allow. Somebody held stays.
static func push(q: Node, way: Vector3) -> void:
	if not q.alive or q.protected or q.kit.under > 0:
		return
	var flat := Vector3(way.x, 0, way.z)
	if flat.length() > 0.01:
		var goal := Charge._along(q, q.global_position, q.global_position, flat.normalized(), PUSH)
		if goal.distance_to(q.global_position) > 0.05:
			q.pull(goal, PUSH_SPEED)


## Server: `amount` to whatever `m` says was met. The slot of the player hurt, or -1.
static func strike(server: RefCounted, p: Node, m: Dictionary, amount: int, weapon: bool) -> int:
	match m.met:
		"player":
			server.damage(m.who, amount, p.id, false, weapon)
			return m.who.slot
		"thing", "bell", "screen":
			server.hurt_thing(m.who, amount, p)
	return -1
