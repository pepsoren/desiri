extends "res://abilities/ability.gd"
## His Q: over forward with the creature held up above him, down on its feet, and it jumps on with him the way he looks.
## All of it is his own predicted movement: a hop, then a throw as soon as they are on the ground.

const Kit := preload("res://abilities/kit.gd")
const State := preload("res://abilities/mender_state.gd")

const WAIT := 10.0
const HOP := 8.0 # metres a second, flat
const HOP_UP := 4.4 # 0.4 s in the air on level ground
const JUMP := 12.0
const JUMP_UP := 8.6 # 0.78 s, 1.7 m high
const LONGEST := 60 # ticks without ground under them, then there is no jump
const LEAST := 8 # ticks before what they stand on counts


func _init() -> void:
	title = "Leap"
	active = LONGEST
	wait = seconds(WAIT)
	refusal = "HELD"
	early = 10
	sound = "mender_leap"
	sound_at_once = true


## Whether `p` is anywhere in it, from the hop to coming down: for the ear.
static func in_it(p: Node) -> bool:
	var act: int = p.kit.act() if p.is_local else p.track.act
	return State.shown_of(p) & State.JUMPED != 0 or act & Kit.ACT_WHAT == (Kit.ONE + 1 | Phase.ACTIVE << 3)


func other_sounds() -> PackedStringArray:
	return ["mender_bound", "mender_down"]


func can_start(p: Node, _c: RefCounted) -> bool:
	return p.kit.status[Kit.HELD] == 0


func _way(c: RefCounted) -> Vector3:
	return Basis(Vector3.UP, c.yaw) * Vector3.FORWARD


func predicted(p: Node, c: RefCounted, moment: Moment) -> void:
	match moment:
		Moment.START:
			p.kit.memory[State.FLAGS] &= ~State.IN_JUMP
			p.pull_off()
			p.fling(_way(c) * HOP + Vector3(0, maxf(HOP_UP, p.velocity.y), 0))
		Moment.END:
			if p.grounded and p.kit.status[Kit.HELD] == 0:
				var more: float = 1.0 + p.kit.mods.card("strong_legs") / 100.0
				p.fling(_way(c) * JUMP * more + Vector3(0, JUMP_UP, 0))
				p.kit.memory[State.FLAGS] |= State.IN_JUMP


func over(p: Node, _c: RefCounted) -> bool:
	return p.kit.status[Kit.HELD] > 0 or p.grounded and p.kit.left[slot] <= p.kit.mods.active(self) - LEAST


func after_move(p: Node, _c: RefCounted) -> void:
	if p.kit.memory[State.FLAGS] & State.IN_JUMP and (p.grounded or p.pulled()):
		p.kit.memory[State.FLAGS] &= ~State.IN_JUMP


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, _eye: Vector3) -> void:
	if moment == Moment.START:
		server.acted.emit({ability = "leap", player = p.id, tick = c.tick})
	elif moment == Moment.END and p.kit.memory[State.FLAGS] & State.IN_JUMP:
		server.tell("mender_bound", [p.slot, p.global_position])
		server.acted.emit({ability = "bound", player = p.id, tick = c.tick})


func on_death(kit: RefCounted) -> void:
	kit.memory[State.FLAGS] = 0
