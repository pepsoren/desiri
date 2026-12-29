extends RefCounted
## Bali, flank: a spear, and for a while his empty hands. See work/kits/BALI.md; what his look, his effects and his sounds
## read is abilities/bali_state.gd.

const Hero := preload("res://heroes/hero.gd")
const Ability := preload("res://abilities/ability.gd")
const Kit := preload("res://abilities/kit.gd")
const T := preload("res://sim/tuning.gd")
const State := preload("res://abilities/bali_state.gd")
const Thrust := preload("res://abilities/bali_thrust.gd")
const Leap := preload("res://abilities/bali_leap.gd")
const Vault := preload("res://abilities/bali_vault.gd")
const Throw := preload("res://abilities/bali_throw.gd")


static func make() -> Hero:
	var h := Hero.new()
	h.key = "bali"
	h.title = "BALI"
	h.health = 200
	h.speed = T.RUN_SPEED * 1.05
	h.eye = 1.64
	h.body_height = 1.82
	h.bot_reach = 3.3
	h.look = "res://heroes/bali_look.gd"
	h.bot = "res://heroes/bali_bot.gd"
	h.memory = State.WORDS
	h.charge_per_damage = 1.5 # 40 damage is worth a second
	h.deed_cap = Ability.seconds(30)

	h.abilities[Kit.WEAPON] = Thrust.new()
	h.abilities[Kit.ALT] = Leap.new()
	h.abilities[State.SPEAR] = Throw.new()
	h.abilities[State.VAULT] = Vault.new()
	return h
