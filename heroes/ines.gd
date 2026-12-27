extends "res://heroes/hero.gd"
## Ines, damage. Her old gun will not waste a bullet: what misses hangs in the air. See HEROES.md,
## kits/BUILD.md and abilities/ines_shots.gd.

const Hero := preload("res://heroes/hero.gd")
const Kit := preload("res://abilities/kit.gd")
const Shots := preload("res://abilities/ines_shots.gd")
const Recall := preload("res://abilities/ines_recall.gd")
const Reel := preload("res://abilities/ines_reel.gd")
const Bore := preload("res://abilities/ines_bore.gd")

const SPREAD_MOVING := 1.5 # degrees; none while she stands
const STANDING := 0.5 # metres a second: slower than this is standing


static func make() -> Hero:
	var h: Hero = load("res://heroes/ines.gd").new()
	h.key = "ines"
	h.title = "INES"
	h.body_height = 1.85
	h.look = "res://heroes/ines_look.gd"
	h.bot = "res://heroes/ines_bot.gd"
	h.draws_gun = true
	h.charge_per_damage = 1.5 # 40 damage is 1 s
	h.deed_cap = Ability.seconds(30)

	h.gun = Gun.Spec.new()
	h.gun.damage = 70
	h.gun.fire_ticks = Ability.seconds(1.0)
	h.gun.mag = 6
	h.gun.reload_ticks = Ability.seconds(1.8)
	h.gun.spread_deg = 0.0
	h.gun.full_range = 1000.0 # the same damage at any range
	h.gun.falloff_range = 1001.0
	h.gun.min_scale = 1.0
	h.gun.max_range = 200.0 # further than any line across the map

	h.abilities[Kit.ONE] = Recall.new()
	h.abilities[Kit.TWO] = Reel.new()
	h.abilities[Kit.ULTIMATE] = Bore.new()
	return h


func gun_spread(p: Node) -> float:
	var still: bool = p.grounded and not p.pulled() and Vector2(p.velocity.x, p.velocity.z).length() < STANDING
	return gun.spread_deg if still else SPREAD_MOVING


func on_shot(server: RefCounted, p: Node, c: RefCounted, from: Vector3, direction: Vector3, to: Vector3, victim: Node, stopped: String, thing: RefCounted) -> void:
	var at := Shots.miss_point(p, from, direction, to, victim, stopped, thing)
	if at != Vector3.INF:
		Shots.add_mark(server, p, c.tick, at)


func on_own_shot(_session: Node, p: Node, c: RefCounted, from: Vector3, direction: Vector3, to: Vector3, victim: Node, stopped: String, thing: RefCounted) -> void:
	var at := Shots.miss_point(p, from, direction, to, victim, stopped, thing)
	if at != Vector3.INF:
		Shots.predict(p, c.tick, at)


func server_tick(server: RefCounted, p: Node) -> void:
	Shots.fly(server, p)
	Shots.fade(p, server.now())


func on_death(server: RefCounted, p: Node) -> void:
	Shots.clear(server, p)
