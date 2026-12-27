extends RefCounted
## Azza, damage. A staff that draws heat out of one place and lets it go in another: black fire, frost and
## the drain. Nothing to get away with. See HEROES.md.

const Hero := preload("res://heroes/hero.gd")
const Ability := preload("res://abilities/ability.gd")
const Kit := preload("res://abilities/kit.gd")
const Fireball := preload("res://abilities/azza_fireball.gd")
const Frost := preload("res://abilities/azza_frost.gd")
const Drain := preload("res://abilities/azza_drain.gd")
const Blackfire := preload("res://abilities/azza_blackfire.gd")


static func make() -> Hero:
	var h := Hero.new()
	h.key = "azza"
	h.title = "AZZA"
	h.health = 200
	h.body_radius = 0.37 # slim
	h.bot_reach = 30.0
	h.look = "res://heroes/azza_look.gd"
	h.bot = "res://heroes/azza_bot.gd"
	h.memory = Blackfire.WORDS
	h.charge_per_damage = 1.5 # 40 damage takes 1 s off
	h.deed_cap = Ability.seconds(30)

	h.abilities[Kit.WEAPON] = Fireball.new()
	h.abilities[Kit.ALT] = Frost.new()
	h.abilities[Kit.ONE] = Drain.new()
	h.abilities[Kit.ULTIMATE] = Blackfire.new()
	return h
