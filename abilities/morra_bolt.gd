extends "res://abilities/ability.gd"
## Morra's weapon: a glowing charge every 0.6 s that takes its time to get there, and hits harder the
## longer her kite has been up. The code calls a charge a bolt.

const Gun := preload("res://player/gun.gd")
const Flight := preload("res://abilities/flight.gd")
const Kite := preload("res://abilities/morra_kite.gd")

const DAMAGE := 45
const CHARGED := 58 # after ten seconds of flying
const SPEED := 60.0
const REACH := 40.0
const SPREAD := 0.5 # degrees


func _init() -> void:
	recover = seconds(0.6)


static func damage_at(charge: int) -> int:
	return roundi(lerpf(DAMAGE, CHARGED, clampf(float(charge) / Kite.CHARGE_TICKS, 0.0, 1.0)))


## What the next bolt does: a staked kite lends it nothing.
static func damage_of(p: Node) -> int:
	var st := Kite.state(p)
	return DAMAGE if st.peg != null and not st.reeling else damage_at(st.charge)


func _shot(p: Node, c: RefCounted, eye: Vector3) -> Flight.Shot:
	return Flight.make(p, slot, c, eye, Gun.spread(c.look_direction(), p.slot, c.tick, SPREAD), SPEED, REACH)


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, eye: Vector3) -> void:
	if moment != Moment.START:
		return
	var shot := _shot(p, c, eye)
	var damage := damage_of(p)
	server.flights.fire(server, p, shot, c, damage)
	server.acted.emit({ability = "bolt", player = p.id, tick = c.tick, damage = damage, from = shot.from, direction = shot.direction})


func on_client(session: Node, p: Node, c: RefCounted, moment: Moment, eye: Vector3) -> bool:
	if moment == Moment.START:
		session.drawn_flights.add(_shot(p, c, eye))
	return false


## Where the drawn charge leaves from, beside the eye its true line starts at: the machine in their
## hands, first person and as others see it.
func shot_muzzle(own: bool) -> Vector3:
	return Vector3(0.22, -0.2, 0) if own else Vector3(0.3, -0.37, 0)


## What is drawn on its way, see vfx/bolt.gd.
func shot_node(color: Color) -> Node3D:
	return preload("res://vfx/bolt.gd").new(color)
