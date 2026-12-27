extends "res://abilities/ability.gd"
## Korda's Q on the first side, the Loop: a small tape machine thrown onto the floor. Wound, it plays for
## eight seconds in a circle everyone sees. Their crew's waits run faster inside it, and each enemy who comes
## in is caught once by a loop of tape. It can be shot, the cart drives over it, and it stays when they flip.

const State := preload("res://abilities/korda_state.gd")
const Marks := preload("res://abilities/korda_marks.gd")
const Kit := preload("res://abilities/kit.gd")
const Ground := preload("res://abilities/ground.gd")
const Cart := preload("res://sim/cart.gd")

const WINDUP_TICKS := 18 # 0.3 s
const WINDING := 36 # 0.6 s where it lies before it plays
const PLAYS := 480 # 8 s
const HEALTH := 80
const REACH := 10.0 # metres it is thrown
const RADIUS := 5.0 # of the circle
const FASTER := 0.3 # its crew's waits
const RISE := 1.6 # feet this far over or under it are still in the circle
const BODY := 0.4 # the machine, for shots
const TALL := 0.55


func _init() -> void:
	title = "Loop"
	windup = WINDUP_TICKS
	active = WINDING + PLAYS
	free_hands = true
	wait = seconds(16.0)
	on_release = true
	sound = "korda_loop_throw"
	not_while = [Kit.ULTIMATE]
	refusal = "NO ROOM"
	thing_radius = BODY
	thing_height = TALL
	thing_target = true
	thing_view = "res://abilities/korda_view.gd"


func keyed(kit: RefCounted) -> bool:
	return not State.far(kit)


## The floor spot the aim names, or INF. Never in a room, by a door, where people appear or on the cart.
static func aim(p: Node, direction: Vector3, tick: int) -> Vector3:
	return Ground.find(p.get_world_3d().direct_space_state, p.eye(), direction, REACH, BODY, TALL, p.cart, tick - 1.0)


static func full_health(kit: RefCounted) -> int:
	return HEALTH + int(kit.mods.card("thick_case"))


func can_start(p: Node, c: RefCounted) -> bool:
	p.kit.spot = aim(p, c.look_direction(), c.tick)
	return p.kit.spot != Vector3.INF


func why_not(p: Node) -> String:
	return refusal if keyed(p.kit) else ""


## Its wait begins when the machine is gone.
func over(p: Node, c: RefCounted) -> bool:
	for t in p.things.all:
		if t.owner == p.slot and t.slot == slot and t.lands <= c.tick and t.gone > c.tick - 30:
			return c.tick >= t.gone
	return false


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, _eye: Vector3) -> void:
	var now: int = server.now()
	match moment:
		Moment.START:
			var old: RefCounted = p.things.of(p.slot, slot, now)
			if old: # one at a time
				p.things.crack(old, now)
			var lands := now + windup
			var t = p.things.add(p, slot, p.kit.spot, now, lands, lands + WINDING + p.kit.mods.active(self) - WINDING, full_health(p.kit))
			t.gone = lands + WINDING + PLAYS + p.kit.mods.active(self) - active
			t.mark = 0 # who it has caught, a bit a player
			server.acted.emit({ability = "loop", player = p.id, tick = c.tick, at = t.pos, lands = lands, gone = t.gone})
		Moment.BREAK:
			p.things.cancel(p.things.of(p.slot, slot, now), now)


static func playing(t: RefCounted, tick: float) -> bool:
	return tick >= t.lands + WINDING and tick < t.gone


## Whether someone with their feet at `feet` is in its circle. Nothing goes into or out of a bell.
static func inside(things: RefCounted, t: RefCounted, feet: Vector3, tick: int) -> bool:
	var flat := Vector2(feet.x - t.pos.x, feet.z - t.pos.z).length()
	if flat > RADIUS or absf(feet.y - t.pos.y) > RISE + (flat * 0.35 if MapData.terrain else 0.0):
		return false
	return things.over(feet, tick) == things.over(t.pos + Vector3(0, 0.05, 0), tick)


func touch(t: RefCounted, p: Node, c: RefCounted, _last: int) -> void:
	if t.ability == self and t.crew == p.crew and playing(t, c.tick) and inside(p.things, t, p.global_position, c.tick):
		p.kit.swift = maxf(p.kit.swift, FASTER)


## Its own wait is not one of those it shortens.
func hasten(_kit: RefCounted, _ticks: int) -> void:
	pass


func serve_thing(server: RefCounted, t: RefCounted) -> void:
	var now: int = server.now()
	if not playing(t, now) or t.health <= 0:
		return
	var session: Node = server.session()
	var owner: Node = session.by_slot(t.owner)
	if not owner:
		return
	for q: Node in session.players.values():
		if q.crew == t.crew or not q.alive or q.protected or q.kit.under > 0 or t.mark >> q.slot & 1:
			continue
		if not inside(session.things, t, q.global_position, now):
			continue
		if Ground.ray(q.get_world_3d().direct_space_state, t.pos + Vector3(0, 1.0, 0), q.global_position + Vector3(0, 1.0, 0)):
			continue # not through a wall
		t.mark |= 1 << q.slot
		Marks.catch(server, owner, q)


func thing_shape(t: RefCounted, _tick: float) -> Dictionary:
	return {"centre": t.pos + Vector3(0, TALL / 2.0, 0), "radius": BODY, "height": TALL}


## The cart drives over it.
func meets_cart(things: RefCounted, t: RefCounted, back: Transform3D, now: int) -> void:
	var local: Vector3 = back * t.pos
	for box: Array in Cart.BOXES:
		var half: Vector3 = box[1]
		var off: Vector3 = local - box[0]
		if absf(off.x) < half.x + BODY and absf(off.z) < half.z + BODY and local.y < half.y * 2.0 and local.y > -TALL:
			things.crack(t, now)


func thing_sounds(t: RefCounted, tick: float) -> Array:
	var out := []
	if tick >= t.lands and tick < t.lands + 20:
		out.append(["korda_loop_land", "land", false])
		out.append(["korda_loop_wind", "wind", false])
	if playing(t, tick) and tick < t.lands + WINDING + 20:
		out.append(["korda_loop_start", "start", false])
	if t.health == 0:
		out.append(["korda_loop_break", "broke", false])
	elif tick >= t.gone - 30 and tick < t.gone and t.gone - t.lands > WINDING:
		out.append(["korda_loop_end", "ends", false])
	return out


func thing_loop(t: RefCounted, tick: float) -> Array:
	return ["korda_loop_play", RADIUS, t.pos] if playing(t, tick) and t.health > 0 else []


## The other side's wait, small on the key.
func beside(p: Node) -> float:
	return p.kit.left[Kit.TWO] / 60.0 if p.kit.phase[Kit.TWO] == Phase.WAITING else 0.0


## Away from an enemy's circle if it has not had this one yet.
func bot_react(p: Node, c: RefCounted, brain: RefCounted, t: RefCounted, move: Vector3) -> Vector3:
	if t.ability != self or p.crew == t.crew or brain.firm or t.gone <= c.tick or t.health <= 0 or c.tick < t.lands:
		return move
	var off: Vector3 = (p.global_position - t.pos) * Vector3(1, 0, 1)
	if off.length() > RADIUS + 1.2 or off.length() < RADIUS - 0.5 or c.tick - t.born < int(30 * brain.level.notice):
		return move
	return off.normalized() # not yet in: stay out


func other_sounds() -> PackedStringArray:
	return ["korda_loop_land", "korda_loop_wind", "korda_loop_start", "korda_loop_play", "korda_loop_end", "korda_loop_break", "korda_loop_hit"]
