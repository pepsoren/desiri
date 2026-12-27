extends "res://abilities/ability.gd"
## Reva's Rush (Q): 40% faster for 4 s, and his steps are quiet. No wind-up.

const PERCENT := 40
const FASTER := 1.0 + PERCENT / 100.0
const SHOWN := 8 # reva_blade.gd RUSHING
const HIDDEN := 16 # reva_blade.gd HIDDEN


func _init() -> void:
	title = "Rush"
	active = seconds(4.0)
	wait = seconds(12.0)
	free_hands = true
	early = 12
	ends_on_death = true
	sound = "reva_rush"


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, _eye: Vector3) -> void:
	if moment == Moment.START:
		server.acted.emit({ability = "rush", player = p.id, tick = c.tick})


func haste(_kit: RefCounted) -> float:
	return FASTER


func shown(kit: RefCounted) -> int:
	return SHOWN if kit.phase[slot] == Phase.ACTIVE else 0


func quiet(bits: int) -> bool:
	return bits & SHOWN != 0


func sounds(was: int, now: int) -> PackedStringArray:
	if now & SHOWN and not was & SHOWN and not now & HIDDEN:
		return PackedStringArray([sound])
	if was & SHOWN and not now & (SHOWN | HIDDEN):
		return PackedStringArray(["reva_rush_end"])
	return PackedStringArray()
