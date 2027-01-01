extends "res://abilities/ability.gd"
## Empty the gun (right click). Everything left in the pistol in about a second: wild, and deadly up close. In the walk,
## whose barrel never runs dry, it is one barrel's worth. The shots are the gun's own, see heroes/lejen.gd.

const State := preload("res://abilities/lejen_state.gd")
const Kit := preload("res://abilities/kit.gd")

const EVERY := 10 # ticks between two shots
const SCATTER := 4.5 # degrees
const AFTER := 20 # ticks before the pistol fires as usual again
const MAG := 6


func _init() -> void:
	title = "Empty the gun"
	attacks = true
	windup = 8
	windup_holds_fire = true
	active = 90 # at most: it is over with the last shot
	wait = seconds(9.0)
	not_while = [Kit.ULTIMATE]
	ends_on_death = true
	early = 12
	refusal = ""
	dull = "lejen_dry"
	sound = "lejen_cock"
	shoots = "lejen_burst"


## Degrees its shots go astray.
static func scatter(kit: RefCounted) -> float:
	return SCATTER * (1.0 - kit.mods.card("tight_fan") / 100.0)


func can_start(p: Node, _c: RefCounted) -> bool:
	return State.walking(p.kit) or p.ammo > 0 and p.reload_end < 0


func usable(p: Node) -> bool:
	return can_start(p, null)


func over(p: Node, _c: RefCounted) -> bool:
	return p.kit.memory[State.BURST] <= 0 or p.kit.status[Kit.SILENCE] > 0


func predicted(p: Node, c: RefCounted, moment: Moment) -> void:
	match moment:
		Moment.LAND:
			p.kit.memory[State.BURST] = MAG if State.walking(p.kit) else p.ammo
			p.next_fire = mini(p.next_fire, c.tick)
		Moment.END:
			p.kit.memory[State.BURST] = 0
			p.next_fire = maxi(p.next_fire, c.tick + AFTER)


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, _eye: Vector3) -> void:
	if moment == Moment.LAND:
		server.acted.emit({ability = "empty", player = p.id, tick = c.tick, shots = p.kit.memory[State.BURST]})


func on_death(kit: RefCounted) -> void:
	kit.memory.fill(0)
