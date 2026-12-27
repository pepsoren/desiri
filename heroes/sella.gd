extends RefCounted
## Sella, damage, holds ground. Lobbed spore pods that grow where they land, a mushroom that throws whoever
## steps on it, and a seed head to float under. Weak when rushed before she has planted anything. See
## HEROES.md.

const Hero := preload("res://heroes/hero.gd")
const Ability := preload("res://abilities/ability.gd")
const Kit := preload("res://abilities/kit.gd")
const Pod := preload("res://abilities/sella_pod.gd")
const Harvest := preload("res://abilities/sella_harvest.gd")
const Mushroom := preload("res://abilities/sella_mushroom.gd")
const Seed := preload("res://abilities/sella_seed.gd")


static func make() -> Hero:
	var h := Hero.new()
	h.key = "sella"
	h.title = "SELLA"
	h.health = 180
	h.eye = 1.0 # a child: her skull is at 1.12 m, and the coral over it does not count
	h.body_radius = 0.32
	h.body_height = 1.14
	h.bot_reach = 22.0
	h.look = "res://heroes/sella_look.gd"
	h.bot = "res://heroes/sella_bot.gd"
	h.memory = 6
	h.charge_per_damage = 1.5 # 40 damage takes 1 s off
	h.deed_cap = Ability.seconds(30)

	h.abilities[Kit.WEAPON] = Pod.new()
	h.abilities[Kit.ALT] = Harvest.new()
	h.abilities[Kit.ONE] = Mushroom.new()
	h.abilities[Kit.ULTIMATE] = Seed.new()
	return h
