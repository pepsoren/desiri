extends RefCounted
## Shots that take time to arrive. Where one is comes from its start, its direction and its age alone,
## the same on every machine; only the server decides what it meets. A thrown thing has gravity, a
## straight one 0.
## Walls, the cart, bells, rings, people and things that can be shot are all checked against each tick's piece of
## the way. People and rings are taken as far in the past as the thrower saw them when letting go, so
## what looked like a hit on their screen is one.

const Gun := preload("res://player/gun.gd")
const Shape := preload("res://abilities/shape.gd")
const Kit := preload("res://abilities/kit.gd")
const Aim := preload("res://abilities/aim.gd")

const MASK := Gun.WORLD_LAYER | MapData.ALL_BARRIERS


static func at(from: Vector3, direction: Vector3, speed: float, gravity: float, age: float) -> Vector3:
	var t := age / 60.0
	return from + direction * speed * t + Vector3(0, -0.5 * gravity * t * t, 0)


## Which way and how fast it goes at that age.
static func way_at(direction: Vector3, speed: float, gravity: float, age: float) -> Vector3:
	return direction * speed + Vector3(0, -gravity * age / 60.0, 0)


## Where the world stops the piece a->b, or b.
static func wall(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(a, b, MASK)
	query.hit_from_inside = true
	var hit := space.intersect_ray(query)
	return hit.position if hit else b


class Shot:
	var owner := 0 # slot
	var by := 0 # id
	var crew := 0
	var from := Vector3.ZERO
	var direction := Vector3.FORWARD
	var speed := 0.0
	var gravity := 0.0
	var radius := 0.0 # of the thing itself
	var reach := 0.0 # metres from the start, in a straight line
	var damage := 0
	var launched := 0 # server tick
	var born := 0 # the thrower's command tick, to name it
	var behind := 0.0 # ticks in the past at which the thrower saw the others
	var picture := 0.0 # tick at which the thrower saw the cart
	var age := 0
	var flown := 0 # ticks before `age` began, for one that has sprung off something
	var news := "" # what to call its end, told to everyone
	var mends := false # it is meant for its own crew and goes past the other
	var basic := true # what their weapon throws, or as good as: it can be taken out of the air, see Ability.catches

	## One tick further. False once it has met something or gone as far as it goes.
	func step(server: RefCounted) -> bool:
		var session: Node = server.session()
		var thrower: Node = session.by_slot(owner)
		if not thrower:
			return false
		age += 1
		var a := Lob.at(from, direction, speed, gravity, age - 1)
		var b := Lob.at(from, direction, speed, gravity, age)
		var last := false
		if b.distance_to(from) > reach:
			b = from + (b - from).limit_length(reach)
			last = true
		var end := Lob.wall(thrower.get_world_3d().direct_space_state, a, b)
		var length := a.distance_to(b)
		var nearest := a.distance_to(end) if end != b else INF
		var met := "wall" if end != b else ""
		var who: Variant = null
		var cart: float = session.cart.blocks(a, b, picture + age)
		if cart >= 0.0 and cart < nearest:
			nearest = cart
			met = "cart"
		for t in session.things.walls(server.now()):
			var d := Shape.cross_bell(a, b, t.pos, t.ability.thing_radius, t.ability.thing_height)
			if d >= 0.0 and d < nearest:
				nearest = d
				met = "bell"
				who = t
		var screen: Array = session.things.screen(crew, a, b, server.now(), picture + age)
		if screen[0] < nearest:
			nearest = screen[0]
			met = "screen"
			who = screen[1]
		var seen: float = server.now() - behind
		for q in session.players.values():
			if (q.crew == crew) != mends or q.slot == owner or not q.alive or not q.track.sample(seen) or not q.track.alive or q.track.life != q.life:
				continue
			if q.track.act & Kit.ACT_WHAT == Kit.ACT_UNDER:
				continue
			if not mends and q.hero.shield > 0.0 and q.track.act & Kit.ACT_SHIELD:
				var d := Shape.enter_ball(a, b, q.track.pos + Vector3(0, 1.0, 0), q.hero.shield)
				if d >= 0.0 and d < nearest:
					nearest = d
					met = "ring"
					who = q
			var h := Gun.body_hit(a, b, q.track.pos - Vector3(0, radius, 0), q.hero.body_radius + radius, q.hero.body_height + radius * 2.0)
			if h >= 0.0 and h < nearest:
				nearest = h
				met = "player"
				who = q
		for t in session.things.all:
			if mends or t.ability.thing_foe(t) != crew or not t.ability.thing_target or not t.stands(server.now()) or t.health <= 0:
				continue
			var s: Dictionary = t.ability.thing_shape(t, t.ability.thing_seen(t, born + flown + age, server.now() - behind))
			if s.is_empty():
				continue
			var h := Gun.body_hit(a, b, s.centre - Vector3(0, s.height / 2.0 + radius, 0), s.radius + radius, s.height + radius * 2.0)
			if h >= 0.0 and h < nearest:
				nearest = h
				met = "thing"
				who = t
		if basic:
			var taken := Aim.magnet(session, crew, a, b, seen, radius)
			if taken[0] < nearest:
				var by_whom: Node = taken[1]
				server.caught(by_whom, damage, thrower, a)
				server.acted.emit({ability = news, player = by, tick = born, met = "magnet", hit = [], at = a.move_toward(b, taken[0]), age = age})
				server.tell(news + "_end", [owner, born, by_whom.hero.catcher.catch_point(by_whom.track.pos, by_whom.track.yaw), "magnet", Vector3.UP])
				return false
		var off: Array = springs(session, a, b, server.now())
		if off[0] < nearest:
			spring(server, off[1], a.move_toward(b, off[0]))
			return true
		if nearest == INF and not last:
			return true
		ends(server, thrower, a.move_toward(b, minf(nearest, length)), met, who, a, b)
		return false

	## What of its own crew's a->b would throw it on: [metres, thing], and what then becomes of it.
	func springs(_session: Node, _a: Vector3, _b: Vector3, _tick: int) -> Array:
		return [INF, null]

	func spring(_server: RefCounted, _off: RefCounted, _at: Vector3) -> void:
		pass

	## What it does where it stops, having met `met` (see the top) with `who` the person or thing, or nothing
	## at the end of its way. `a`->`b` is the piece of its way on which it did.
	func ends(server: RefCounted, thrower: Node, stop: Vector3, met: String, who: Variant, _a: Vector3, _b: Vector3) -> void:
		match met:
			"player":
				server.damage(who, damage, by, false, true)
			"bell", "thing", "screen":
				server.hurt_thing(who, roundi(damage * (1.0 + thrower.kit.mods.card("stonebreaker") / 100.0)), thrower)
			"ring":
				who.kit.earn(damage * who.hero.charge_per_stopped)
		server.acted.emit({ability = news, player = by, tick = born, met = met if met else "nothing",
				hit = [who.id] if met == "player" else [], at = stop, age = age})
		server.tell(news + "_end", [owner, born, stop, met])

const Lob := preload("res://abilities/lob.gd")
