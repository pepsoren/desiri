extends RefCounted
## Merjensy, support. A caretaker robot who kept the lights on in an empty shelter. See HEROES.md and
## work/kits/BUILD.md.

const Hero := preload("res://heroes/hero.gd")
const Ability := preload("res://abilities/ability.gd")
const Kit := preload("res://abilities/kit.gd")
const Beam := preload("res://abilities/merjensy_beam.gd")
const Lamp := preload("res://abilities/merjensy_lamp.gd")
const Overload := preload("res://abilities/merjensy_overload.gd")
const Light := preload("res://abilities/merjensy_light.gd")


static func make() -> Hero:
	var h := Hero.new()
	h.key = "merjensy"
	h.title = "MERJENSY"
	h.health = 200
	h.eye = 2.0 # tall and thin
	h.body_height = 2.3
	h.look = "res://heroes/merjensy_look.gd"
	h.bot = "res://heroes/merjensy_bot.gd"
	h.charge_per_damage = 1.5 # 40 damage or healing is 1 s
	h.deed_cap = Ability.seconds(30)
	h.memory = Lamp.WORDS
	h.bot_reach = 17.0

	var beam := Beam.new()
	beam.active = 1 # with the rest, one hit every 0.1 s while held
	beam.recover = Ability.seconds(0.1) - 1
	beam.reach = 18.0
	beam.feed_reach = 30.0
	beam.damage = 8
	beam.sound = "beam_on"
	h.abilities[Kit.WEAPON] = beam

	var overload := Overload.new()
	overload.title = "Overload"
	overload.attacks = true
	overload.windup = Ability.seconds(0.8)
	overload.wait = Ability.seconds(10.0)
	overload.sound = "overload_start"
	h.abilities[Kit.ONE] = overload

	var lamp := Lamp.new()
	lamp.title = "Lamp"
	lamp.wait = Ability.seconds(4.0) # also when it only moves one
	lamp.reach = 12.0
	lamp.health = 75
	lamp.flight = Ability.seconds(0.5)
	lamp.rebuild = Ability.seconds(6.0)
	h.abilities[Kit.TWO] = lamp

	var light := Light.new()
	light.title = "Every light"
	light.windup = Ability.seconds(1.5)
	light.active = Ability.seconds(8.0)
	light.free_hands = true
	light.cost = Ability.seconds(150)
	light.sight = 18.0
	light.sound = "every_light_buzz"
	light.sound_everywhere = true
	h.abilities[Kit.ULTIMATE] = light
	return h
