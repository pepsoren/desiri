extends "res://abilities/swing.gd"
## Anka's hammer (left click, held): slow swings from her right to her left and back, in turn. After a pause she has
## it at her right again, and the first one comes from there. Everyone in the
## sweep is hit once; what somebody built takes double. One that has begun is finished, unless she is staggered.

const State := preload("res://abilities/anka_state.gd")

const DAMAGE := 65
const REACH := 3.8 # metres from her eyes
const SWEEP := 110.0 # degrees, all of it
const BUILT := 2 # times that to bells, shields, lamps, machines, mushrooms and pegs
const WALKS := 0.85 # share of her speed while she winds up


func _init() -> void:
	super()
	title = "Hammer"
	windup = State.SWING_WINDUP
	recover = State.SWING_EVERY - State.SWING_WINDUP
	windup_speed = WALKS
	breaks = true
	reach = REACH
	half_angle = deg_to_rad(SWEEP / 2.0)
	damage = DAMAGE
	to_built = BUILT
	sound = "anka_swing"


func predicted(p: Node, c: RefCounted, moment: Moment) -> void:
	if moment == Moment.START:
		var last: int = p.kit.memory[State.SIDE]
		var now: int = c.tick & State.WHEN
		var paused: bool = (now - (last >> 1)) & State.WHEN > State.SWING_AGAIN
		p.kit.memory[State.SIDE] = now << 1 | (1 if paused else ~last & 1)


func landed(server: RefCounted, p: Node, c: RefCounted, eye: Vector3, people: int, things: int) -> void:
	if people + things > 0:
		server.tell("anka_hit", [p.slot, people, things, eye + c.look_direction() * REACH * 0.6])


func shown(kit: RefCounted) -> int:
	return State.bits(kit) # all of hers, once


func other_sounds() -> PackedStringArray:
	return ["anka_hit", "anka_hit_built"]
