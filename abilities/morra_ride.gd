extends "res://abilities/ability.gd"
## Up the line: she is pulled to just under her kite and it carries her, slowly and sinking a little, while
## she shoots; a jump lets go. All of it is her own predicted movement; the kite stands still from the first
## tick of the wind-up, so both sides aim the pull at the same place, and once she hangs there it goes with her.

const Kit := preload("res://abilities/kit.gd")
const Command := preload("res://net/command.gd")
const Kite := preload("res://abilities/morra_kite.gd")
const Above := preload("res://abilities/morra_sky.gd")

const SPEED := 12.0
const HANG := 240 # ticks
const GLIDE := Vector2(2.4, 0.4) # metres a second she steers, and sinks: a run is 7
const WING := 1.0 # metres of air the cloth needs to each side
const BELOW := 1.0 # metres between her head and the kite


func _init() -> void:
	title = "Ride"
	windup = seconds(0.5)
	sound = "ride_windup"
	active = seconds(7.0) # the way up and the four seconds
	wait = seconds(10.0)
	free_hands = true


static func target(p: Node, kite: RefCounted) -> Vector3:
	return kite.pos - Vector3(0, BELOW + p.hero.body_height, 0)


## A kite that is full size, in the air and in her hands.
func _kite(p: Node, tick: int) -> RefCounted:
	var t := Kite.kite(p.things, p.slot, tick)
	if not t or t.health <= 0 or Kite.mode(t) != Kite.FULL or Kite.is_staked(t) or Kite.is_reeling(t):
		return null
	return t


func usable(p: Node) -> bool:
	return _kite(p, p._tick) != null


func can_start(p: Node, c: RefCounted) -> bool:
	return p.kit.status[Kit.HELD] == 0 and _kite(p, c.tick) != null


func why_not(_p: Node) -> String:
	return "NO SKY"


func predicted(p: Node, c: RefCounted, moment: Moment) -> void:
	if moment == Moment.START:
		p.kit.memory[0] = 0
	if moment != Moment.LAND:
		return
	var t := Kite.kite(p.things, p.slot, c.tick)
	if t and t.health > 0 and not Kite.is_staked(t):
		p.pull(target(p, t), SPEED, slot)
	else:
		p.kit.left[slot] = 1


func arrived(p: Node) -> void:
	var t := Kite.kite(p.things, p.slot, p._tick)
	p.kit.memory[0] = int(t != null and p.global_position.distance_to(target(p, t)) < 0.3) # else something stopped her on the way
	p.kit.left[slot] = mini(p.kit.left[slot], HANG + p.kit.mods.card_ticks("long_ride"))


func holds(_p: Node) -> bool:
	return true


## It has her and goes where she goes.
static func glides(p: Node) -> bool:
	return p.alive and p.kit.phase[Kit.TWO] == Phase.ACTIVE and p.kit.memory[0] == 1 and not p.pulled()


func carries(p: Node) -> Vector2:
	return GLIDE if glides(p) else Vector2.ZERO


## The cloth over her goes through no wall and under no roof.
func has_room(p: Node, feet: Vector3) -> bool:
	var chest := feet + Vector3(0, 1.0, 0)
	var top := feet + Vector3(0, BELOW + p.hero.body_height, 0)
	if Above.blocked(chest, top + Vector3(0, 0.3, 0)):
		return false
	for way: Vector3 in [Vector3(WING, 0, 0), Vector3(-WING, 0, 0), Vector3(0, 0, WING), Vector3(0, 0, -WING)]:
		if Above.blocked(top, top + way):
			return false
	return true


## Q again or jump lets go, and so do a Toll and the ground. Damage does not.
func over(p: Node, c: RefCounted) -> bool:
	if not p.alive or p.kit.status[Kit.SILENCE] > 0 or p.kit.status[Kit.HELD] > 0:
		return true
	if c.held(Command.ABILITY_2) and not p.kit.held >> slot & 1 or c.held(Command.JUMP) and not p.jump_was:
		return true
	if p.grounded and glides(p):
		return true
	var t := Kite.kite(p.things, p.slot, c.tick)
	return not t or t.health <= 0
