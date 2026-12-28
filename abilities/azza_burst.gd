extends RefCounted
## What Azza's bursts and flames reach. Walls, barriers, the cart, bells, shields and rings stand in the
## way, as they do in that of shots. Server only: people are where the shooter saw them, at `seen`.

const Ground := preload("res://abilities/ground.gd")
const Shape := preload("res://abilities/shape.gd")
const Aim := preload("res://abilities/aim.gd")
const Kit := preload("res://abilities/kit.gd")


## Where a person's middle and head are tried, over their feet.
static func points(feet: Vector3, height: float) -> Array[Vector3]:
	return [feet + Vector3(0, height * 0.55, 0), feet + Vector3(0, height - 0.15, 0)]


## What is between `from` and `to` for one of the crew `crew`: ["", null] if nothing, else "wall", "cart",
## "bell", "screen", "ring" or "magnet" and the thing or the player. `skip`: the bell that is being looked at.
## With `shields` false only what is solid counts: flames under someone's feet.
## With `basic`, for what a weapon does, so does a magnet: "magnet".
static func between(session: Node, space: PhysicsDirectSpaceState3D, crew: int, from: Vector3, to: Vector3,
		tick: int, seen: float, picture: float, skip: RefCounted = null, shields := true, basic := false) -> Array:
	if Ground.ray(space, from, to):
		return ["wall", null]
	if session.cart.blocks(from, to, picture) >= 0.0:
		return ["cart", null]
	for t: RefCounted in session.things.walls(tick):
		if t != skip and Shape.cross_bell(from, to, t.pos, t.ability.thing_radius, t.ability.thing_height) >= 0.0:
			return ["bell", t]
	if not shields:
		return ["", null]
	var screen: Array = session.things.screen(crew, from, to, tick, picture)
	if screen[1] and screen[1] != skip:
		return ["screen", screen[1]]
	for q: Node in session.players.values():
		if q.crew == crew or q.hero.shield <= 0.0 or not q.track.sample(seen) or q.track.act & Kit.ACT_SHIELD == 0 or not q.track.alive:
			continue
		if Shape.enter_ball(from, to, q.track.pos + Vector3(0, 1.0, 0), q.hero.shield) >= 0.0:
			return ["ring", q]
	var taken := Aim.magnet(session, crew, from, to, seen) if basic else [INF, null]
	return ["magnet", taken[1]] if taken[1] else ["", null]


## Metres from `at` to the body of someone whose feet are at `feet`, 0 inside it.
static func to_body(at: Vector3, feet: Vector3, radius: float, height: float) -> float:
	var near := Geometry3D.get_closest_point_to_segment(at, feet + Vector3(0, radius, 0), feet + Vector3(0, height - radius, 0))
	return maxf(0.0, at.distance_to(near) - radius)


## The same for an upright round thing, see Ability.thing_shape().
static func to_shape(at: Vector3, shape: Dictionary) -> float:
	var centre: Vector3 = shape.centre
	var flat := maxf(0.0, Vector2(at.x - centre.x, at.z - centre.z).length() - shape.radius)
	var up := maxf(0.0, absf(at.y - centre.y) - shape.height / 2.0)
	return Vector2(flat, up).length()


## The point of a thing's surface that a line from `at` ends at.
static func surface(at: Vector3, shape: Dictionary) -> Vector3:
	var centre: Vector3 = shape.centre
	var to := centre
	to.y = clampf(at.y, centre.y - shape.height / 2.0 + 0.1, centre.y + shape.height / 2.0 - 0.1)
	return to.move_toward(at, shape.radius + 0.02)


## A burst at `at` of player `by`'s: `amount.call(metres, direct)` to everyone and everything of the other
## crew within `radius`. `direct` is the one the shot itself hit, who is reached whatever stands round it.
## `weapon`: the burst is what her weapon does, not an ability. Returns the ids hurt, the ids of things hurt and [id, by what] of those something kept it off.
static func burst(server: RefCounted, by: Node, at: Vector3, radius: float, amount: Callable, direct: Object, tick: int, seen: float, picture: float,
		weapon := false) -> Dictionary:
	var session: Node = server.session()
	var space: PhysicsDirectSpaceState3D = by.get_world_3d().direct_space_state
	var out := {"hit": [], "objects": [], "stopped": []}
	# what rings and screens keep off is measured before anyone falls
	var victims := []
	for q: Node in session.players.values():
		if q.crew == by.crew or not q.alive or q.kit.under > 0:
			continue
		var feet: Vector3 = q.track.pos if q.track.sample(seen) and q.track.alive and q.track.life == q.life else q.global_position
		var far := 0.0 if q == direct else to_body(at, feet, q.hero.body_radius, q.hero.body_height)
		if far <= radius:
			victims.append([q, feet, far])
	for v: Array in victims:
		var q: Node = v[0]
		var damage: int = amount.call(v[2], q == direct)
		var kept := []
		var open := q == direct
		for point: Vector3 in points(v[1], q.hero.body_height):
			if open:
				break
			kept = between(session, space, by.crew, at, point, tick, seen, picture, null, true, weapon)
			open = kept[0] == ""
		if open:
			server.damage(q, damage, by.id, true, weapon)
			out.hit.append(q.id)
		else:
			out.stopped.append([q.id, kept[0]])
			if kept[0] == "screen":
				server.hurt_thing(kept[1], damage, by)
			elif kept[0] == "ring":
				kept[1].kit.earn(damage * kept[1].hero.charge_per_stopped)
			elif kept[0] == "magnet":
				server.caught(kept[1], damage, by, at)
	for t: RefCounted in session.things.targets(by.crew, tick) + session.things.walls(tick):
		if t.crew == by.crew and t.ability.thing_foe(t) != by.crew or t.health <= 0: # own walls, not what is theirs to shoot
			continue
		var shape: Dictionary = t.ability.thing_shape(t, t.ability.thing_seen(t, tick, seen))
		if shape.is_empty():
			continue
		var far := 0.0 if t == direct else to_shape(at, shape)
		if far > radius:
			continue
		if t != direct and between(session, space, by.crew, at, surface(at, shape), tick, seen, picture, t)[0] != "":
			continue
		server.hurt_thing(t, amount.call(far, t == direct), by)
		out.objects.append(t.id)
	return out
