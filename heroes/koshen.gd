extends RefCounted
## Koshen, flank. A digging mutant, born underground and nearly blind, with the old warning sign he was
## found under on his back. See HEROES.md and kits/BUILD.md.

const Hero := preload("res://heroes/hero.gd")
const Ability := preload("res://abilities/ability.gd")
const Kit := preload("res://abilities/kit.gd")
const Claws := preload("res://abilities/koshen_claws.gd")
const Rubble := preload("res://abilities/koshen_rubble.gd")
const Dig := preload("res://abilities/koshen_dig.gd")
const Listen := preload("res://abilities/koshen_listen.gd")
const CaveIn := preload("res://abilities/koshen_cavein.gd")
const VIEW := "res://abilities/koshen_view.gd"


static func make() -> Hero:
	var h := Hero.new()
	h.key = "koshen"
	h.title = "KOSHEN"
	h.health = 250
	h.eye = 1.52 # hunched
	h.body_radius = 0.45
	h.body_height = 1.75
	h.bot_reach = 3.0
	h.look = "res://heroes/koshen_look.gd"
	h.bot = "res://heroes/koshen_bot.gd"
	h.charge_per_damage = 1.5 # 40 damage takes 1 s off
	h.deed_cap = Ability.seconds(30)

	var claws := Claws.new()
	claws.windup = Ability.seconds(0.15)
	claws.recover = Ability.seconds(0.6) - claws.windup
	claws.reach = 2.5
	claws.half_angle = deg_to_rad(45)
	claws.damage = 50
	claws.world_look = VIEW
	claws.sound = "claw_swing"
	h.abilities[Kit.WEAPON] = claws

	var rubble := Rubble.new()
	rubble.title = "Rubble"
	rubble.windup = Ability.seconds(0.3)
	rubble.recover = Ability.seconds(0.9) - rubble.windup
	rubble.damage = 50
	rubble.speed = 30.0
	rubble.gravity = 15.0
	rubble.reach = 30.0
	rubble.spread_deg = 1.0
	rubble.world_look = VIEW
	rubble.sound = "rubble_lift"
	h.abilities[Kit.ALT] = rubble

	var listen := Listen.new()
	listen.title = "Listen"
	listen.windup = Ability.seconds(0.4)
	listen.active = Ability.seconds(3.0)
	listen.wait = Ability.seconds(10.0)
	listen.still_windup = true
	listen.still_active = true
	listen.ends_on_death = true
	listen.reach = 18.0
	listen.world_look = VIEW
	listen.sound = "listen_plant"
	h.abilities[Kit.ONE] = listen

	var dig := Dig.new()
	dig.title = "Dig"
	dig.windup = Ability.seconds(0.9)
	dig.stay = Ability.seconds(6.0)
	dig.active = Ability.seconds(9.0) # in truth until the holes close, see over()
	dig.wait = Ability.seconds(14.0)
	dig.free_hands = true
	dig.on_release = true
	dig.still_windup = true
	dig.no_return = 12 # nearly open: a Toll no longer stops it. Must not be under Things.NOTICE
	dig.world_look = VIEW
	dig.sound = "dig_scrape"
	h.abilities[Kit.TWO] = dig

	var cave := CaveIn.new()
	cave.title = "Cave-in"
	cave.attacks = true
	cave.windup = Ability.seconds(2.0) # the cracking: it can be stopped, at half the charge
	cave.recover = Ability.seconds(0.4)
	cave.cost = Ability.seconds(150)
	cave.on_release = true
	cave.no_return = 12
	cave.reach = 20.0
	cave.radius = 6.0
	cave.rise = 1.5
	cave.damage = 100
	cave.hold = Ability.seconds(2.5)
	cave.world_look = VIEW
	cave.sound = "cave_start"
	h.abilities[Kit.ULTIMATE] = cave
	return h
