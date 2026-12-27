extends "res://abilities/ability.gd"
## Azza's left click: a small ball of black fire off the head of her staff. It hurts whom it hits and,
## less, those close to where it bursts. One a second: the core of her staff goes out and fills again.

const Flight := preload("res://abilities/flight.gd")
const Ink := preload("res://abilities/azza_ink.gd")
const Burst := preload("res://abilities/azza_burst.gd")

const DAMAGE := 75
const SPLASH := 30
const BURST := 2.0 # metres
const SPEED := 34.0
const REACH := 40.0
const LEAVES := 6 # ticks from the click
const WAIT := 54 # and these make one second of it


func _init() -> void:
	title = "Fireball"
	windup = LEAVES
	recover = WAIT
	sound = "azza_fire_draw"
	shot_from_drawn = true
	shot_left = "azza_fire"
	shot_met = "azza_fire_burst"
	shot_met_sound = "azza_fire_burst"
	shot_met_body = "azza_fire_hit"
	shot_passes = "azza_fire_pass"
	shot_bursts = true


## How full the core of her staff is, 0 just after one has left, from what her kit says.
static func full(kit: RefCounted) -> float:
	var phase: int = kit.phase[0]
	if phase == Phase.RECOVER:
		return 1.0 - clampf(float(kit.left[0]) / kit.pause_of(0), 0.0, 1.0) # shorter with attack speed
	return 1.0


func _shot(p: Node, c: RefCounted, eye: Vector3) -> Flight.Shot:
	return Flight.make(p, slot, c, eye, c.look_direction(), SPEED, REACH + p.kit.mods.card("far_fire"))


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, eye: Vector3) -> void:
	if moment != Moment.LAND:
		return
	var shot := _shot(p, c, eye)
	server.flights.fire(server, p, shot, c, DAMAGE)
	server.acted.emit({ability = "fireball", player = p.id, tick = c.tick, from = shot.from, direction = shot.direction})


func on_client(session: Node, p: Node, c: RefCounted, moment: Moment, eye: Vector3) -> bool:
	if moment == Moment.LAND:
		session.drawn_flights.add(_shot(p, c, eye))
	return false


func shot_ends(server: RefCounted, s: RefCounted, at: Vector3, off: Vector3, victim: Node, met: String, thing: Object) -> bool:
	var by: Node = server.session().by_slot(s.owner)
	if not by:
		return true
	var direct: Object = victim
	if met == "thing" or met == "bell": # it takes the whole of it
		direct = thing
	elif met == "screen": # a shield takes the ball itself
		server.hurt_thing(thing, DAMAGE, by)
	elif met == "ring":
		thing.kit.earn(DAMAGE * thing.hero.charge_per_stopped)
	var wide: float = BURST + by.kit.mods.card("wide_fire")
	var got := Burst.burst(server, by, at + off * 0.08, wide, func(_far: float, hit: bool) -> int: return DAMAGE if hit else SPLASH,
			direct, s.born + s.age, s.seen + s.age, s.picture + s.age, true)
	server.acted.emit({ability = "fire_burst", player = by.id, tick = s.born, at = at, direct = victim.id if victim else 0,
			hit = got.hit, objects = got.objects, stopped = got.stopped, met = met})
	return true


func other_sounds() -> PackedStringArray:
	return [shot_left, shot_met_sound, shot_met_body, shot_passes, "azza_core"] # the last: the core has filled again


func shot_muzzle(own: bool) -> Vector3:
	return Ink.muzzle(own)


func shot_node(color: Color) -> Node3D:
	return preload("res://vfx/azza_orb.gd").new(color, 0.11, false)
