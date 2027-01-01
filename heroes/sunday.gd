extends RefCounted
## Sunday, front line. A gentle giant with a cracked bell on their back. See HEROES.md.

const Hero := preload("res://heroes/hero.gd")
const Ability := preload("res://abilities/ability.gd")
const Kit := preload("res://abilities/kit.gd")
const Swing := preload("res://abilities/swing.gd")
const Ring := preload("res://abilities/ring.gd")
const Drop := preload("res://abilities/drop.gd")
const Toll := preload("res://abilities/toll.gd")


static func make() -> Hero:
	var h := Hero.new()
	h.key = "sunday"
	h.title = "SUNDAY"
	h.health = 400
	h.eye = 1.72
	h.body_radius = 0.55
	h.body_height = 2.05
	h.bot_reach = 3.5
	h.look = "res://heroes/sunday_look.gd"
	h.bot = "res://heroes/sunday_bot.gd"
	h.charge_per_damage = 1.5 # a full enemy, 200 health, is worth 5 s
	h.charge_per_stopped = 0.5

	var clapper := Swing.new()
	clapper.windup = Ability.seconds(0.25)
	clapper.recover = Ability.seconds(0.9) - clapper.windup
	clapper.reach = 4.5
	clapper.half_angle = deg_to_rad(35)
	clapper.damage = 55
	h.abilities[Kit.WEAPON] = clapper

	var ring := Ring.new()
	ring.title = "Ring"
	ring.windup = Ability.seconds(0.5)
	ring.active = Ability.seconds(2.0)
	ring.wait = Ability.seconds(12.0)
	ring.free_hands = true
	ring.shield = 5.0
	ring.not_while = [Kit.TWO] # the bell is not on their back
	h.abilities[Kit.ONE] = ring

	var drop := Drop.new()
	drop.title = "Drop"
	drop.windup = Ability.seconds(0.7)
	drop.active = Ability.seconds(4.0)
	drop.wait = Ability.seconds(14.0)
	drop.free_hands = true
	drop.on_release = true
	drop.no_return = 12 # nearly down: it lands even if Sunday falls. Must not be under Things.NOTICE
	drop.not_while = [Kit.ONE]
	drop.reach = 12.0
	drop.health = 300
	drop.thing_solid = true
	drop.thing_radius = 1.1
	drop.thing_height = 2.8
	h.abilities[Kit.TWO] = drop

	var toll := Toll.new()
	toll.title = "Toll"
	toll.attacks = true
	toll.windup = Ability.seconds(1.5)
	toll.recover = Ability.seconds(0.4)
	toll.cost = Ability.seconds(150)
	toll.reach = 15.0
	toll.stagger = Ability.seconds(1.5)
	toll.slow_to = 40
	toll.not_while = [Kit.TWO]
	h.abilities[Kit.ULTIMATE] = toll
	return h
