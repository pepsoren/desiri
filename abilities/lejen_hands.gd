extends "res://abilities/ability.gd"
## All hands (E). A gun in each of his three hands. Each click fires all three at the crosshair, six times and never
## more: neither the walk nor a kill puts anything back. The shots are the gun's own, see heroes/lejen.gd.

const State := preload("res://abilities/lejen_state.gd")
const Kit := preload("res://abilities/kit.gd")

const CLICKS := 6
const LOWERS := 14 # ticks after the last click until the guns go down


func _init() -> void:
	title = "All hands"
	attacks = true
	windup = seconds(0.6)
	windup_holds_fire = true
	active = seconds(12.0) # at most: usually the last click ends it
	free_hands = true
	cost = seconds(150)
	ends_on_death = true
	early = 12
	sound = "lejen_hands"
	sound_everywhere = true


func over(p: Node, c: RefCounted) -> bool:
	return p.kit.memory[State.LEFT] <= 0 and c.tick >= p.next_fire - p.hero.gun.fire_ticks + LOWERS


func predicted(p: Node, c: RefCounted, moment: Moment) -> void:
	match moment:
		Moment.LAND:
			p.kit.memory[State.LEFT] = CLICKS
			p.ammo = p.hero.gun.mag # what they load last is the one he keeps
			p.reload_end = -1
			p.next_fire = mini(p.next_fire, c.tick)
		Moment.END:
			p.kit.memory[State.LEFT] = 0
			p.kit.memory[State.PRESS] = 0


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, _eye: Vector3) -> void:
	if moment in [Moment.LAND, Moment.END]:
		server.acted.emit({ability = "hands" if moment == Moment.LAND else "hands_end", player = p.id, tick = c.tick})


func shown(kit: RefCounted) -> int:
	return State.HANDS | kit.memory[State.LEFT] << State.LEFT_AT if kit.phase[slot] == Phase.ACTIVE else 0


func sounds(was: int, now: int) -> PackedStringArray:
	return PackedStringArray(["lejen_hands_end"]) if was & State.HANDS and not now & State.HANDS else PackedStringArray()
