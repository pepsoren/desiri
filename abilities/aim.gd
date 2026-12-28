extends RefCounted
## What stands between a shot and its target besides walls: the cart, bells and rings.
## The same function gives the shooter's instant picture and the server's verdict.

const Shape := preload("res://abilities/shape.gd")
const Kit := preload("res://abilities/kit.gd")
const Gun := preload("res://player/gun.gd")
const Things := preload("res://abilities/things.gd")


## What the shot from `from` to `to` meets first: [metres, "bell", Thing], [metres, "thing", Thing] for
## one of the other crew's that can be shot, [metres, "screen", Thing] for a screen of theirs, [metres, "ring", player],
## [metres, "magnet", player] for one who takes shots out of the air (only with `bends`), [metres, "cart", null], or [INF, "", null]. Favours the shooter in all cases:
## - A bell stands from the tick it was announced for on everyone's clock, so it is judged by the tick
##   of the command: fired before it landed on the shooter's own screen, the shot goes through.
## - A ring moves with its player, so it is judged where and whether the shooter saw it, at `seen`.
## - The cart is judged where it was on their screen, at `picture` (see Cart.picture).
## - So does what takes shots out of the air; `wide` is the shot's own radius for it.
## With `things` false what can be shot is left out: see thing().
static func stop(session: Node, shooter: Node, from: Vector3, to: Vector3, tick: int, seen: float, picture: float, things := true, bends := false, wide := 0.0) -> Array:
	var out := [INF, "", null]
	var cart: float = session.cart.blocks(from, to, picture)
	if cart > 0.0: # 0: they are wedged in it, and shoot out of it
		out = [cart, "cart", null]
	for t in session.things.walls(tick):
		var d := Shape.cross_bell(from, to, t.pos, t.ability.thing_radius, t.ability.thing_height)
		if d >= 0.0 and d < out[0]:
			out = [d, "bell", t]
	var screen: Array = session.things.screen(shooter.crew, from, to, tick, picture)
	if screen[0] < out[0]:
		out = [screen[0], "screen", screen[1]]
	var object := object_hit(session, shooter.crew, from, to, tick, seen) if things else []
	for q in session.players.values():
		if q.crew == shooter.crew or q.hero.shield <= 0.0 or not q.track.sample(seen):
			continue
		if q.track.act & Kit.ACT_SHIELD == 0 or not q.track.alive or session.server and q.track.life != q.life:
			continue
		var d := Shape.enter_ball(from, to, q.track.pos + Vector3(0, 1.0, 0), q.hero.shield)
		if d >= 0.0 and d < out[0] and not lets_by(session, shooter.crew, from, to, q.track.pos + Vector3(0, 1.0, 0), q.hero.shield, tick, seen):
			out = [d, "ring", q]
	if object and object[0] < out[0]:
		out = [object[0], "thing", object[1]]
	if bends:
		var taken := magnet(session, shooter.crew, from, to, seen, wide)
		if taken[0] < out[0]:
			out = [taken[0], "magnet", taken[1]]
	return out


## The first of the other crew than `crew` who takes a shot on its way from->to out of the air, where and whether the
## shooter saw them holding it up at `seen`: [metres, player] or [INF, null]. On the server only if it still has room.
static func magnet(session: Node, crew: int, from: Vector3, to: Vector3, seen: float, wide := 0.0) -> Array:
	var out := [INF, null]
	for q: Node in session.players.values():
		if q.crew == crew or not q.hero.catcher or not q.alive or not q.track.sample(seen) or not q.track.alive:
			continue
		if session.server and (q.track.life != q.life or q.hero.catcher.catches_no_more(q.kit)) or not q.hero.catcher.catching(q.track.act, q.track.shown):
			continue
		var bell: RefCounted = session.things.over(q.track.pos, int(seen))
		if bell and session.things.over(from, int(seen)) != bell: # nothing gets in to it
			continue
		var d: float = q.hero.catcher.catch_at(q.track.pos, q.track.yaw, from, to, wide)
		if d >= 0.0 and d < out[0]:
			out = [d, q]
	return out


## The same on this screen, by what is drawn now: [metres, where what is caught ends up] or [INF, Vector3.INF].
static func drawn_magnet(crew: int, from: Vector3, to: Vector3, wide := 0.0) -> Array:
	var out := [INF, Vector3.INF]
	for q: Node in Session.players.values():
		if q.crew == crew or not q.hero.catcher or not q.alive or not q.is_local and not q.view.visible:
			continue
		var by: RefCounted = q.hero.catcher
		if not by.catching(q.kit.act() if q.is_local else q.track.act, q.kit.shown() if q.is_local else q.track.shown):
			continue
		var feet: Vector3 = q.view.global_position
		var yaw: float = q.view.global_rotation.y
		var bell: RefCounted = Session.things.over(feet, int(NetworkTime.tick))
		if bell and Session.things.over(from, int(NetworkTime.tick)) != bell:
			continue
		var d: float = by.catch_at(feet, yaw, from, to, wide)
		if d >= 0.0 and d < out[0]:
			out = [d, by.catch_point(feet, yaw)]
	return out


## The ring does not protect a kite, peg or lamp: a shot on its way into one inside it gets through, so long
## as no body is in front of it. `to` may be a short step of a longer flight: the line is followed on.
static func lets_by(session: Node, crew: int, from: Vector3, to: Vector3, middle: Vector3, radius: float, tick: int, seen: float) -> bool:
	var far := from + (to - from).normalized() * Gun.RANGE
	var object := object_hit(session, crew, from, far, tick, seen)
	if not object or object[2].distance_to(middle) > radius:
		return false
	for q: Node in session.players.values():
		if q.crew == crew or not q.alive:
			continue
		var feet: Vector3 = q.track.pos if q.track.sample(seen) else q.global_position
		var d := Gun.body_hit(from, far, feet, q.hero.body_radius, q.hero.body_height)
		if d >= 0.0 and d < object[0]:
			return false
	return true


## The first thing of the other crew than `crew` that can be shot along from->to, where it was at `seen`:
## [metres, Thing, its centre], or [] for none. See Ability.thing_target.
static func object_hit(session: Node, crew: int, from: Vector3, to: Vector3, tick: int, seen: float) -> Array:
	var out := []
	for t in session.things.all:
		if not t.ability.thing_target or t.ability.thing_foe(t) != crew or t.health <= 0 or not t.stands(tick):
			continue
		var shape: Dictionary = t.ability.thing_shape(t, t.ability.thing_seen(t, tick, seen))
		if shape.is_empty():
			continue
		var d := Shape.cylinder(from, to, shape.centre, shape.radius, shape.height)
		if d >= 0.0 and (not out or d < out[0]):
			out = [d, t, shape.centre]
	return out


## The first Thing of the other crew that the shot from `from` to `to` hits: [metres, Thing] or [INF, null].
## A ring does not protect it, a bell, a screen and the cart do. It stands by the tick of the command, like a bell; if it can
## move, it is where the shooter saw it, at `seen`.
static func thing(session: Node, shooter: Node, from: Vector3, to: Vector3, tick: int, seen: float, picture: float) -> Array:
	var out := [INF, null]
	for t in session.things.targets(shooter.crew, tick):
		var d: float = Things.meets(from, to, t.ability.thing_shape(t, t.ability.thing_seen(t, tick, seen)))
		if d >= 0.0 and d < out[0]:
			out = [d, t]
	if out[1]:
		var cart: float = session.cart.blocks(from, to, picture)
		if cart >= 0.0 and cart < out[0]:
			return [INF, null]
		for t in session.things.walls(tick):
			var d := Shape.cross_bell(from, to, t.pos, t.ability.thing_radius, t.ability.thing_height)
			if d >= 0.0 and d < out[0]:
				return [INF, null]
		if session.things.screen(shooter.crew, from, to, tick, picture)[0] < out[0]:
			return [INF, null]
	return out
