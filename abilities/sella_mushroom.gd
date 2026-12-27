extends "res://abilities/ability.gd"
## Sella's Q, the bounce mushroom: aimed at a spot on the floor. Anybody who lands or walks on it, of either
## crew, is thrown up and keeps what they had forwards. The throw is part of Player.step(), so whoever is
## thrown feels it at once; the mushroom itself is a Thing everyone hears of NOTICE ticks ahead. Her pods
## spring off it too, see sella_pod.gd.

const Ground := preload("res://abilities/ground.gd")
const Kit := preload("res://abilities/kit.gd")
const Cart := preload("res://sim/cart.gd")

const WINDUP_TICKS := 21 # 0.35 s
const GROW := 30 # 0.5 s
const STAND := 720 # 12 s
const HEALTH := 120
const REACH := 14.0
const HALF := 0.8 # it is 1.6 m wide
const TALL := 0.85
const THROW := 14.0 # metres a second upwards, about 4.5 m
const REST := 36 # 0.6 s before it throws the same person again
const UNDER := 0.3 # feet this far below its floor still count, on a slope


func _init() -> void:
	title = "Bounce mushroom"
	windup = WINDUP_TICKS
	wait = seconds(14.0)
	on_release = true
	sound = "sella_mushroom_cast"
	not_while = [Kit.ULTIMATE]
	refusal = "NO ROOM"
	thing_radius = HALF
	thing_height = TALL
	thing_target = true
	thing_view = "res://abilities/sella_view.gd"


## The floor spot the aim names, or INF. Never in a room of either crew, by a door or where people appear, or
## on the cart, see ground.gd.
static func aim(p: Node, direction: Vector3, tick: int) -> Vector3:
	return Ground.find(p.get_world_3d().direct_space_state, p.eye(), direction, REACH, HALF, TALL, p.cart, tick - 1.0)


static func full_health(kit: RefCounted) -> int:
	return HEALTH + int(kit.mods.card("thick_cap"))


func can_start(p: Node, c: RefCounted) -> bool:
	p.kit.spot = aim(p, c.look_direction(), c.tick)
	return p.kit.spot != Vector3.INF


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, _eye: Vector3) -> void:
	var now: int = server.now()
	match moment:
		Moment.START:
			var old: RefCounted = p.things.of(p.slot, slot, now)
			if old: # one at a time
				p.things.crack(old, now)
			var lands := now + windup + GROW
			var t = p.things.add(p, slot, p.kit.spot, now, lands, lands + STAND, full_health(p.kit))
			server.acted.emit({ability = "mushroom", player = p.id, tick = c.tick, at = t.pos, lands = lands})
		Moment.BREAK:
			p.things.cancel(p.things.of(p.slot, slot, now), now)


## Inside Player.step(), after they have moved and unless something holds them up: whether it throws them now.
func bounces(t: RefCounted, p: Node, c: RefCounted) -> bool:
	if not t.stands(c.tick) or p.kit.bounce_rest > 0 or p.kit.status[Kit.HELD] > 0 or p.velocity.y > 0.1:
		return false
	var off: Vector3 = p.global_position - t.pos
	if off.y < -UNDER or off.y > TALL or Vector2(off.x, off.z).length() > HALF:
		return false
	p.fling(Vector3(p.velocity.x, THROW, p.velocity.z))
	p.flung = false # ordinary steering in the air
	p.kit.bounce_rest = REST
	p.kit.reached.append([t, p.global_position])
	return true


func on_reached(server: RefCounted, t: RefCounted, p: Node, _data: Variant) -> void:
	var others: Array = server.session().players.keys().filter(func(id: int) -> bool: return id != p.id)
	if others:
		server.tell("sella_bounce", [t.id, p.id, t.pos], others)
	server.acted.emit({ability = "bounce", player = p.id, at = t.pos, thing = t.id, tick = server.now()})


## The cart drives over it.
func meets_cart(things: RefCounted, t: RefCounted, back: Transform3D, now: int) -> void:
	var local: Vector3 = back * t.pos
	for box: Array in Cart.BOXES:
		var half: Vector3 = box[1]
		var off: Vector3 = local - box[0]
		if absf(off.x) < half.x + HALF and absf(off.z) < half.z + HALF and local.y < half.y * 2.0 and local.y > -TALL:
			things.crack(t, now)


func thing_shape(t: RefCounted, _tick: float) -> Dictionary:
	return {"centre": t.pos + Vector3(0, TALL / 2.0, 0), "radius": HALF - 0.1, "height": TALL}


func other_sounds() -> PackedStringArray:
	return ["sella_mushroom_grow", "sella_mushroom_up", "sella_bounce", "sella_mushroom_hit", "sella_mushroom_break", "sella_mushroom_wither"]


## Onto an enemy's? Not on purpose. Onto their own when somebody is on their heels.
func bot_react(p: Node, c: RefCounted, brain: RefCounted, t: RefCounted, move: Vector3) -> Vector3:
	if brain.firm or not t.stands(c.tick) or p.health > p.hero.health / 2:
		return move
	var to: Vector3 = (t.pos - p.global_position) * Vector3(1, 0, 1)
	if t.crew != p.crew or to.length() > 5.0 or absf(t.pos.y - p.global_position.y) > 1.0:
		return move
	return to.normalized()
