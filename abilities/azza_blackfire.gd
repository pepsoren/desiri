extends "res://abilities/ability.gd"
## Azza's E, Blackfire: a long loud wind-up, then a big slow black orb. It bursts on a wall, the ground,
## an enemy, at the end of its way or when she presses E again, and leaves black flames on the floor.
## The server judges the orb no further than her own commands have come, so that her E ends it where
## she saw it.

const Command := preload("res://net/command.gd")
const Flight := preload("res://abilities/flight.gd")
const Ink := preload("res://abilities/azza_ink.gd")
const Burst := preload("res://abilities/azza_burst.gd")
const Ground := preload("res://abilities/ground.gd")

const SPEED := 9.0
const REACH := 32.0
const RADIUS := 0.6 # the orb is 1.2 m
const BURST := 7.0
const MIDDLE := 150
const EDGE := 70
const FLAMES := 5.0 # metres the black flames lie
const BURNS := 4.0 # seconds
const EVERY := 12 # ticks between bites of the flames
const BITE := 5 # five bites a second: 25
const DROP := 7.0 # metres under the burst that flames still reach the floor
const RISE := 1.5 # how far over or under the flames' floor feet may be to burn

# Kit.memory words
const BORN := 0 # the low 16 bits of the command the orb left on
const WORDS := 1

# Thing.extra
const HEIGHT_STEP := 0.05 # metres: how high over the flames it burst
const NO_FLOOR := 1 << 15


func _init() -> void:
	title = "Blackfire"
	attacks = true
	windup = seconds(1.3)
	active = ceili(REACH / SPEED * TICKS) + 1
	cost = seconds(150)
	free_hands = true
	windup_speed = 0.5
	sound = "azza_black_windup"
	shot_radius = RADIUS
	shot_held = true
	shot_from_drawn = true
	shot_left = "azza_black"
	shot_met = ""
	shot_met_sound = "" # its Thing says it burst
	shot_hum = "azza_black_hum"
	thing_view = "res://abilities/azza_view.gd"


static func damage_at(far: float) -> int:
	return roundi(lerpf(MIDDLE, EDGE, clampf(far / BURST, 0.0, 1.0)))


## E again while it flies. `held` is still what the command before had down.
func over(p: Node, c: RefCounted) -> bool:
	return p.alive and c.held(Command.ULTIMATE) and not p.kit.held >> slot & 1


func predicted(p: Node, c: RefCounted, moment: Moment) -> void:
	if moment == Moment.LAND:
		p.kit.memory[BORN] = c.tick & 0xFFFF


func _age(p: Node, c: RefCounted) -> int:
	return (c.tick - p.kit.memory[BORN]) & 0xFFFF


func _shot(p: Node, c: RefCounted, eye: Vector3) -> Flight.Shot:
	return Flight.make(p, slot, c, eye, c.look_direction(), SPEED, REACH)


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, eye: Vector3) -> void:
	match moment:
		Moment.LAND:
			var shot := _shot(p, c, eye)
			server.flights.fire(server, p, shot, c, MIDDLE)
			server.acted.emit({ability = "blackfire", player = p.id, tick = c.tick, from = shot.from, direction = shot.direction})
		Moment.END:
			server.flights.end_at(p.slot, slot, _age(p, c))


func on_client(session: Node, p: Node, c: RefCounted, moment: Moment, eye: Vector3) -> bool:
	if moment == Moment.LAND:
		session.drawn_flights.add(_shot(p, c, eye))
	elif moment == Moment.END:
		session.drawn_flights.end_at(p.slot, slot, _age(p, c))
	return false


func shot_ends(server: RefCounted, s: RefCounted, at: Vector3, off: Vector3, victim: Node, met: String, thing: Object) -> bool:
	var by: Node = server.session().by_slot(s.owner)
	if not by:
		return true
	var direct: Object = victim
	if met == "thing" or met == "bell": # it takes the whole of it
		direct = thing
	elif met == "screen":
		server.hurt_thing(thing, MIDDLE, by)
	elif met == "ring":
		thing.kit.earn(MIDDLE * thing.hero.charge_per_stopped)
	var middle: Vector3 = at + off * 0.1
	var got := Burst.burst(server, by, middle, BURST, func(far: float, hit: bool) -> int: return MIDDLE if hit else damage_at(far),
			direct, s.born + s.age, s.seen + s.age, s.picture + s.age)
	# what stays behind, on the floor under it
	var space: PhysicsDirectSpaceState3D = by.get_world_3d().direct_space_state
	var down := Ground.ray(space, middle + Vector3(0, 0.05, 0), middle - Vector3(0, DROP, 0))
	var floored: bool = not down.is_empty() and down.normal.y > 0.5
	var on: Vector3 = down.position if floored else middle
	var now: int = server.now()
	var t: RefCounted = server.session().things.add(by, slot, on, now, now, now + _burns(by))
	server.session().things.set_extra(t, clampi(roundi((middle.y - on.y) / HEIGHT_STEP), 0, 0x7FFF) | (0 if floored else NO_FLOOR), now)
	server.acted.emit({ability = "black_burst", player = by.id, tick = s.born, at = at, age = s.age, direct = victim.id if victim else 0,
			hit = got.hit, objects = got.objects, stopped = got.stopped, met = met, floor = floored, flames = on})
	return true


func _burns(by: Node) -> int:
	return seconds(BURNS + by.kit.mods.card("long_flames"))


## Whether flames round `middle` lie under feet at `feet`: nothing solid in between, not above a room's door.
static func burns(session: Node, space: PhysicsDirectSpaceState3D, crew: int, middle: Vector3, feet: Vector3, tick: int) -> bool:
	var flat := Vector2(feet.x - middle.x, feet.z - middle.z).length()
	if flat > FLAMES or absf(feet.y - middle.y) > RISE + (flat * 0.35 if MapData.terrain else 0.0):
		return false
	return Burst.between(session, space, crew, middle + Vector3(0, 0.45, 0), feet + Vector3(0, 0.45, 0), tick, tick, tick, null, false)[0] == ""


func serve_thing(server: RefCounted, t: RefCounted) -> void:
	var now: int = server.now()
	if t.extra & NO_FLOOR or now < t.lands or now >= t.gone or (now - t.lands) % EVERY != 0:
		return
	var session: Node = server.session()
	var by: Node = session.by_slot(t.owner)
	if not by:
		return
	var space: PhysicsDirectSpaceState3D = by.get_world_3d().direct_space_state
	for q: Node in session.players.values():
		if q.crew != t.crew and q.alive and q.kit.under == 0 and burns(session, space, t.crew, t.pos, q.global_position, now):
			var taken: float = server.damage(q, BITE, by.id, true)
			if taken > 0.0:
				server.acted.emit({ability = "black_flames", player = by.id, tick = now, victim = q.id, taken = taken})
	for o: RefCounted in session.things.targets(t.crew, now):
		var shape: Dictionary = o.ability.thing_shape(o, now)
		if not shape.is_empty() and shape.centre.y - shape.height / 2.0 < t.pos.y + 0.6 and burns(session, space, t.crew, t.pos, o.pos, now):
			server.hurt_thing(o, BITE, by)


func thing_danger(t: RefCounted) -> float:
	return 0.0 if t.extra & NO_FLOOR else FLAMES


## Out of the black flames.
func bot_react(p: Node, c: RefCounted, brain: RefCounted, t: RefCounted, move: Vector3) -> Vector3:
	if t.ability != self or p.crew == t.crew or t.extra & NO_FLOOR or not t.stands(c.tick) or c.tick - t.born < int(12 * brain.level.notice):
		return move
	var off: Vector3 = p.global_position - t.pos
	if absf(off.y) > RISE + 1.0:
		return move
	off.y = 0
	if off.length() >= FLAMES + 0.6:
		return move if (off + move * 0.6).length() >= FLAMES + 0.3 else Vector3.ZERO
	return off.normalized() if off.length() > 0.05 else Vector3.RIGHT


func thing_sounds(t: RefCounted, tick: float) -> Array:
	var out := []
	if tick >= t.born and tick < t.born + 30:
		out.append(["azza_black_burst", "burst", false])
	if not t.extra & NO_FLOOR and tick >= t.gone - 24 and tick < t.gone:
		out.append(["azza_flames_end", "out", false])
	return out


func thing_loop(t: RefCounted, tick: float) -> Array:
	return ["azza_flames", FLAMES, t.pos] if not t.extra & NO_FLOOR and tick >= t.born + 8 and tick < t.gone - 20 else []


func other_sounds() -> PackedStringArray:
	return [shot_left, shot_hum, "azza_black_burst", "azza_flames", "azza_flames_end"]


func shot_muzzle(own: bool) -> Vector3:
	return Ink.muzzle(own)


func shot_node(color: Color) -> Node3D:
	return preload("res://vfx/azza_orb.gd").new(color, RADIUS, false)
