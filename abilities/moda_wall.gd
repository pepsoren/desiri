extends "res://abilities/ability.gd"
## Moda's shield (Q): a curved wall of old light slammed down in front of him. The other crew's shots,
## throws, beams and blows stop on it; his own crew's go through, and everyone can walk through it.
## Set within NEAR_CART of the cart it rides with it.
##
## The Thing: `pos` is the middle of the wall's foot, in the world, or in the cart's own space when it
## rides. `extra` holds which way it faces (bits 0-7), RIDES, and the way the cart faced then (bits 9-15),
## which keeps it on its side when the cart's front changes ends.

const Ground := preload("res://abilities/ground.gd")
const Shots := preload("res://abilities/ines_shots.gd")
const Cart := preload("res://sim/cart.gd")
const Wire := preload("res://net/wire.gd")

const AHEAD := 2.0 # metres in front of him, to its middle
const WIDE := 4.5 # metres from end to end
const TALL := 2.4
const BEND := 4.0 # metres: the radius of its curve, round his side
const HALF := 0.5974 # radians to each side of that: asin(WIDE / 2 / BEND)
const HEALTH := 500
const DRINK := 0.25 # of the damage he does to people while it stands comes back to him as health
const NEAR_CART := 2.0 # metres from the wall to the cart's side
const RIDES := 256


func _init() -> void:
	title = "Shield"
	windup = seconds(0.35)
	active = seconds(6.0)
	wait = seconds(13.0)
	free_hands = true
	windup_holds_fire = true
	still_windup = true
	sound = "moda_wall_slam"
	thing_screen = true
	thing_view = "res://abilities/moda_view.gd"


## Where it would stand looking `yaw`: [middle of its foot, yaw], in the world.
static func place(p: Node, yaw: float) -> Array:
	var ahead := Basis(Vector3.UP, yaw) * Vector3.FORWARD
	var at: Vector3 = p.global_position + ahead * AHEAD
	var on_cart: bool = p.cart != null and p.cart.is_here() and _to_cart(at, p.cart.at(p._tick)) < 0.01
	if not on_cart: # on the floor there: a step or a slope, not the drop off a ledge
		var floor_hit := Ground.ray(p.get_world_3d().direct_space_state, at + Vector3(0, 1.5, 0), at - Vector3(0, 2.0, 0))
		if floor_hit:
			at.y = floor_hit.position.y
	return [at, yaw]


## Metres from `spot` to the cart's side, seen from above; INF if it is above or below it.
static func _to_cart(spot: Vector3, pose: Transform3D) -> float:
	var local := pose.affine_inverse() * spot
	if absf(local.y) > 3.0:
		return INF
	return Vector2(maxf(0.0, absf(local.x) - Tuning.CART_BED.x / 2), maxf(0.0, absf(local.z) - Tuning.CART_BED.z / 2)).length()


## A point of its curve, `side` of the way from the middle to an end (-1..1), in its own space: it faces -z.
static func point(side: float, up := 0.0) -> Vector3:
	var a := side * HALF
	return Vector3(sin(a) * BEND, up, BEND * (1.0 - cos(a)))


func can_start(p: Node, c: RefCounted) -> bool:
	var at := place(p, c.yaw)
	var foot := Transform3D(Basis(Vector3.UP, at[1]), at[0])
	return not [-1.0, 0.0, 1.0].any(func(side: float) -> bool: return Shots.barred(foot * point(side)))


func over(p: Node, c: RefCounted) -> bool:
	for t in p.things.all:
		if t.owner == p.slot and t.slot == slot and t.lands <= c.tick and t.gone > c.tick - 30:
			return c.tick >= t.gone
	return false


func drinks(kit: RefCounted) -> float:
	return DRINK if kit.phase[slot] == Phase.ACTIVE else 0.0


static func yaw_byte(yaw: float) -> int:
	return roundi(fposmod(yaw, TAU) / TAU * 256.0) % 256


## Its foot in the world at `time`: -z is the way it faces.
static func pose(t: RefCounted, cart: RefCounted, time: float) -> Transform3D:
	var own := Transform3D(Basis(Vector3.UP, (t.extra & 255) * TAU / 256.0), t.pos)
	if not t.extra & RIDES or cart == null or not cart.is_here():
		return own
	return _cart_frame(cart.at_time(time), (t.extra >> 9) * TAU / 128.0) * own


## The cart's place turned so that its front is the end that faced `yaw`: it turns round on the point,
## the wall must not.
static func _cart_frame(at: Transform3D, yaw: float) -> Transform3D:
	if (-at.basis.z).dot(Basis(Vector3.UP, yaw) * Vector3.FORWARD) < 0.0:
		at.basis = Basis(-at.basis.x, at.basis.y, -at.basis.z)
	return at


## Metres along from->to at which the curve is crossed, or -1. From either side.
func screen_hit(t: RefCounted, from: Vector3, to: Vector3, cart: RefCounted, time: float) -> float:
	var back := pose(t, cart, time).affine_inverse()
	var a := back * from
	var d := back * to - a
	# the circle it is part of, seen from above: |a + d*f - middle| = BEND
	var off := Vector2(a.x, a.z - BEND)
	var flat := Vector2(d.x, d.z)
	var len2 := flat.length_squared()
	if len2 < 0.0000001:
		return -1.0
	var mid := -off.dot(flat) / len2
	var half := mid * mid - (off.length_squared() - BEND * BEND) / len2
	if half < 0.0:
		return -1.0
	half = sqrt(half)
	for f: float in [mid - half, mid + half]:
		if f < 0.0 or f > 1.0:
			continue
		var at := a + d * f
		if absf(atan2(at.x, BEND - at.z)) <= HALF and at.y >= -0.1 and at.y <= TALL:
			return from.distance_to(to) * f
	return -1.0


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, _eye: Vector3) -> void:
	var now: int = server.now()
	match moment:
		Moment.START:
			var at := place(p, c.yaw)
			var lands := now + windup
			var t = p.things.add(p, slot, at[0], now, lands, lands + p.kit.mods.active(self), HEALTH + p.kit.mods.sturdy())
			t.extra = yaw_byte(at[1])
			var cart: RefCounted = p.cart
			if cart and cart.is_here():
				var under: Transform3D = cart.at(c.tick)
				var foot := Transform3D(Basis(Vector3.UP, at[1]), at[0])
				if [-1.0, -0.5, 0.0, 0.5, 1.0].any(func(side: float) -> bool: return _to_cart(foot * point(side), under) <= NEAR_CART):
					_ride(t, under, at)
			server.acted.emit({ability = "shield", player = p.id, tick = c.tick, at = at[0], rides = t.extra & RIDES != 0, lands = lands})
		Moment.BREAK:
			p.things.cancel(p.things.of(p.slot, slot, now), now)


## Turns its place into one measured from the cart as it is under `pose` now.
func _ride(t: RefCounted, under: Transform3D, at: Array) -> void:
	var ahead := -under.basis.z
	var faced := roundi(fposmod(atan2(-ahead.x, -ahead.z), TAU) / TAU * 128.0) % 128
	var frame := _cart_frame(under, faced * TAU / 128.0)
	var way := frame.basis.inverse() * (Basis(Vector3.UP, at[1]) * Vector3.FORWARD)
	t.pos = Wire.round_pos(frame.affine_inverse() * at[0])
	t.extra = yaw_byte(atan2(-way.x, -way.z)) | RIDES | faced << 9


## A blow or a shot has been stopped on it: the drawing of it.
func screen_struck(view: Node3D, t: RefCounted, at: Vector3) -> void:
	view._sound("moda_wall_hit", at, -4.0)
	preload("res://vfx/vfx.gd").play("moda_wall_hit", at, {"side": view._color(t.crew), "way": at - pose(t, Session.cart, view.now()) * Vector3(0, at.y, BEND)})
