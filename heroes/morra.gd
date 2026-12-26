extends RefCounted
## Morra, support. Walks with a kite over her and a bolt thrower in her hands. See HEROES.md.

const Hero := preload("res://heroes/hero.gd")
const Ability := preload("res://abilities/ability.gd")
const Kit := preload("res://abilities/kit.gd")
const Bolt := preload("res://abilities/morra_bolt.gd")
const Kite := preload("res://abilities/morra_kite.gd")
const Stake := preload("res://abilities/morra_stake.gd")
const Ride := preload("res://abilities/morra_ride.gd")
const Cloth := preload("res://abilities/morra_cloth.gd")


static func make() -> Hero:
	var h := Hero.new()
	h.key = "morra"
	h.title = "MORRA"
	h.health = 200
	h.bot_reach = 30.0
	h.eye = 1.55
	h.body_height = 1.68
	h.look = "res://heroes/morra_look.gd"
	h.bot = "res://heroes/morra_bot.gd"
	h.memory = 1 # Ride: whether the kite carries her
	h.charge_per_damage = 1.5 # 40 damage or healing is worth a second
	h.deed_cap = Ability.seconds(30.0)
	h.abilities[Kit.WEAPON] = Bolt.new()
	h.abilities[Kit.ONE] = Stake.new()
	h.abilities[Kit.TWO] = Ride.new()
	h.abilities[Kit.MOVE] = Kite.new()
	h.abilities[Kit.ULTIMATE] = Cloth.new()
	return h
