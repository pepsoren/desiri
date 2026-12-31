extends "res://heroes/hero.gd"
## Lejen, damage. A gunman out of the stories people tell, with a third arm that holds the gun while the other two
## load it. See work/kits/LEJEN.md and abilities/lejen_state.gd.

const Hero := preload("res://heroes/hero.gd")
const Kit := preload("res://abilities/kit.gd")
const State := preload("res://abilities/lejen_state.gd")
const Empty := preload("res://abilities/lejen_empty.gd")
const Walk := preload("res://abilities/lejen_walk.gd")
const Hands := preload("res://abilities/lejen_hands.gd")

const MAG := 6
const DAMAGE := 45 # five of them kill
const PRESS_KEPT := 12 # ticks a click in All hands waits for the guns

var _emptied := Gun.Spec.new() # each shot of Empty the gun
var _three := Gun.Spec.new() # one click of All hands: three bullets, all to the crosshair


static func make() -> Hero:
	var h: Hero = load("res://heroes/lejen.gd").new()
	h.key = "lejen"
	h.title = "LEJEN"
	h.body_height = 1.86
	h.eye = 1.66
	h.look = "res://heroes/lejen_look.gd"
	h.bot = "res://heroes/lejen_bot.gd"
	h.draws_gun = true
	h.memory = State.WORDS
	h.charge_per_damage = 1.5 # 40 damage is 1 s
	h.deed_cap = Ability.seconds(30)

	h.gun = Gun.Spec.new()
	h.gun.damage = DAMAGE
	h.gun.fire_ticks = Ability.seconds(0.55)
	h.gun.mag = MAG
	h.gun.reload_ticks = Ability.seconds(1.4)
	h.gun.spread_deg = 0.0
	h.gun.full_range = 24.0
	h.gun.falloff_range = 45.0
	h.gun.min_scale = 0.6
	h.gun.max_range = 120.0

	h._emptied.damage = 28
	h._emptied.full_range = 7.0
	h._emptied.falloff_range = 18.0
	h._emptied.min_scale = 0.35
	h._emptied.max_range = 60.0

	h._three.damage = DAMAGE * 3
	h._three.full_range = h.gun.full_range
	h._three.falloff_range = h.gun.falloff_range
	h._three.min_scale = h.gun.min_scale
	h._three.max_range = h.gun.max_range

	h.abilities[Kit.ALT] = Empty.new()
	h.abilities[Kit.ONE] = Walk.new()
	h.abilities[Kit.ULTIMATE] = Hands.new()
	return h


## Before each shot: which way the gun fires in this command, and the other hands at their work.
func gun_step(p: Node, c: RefCounted) -> bool:
	var m: PackedInt32Array = p.kit.memory
	m[State.WAY] = State.ALL if State.all_hands(p.kit) else State.EMPTYING if m[State.BURST] > 0 else State.PISTOL
	var down: bool = c.held(FIRE)
	if down and m[State.DOWN] == 0:
		m[State.PRESS] = PRESS_KEPT
	elif m[State.PRESS] > 0:
		m[State.PRESS] -= 1
	m[State.DOWN] = int(down)
	if endless(p):
		p.reload_end = -1
	elif p.ammo <= 0 and p.reload_end < 0: # nobody has to tell them to
		p.reload_end = c.tick + roundi(p.kit.mods.reload(gun) / (1.0 + p.kit.quick))
	return true


func wants_shot(p: Node, c: RefCounted) -> bool:
	var m: PackedInt32Array = p.kit.memory
	match m[State.WAY]:
		State.ALL: # one click, one shot
			return m[State.PRESS] > 0 and m[State.LEFT] > 0
		State.EMPTYING:
			return true
	return c.held(FIRE)


## The walk never runs dry, and All hands has bullets of its own.
func endless(p: Node) -> bool:
	return State.walking(p.kit) or State.all_hands(p.kit)


func after_shot(p: Node, _c: RefCounted) -> void:
	var m: PackedInt32Array = p.kit.memory
	match m[State.WAY]:
		State.ALL:
			m[State.LEFT] -= 1
			m[State.PRESS] = 0
		State.EMPTYING:
			m[State.BURST] -= 1


func fire_gap(p: Node) -> int:
	return p.kit.gap(Empty.EVERY if p.kit.memory[State.WAY] == State.EMPTYING else gun.fire_ticks)


func gun_spread(p: Node) -> float:
	return Empty.scatter(p.kit) if p.kit.memory[State.WAY] == State.EMPTYING else 0.0


func gun_now(p: Node) -> Gun.Spec:
	var plain: Gun.Spec = gun
	match p.kit.memory[State.WAY]:
		State.EMPTYING:
			return _emptied
		State.ALL:
			plain = _three
	var more: float = p.kit.mods.card("long_barrel")
	if more <= 0.0:
		return plain
	var out := Gun.Spec.new()
	out.damage = plain.damage
	out.full_range = plain.full_range + more
	out.falloff_range = plain.falloff_range + more
	out.min_scale = plain.min_scale
	out.max_range = plain.max_range
	return out


func shoots(bits: int) -> String:
	return "lejen_all" if bits & State.HANDS else "lejen_shot"


func rounds(p: Node) -> Array:
	return [p.kit.memory[State.LEFT], MAG] if State.all_hands(p.kit) else [p.ammo, MAG]


## Whoever falls to him fills the gun, at once. Never the bullets of All hands.
func on_kill(_server: RefCounted, p: Node, _victim: Node) -> void:
	if not p.alive:
		return
	p.ammo = MAG
	p.reload_end = -1
	if p.kit.phase[Kit.ULTIMATE] == Kit.Phase.READY:
		p.kit.deed(p.kit.mods.card_ticks("word_spreads"))
