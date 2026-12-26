extends "res://abilities/ability.gd"
## Reva's Unseen (E): invisible until he throws, at most 12 s. Nearer than SHIMMER an enemy sees a faint
## shimmer; further off the server does not send them his place (net/server_side.gd hidden()). Being hurt
## makes him flicker into sight; lamps, Listen and Every light show him as always. While unseen he counts
## for neither the point nor the cart. His first hit within a second of coming out does half as much again.

const SHIMMER := 4.0 # metres
const FLICKERS := 24 # commands, 0.4 s
const FRESH_FOR := 60 # commands after coming out
const PERCENT := 50 # more on the first hit after coming out
const FIRST_HIT := 1.0 + PERCENT / 100.0
const SHOWN := 16 # reva_blade.gd HIDDEN
const FLICKERING := 32 # reva_blade.gd FLICKER

# Kit.memory words, after the dash's
const FLICKER := 16
const FRESH := 17
const WORDS := 18 # all of Reva's


func _init() -> void:
	title = "Unseen"
	windup = seconds(0.5)
	active = seconds(12.0)
	cost = seconds(150)
	free_hands = true
	ends_on_death = true
	sound = "reva_unseen_windup"


func predicted(p: Node, _c: RefCounted, moment: Moment) -> void:
	var Blade := load("res://abilities/reva_blade.gd")
	if moment == Moment.LAND:
		p.kit.memory[Blade.STATE] = Blade.IN # a blade still out goes with him
		p.kit.memory[FLICKER] = 0
	elif moment == Moment.END:
		p.kit.memory[FRESH] = FRESH_FOR
		p.kit.memory[FLICKER] = 0


func age(kit: RefCounted) -> void:
	for word: int in [FLICKER, FRESH]:
		if kit.memory[word] > 0:
			kit.memory[word] -= 1


func on_death(kit: RefCounted) -> void:
	kit.memory[FLICKER] = 0
	kit.memory[FRESH] = 0


func on_hurt(kit: RefCounted) -> void:
	if kit.phase[slot] == Phase.ACTIVE:
		kit.memory[FLICKER] = FLICKERS


func unseen(kit: RefCounted) -> bool:
	return kit.phase[slot] == Phase.ACTIVE


func hidden_beyond(kit: RefCounted) -> float:
	return SHIMMER - kit.mods.card("thin_air") if kit.phase[slot] == Phase.ACTIVE and kit.memory[FLICKER] == 0 else 0.0


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, _eye: Vector3) -> void:
	if moment == Moment.LAND:
		server.acted.emit({ability = "unseen", player = p.id, tick = c.tick})


func shown(kit: RefCounted) -> int:
	if kit.phase[slot] != Phase.ACTIVE:
		return 0
	return SHOWN | (FLICKERING if kit.memory[FLICKER] > 0 else 0)


func veiled(bits: int) -> bool:
	return bits & SHOWN != 0


func quiet(bits: int) -> bool:
	return bits & SHOWN != 0


func sounds(was: int, now: int) -> PackedStringArray:
	if was & SHOWN and not now & SHOWN:
		return PackedStringArray(["reva_unseen_end"])
	return PackedStringArray()
