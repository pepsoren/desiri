extends "res://abilities/ability.gd"
## Merjensy's lamps (E): throwing, moving the oldest, picking up, rebuilding, and what their light does.
##
## Which of the three is where is in her Kit.memory, part of the predicted state, one word each:
## state << 14 | generation << 10 | value. The value is the order among the planted ones (1 is the oldest)
## or the commands left until it is rebuilt. The server keeps the Things in step with that: a Thing whose
## lamp is no longer out, or was thrown again, goes. A Thing's `extra` says which lamp and which throw of
## it this is, and what it is doing.

const Kit := preload("res://abilities/kit.gd")
const Ground := preload("res://abilities/ground.gd")
const Shape := preload("res://abilities/shape.gd")

const COUNT := 3
const WORDS := 4 # the three lamps, and Overload's choice
const TARGET := 3 # word: the lamp Overload is on, its index + 1

const RACK := 0
const OUT := 1
const REBUILD := 2

# Thing.extra: bits 0-1 which lamp, bits 8-11 which throw of it
const FLICKER := 4 # about to burst
const BURST := 8 # burst
const BIG := 16 # Every light
const FED := 32 # her beam is on it

const FOREVER := 1 << 28 # ticks: a planted lamp stays until something ends it
const HEIGHT := 0.7
const RADIUS := 0.3
const CART_ROOM := 0.15 # metres kept free between it and the cart
const EYE := 0.45 # the light comes from this high
const CHEST := 1.2 # and has to reach a person here
const UP := 2.5 # feet this far above the lamp are still in the light
const DOWN := 2.0
const FLOORS: Array[float] = [0.0, MapData.POINT_H, MapData.ROOFTOP_H] # ground, the point, rooftops and balconies
const LEVEL := 0.78 # on a map of free ground: how level it has to be, as the height of its normal
const BASE_X := 75.0 # past this is a spawn room
const FEED_TAIL := 3 # ticks a lamp stays fed after the last command that fed it

var reach := 12.0 # metres, flat
var health := 75
var flight := 30 # ticks from the throw until it lights
var rebuild := 360
var pickup := 0.7 # metres
var light := 4.0
var heal := 25.0 # a second
var big_light := 6.0
var big_heal := 45.0
var fed_heal := 60.0
var reveal_tail := 30 # ticks an enemy stays outlined after leaving


func _init() -> void:
	thing_radius = RADIUS
	thing_height = HEIGHT
	thing_target = true
	thing_view = "res://heroes/merjensy_look.gd"


# ---- the rack

static func state(kit: Kit, i: int) -> int:
	return kit.memory[i] >> 14


static func generation(kit: Kit, i: int) -> int:
	return kit.memory[i] >> 10 & 15


static func value(kit: Kit, i: int) -> int:
	return kit.memory[i] & 1023


static func _put(kit: Kit, i: int, what: int, gen: int, at: int) -> void:
	kit.memory[i] = what << 14 | (gen & 15) << 10 | at


static func count(kit: Kit, what: int) -> int:
	var n := 0
	for i in COUNT:
		n += int(state(kit, i) == what)
	return n


## Takes lamp `i` out of the planted ones: those thrown after it move up.
static func _leave(kit: Kit, i: int) -> void:
	if state(kit, i) != OUT:
		return
	var order := value(kit, i)
	for j in COUNT:
		if j != i and state(kit, j) == OUT and value(kit, j) > order:
			_put(kit, j, OUT, generation(kit, j), value(kit, j) - 1)
	_put(kit, i, RACK, generation(kit, i), 0)


## The lamp E would throw: one from the rack, else the oldest planted one, else -1.
static func next_lamp(kit: Kit) -> int:
	var oldest := -1
	for i in COUNT:
		if state(kit, i) == RACK:
			return i
		if state(kit, i) == OUT and (oldest < 0 or value(kit, i) < value(kit, oldest)):
			oldest = i
	return oldest


static func lose(kit: Kit, i: int, ticks: int) -> void:
	_leave(kit, i)
	_put(kit, i, REBUILD, generation(kit, i), ticks)


## Ticks until a lost one is on the rack again.
func remake(kit: Kit) -> int:
	return rebuild - kit.mods.card_ticks("spare_parts")


## The Thing of lamp `i` as it is now planted, or null (not heard of yet, or gone).
func thing_of(things: RefCounted, p: Node, i: int) -> RefCounted:
	if state(p.kit, i) != OUT:
		return null
	for t: RefCounted in things.all:
		if t.owner == p.slot and t.ability == self and t.extra & 3 == i and t.extra >> 8 & 15 == generation(p.kit, i):
			return t
	return null


## Her planted lamps that can do anything at `tick`: lit, whole and not under a bell.
func lamps(things: RefCounted, p: Node, tick: int) -> Array:
	var out := []
	for i in COUNT:
		var t := thing_of(things, p, i)
		if t and lit(things, t, tick):
			out.append(t)
	return out


func lit(things: RefCounted, t: RefCounted, tick: int) -> bool:
	return t.stands(tick) and t.health > 0 and things.over(t.pos + Vector3(0, 0.2, 0), tick) == null


# ---- what a lamp can reach

## No wall, door or bell and not the cart between two points.
static func clear(space: PhysicsDirectSpaceState3D, things: RefCounted, from: Vector3, to: Vector3, tick: int) -> bool:
	if Ground.ray(space, from, to) or things.cart.blocks(from, to, tick) >= 0.0:
		return false
	for t: RefCounted in things.walls(tick):
		if Shape.cross_bell(from, to, t.pos, t.ability.thing_radius, t.ability.thing_height) >= 0.0:
			return false
	return true


## Whether someone with their feet at `feet` is in the light of `radius` of a lamp at `lamp`.
static func reaches(space: PhysicsDirectSpaceState3D, things: RefCounted, lamp: Vector3, radius: float, feet: Vector3, tick: int) -> bool:
	var d := feet - lamp
	if Vector2(d.x, d.z).length() > radius or d.y > UP or d.y < -DOWN:
		return false
	return clear(space, things, lamp + Vector3(0, EYE, 0), feet + Vector3(0, CHEST, 0), tick)


# ---- where a throw ends

## Where a lamp thrown from `eye` along `direction` comes to stand, or Vector3.INF. It goes where it is
## pointed, at most `far` metres off. Off a wall it falls to the floor below, off a ramp it slides down,
## off anything else that is not one of the floors it drops back the way it came. Only the map and the
## cart as it was at `time` count, so the owner's machine and the server agree. Off the cart it falls beside it.
static func landing(space: PhysicsDirectSpaceState3D, eye: Vector3, direction: Vector3, far: float, cart: RefCounted = null, time := 0.0) -> Vector3:
	var flat := Vector2(direction.x, direction.z).length()
	var length := minf(far / maxf(flat, 0.001), 30.0)
	var hit := Ground.ray(space, eye, eye + direction * length, true)
	var at := eye + direction * length
	var met: Array = cart.meet(eye, hit.position if hit else at, time) if cart else [-1.0]
	if met[0] >= 0.0:
		at = cart.outside(eye + direction * met[0], RADIUS + CART_ROOM, time)
	elif hit:
		if hit.normal == Vector3.ZERO:
			return Vector3.INF
		at = hit.position + hit.normal * (RADIUS + 0.05)
	var back := Vector3(-direction.x, 0, -direction.z).normalized()
	var found := Vector3.INF
	for i in 60:
		var down := Ground.ray(space, at, at + Vector3(0, -20, 0))
		if not down:
			return Vector3.INF
		if _stands(down):
			found = down.position
			break
		var slide := Vector3(down.normal.x, 0, down.normal.z)
		slide = slide.normalized() if slide.length() > 0.05 else back
		var next: Vector3 = down.position + Vector3(0, 0.35, 0) + slide * 0.25
		if Ground.ray(space, down.position + Vector3(0, 0.35, 0), next):
			return Vector3.INF
		at = next
	if found == Vector3.INF:
		return found
	if cart and cart.covers(found, RADIUS + 0.1, HEIGHT, time):
		var out: Vector3 = cart.outside(found, RADIUS + CART_ROOM, time)
		var down := Ground.ray(space, out + Vector3(0, 0.5, 0), out + Vector3(0, -0.5, 0))
		if not down or not (_stands(down) if MapData.terrain else is_floor(down.position.y)) or Ground.ray(space, found + Vector3(0, 0.4, 0), out + Vector3(0, 0.4, 0)):
			return Vector3.INF
		found = down.position
	found = _off_walls(space, found)
	if closed(found) or Vector2(found.x - eye.x, found.z - eye.z).length() > far + 0.6:
		return Vector3.INF
	return found


static func is_floor(y: float) -> bool:
	return FLOORS.any(func(f: float) -> bool: return absf(y - f) < 0.05)


## Whether a lamp can stand where a ray down has hit.
static func _stands(hit: Dictionary) -> bool:
	if MapData.terrain:
		return hit.normal.y > LEVEL and MapData.terrain.trodden(hit.position)
	return hit.normal.y > 0.99 and is_floor(hit.position.y)


## Nothing may be put into a tunnel room or a spawn room. Barriers stop the throw itself.
static func closed(at: Vector3) -> bool:
	return MapData.kept(at, BASE_X)


## Moved a little so that it does not stand half in a wall.
static func _off_walls(space: PhysicsDirectSpaceState3D, at: Vector3) -> Vector3:
	for i in 8:
		var way := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 8.0)
		var from := at + Vector3(0, 0.3, 0)
		var hit := Ground.ray(space, from, from + way * RADIUS)
		if hit:
			at -= way * (RADIUS - from.distance_to(hit.position))
	return at


# ---- E

func can_start(p: Node, c: RefCounted) -> bool:
	var kit: Kit = p.kit
	var i := next_lamp(kit)
	if i < 0:
		return false
	var spot := landing(p.get_world_3d().direct_space_state, p.eye(), c.look_direction(), reach + p.kit.mods.card("long_throw"), p.cart, c.tick - 1.0)
	if spot == Vector3.INF:
		return false
	kit.spot = spot
	_leave(kit, i) # if it is being moved
	_put(kit, i, OUT, generation(kit, i) + 1, count(kit, OUT) + 1)
	return true


func why_not(p: Node) -> String:
	return "NO LAMPS" if next_lamp(p.kit) < 0 else "NO ROOM"


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, eye: Vector3) -> void:
	if moment != Moment.START:
		return
	var now: int = server.now()
	var kit: Kit = p.kit
	var i := -1
	for j in COUNT: # the newest is the one just thrown
		if state(kit, j) == OUT and value(kit, j) == count(kit, OUT):
			i = j
	if i < 0:
		return
	var moved := false
	for t: RefCounted in p.things.all:
		if t.owner == p.slot and t.ability == self and t.extra & 3 == i and t.gone > now:
			p.things.remove(t, now)
			moved = true
	var lamp: RefCounted = p.things.add(p, slot, kit.spot, now, now + flight, now + FOREVER, health + p.kit.mods.sturdy())
	lamp.extra = i | generation(kit, i) << 8
	server.acted.emit({ability = "lamp", player = p.id, tick = c.tick, index = i, at = lamp.pos, from = eye, moved = moved, thing = lamp.id, lands = lamp.lands})


## Walking over one of her own picks it up. On both machines, from where she is and how she moves.
func touch(t: RefCounted, p: Node, c: RefCounted, _last: int) -> void:
	if t.owner != p.slot or t.ability != self or not p.alive or not t.stands(c.tick) or t.health <= 0:
		return
	var i: int = t.extra & 3
	if state(p.kit, i) != OUT or t.extra >> 8 & 15 != generation(p.kit, i):
		return
	var to: Vector3 = t.pos - p.global_position
	if absf(to.y) > 1.0:
		return
	to.y = 0
	if to.length() > pickup or Vector3(p.velocity.x, 0, p.velocity.z).dot(to.normalized()) < 1.0:
		return
	_leave(p.kit, i)


# ---- her state

func age(kit: RefCounted) -> void:
	for i in COUNT:
		if state(kit, i) != REBUILD:
			continue
		var left := value(kit, i) - 1
		_put(kit, i, REBUILD if left > 0 else RACK, generation(kit, i), maxi(0, left))


## All go out, and she comes back with a full rack.
func on_death(kit: RefCounted) -> void:
	for i in COUNT:
		_put(kit, i, RACK, generation(kit, i), 0)
	kit.memory[TARGET] = 0


func shown(kit: RefCounted) -> int:
	return count(kit, RACK)


func pips(p: Node) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in COUNT:
		match state(p.kit, i):
			RACK: out.append(1.0)
			OUT: out.append(-1.0)
			_: out.append(clampf(1.0 - value(p.kit, i) / float(remake(p.kit)), 0.0, 0.99))
	return out


# ---- the thing

func thing_shape(t: RefCounted, _tick: float) -> Dictionary:
	return {"centre": t.pos + Vector3(0, HEIGHT / 2.0, 0), "radius": RADIUS, "height": HEIGHT}


func thing_danger(t: RefCounted) -> float:
	return 4.0 if t.extra & FLICKER else 0.0


func serve_thing(server: RefCounted, t: RefCounted) -> void:
	var session: Node = server.session()
	var things: RefCounted = session.things
	var now: int = server.now()
	var owner: Node = session.by_slot(t.owner)
	if not owner or owner.hero.abilities[slot] != self:
		things.remove(t, now)
		return
	var kit: Kit = owner.kit
	var i: int = t.extra & 3
	var mine: bool = state(kit, i) == OUT and t.extra >> 8 & 15 == generation(kit, i)
	if t.health <= 0: # broken or burst: it fades by itself, and the rack starts making another
		if mine:
			lose(kit, i, remake(kit))
			server.acted.emit({ability = "broken", player = owner.id, tick = now, index = i, burst = t.extra & BURST != 0})
		return
	if not mine:
		things.remove(t, now)
		return
	var big: bool = kit.phase[Kit.ULTIMATE] == Phase.ACTIVE
	var fed: bool = t.mark > now
	var on := lit(things, t, now)
	var extra: int = t.extra & 0xF03
	if on:
		if big:
			extra |= BIG
		if fed:
			extra |= FED
	if kit.phase[Kit.ONE] == Phase.WINDUP and kit.memory[TARGET] == i + 1:
		extra |= FLICKER
	things.set_extra(t, extra, now)
	if not on or not owner.alive:
		return
	var radius := big_light if big else light
	var rate := big_heal if big else heal
	if fed:
		rate = maxf(rate, fed_heal + kit.mods.card("strong_feed"))
	var space: PhysicsDirectSpaceState3D = owner.get_world_3d().direct_space_state
	for q: Node in session.players.values():
		if not q.alive or not reaches(space, things, t.pos, radius, q.global_position, now):
			continue
		if q.crew == t.crew:
			# one's own light only gives half, so the card is doubled
			server.healing.offer(q, rate + (kit.mods.card("own_light") * 2.0 if q == owner else 0.0), owner)
		else:
			session.reveals.show(t.crew, q.slot, session.reveals.OUTLINE, reveal_tail + kit.mods.card_ticks("afterglow"))


## Lamps never ride the cart: one under it is pushed out to the ground beside it.
func on_cart(t: RefCounted, cart: Transform3D, space: PhysicsDirectSpaceState3D) -> bool:
	var at: Vector3 = cart.affine_inverse() * t.pos
	var half := Vector2(Tuning.CART_SIZE.x, Tuning.CART_SIZE.z) / 2.0 + Vector2(RADIUS, RADIUS)
	if absf(at.x) >= half.x or absf(at.z) >= half.y or at.y > Tuning.CART_SIZE.y or at.y < -1.0:
		return false
	var sides := [Vector3(half.x + 0.05, at.y, at.z), Vector3(-half.x - 0.05, at.y, at.z), Vector3(at.x, at.y, half.y + 0.05), Vector3(at.x, at.y, -half.y - 0.05)]
	sides.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(at) < b.distance_squared_to(at))
	for side: Vector3 in sides:
		var out: Vector3 = cart * side
		var down := Ground.ray(space, out + Vector3(0, 1.0, 0), out + Vector3(0, -2.0, 0))
		if not down or down.normal.y < 0.7 or Ground.ray(space, t.pos + Vector3(0, 1.0, 0), Vector3(out.x, t.pos.y + 1.0, out.z)):
			continue
		if closed(down.position):
			continue
		t.pos = down.position
		return true
	return false
