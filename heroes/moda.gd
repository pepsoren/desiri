extends "res://heroes/hero.gd"
## Moda, front line. A huge, loud, bionic man whose right arm is a minigun. See work/kits/TWO.md.

const Hero := preload("res://heroes/hero.gd")
const Kit := preload("res://abilities/kit.gd")
const Minigun := preload("res://abilities/moda_minigun.gd")
const Shotgun := preload("res://abilities/moda_shotgun.gd")
const Wall := preload("res://abilities/moda_wall.gd")
const Rally := preload("res://abilities/moda_rally.gd")


static func make() -> Hero:
	var h: Hero = load("res://heroes/moda.gd").new()
	h.key = "moda"
	h.title = "MODA"
	h.health = 400
	h.speed = T.RUN_SPEED * 0.92 # a little slower than the others
	h.eye = 1.72 # body as Sunday's
	h.body_radius = 0.55
	h.body_height = 2.05
	h.look = "res://heroes/moda_look.gd"
	h.bot = "res://heroes/moda_bot.gd"
	h.draws_gun = true
	h.memory = Minigun.WORDS
	h.charge_per_damage = 1.5 # a full enemy, 200 health, is worth 5 s
	h.charge_per_stopped = 0.5 # what his shield takes
	h.deed_cap = Ability.seconds(30)

	h.gun = Gun.Spec.new()
	h.gun.damage = 9
	h.gun.fire_ticks = 5 # see fire_gap(): 11 a second
	h.gun.mag = 0 # none: it heats instead
	h.gun.spread_deg = Minigun.SPREAD_START
	h.gun.full_range = 16.0
	h.gun.falloff_range = 32.0
	h.gun.min_scale = 4.0 / 9.0
	h.gun.max_range = 45.0

	h.abilities[Kit.WEAPON] = Minigun.new()
	h.abilities[Kit.ALT] = Shotgun.new()
	h.abilities[Kit.ONE] = Wall.new()
	h.abilities[Kit.ULTIMATE] = Rally.new()
	return h


func gun_step(p: Node, c: RefCounted) -> bool:
	return abilities[Kit.WEAPON].run(p, c)


func fire_gap(p: Node) -> int:
	return abilities[Kit.WEAPON].gap(p.kit)


func gun_spread(p: Node) -> float:
	return abilities[Kit.WEAPON].spread(p.kit)


## The gun's place among the keys on screen: steaming, it is waiting.
func gun_door(p: Node) -> Dictionary:
	var left: int = p.kit.memory[Minigun.STEAM]
	return {"state": "wait", "left": left / 60.0, "fill": 1.0 - float(left) / Minigun.steam(p.kit)} if left > 0 else {}
