extends RefCounted
## Korda, damage, with a little help for their crew: two sides of one tape. The first side ties threads and
## sets down the Loop; the far side, a turn of the reels away, lashes up close and plays an echo back. Weak
## alone on the first side, and nothing past 18 m on the far one. See HEROES.md.

const Hero := preload("res://heroes/hero.gd")
const Ability := preload("res://abilities/ability.gd")
const Kit := preload("res://abilities/kit.gd")
const State := preload("res://abilities/korda_state.gd")
const Tape := preload("res://abilities/korda_tape.gd")
const Flip := preload("res://abilities/korda_flip.gd")
const Loop := preload("res://abilities/korda_loop.gd")
const Playback := preload("res://abilities/korda_playback.gd")
const Marks := preload("res://abilities/korda_marks.gd")
const Reel := preload("res://abilities/korda_reel.gd")


static func make() -> Hero:
	var h := Hero.new()
	h.key = "korda"
	h.title = "KORDA"
	h.health = 200
	h.bot_reach = 25.0
	h.look = "res://heroes/korda_look.gd"
	h.bot = "res://heroes/korda_bot.gd"
	h.memory = State.WORDS
	h.charge_per_damage = 1.5 # 40 damage takes 1 s off
	h.deed_cap = Ability.seconds(30)

	h.abilities[Kit.WEAPON] = Tape.new()
	h.abilities[Kit.ALT] = Flip.new()
	h.abilities[Kit.ONE] = Loop.new()
	h.abilities[Kit.TWO] = Playback.new()
	h.abilities[Kit.MOVE] = Marks.new()
	h.abilities[Kit.ULTIMATE] = Reel.new()
	return h
