extends "res://abilities/ability.gd"
## A peg that holds the kite: into the ground beside her, or into the cart. The peg is a Thing with its
## own health; the kite's own tick (morra_kite.gd) flies the kite to it, rides it and reels it in.

const Kit := preload("res://abilities/kit.gd")
const Command := preload("res://net/command.gd")
const Kite := preload("res://abilities/morra_kite.gd")
const Above := preload("res://abilities/morra_sky.gd")
const Shape := preload("res://abilities/shape.gd")
const Track := preload("res://net/track.gd")
const T := preload("res://sim/tuning.gd")

const REACH := 1.5 # metres from her
const HEALTH := 100
const RIM := Vector2(1.55, 2.15) # metres from the middle of the cart: its bed, beside what it carries


func _init() -> void:
	title = "Stake"
	windup = seconds(0.6)
	sound = "stake_windup"
	active = seconds(60.0) # ends when the kite is back
	wait = seconds(8.0)
	free_hands = true
	not_while = [Kit.TWO]
	thing_target = true
	no_bell = true
	thing_radius = 0.25
	thing_height = 0.9


func usable(p: Node) -> bool:
	var t := Kite.kite(p.things, p.slot, p._tick)
	return t != null and t.health > 0


func can_start(p: Node, c: RefCounted) -> bool:
	p.kit.spot = Vector3.INF
	var t := Kite.kite(p.things, p.slot, c.tick)
	if not t or t.health <= 0 or Kite.mode(t) == Kite.DOWN:
		return false
	var spot := _on_cart(p, c.tick)
	p.set_meta("morra_on_cart", spot != Vector3.INF)
	if spot == Vector3.INF:
		spot = _on_ground(p, c)
	p.kit.spot = spot
	return spot != Vector3.INF


## The place on the cart nearest to her, INF if it is too far.
static func _on_cart(p: Node, tick: int) -> Vector3:
	if not p.cart or not p.cart.is_here():
		return Vector3.INF
	var cart: Transform3D = p.cart.at(tick)
	var at: Vector3 = cart.affine_inverse() * p.global_position
	var bed := T.CART_BED / 2.0
	var near := Vector2(clampf(at.x, -bed.x, bed.x), clampf(at.z, -bed.z, bed.z))
	if Vector2(at.x, at.z).distance_to(near) > REACH or at.y < -1.5 or at.y > T.CART_LOAD.y + 0.6:
		return Vector3.INF
	var spot: Vector3
	if at.y > T.CART_LOAD.y - 0.3: # they stand on what it carries
		spot = Vector3(clampf(at.x, -T.CART_LOAD.x / 2.0 + 0.3, T.CART_LOAD.x / 2.0 - 0.3), T.CART_LOAD.y, clampf(at.z, -T.CART_LOAD.z / 2.0 + 0.3, T.CART_LOAD.z / 2.0 - 0.3))
	elif absf(at.x) / bed.x > absf(at.z) / bed.z: # beside it
		spot = Vector3(RIM.x * signf(at.x), T.CART_BED.y, clampf(at.z, -RIM.y, RIM.y))
	else:
		spot = Vector3(clampf(at.x, -RIM.x, RIM.x), T.CART_BED.y, RIM.y * (signf(at.z) if at.z else 1.0))
	spot = cart * spot
	return spot if _allowed(p, spot) else Vector3.INF


static func _on_ground(p: Node, c: RefCounted) -> Vector3:
	var way := Basis(Vector3.UP, c.yaw) * Vector3.FORWARD
	var feet: Vector3 = p.global_position
	for far: float in [1.4, 1.0, 0.6, 0.3]:
		var at := feet + way * far
		var floor := Above.floor_below(at.x, at.z, feet.y + 0.5)
		if absf(floor - feet.y) > 1.0:
			continue
		var spot := Vector3(at.x, floor, at.z)
		if not Above.inside(spot + Vector3(0, 0.3, 0)) and _clear_of_cart(p, spot, c.tick) and _allowed(p, spot):
			return spot
	return Vector3.INF


static func _clear_of_cart(p: Node, spot: Vector3, tick: int) -> bool:
	return not p.cart or not p.cart.covers(spot, 0.3, 0.9, tick) and p.cart.blocks(p.global_position + Vector3(0, p.hero.eye, 0), spot + Vector3(0, 0.6, 0), tick) < 0.0


## Not into a tunnel room or a base's spawn room, not through a wall, a door or a bell, not under one.
static func _allowed(p: Node, spot: Vector3) -> bool:
	if MapData.kept(spot, 75.5):
		return false
	var top := spot + Vector3(0, 0.6, 0)
	if Above.blocked(p.global_position + Vector3(0, p.hero.eye, 0), top):
		return false
	for t in p.things.all:
		if not t.ability.thing_solid or t.gone <= p._tick:
			continue
		if Vector2(spot.x - t.pos.x, spot.z - t.pos.z).length() < t.ability.thing_radius + 0.25 and absf(spot.y - t.pos.y) < t.ability.thing_height:
			return false
		if Shape.cross_bell(p.global_position + Vector3(0, p.hero.eye, 0), top, t.pos, t.ability.thing_radius, t.ability.thing_height) >= 0.0:
			return false
	return true


## Back in her hands: until then the key reels it in early.
func over(p: Node, c: RefCounted) -> bool:
	if not p.alive:
		return true
	if c.held(Command.ABILITY_1) and not p.kit.held >> slot & 1:
		p.set_meta("morra_reel", true)
	for i in range(p.things.all.size() - 1, -1, -1):
		var t = p.things.all[i]
		if t.owner == p.slot and t.slot == slot and t.lands <= c.tick and t.gone > c.tick - 30:
			return c.tick >= t.gone
	return false


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, _eye: Vector3) -> void:
	var now: int = server.now()
	match moment:
		Moment.START:
			var t = p.things.add(p, slot, p.kit.spot, now, now + windup, now + Kite.FOREVER, HEALTH)
			if p.get_meta("morra_on_cart", false):
				t.extra = 1
				t.set_meta("offset", p.cart.at(c.tick).affine_inverse() * t.pos)
			t.track = Track.new()
			t.track.put(now, t.pos, 0.0, 0.0, true, 0)
			p.set_meta("morra_reel", false)
			server.acted.emit({ability = "stake", player = p.id, tick = c.tick, at = t.pos, cart = t.extra & 1})
		Moment.BREAK:
			p.things.cancel(p.things.of(p.slot, slot, now), now)


# ---- the peg as something to shoot

## Where it is at a tick. On the cart it is wherever the cart is, which every machine knows.
static func place(thing: RefCounted, tick: float) -> Vector3:
	if thing.extra & 1 and thing.has_meta("offset") and Session.cart.is_here():
		return Session.cart.at_time(tick) * (thing.get_meta("offset") as Vector3)
	return thing.pos


## One on the cart is seen where the cart is, a little behind the shooter's own command.
func thing_seen(thing: RefCounted, tick: int, seen: float) -> float:
	return tick - 1.5 if thing.extra & 1 else seen


func thing_shape(thing: RefCounted, tick: float) -> Dictionary:
	if thing.extra & 2: # pulled up
		return {}
	var at: Vector3 = place(thing, tick)
	return {centre = at + Vector3(0, thing_height / 2.0, 0), radius = thing_radius, height = thing_height}


## The kite sees to it: it falls when its peg breaks.
func thing_broke(_things: RefCounted, _thing: RefCounted, _now: int) -> void:
	pass


func thing_heard(thing: RefCounted, tick: int) -> void:
	if not thing.track:
		thing.track = Track.new()
	thing.track.put(tick, thing.pos, 0.0, 0.0, true, 0)
	if thing.extra & 1 and not thing.has_meta("offset") and Session.cart.is_here():
		thing.set_meta("offset", Session.cart.at(tick).affine_inverse() * thing.pos)


func thing_sounds(thing: RefCounted, tick: float) -> Array:
	return [["stake_out", "out", false]] if thing.extra & 2 else [["stake_in", "in", false]] if tick >= thing.lands else []
