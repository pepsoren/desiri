extends "res://abilities/ability.gd"
## Reva's boomerang (left click). Out along the aim, then back to wherever he is by then; a wall, a bell, a
## ring, the cart or anything that can be shot turns it round at once. Nothing to throw until it is caught.
## Where it is follows from its start, its direction, how long it has flown, where it turned and where he is,
## so it is part of his predicted state. The server alone decides whom it hurts, with the others where he
## saw them on that command.

const Kit := preload("res://abilities/kit.gd")
const Items := preload("res://abilities/items.gd")
const Gun := preload("res://player/gun.gd")
const Aim := preload("res://abilities/aim.gd")
const Shape := preload("res://abilities/shape.gd")
const Cart := preload("res://sim/cart.gd")
const Dash := preload("res://abilities/reva_dash.gd")
const Unseen := preload("res://abilities/reva_unseen.gd")

const COLOR := Color("e6eef5") # Reva's silver white

# bits of Ability.shown() that all of Reva's abilities use
const OUT := 1 # the blade is out
const COMING := 2 # and on its way back
const DASHING := 4
const RUSHING := 8
const HIDDEN := 16 # unseen
const FLICKER := 32 # unseen, but showing for a moment
const BUMPED := 64 # his last dash ended against something

# Kit.memory words. Positions are kept in Wire.POS_STEP, moved up by HALF to fit 16 bits
const STATE := 0 # IN, AWAY or BACK
const AGE := 1 # commands since it left his hand
const FAR := 2 # centimetres out from the start at which it turns
const TURNED := 3 # its age when it turned
const FROM := 4 # 3 words
const YAW := 7
const PITCH := 8
const AT := 9 # 3 words: where it is
const SERIAL := 12 # counts throws, so the server knows one from the next
const HALF := 32768
const STEP := 1.0 / 128.0

const IN := 0
const AWAY := 1
const BACK := 2

const HAND := 1.15 # metres over his feet at which it is caught
const LOST := 600 # commands after which it is in his hand whatever happened

var reach := 15.0
var speed := 26.0 # metres a second on the way out
var back_speed := 30.0
var damage := 50

var _moved := {} # server: player -> what the last command's flight was
var _struck := {} # server: player -> {serial, out: {id}, back: {id}, things: {id}}


func _init() -> void:
	title = "Blade"
	weapon = true
	every_command = true
	refusal = ""
	early = 15 # a click as the blade comes home throws it again
	sound = "reva_blade_throw"


static func is_out(kit: RefCounted) -> bool:
	return kit.memory[STATE] != IN


static func put(kit: RefCounted, word: int, v: Vector3) -> void:
	for i in 3:
		kit.memory[word + i] = clampi(roundi(v[i] / STEP) + HALF, 0, 65535)


static func take(kit: RefCounted, word: int) -> Vector3:
	return Vector3(kit.memory[word] - HALF, kit.memory[word + 1] - HALF, kit.memory[word + 2] - HALF) * STEP


static func way(kit: RefCounted) -> Vector3:
	var yaw: float = kit.memory[YAW] * TAU / 65536.0
	var pitch: float = (kit.memory[PITCH] - HALF) * PI / 65536.0
	return Basis.from_euler(Vector3(pitch, yaw, 0)) * Vector3.FORWARD


static func hand(p: Node) -> Vector3:
	return p.global_position + Vector3(0, HAND, 0)


func can_start(p: Node, _c: RefCounted) -> bool:
	return not is_out(p.kit)


## A throw ends Unseen, as it starts: the others get the wind-up to see him by.
func predicted(p: Node, c: RefCounted, moment: Moment) -> void:
	if moment == Moment.START:
		p.kit.finish(p, c, Kit.ULTIMATE)
	if moment != Moment.LAND:
		return
	var from: Vector3 = p.eye()
	var kit: RefCounted = p.kit
	kit.memory[STATE] = AWAY
	kit.memory[AGE] = 0
	kit.memory[TURNED] = 0
	kit.memory[SERIAL] = (kit.memory[SERIAL] + 1) & 0xFFFF
	kit.memory[YAW] = roundi(c.yaw * 65536.0 / TAU) & 0xFFFF
	kit.memory[PITCH] = clampi(roundi(c.pitch * 65536.0 / PI) + HALF, 0, 65535)
	put(kit, FROM, from)
	put(kit, AT, from)
	var start := take(kit, FROM)
	var wall := Gun.wall_point(p.get_world_3d().direct_space_state, start, way(kit), reach + kit.mods.card("far_blade"))
	kit.memory[FAR] = roundi(start.distance_to(wall) * 100.0)


func after_move(p: Node, c: RefCounted) -> void:
	var kit: RefCounted = p.kit
	if not is_out(kit):
		return
	kit.memory[AGE] += 1
	var age: int = kit.memory[AGE]
	var from := take(kit, FROM)
	var forward := way(kit)
	var prev := take(kit, AT)
	var faster: float = 1.0 + kit.mods.card("fast_blade") / 100.0
	var moved := {"tick": c.tick, "from": prev, "back": kit.memory[STATE] == BACK, "met": null, "caught": false}
	var at := prev
	if kit.memory[STATE] == AWAY:
		var far: float = kit.memory[FAR] / 100.0
		var d := minf(speed * faster * age / 60.0, far)
		at = from + forward * d
		var stop := _stopped(p, c, prev, at)
		if stop[0] >= 0.0:
			at = prev + (at - prev).normalized() * stop[0]
			d = from.distance_to(at)
			moved.met = stop[1]
			turn(kit, d)
		elif d >= far:
			turn(kit, far)
	else:
		var turned: Vector3 = from + forward * (kit.memory[FAR] / 100.0)
		var home := hand(p)
		# attack speed brings it home sooner: his pause between throws. The way out, which is dodged, is as ever
		var d: float = back_speed * faster * (1.0 + Items.RETURN * minf(kit.mods.haste(), Items.HASTE_MOST)) * (age - kit.memory[TURNED]) / 60.0
		at = turned.move_toward(home, d)
		if d >= turned.distance_to(home) or age > LOST:
			moved.caught = true
	moved.to = at
	_moved[p] = moved
	if moved.caught:
		kit.memory[STATE] = IN
		if kit.phase[Kit.ALT] == Phase.ACTIVE:
			kit.memory[Dash.FLAGS] |= Dash.CAUGHT
	else:
		put(kit, AT, at)


## It turns round `far` metres along its way.
static func turn(kit: RefCounted, far: float) -> void:
	kit.memory[STATE] = BACK
	kit.memory[FAR] = roundi(far * 100.0)
	kit.memory[TURNED] = kit.memory[AGE]


## What both sides know may stand in its way besides the map: bells, walls of light and the cart.
## [metres or -1, the bell or wall, or null]
func _stopped(p: Node, c: RefCounted, a: Vector3, b: Vector3) -> Array:
	var out := [-1.0, null]
	if p.cart:
		var d: float = p.cart.blocks(a, b, Cart.picture(c))
		if d > 0.0: # 0: thrown from within it
			out = [d, null]
	if p.things and p.things.all:
		for t: RefCounted in p.things.walls(c.tick):
			var d := Shape.cross_bell(a, b, t.pos, t.ability.thing_radius, t.ability.thing_height)
			if d >= 0.0 and (out[0] < 0.0 or d < out[0]):
				out = [d, t]
		var screen: Array = p.things.screen(p.crew, a, b, c.tick, Cart.picture(c))
		if screen[1] and (out[0] < 0.0 or screen[0] < out[0]):
			out = screen
	return out


func looking(kit: RefCounted) -> bool:
	return is_out(kit) or kit.phase[slot] == Phase.WINDUP


# ---- server: whom it met on this command

func on_command(server: RefCounted, p: Node, c: RefCounted, _eye: Vector3) -> void:
	var m: Variant = _moved.get(p)
	if m == null or m.tick != c.tick:
		return
	_moved.erase(p)
	var session: Node = server.session()
	var serial: int = p.kit.memory[SERIAL]
	var log: Variant = _struck.get(p)
	if log == null or log.serial != serial:
		log = {"serial": serial, "out": {}, "back": {}, "things": {}}
		_struck[p] = log
	var a: Vector3 = m.from
	var b: Vector3 = m.to
	var seen: float = server.seen_by(p, c)
	var tick: int = maxi(c.tick, server.now() - server.MAX_REWIND)
	var stopped := ""
	if not m.back:
		# rings and what can be shot are only the server's to judge; bells may already have turned it
		var met: Array = Aim.stop(session, p, a, b, tick, seen, server.cart_seen(c), true, true)
		if m.met:
			server.hurt_thing(m.met, damage, p)
			log.things[m.met.id] = true
			stopped = "bell"
		elif met[0] < INF:
			b = a + (b - a).normalized() * met[0]
			stopped = met[1]
			if met[1] in ["bell", "screen", "thing"]:
				server.hurt_thing(met[2], damage, p)
				log.things[met[2].id] = true
			elif met[1] == "ring":
				met[2].kit.earn(damage * met[2].hero.charge_per_stopped)
			elif met[1] == "magnet":
				server.caught(met[2], damage, p, a)
			if met[1] != "cart" and is_out(p.kit):
				turn(p.kit, take(p.kit, FROM).distance_to(b))
				put(p.kit, AT, b)
	else: # on the way back nothing turns it, but a bell or wall it passes through is struck
		var crossed: Array = session.things.walls(tick).filter(func(t: RefCounted) -> bool: return Shape.cross_bell(a, b, t.pos, t.ability.thing_radius, t.ability.thing_height) >= 0.0)
		var screen: Array = session.things.screen(p.crew, a, b, tick, server.cart_seen(c))
		if screen[1]:
			crossed.append(screen[1])
		for t: RefCounted in crossed:
			if not log.things.has(t.id):
				log.things[t.id] = true
				server.hurt_thing(t, damage, p)
	var done: Dictionary = log.back if m.back else log.out
	for q: Node in session.players.values():
		if q.crew == p.crew or not q.alive or done.has(q.id) or not q.track.sample(seen):
			continue
		if not q.track.alive or q.track.life != q.life or q.track.act & Kit.ACT_WHAT == Kit.ACT_UNDER:
			continue
		if Gun.body_hit(a, b, q.track.pos, q.hero.body_radius, q.hero.body_height) < 0.0:
			continue
		# on the way back it hurts nobody through a wall, a bell or a ring
		if m.back and not _open(session, p, a, q.track.pos + Vector3(0, q.hero.body_height * 0.55, 0), tick, seen, server.cart_seen(c)):
			continue
		done[q.id] = true
		var dealt := damage
		if p.kit.memory[Unseen.FRESH] > 0: # his first hit after coming out
			dealt = roundi(damage * Unseen.FIRST_HIT)
			p.kit.memory[Unseen.FRESH] = 0
		server.damage(q, dealt, p.id, false, true)
		server.acted.emit({ability = "blade", player = p.id, tick = c.tick, used = seen, victim = q.id, back = m.back, damage = dealt, at = b})
	server.acted.emit({ability = "blade_at", player = p.id, tick = c.tick, at = b, back = m.back, stopped = stopped, caught = m.caught})


func _open(session: Node, p: Node, from: Vector3, to: Vector3, tick: int, seen: float, picture: float) -> bool:
	if Gun.wall_point(p.get_world_3d().direct_space_state, from, (to - from).normalized(), from.distance_to(to)).distance_to(to) > 0.05:
		return false
	return Aim.stop(session, p, from, to, tick, seen, picture, false)[0] == INF


func on_owner_died(_server: RefCounted, p: Node) -> void:
	_moved.erase(p)
	_struck.erase(p)


## If he dies it falls.
func on_death(kit: RefCounted) -> void:
	kit.memory[STATE] = IN


func shown(kit: RefCounted) -> int:
	return 0 if not is_out(kit) else OUT | (COMING if kit.memory[STATE] == BACK else 0)


func sounds(was: int, now: int) -> PackedStringArray:
	if now & HIDDEN:
		return PackedStringArray()
	if was & OUT and not now & OUT:
		return PackedStringArray(["reva_blade_catch"])
	if now & COMING and not was & COMING:
		return PackedStringArray(["reva_blade_turn"])
	return PackedStringArray()


# ---- for the key on screen

func usable(p: Node) -> bool:
	return not is_out(p.kit)


func pips(p: Node) -> PackedFloat32Array:
	return PackedFloat32Array([-1.0 if is_out(p.kit) else 1.0])
