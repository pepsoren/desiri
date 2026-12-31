extends "res://abilities/ability.gd"
## The walk (Q). He slows to a walk and nothing slows, holds, staggers or shoves him. His barrel does not run dry, he
## takes half of all damage, and everyone near hears him come. It goes together with All hands.

const State := preload("res://abilities/lejen_state.gd")
const Kit := preload("res://abilities/kit.gd")

const PACE := 0.55 # of his running speed
const TAKES := 0.5 # of all damage
const HEARD := 30.0 # metres


func _init() -> void:
	title = "The walk"
	active = seconds(3.5)
	wait = seconds(16.0)
	free_hands = true
	ends_on_death = true
	early = 12
	sound = "lejen_walk"


func predicted(p: Node, _c: RefCounted, moment: Moment) -> void:
	if moment == Moment.START:
		p.kit.status[Kit.SLOW] = 0
		p.kit.status[Kit.HELD] = 0
		if p.pulled() and p.pull_slot < 0: # somebody's shove
			p.pull_off()
		p.ammo = p.hero.gun.mag
		p.reload_end = -1


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, _eye: Vector3) -> void:
	if moment == Moment.START:
		server.acted.emit({ability = "walk", player = p.id, tick = c.tick})


func steadies(kit: RefCounted) -> bool:
	return kit.phase[slot] == Phase.ACTIVE


func keeps_down(kit: RefCounted) -> bool:
	return kit.phase[slot] == Phase.ACTIVE


func toughens(kit: RefCounted) -> float:
	return TAKES if kit.phase[slot] == Phase.ACTIVE else 1.0


func pace(kit: RefCounted) -> float:
	return PACE * (1.0 + kit.mods.card("good_boots") / 100.0) if kit.phase[slot] == Phase.ACTIVE else 1.0


func shown(kit: RefCounted) -> int:
	return State.WALKS if kit.phase[slot] == Phase.ACTIVE else 0


func heavy(bits: int) -> float:
	return HEARD if bits & State.WALKS else 0.0


func sounds(was: int, now: int) -> PackedStringArray:
	return PackedStringArray(["lejen_walk_end"]) if was & State.WALKS and not now & State.WALKS else PackedStringArray()
