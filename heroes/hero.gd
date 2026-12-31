extends RefCounted
## What makes a hero: numbers and abilities. Each hero is one file that fills one of these in;
## add it to list.gd and it can be picked. Nothing in net/ knows any hero.

const T := preload("res://sim/tuning.gd")
const Gun := preload("res://player/gun.gd")
const Ability := preload("res://abilities/ability.gd")
const Items := preload("res://abilities/items.gd")
const FIRE := preload("res://net/command.gd").FIRE

var index := 0 # place in list.gd; this is what is sent
var key := "" # --hero=key
var title := ""
var many := false # may be picked more than once per crew
var health := T.HEALTH
var speed := T.RUN_SPEED
var eye := T.PLAYER_EYE
# What shots and blows can hit. Walking uses the same narrow body for everyone, so every hero fits everywhere.
var body_radius := T.PLAYER_RADIUS
var body_height := T.PLAYER_HEIGHT
var gun: Gun.Spec # null: the weapon is an ability in slot 0
var abilities: Array = [null, null, null, null, null, null] # Ability per slot, see Kit
var look := "" # scene script that draws the hero, see heroes/look.gd
var bot := "" # script that adds to what a bot does
var draws_gun := false # its look draws the weapon, so the plain gun is not shown
var memory := 0 # words of 16 bits of predicted state its abilities keep, see Kit.memory
var deed_cap := 0 # most ticks of one charge that damage and healing may bring, 0 for no limit
var bot_reach := 25.0 # metres at which its left click hurts, for bots that want to break something

# Worked out by ready()
var used := PackedInt32Array() # slots with an ability
var charge := 0 # what the ultimate costs, 0 without one
var charge_per_damage := 0.0 # ticks of charge per point of damage dealt, and of healing done to others
var charge_per_stopped := 0.0 # and per point stopped by the ring or the bell
var shield := 0.0 # metres of ring this hero can hold up
var catcher: Ability # what this hero can hold up to take shots out of the air, null for nothing
var carrier: Ability # what this hero takes others along with, null for nothing
var health_step := 1 # health is sent in one byte, in steps of this


func ready(at: int) -> void:
	index = at
	health_step = ceili(health * (1.0 + Items.STEW_MOST) / 255.0) # and what Stew may add
	for slot in abilities.size():
		var a: Ability = abilities[slot]
		if a:
			a.slot = slot
			used.append(slot)
			charge = maxi(charge, a.cost)
			shield = maxf(shield, a.shield)
			if a.catches:
				catcher = a
			if a.takes_along:
				carrier = a


# ---- hooks. Nothing in net/ knows any hero: it calls these.

## The spread of its gun in degrees for the shot of this command. The same on both sides.
func gun_spread(_p: Node) -> float:
	return gun.spread_deg


## Every command of a living player with a gun, before it fires: whether it may. Part of step(), so the
## same rules as Ability.touch() apply.
func gun_step(_p: Node, _c: RefCounted) -> bool:
	return true


## Inside step(): whether the trigger is pulled in this command.
func wants_shot(_p: Node, c: RefCounted) -> bool:
	return c.held(FIRE)


## Inside step(): shots take nothing out of the magazine just now, and it is not loaded either.
func endless(_p: Node) -> bool:
	return false


## Inside step(): a shot has just gone off in this command.
func after_shot(_p: Node, _c: RefCounted) -> void:
	pass


## The gun as the shot of this command leaves it: its damage and range. The same on both sides.
func gun_now(_p: Node) -> Gun.Spec:
	return gun


## What a shot of it is drawn and heard as, going by what everyone can see of them (`bits`, see Kit.shown), "" for the
## plain one. For one whose ability does not fill the hands; else see Ability.shoots.
func shoots(_bits: int) -> String:
	return ""


## [rounds left, rounds in full] for the screen, empty for a weapon that needs none.
func rounds(p: Node) -> Array:
	return [p.ammo, gun.mag] if gun and gun.mag > 0 else []


## Server: `victim` of the other crew has just died by this player's hand.
func on_kill(_server: RefCounted, _p: Node, _victim: Node) -> void:
	pass


## Ticks from a shot of its gun to the next.
func fire_gap(p: Node) -> int:
	return p.kit.gap(gun.fire_ticks)


## What the gun's place among the keys on screen shows beyond ready and reloading, see heroes_link.gd.
func gun_door(_p: Node) -> Dictionary:
	return {}


## Server: a shot of its gun has been judged. `to` is where it stopped; `victim` the player hit or null;
## `stopped` what else it met ("", "bell", "thing", "ring") and `thing` the bell or thing.
func on_shot(_server: RefCounted, _p: Node, _c: RefCounted, _from: Vector3, _direction: Vector3, _to: Vector3, _victim: Node, _stopped: String, _thing: RefCounted) -> void:
	pass


## The owner's machine: the same for its own shot as it saw it. Never decides anything.
func on_own_shot(_session: Node, _p: Node, _c: RefCounted, _from: Vector3, _direction: Vector3, _to: Vector3, _victim: Node, _stopped: String, _thing: RefCounted) -> void:
	pass


## Server: every tick, after everybody's commands.
func server_tick(_server: RefCounted, _p: Node) -> void:
	pass


## Server: this player has just died.
func on_death(_server: RefCounted, _p: Node) -> void:
	pass
