extends "res://abilities/ability.gd"
## Azza's Q: a slow orb that takes heat out of the first enemy it touches. What it took flies back to her
## as a light everyone sees, through walls, and heals her when it arrives.
##
## The heal is one piece, not a healing per second: it does not compete with a lamp's or a kite's light
## (only the strongest of those counts, this comes on top), is not halved for being her own, and is cut by
## Salt and raised by Bandages like any healing.

const Flight := preload("res://abilities/flight.gd")
const Ink := preload("res://abilities/azza_ink.gd")
const Shape := preload("res://abilities/shape.gd")

const WINDUP_TICKS := 18
const DAMAGE := 50
const HEAL := 60
const SPEED := 16.0
const REACH := 22.0
const RADIUS := 0.25 # the orb is half a metre
const BACK := 18.0 # metres a second, the light
const HOME := 1.1 # metres over her feet it flies to
const THERE := 0.35
const LONGEST := 600 # ticks the light may be under way


func _init() -> void:
	title = "Drain"
	attacks = true
	windup = WINDUP_TICKS
	wait = seconds(10.0)
	sound = "azza_drain_windup"
	shot_radius = RADIUS
	shot_from_drawn = true
	shot_left = "azza_drain"
	shot_met = "azza_drain_hit"
	shot_met_sound = "azza_drain_gone"
	shot_met_body = "azza_drain_hit"
	shot_hum = "azza_drain_hum"
	thing_view = "res://abilities/azza_view.gd"


func _shot(p: Node, c: RefCounted, eye: Vector3) -> Flight.Shot:
	return Flight.make(p, slot, c, eye, c.look_direction(), SPEED, REACH)


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, eye: Vector3) -> void:
	if moment != Moment.LAND:
		return
	var shot := _shot(p, c, eye)
	server.flights.fire(server, p, shot, c, DAMAGE)
	server.acted.emit({ability = "drain", player = p.id, tick = c.tick, from = shot.from, direction = shot.direction})


func on_client(session: Node, p: Node, c: RefCounted, moment: Moment, eye: Vector3) -> bool:
	if moment == Moment.LAND:
		session.drawn_flights.add(_shot(p, c, eye))
	return false


func shot_ends(server: RefCounted, s: RefCounted, at: Vector3, _off: Vector3, victim: Node, _met: String, _thing: Object) -> bool:
	if not victim:
		return false # shields, lamps and the rest take it like any shot, and give nothing back
	var by: Node = server.session().by_slot(s.owner)
	if not by:
		return true
	var taken: float = server.damage(victim, DAMAGE, by.id)
	server.acted.emit({ability = "drained", player = by.id, tick = s.born, victim = victim.id, taken = taken})
	if taken > 0.0 and by.alive:
		var from: Vector3 = victim.track.pos if victim.track.sample(s.seen + s.age) else victim.global_position
		var now: int = server.now()
		var t: RefCounted = server.session().things.add(by, slot, from + Vector3(0, HOME, 0), now, now, now + LONGEST)
		server.flying.append(Light.new(by, t, HEAL + roundi(by.kit.mods.card("deep_drain"))))
	return true


## The stolen life on its way home, on the server: see server.flying.
class Light:
	var owner := 0 # slot
	var life := 0
	var heal := 0
	var at := Vector3.ZERO
	var thing: RefCounted

	func _init(p: Node, t: RefCounted, amount: int) -> void:
		owner = p.slot
		life = p.life
		heal = amount
		at = t.pos
		thing = t

	func step(server: RefCounted) -> bool:
		var session: Node = server.session()
		var p: Node = session.by_slot(owner)
		var now: int = server.now()
		if not p or not p.alive or p.life != life or now >= thing.gone:
			return _end(session, now, p, 0.0, "lost")
		var home: Vector3 = p.global_position + Vector3(0, HOME, 0)
		var next := at.move_toward(home, BACK / 60.0)
		for bell: RefCounted in session.things.walls(now): # nothing goes into or out of a bell
			if Shape.cross_bell(at, next, bell.pos, bell.ability.thing_radius, bell.ability.thing_height) >= 0.0:
				return _end(session, now, p, 0.0, "bell")
		at = next
		if at.distance_to(home) > THERE:
			return true
		return _end(session, now, p, server.heal(p, heal * p.kit.mods.healed(now)), "home")

	func _end(session: Node, now: int, p: Node, got: float, how: String) -> bool:
		session.things.remove(thing, now)
		if p:
			session.server.acted.emit({ability = "drain_back", player = p.id, tick = now, got = got, how = how})
		return false


## Where its light is drawn, see azza_view.gd.
func thing_loop(t: RefCounted, tick: float) -> Array:
	var p: Node = Session.by_slot(t.owner)
	if not p or not p.alive or tick < t.born or tick >= t.gone:
		return []
	return ["azza_drain_light", 0.0, t.pos.move_toward(p.view.global_position + Vector3(0, HOME, 0), BACK * (tick - t.born) / 60.0)]


func other_sounds() -> PackedStringArray:
	return [shot_left, shot_met_sound, shot_met_body, shot_hum, "azza_drain_light", "azza_drain_back"] # the last: the light has reached her


func shot_muzzle(own: bool) -> Vector3:
	return Ink.muzzle(own)


func shot_node(color: Color) -> Node3D:
	return preload("res://vfx/azza_orb.gd").new(color, RADIUS, true)
