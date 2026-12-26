extends "res://abilities/ability.gd"
## Two holes with a short way between them, open to anyone. The entrance is at his feet, the exit where he
## looks on the ground, 4 to 14 m off, through walls. Legal ground is checked the same on both machines:
## only the fixed map and the cart count. Both holes are Things; `extra` says which end is which.

const Ground := preload("res://abilities/ground.gd")
const Kit := preload("res://abilities/kit.gd")
const Nav := preload("res://bots/nav.gd")
const Wire := preload("res://net/wire.gd")

const ENTRANCE := 0
const EXIT := 1
const NEAREST := 4.0 # metres to the exit
const FARTHEST := 14.0
const MIDDLE := 0.6 # step this near the middle of a hole and it takes you
const LEVEL := 0.35 # metres above or below that still count as on it
const FLOOR_LOW := -0.02
const FLOOR_HIGH := 0.42 # ground or the point
const CLEAR_HIGH := 1.9 # room the exit needs
const CLEAR_WIDE := 1.0
const WALK_MOST := 40.0 # metres on foot between the two
const STEEP := 0.85 # on a map of free ground: how level it has to be, as the height of its normal
const STOREY := 4.0 # and how much higher or lower than his feet the exit may be
const CART_MARGIN := 1.0

var stay := 0 # ticks both holes stay

static var _nav: Nav = null # of the map that was up at `_edition`
static var _edition := -1
static var _ramps: Array[AABB] = []


## Where the exit would be: the spot on the ground the eye looks at, held between 4 and 14 m.
static func distance_for(pitch: float, eye: float) -> float:
	return FARTHEST if pitch > -0.001 else clampf(eye / tan(-pitch), NEAREST, FARTHEST)


## The pitch that puts the exit `distance` away.
static func pitch_for(distance: float, eye: float) -> float:
	return -atan(eye / distance)


## {yaw, pitch} of the look that puts the exit at `at`.
static func look_at(p: Node, at: Vector3) -> Dictionary:
	var to: Vector3 = at - p.global_position
	var far := Vector2(to.x, to.z).length()
	var pitch := pitch_for(far, p.hero.eye)
	if MapData.terrain and not MapData.segment_blocked(p.eye(), at + Vector3(0, 0.15, 0)):
		pitch = atan2(at.y - p.eye().y, far)
	return {yaw = atan2(-to.x, -to.z), pitch = pitch}


## On free ground: the floor looked at, or, with a wall in the way or too near or far, the floor in that place
## that is nearest in height to his feet.
static func _looked_at(space: PhysicsDirectSpaceState3D, p: Node, yaw: float, pitch: float) -> Vector3:
	var eye: Vector3 = p.eye()
	var feet: Vector3 = p.global_position
	var hit := Ground.ray(space, eye, eye + Basis.from_euler(Vector3(pitch, yaw, 0)) * Vector3.FORWARD * 40.0)
	if hit and hit.normal.y > STEEP:
		var far := Vector2(hit.position.x - feet.x, hit.position.z - feet.z).length()
		if far >= NEAREST and far <= FARTHEST:
			return hit.position
	var at := feet + Vector3(-sin(yaw), 0, -cos(yaw)) * distance_for(pitch, p.hero.eye)
	var cell := MapData.terrain.cell_at(at, STOREY, STOREY)
	if cell < 0:
		return Vector3.INF
	var down := Ground.ray(space, Vector3(at.x, MapData.terrain.cell_y(cell) + 0.6, at.z), Vector3(at.x, MapData.terrain.cell_y(cell) - 0.6, at.z))
	return down.position if down else Vector3.INF


## {entrance, exit, ok, why}: the two ends for a look, and why not if they will not do.
static func plan(p: Node, yaw: float, pitch: float, _things: RefCounted) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var feet: Vector3 = p.global_position
	var way := Vector3(-sin(yaw), 0, -cos(yaw))
	var at := feet + way * distance_for(pitch, p.hero.eye)
	var floor := _looked_at(space, p, yaw, pitch) if MapData.terrain else _floor(space, Vector3(at.x, CLEAR_HIGH, at.z))
	var entrance := _floor(space, feet + Vector3(0, 0.3, 0))
	var out := {entrance = feet if entrance == Vector3.INF else entrance, exit = Vector3(at.x, feet.y, at.z) if floor == Vector3.INF else floor,
			ok = false, why = ""}
	if not p.grounded or entrance == Vector3.INF or absf(entrance.y - feet.y) > LEVEL:
		out.why = "air"
		return out
	out.why = _bad_ground(entrance, p)
	if out.why == "":
		out.why = "no floor" if floor == Vector3.INF else _bad_ground(floor, p)
	if out.why == "" and not _clear(space, floor):
		out.why = "no room"
	if out.why == "" and _barred(entrance, floor):
		out.why = "barrier"
	if out.why == "" and not _walk(space, entrance, floor):
		out.why = "no way on foot"
	out.ok = out.why == ""
	return out


## The same rules for either end; "" if a hole may be there.
static func _bad_ground(at: Vector3, p: Node) -> String:
	if MapData.terrain:
		if absf(at.y - p.global_position.y) > STOREY or not MapData.terrain.trodden(at):
			return "height"
		var level := Ground.ray(p.get_world_3d().direct_space_state, at + Vector3(0, 0.3, 0), at - Vector3(0, 0.3, 0))
		if not level or level.normal.y < STEEP:
			return "ramp"
	elif at.y < FLOOR_LOW or at.y > FLOOR_HIGH:
		return "height"
	elif not MapData.BOUNDS.grow(-CLEAR_WIDE / 2.0).has_point(at + Vector3(0, 1, 0)):
		return "out of bounds"
	elif _on_ramp(at):
		return "ramp"
	if MapData.at_base(at) or Ground.closed(at):
		return "shut"
	if p.cart and p.cart.is_here() and in_cart(at, p.cart.at(p._tick), CART_MARGIN):
		return "cart"
	return ""


## Inside the cart's footprint, `margin` metres wider all round.
static func in_cart(at: Vector3, cart: Transform3D, margin: float) -> bool:
	var local := cart.affine_inverse() * at
	return absf(local.x) < Tuning.CART_SIZE.x / 2.0 + margin and absf(local.z) < Tuning.CART_SIZE.z / 2.0 + margin \
			and absf(local.y) < Tuning.CART_SIZE.y


static func _floor(space: PhysicsDirectSpaceState3D, from: Vector3) -> Vector3:
	var hit := Ground.ray(space, from, Vector3(from.x, from.y - 1.0 if MapData.terrain else -0.6, from.z))
	return hit.position if hit and hit.normal.y > 0.7 else Vector3.INF


static func _on_ramp(at: Vector3) -> bool:
	if _ramps.is_empty():
		for r in MapData.ramps():
			var b: AABB = r.box
			_ramps.append(b.grow(CLEAR_WIDE / 2.0))
	for b in _ramps:
		if b.has_point(Vector3(at.x, b.get_center().y, at.z)) and at.y < b.end.y:
			return true
	return false


## A cylinder 1 m wide up to 1.9 m, from above the point's edge.
static func _clear(space: PhysicsDirectSpaceState3D, floor: Vector3) -> bool:
	var shape := CylinderShape3D.new()
	shape.radius = CLEAR_WIDE / 2.0
	var bottom := floor.y + 0.45 if MapData.terrain else FLOOR_HIGH + 0.02
	shape.height = floor.y + CLEAR_HIGH - bottom
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform.origin = Vector3(floor.x, bottom + shape.height / 2.0, floor.z)
	query.collision_mask = Ground.MASK
	return space.intersect_shape(query, 1).is_empty()


## Nothing goes through a barrier: a tunnel door or a base door between the ends.
static func _barred(a: Vector3, b: Vector3) -> bool:
	var from := a + Vector3(0, 0.5, 0)
	var to := b + Vector3(0, 0.5, 0)
	for d in MapData.barriers() + MapData.doors():
		if MapData.passes(d, from, to, 0.05):
			return true
	return false


static func _walk(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> bool:
	if not _nav or _nav.space != space or _edition != MapData.edition:
		_edition = MapData.edition
		_nav = Nav.new(space)
	return _nav.on_foot(a, b, WALK_MOST) < WALK_MOST


func can_start(p: Node, c: RefCounted) -> bool:
	var found := plan(p, c.yaw, c.pitch, p.things)
	p.kit.spot = found.exit
	return found.ok


## Both holes of one digging.
static func ends(things: RefCounted, owner: int, slot: int, tick: int) -> Array:
	var out := []
	for t in things.all:
		if t.owner == owner and t.slot == slot and t.gone > tick:
			out.append(t)
	return out


static func partner(things: RefCounted, t: RefCounted) -> RefCounted:
	for o in things.all:
		if o != t and o.owner == t.owner and o.slot == t.slot and o.hero == t.hero and o.lands == t.lands and o.extra != t.extra:
			return o
	return null


## Until the holes are closed: the wait starts from then.
func over(p: Node, c: RefCounted) -> bool:
	for t in p.things.all:
		if t.owner == p.slot and t.slot == slot and t.lands <= c.tick and t.gone > c.tick - 30:
			return c.tick >= t.gone
	return false


func takes(t: RefCounted, p: Node, c: RefCounted, from: Vector3, was_grounded: bool) -> Vector3:
	if not t.stands(c.tick) or not _on(p.global_position, t.pos):
		return Vector3.INF
	if was_grounded and _on(from, t.pos): # stood there already: one steps or jumps onto it
		return Vector3.INF
	var other := partner(p.things, t)
	if not other or not other.stands(c.tick):
		return Vector3.INF
	# nothing goes in or out of a bell: while one stands over either end the way is shut
	if p.things.over(t.pos, c.tick) or p.things.over(other.pos, c.tick):
		return Vector3.INF
	return other.pos


static func _on(feet: Vector3, hole: Vector3) -> bool:
	return Vector2(feet.x - hole.x, feet.z - hole.z).length() <= MIDDLE and absf(feet.y - hole.y) <= LEVEL


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, _eye: Vector3) -> void:
	var now: int = server.now()
	match moment:
		Moment.START:
			var from := _floor(p.get_world_3d().direct_space_state, p.global_position + Vector3(0, 0.3, 0))
			if from == Vector3.INF:
				from = p.global_position
			for end in [[ENTRANCE, from], [EXIT, p.kit.spot]]:
				var t = p.things.add(p, slot, end[1], now, now + windup, now + windup + stay + p.kit.mods.card_ticks("open_holes"))
				t.extra = end[0]
			server.acted.emit({ability = "dig", player = p.id, tick = c.tick, from = from, at = p.kit.spot, lands = now + windup})
		Moment.BREAK:
			_close(p.things, p.slot, now)



func _close(things: RefCounted, owner: int, now: int) -> void:
	for t in ends(things, owner, slot, now):
		if now < t.lands:
			things.cancel(t, now)
		else:
			things.crack(t, now)


func on_owner_died(server: RefCounted, p: Node) -> void:
	_close(p.things, p.slot, server.now())


## The cart rolls over a hole: both close. Anyone below still comes out at the other end.
func meets_cart(things: RefCounted, t: RefCounted, back: Transform3D, now: int) -> void:
	if t.gone <= now:
		return
	var local: Vector3 = back * t.pos
	if absf(local.x) < Tuning.CART_SIZE.x / 2.0 + MIDDLE and absf(local.z) < Tuning.CART_SIZE.z / 2.0 + MIDDLE and absf(local.y) < Tuning.CART_SIZE.y:
		_close(things, t.owner, now)


## Somebody went in: everyone hears the knock at the other end before they are out.
func on_reached(server: RefCounted, _thing: RefCounted, p: Node, data: Variant) -> void:
	server.tell("knock", [data, server.now()])
	server.deeds.mend(server, p, p.kit.mods.card("burrow_rest"))
	server.acted.emit({ability = "travel", player = p.id, at = data, tick = server.now()})


## Bots of the other crew wait at the exit if they are well enough to meet who comes out.
func bot_react(p: Node, c: RefCounted, brain: RefCounted, t: RefCounted, move: Vector3) -> Vector3:
	if t.crew == p.crew or t.extra != EXIT or c.tick >= t.gone or c.tick - t.born < 20 + p.slot % 4 * 6:
		return move
	if p.health <= 100 or brain._target:
		return move
	var to: Vector3 = t.pos - p.global_position
	var far := Vector2(to.x, to.z).length()
	if far > 16.0 or absf(to.y) > 1.5:
		return move
	# heard from near by, seen from further off
	if far > 8.0 and brain.nav.blocked(p.eye(), t.pos + Vector3(0, 0.6, 0)):
		return move
	brain.face(p, c, t.pos + Vector3(0, 1.1, 0))
	if far > 4.0:
		return Vector3(to.x, 0, to.z).normalized()
	if far < 2.0: # not on it: that would take them down
		return -Vector3(to.x, 0, to.z).normalized() if far > 0.05 else Vector3.RIGHT
	return Vector3.ZERO
