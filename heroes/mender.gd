extends RefCounted
## The new healer, support: Jubal, a man, and Pinto, the mutated creature on his shoulder, which does the work.
## See work/kits/MENDER.md; what his look reads is abilities/mender_state.gd.

const Hero := preload("res://heroes/hero.gd")
const Ability := preload("res://abilities/ability.gd")
const Kit := preload("res://abilities/kit.gd")
const State := preload("res://abilities/mender_state.gd")
const Spit := preload("res://abilities/mender_spit.gd")
const Quill := preload("res://abilities/mender_quill.gd")
const Leap := preload("res://abilities/mender_leap.gd")
const Fetch := preload("res://abilities/mender_fetch.gd")


static func make() -> Hero:
	var h := Hero.new()
	h.key = "mender"
	h.title = "JUBAL"
	h.health = 200
	h.eye = 1.66
	h.body_height = 1.85
	h.bot_reach = 26.0
	h.look = "res://heroes/mender_look.gd"
	h.bot = "res://heroes/mender_bot.gd"
	h.memory = State.WORDS
	h.charge_per_damage = 1.5 # 40 damage or healing is worth a second
	h.deed_cap = Ability.seconds(30)

	h.abilities[Kit.WEAPON] = Spit.new()
	h.abilities[Kit.ALT] = Quill.new()
	h.abilities[Kit.ONE] = Leap.new()
	h.abilities[Kit.ULTIMATE] = Fetch.new()
	return h
