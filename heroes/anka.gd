extends RefCounted
## Anka, front line. One hammer made of a crane's magnets, and a mechanical heart that can be started again.
## Nothing at all beyond 12 m. See work/kits/ANKA.md; what her look reads is abilities/anka_state.gd.

const Hero := preload("res://heroes/hero.gd")
const Ability := preload("res://abilities/ability.gd")
const Kit := preload("res://abilities/kit.gd")
const T := preload("res://sim/tuning.gd")
const State := preload("res://abilities/anka_state.gd")
const Hammer := preload("res://abilities/anka_hammer.gd")
const Magnet := preload("res://abilities/anka_magnet.gd")
const Charge := preload("res://abilities/anka_charge.gd")
const Restart := preload("res://abilities/anka_restart.gd")


static func make() -> Hero:
	var h := Hero.new()
	h.key = "anka"
	h.title = "ANKA"
	h.health = 450
	h.speed = T.RUN_SPEED * 0.92 # a little slower than the others
	h.eye = 1.72 # body as Sunday's
	h.body_radius = 0.55
	h.body_height = 2.05
	h.bot_reach = 3.4
	h.look = "res://heroes/anka_look.gd"
	h.bot = "res://heroes/anka_bot.gd"
	h.memory = State.WORDS
	h.charge_per_damage = 1.5 # a full enemy, 200 health, is worth 5 s
	h.charge_per_stopped = 0.5 # what the magnet takes
	h.deed_cap = Ability.seconds(30)

	h.abilities[Kit.WEAPON] = Hammer.new()
	h.abilities[Kit.ALT] = Magnet.new()
	h.abilities[Kit.ONE] = Charge.new()
	h.abilities[Kit.ULTIMATE] = Restart.new()
	return h
