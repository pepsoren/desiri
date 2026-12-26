extends RefCounted
## Reva, flank. One thrown blade and quick feet: see HEROES.md.

const Hero := preload("res://heroes/hero.gd")
const Ability := preload("res://abilities/ability.gd")
const Kit := preload("res://abilities/kit.gd")
const Blade := preload("res://abilities/reva_blade.gd")
const Dash := preload("res://abilities/reva_dash.gd")
const Rush := preload("res://abilities/reva_rush.gd")
const Unseen := preload("res://abilities/reva_unseen.gd")


static func make() -> Hero:
	var h := Hero.new()
	h.key = "reva"
	h.title = "REVA"
	h.health = 180
	h.speed = Tuning.RUN_SPEED * 1.08
	h.body_radius = 0.37 # slim
	h.bot_reach = 15.0
	h.look = "res://heroes/reva_look.gd"
	h.bot = "res://heroes/reva_bot.gd"
	h.memory = Unseen.WORDS
	h.charge_per_damage = 1.5 # 40 damage takes 1 s off
	h.deed_cap = Ability.seconds(30)

	var blade := Blade.new()
	blade.windup = Ability.seconds(0.12)
	h.abilities[Kit.WEAPON] = blade
	h.abilities[Kit.ALT] = Dash.new()
	h.abilities[Kit.ONE] = Rush.new()
	h.abilities[Kit.ULTIMATE] = Unseen.new()
	return h
