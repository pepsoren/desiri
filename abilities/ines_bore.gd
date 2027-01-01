extends "res://abilities/ability.gd"
## Full Bore (E). She plants her feet and the rifle gives everything it has, three times: each blast charges,
## in sight of everyone, and goes off by itself along her aim. It is wider than a bullet and goes through
## people and what they have put up, to the first wall, the cart, a bell, a screen or a Ring. One that meets
## nobody hangs in the air like any other miss.

const Shots := preload("res://abilities/ines_shots.gd")
const Aim := preload("res://abilities/aim.gd")
const Gun := preload("res://player/gun.gd")
const Kit := preload("res://abilities/kit.gd")
const Cart := preload("res://sim/cart.gd")
const Ground := preload("res://abilities/ground.gd")
const Things := preload("res://abilities/things.gd")

const SHOTS := 3
const FIRST := 60 # ticks the first one charges: the warning everybody gets
const NEXT := 42 # and each of the others
const WIDE := 0.35 # metres to each side of the line
const AFTER := 24 # ticks before the rifle can fire as usual again

var damage := 150


func _init() -> void:
	title = "Full Bore"
	attacks = true
	windup = FIRST
	active = NEXT * (SHOTS - 1) + 1 # the last one goes off a tick before it is over
	cost = seconds(150)
	still_windup = true
	still_active = true
	windup_holds_fire = true
	braced = true
	ends_on_death = true
	sound = "ines_bore_charge"
	shoots = "bore"


func beats(left: int) -> bool:
	return left % NEXT == 1


## A stagger stops what is still charging, the first as well as the others.
func over(p: Node, _c: RefCounted) -> bool:
	return p.kit.status[Kit.SILENCE] > 0


func predicted(p: Node, c: RefCounted, moment: Moment) -> void:
	if moment == Moment.END:
		p.next_fire = maxi(p.next_fire, c.tick + AFTER)


## Each of the three is judged against the picture she had.
func looking(kit: RefCounted) -> bool:
	return kit.phase[slot] == Phase.WINDUP and kit.left[slot] <= 2 or kit.phase[slot] == Phase.ACTIVE and kit.left[slot] % NEXT in [2, 3]


## How many are still to come, from what her kit says.
static func to_come(phase: int, left: int) -> int:
	return SHOTS if phase == Phase.WINDUP else ceili((left - 1) / float(NEXT)) if phase == Phase.ACTIVE else 0


## How far the one that is charging has come, 0 to 1, `gone` ticks into that phase.
static func charged(phase: int, gone: float) -> float:
	return clampf(gone / FIRST, 0.0, 1.0) if phase == Phase.WINDUP else clampf(fmod(gone, NEXT) / NEXT, 0.0, 1.0) if gone < NEXT * (SHOTS - 1) else 0.0


## How far the rifle stands on end, `t` seconds into it, before it is levelled for the first.
static func upright(phase: int, t: float) -> float:
	return smoothstep(0.02, 0.20, t) * (1.0 - smoothstep(0.34, 0.52, t)) if phase == Phase.WINDUP else 0.0


func badge(p: Node) -> int:
	var n := to_come(p.kit.phase[slot], p.kit.left[slot])
	return n if n > 0 else -1


## What a blast from `eye` along `way` meets: {to, met: what stopped it, thing, people, things}. `where` says of
## a player where their feet are for whoever judges, or INF for not there.
func _meets(session: Node, p: Node, c: RefCounted, eye: Vector3, way: Vector3, tick: int, seen: float, picture: float, where: Callable) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var end := Gun.wall_point(space, eye, way, p.hero.gun.max_range)
	var stop := Aim.stop(session, p, eye, end, tick, seen, picture, false, false)
	if stop[0] < INF:
		end = eye + way * stop[0]
	# wide as it is, it does not reach round what the line itself cannot pass
	var open := func(middle: Vector3) -> bool:
		var on := Geometry3D.get_closest_point_to_segment(middle, eye, end).move_toward(eye, 0.05)
		return on.distance_to(middle) < 0.02 or not Ground.ray(space, on, middle) and Aim.stop(session, p, on, middle, tick, seen, picture, false, false)[0] == INF
	var people := []
	for q: Node in session.players.values():
		if q.crew == p.crew:
			continue
		var feet: Vector3 = where.call(q)
		if feet == Vector3.INF:
			continue
		var d := Gun.body_hit(eye, end, feet - Vector3(0, WIDE, 0), q.hero.body_radius + WIDE, q.hero.body_height + 2.0 * WIDE)
		if d >= 0.0 and open.call(feet + Vector3(0, q.hero.body_height * 0.6, 0)):
			people.append(q)
	var things := []
	for t: Things.Thing in session.things.targets(p.crew, tick):
		var shape: Dictionary = t.ability.thing_shape(t, t.ability.thing_seen(t, tick, seen))
		if shape.is_empty():
			continue
		shape = {"centre": shape.centre, "radius": shape.radius + WIDE, "height": shape.height + 2.0 * WIDE}
		if Things.meets(eye, end, shape) >= 0.0 and open.call(shape.centre):
			things.append(t)
	return {"to": end, "met": stop[1], "thing": stop[2], "people": people, "things": things}


## Where it comes to hang if it met nobody and nothing of theirs, else INF.
static func _miss(p: Node, eye: Vector3, way: Vector3, m: Dictionary) -> Vector3:
	return Shots.miss_point(p, eye, way, m.to, m.people[0] if m.people else null, "thing" if m.things else m.met, m.thing if m.met == "bell" else null)


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, eye: Vector3) -> void:
	if moment != Moment.LAND and moment != Moment.BEAT:
		return
	var seen: float = server.seen_by(p, c)
	var way: Vector3 = c.look_direction()
	var m := _meets(server.session(), p, c, eye, way, maxi(c.tick, server.now() - server.MAX_REWIND), seen, server.cart_seen(c), func(q: Node) -> Vector3:
		if not q.alive or not q.track.sample(seen) or not q.track.alive or q.track.life != q.life or q.track.act & Kit.ACT_WHAT == Kit.ACT_UNDER:
			return Vector3.INF
		return q.track.pos)
	server.show_shot(p, eye, m.to)
	for q: Node in m.people:
		server.damage(q, damage, p.id, true)
	for t: Things.Thing in m.things:
		server.hurt_thing(t, damage, p)
	if m.met in ["bell", "screen"]:
		server.hurt_thing(m.thing, damage, p)
	elif m.met == "ring":
		m.thing.kit.earn(damage * m.thing.hero.charge_per_stopped)
	var at := _miss(p, eye, way, m)
	if at != Vector3.INF:
		Shots.add_mark(server, p, c.tick, at)
	server.acted.emit({ability = "bore", player = p.id, tick = c.tick, from = eye, to = m.to, met = m.met, hung = at != Vector3.INF,
			hit = m.people.map(func(q: Node) -> int: return q.id), things = m.things.size()})


## The pure client draws its own at once; the server's own player sees the one it was judged by.
func on_client(session: Node, p: Node, c: RefCounted, moment: Moment, eye: Vector3) -> bool:
	if moment != Moment.LAND and moment != Moment.BEAT or session.server:
		return false
	var way: Vector3 = c.look_direction()
	var m := _meets(session, p, c, eye, way, c.tick, c.view, Cart.picture(c), func(q: Node) -> Vector3:
		return q.global_position if q.view.visible else Vector3.INF)
	p.shot.emit(eye, m.to)
	var at := _miss(p, eye, way, m)
	if at != Vector3.INF:
		Shots.predict(p, c.tick, at)
	return not m.people.is_empty()


func other_sounds() -> PackedStringArray:
	return ["ines_bore"]
