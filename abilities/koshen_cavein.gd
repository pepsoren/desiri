extends "res://abilities/ability.gd"
## A circle of floor cracks and rumbles for the length of the wind-up, then drops: enemies on it are
## hurt and held. It is a Thing from the start, so everyone sees it, and each player is checked on their
## own command for that tick: whoever got out on their own screen is out, and nobody is pulled back.

const Ground := preload("res://abilities/ground.gd")
const Kit := preload("res://abilities/kit.gd")
const Shape := preload("res://abilities/shape.gd")
const Things := preload("res://abilities/things.gd")

const SHOWN := 180 # ticks the sunken floor stays afterwards
const STEEP := 0.45 # metres more of it for every metre from the middle, on a map with slopes

var reach := 0.0 # metres, flat, to the middle of it
var radius := 0.0
var rise := 0.0 # metres above or below its height that it takes
var damage := 0
var hold := 0 # ticks


## {at, ok}: the floor the eye looks at, at most `reach` off, and whether it may give way there.
func plan(p: Node, yaw: float, pitch: float, things: RefCounted) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var eye: Vector3 = p.eye()
	var way := Basis.from_euler(Vector3(pitch, yaw, 0)) * Vector3.FORWARD
	var hit := Ground.ray(space, eye, eye + way * 60.0, true)
	var at := eye + way * reach
	var met: Array = p.cart.meet(eye, hit.position if hit else eye + way * 60.0, p._tick - 1.0) if p.cart else [-1.0]
	if met[0] >= 0.0:
		hit = {position = eye + way * met[0], normal = met[1]}
	if hit:
		var out: Vector3 = hit.normal
		at = hit.position + out * 0.05
		if out.y < 0.7:
			at += Vector3(out.x, 0, out.z).normalized() * 0.3
	var flat := Vector3(at.x - eye.x, 0, at.z - eye.z)
	if flat.length() > reach:
		flat = flat.limit_length(reach)
		at = Vector3(eye.x + flat.x, maxf(at.y, eye.y) if not hit else at.y + 0.3, eye.z + flat.z)
	var down := Ground.ray(space, at + Vector3(0, 0.05, 0), at + Vector3(0, -14, 0))
	if not down or down.normal.y <= 0.7:
		return {at = at, ok = false}
	at = down.position
	var ok := not _shut(at) and not Ground.ray(space, eye, at + Vector3(0, 0.15, 0))
	if ok and p.cart and p.cart.blocks(eye, at + Vector3(0, 0.15, 0), p._tick - 1.0) >= 0.0:
		ok = false
	if ok and things:
		for t in things.walls(p._tick):
			if Shape.cross_bell(eye, at + Vector3(0, 0.15, 0), t.pos, t.ability.thing_radius, t.ability.thing_height) >= 0.0:
				ok = false
	return {at = at, ok = ok}


static func _shut(at: Vector3) -> bool:
	return MapData.kept(at)


func can_start(p: Node, c: RefCounted) -> bool:
	var found := plan(p, c.yaw, c.pitch, p.things)
	p.kit.spot = found.at
	return found.ok


func inside(feet: Vector3, middle: Vector3) -> bool:
	var off := Vector2(feet.x - middle.x, feet.z - middle.z).length()
	return off <= radius and absf(feet.y - middle.y) <= rise + (off * STEEP if MapData.terrain else 0.0)


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, _eye: Vector3) -> void:
	var now: int = server.now()
	match moment:
		Moment.START:
			var t = p.things.add(p, slot, p.kit.spot, now, now + windup, now + windup + SHOWN)
			server.acted.emit({ability = "cavein", player = p.id, tick = c.tick, at = t.pos, lands = t.lands})
		Moment.BREAK:
			p.things.cancel(p.things.of(p.slot, slot, now), now)


func touch(t: RefCounted, p: Node, c: RefCounted, last: int) -> void:
	if p.crew == t.crew or t.gone < t.lands or c.tick < t.lands or last >= t.lands or c.tick > t.lands + 30:
		return
	var feet: Vector3 = p.global_position
	if p.is_safe(c.tick) or not inside(feet, t.pos):
		return
	# not under a bell, not in a room, not beyond a barrier
	if p.things.over(feet, c.tick) or _shut(feet) or _beyond(t.pos, feet):
		return
	p.kit.affect(Kit.HELD, hold)
	p.kit.reached.append([t, damage])


static func _beyond(middle: Vector3, feet: Vector3) -> bool:
	for d in MapData.barriers():
		if MapData.passes(d, middle + Vector3(0, 0.5, 0), feet + Vector3(0, 0.5, 0)):
			return true
	return false


func on_reached(server: RefCounted, t: RefCounted, p: Node, data: Variant) -> void:
	var owner: Node = server.session().by_slot(t.owner)
	server.damage(p, data, owner.id if owner else 0, true)
	server.acted.emit({ability = "caved", player = p.id, by = owner.id if owner else 0, tick = server.now()})


## Lamps and pegs of the other crew in the circle are broken.
func on_lands(server: RefCounted, t: RefCounted) -> void:
	var session: Node = server.session()
	var owner: Node = session.by_slot(t.owner)
	if not owner:
		return
	for o in session.things.all:
		if o.crew == t.crew or o.ability.thing_foe(o) != t.crew or not o.ability.thing_target or not o.stands(server.now()) or o.health <= 0:
			continue
		var s: Dictionary = o.ability.thing_shape(o, server.now())
		if s.is_empty():
			continue
		if inside(Vector3(s.centre.x, o.pos.y, s.centre.z), t.pos) and absf(s.centre.y - t.pos.y) <= rise + 1.0 \
				and not session.things.over(o.pos, server.now()):
			server.hurt_thing(o, o.health, owner)
	server.acted.emit({ability = "caved_in", player = owner.id, tick = server.now(), at = t.pos})


## Nothing slows anyone inside while it rumbles.
func frees_slow(t: RefCounted, feet: Vector3, tick: int) -> bool:
	return t.ability == self and tick >= t.born + Things.NOTICE and tick < t.lands and tick < t.gone and inside(feet, t.pos)


## Out of an enemy's circle, straight. In a fight it takes longer to notice the floor.
func bot_react(p: Node, c: RefCounted, brain: RefCounted, t: RefCounted, move: Vector3) -> Vector3:
	var notice := int((24 + p.slot % 4 * 8 + (36 if brain._target else 0)) * brain.level.notice)
	if t.crew == p.crew or c.tick >= t.lands or t.gone < t.lands or c.tick - t.born < notice:
		return move
	var off: Vector3 = p.global_position - t.pos
	if absf(off.y) > rise + 1.0:
		return move
	off.y = 0
	if off.length() > radius + 0.8:
		return move if (off + move).length() > radius + 0.8 else Vector3.ZERO
	return off.normalized() if off.length() > 0.05 else Vector3.RIGHT
