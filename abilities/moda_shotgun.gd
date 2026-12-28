extends "res://abilities/ability.gd"
## Moda's shotgun (right click): a wind-up, then a cone of pellets that hit at once. Whoever takes most of
## them is pushed back.

const Gun := preload("res://player/gun.gd")
const Kit := preload("res://abilities/kit.gd")

const PELLETS := 9
const DAMAGE := 11 # a pellet
const CONE := 4.5 # degrees to each side: 9 in all
const FULL := 5.0 # metres at full damage, then less and less
const REACH := 14.0 # to nothing here
const PUSH_FROM := 5 # pellets
const PUSH := 3.5 # metres
const PUSH_SPEED := 14.0 # metres a second


func _init() -> void:
	title = "Shotgun"
	windup = seconds(0.25)
	wait = seconds(5.0)
	needs_view = true
	weapon = true
	windup_holds_fire = true
	sound = "moda_shotgun_wind"


## Where pellet `i` of the blast of this command goes: the same on both sides.
static func way(p: Node, c: RefCounted, i: int) -> Vector3:
	return Gun.spread(c.look_direction(), p.slot, c.tick * 16 + i + 1, CONE)


## What one pellet does at `metres`.
static func damage_at(metres: float) -> float:
	return DAMAGE * clampf((REACH - metres) / (REACH - FULL), 0.0, 1.0)


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, eye: Vector3) -> void:
	if moment != Moment.LAND:
		return
	var hit := {} # player -> [pellets, damage]
	var broken := {} # bell, thing or screen -> damage
	var ringed := {} # who holds the ring -> damage
	var taken := {} # who holds the magnet -> damage
	for i in PELLETS:
		var m: Dictionary = server.trace(p, c, eye, way(p, c, i), REACH)
		server.show_shot(p, eye, m.to)
		var hurt := damage_at(m.d) if m.d < INF else 0.0
		if hurt <= 0.0:
			continue
		if m.victim:
			var sum: Array = hit.get_or_add(m.victim, [0, 0.0])
			sum[0] += 1
			sum[1] += hurt
		elif m.met in ["bell", "thing", "screen"]:
			broken[m.thing] = broken.get(m.thing, 0.0) + hurt
		elif m.met == "ring":
			ringed[m.thing] = ringed.get(m.thing, 0.0) + hurt
		elif m.met == "magnet":
			taken[m.thing] = taken.get(m.thing, 0.0) + hurt
	for q: Node in hit:
		server.damage(q, roundi(hit[q][1]), p.id)
		if hit[q][0] >= PUSH_FROM:
			_push(server, p, q)
	for t: RefCounted in broken:
		server.hurt_thing(t, roundi(broken[t]), p)
	for q: Node in ringed:
		q.kit.earn(ringed[q] * q.hero.charge_per_stopped)
	for q: Node in taken:
		server.caught(q, roundi(taken[q]), p, eye)
	server.acted.emit({ability = "shotgun", player = p.id, tick = c.tick, asked = c.view,
			hit = hit.keys().map(func(q: Node) -> int: return q.id), pellets = hit.values().map(func(v: Array) -> int: return v[0]),
			stopped = broken.size() + ringed.size()})


## Straight back, as far as walls allow. Not someone who is dead, gone under or cannot be harmed.
func _push(server: RefCounted, p: Node, q: Node) -> void:
	if not q.alive or q.protected or q.kit.under > 0:
		return
	var off: Vector3 = (q.global_position - p.global_position) * Vector3(1, 0, 1)
	if off.length() < 0.01:
		return
	q.pull(q.global_position + off.normalized() * PUSH, PUSH_SPEED)


## The pure client draws its own pellets at once; the server's own player sees those it was judged by.
func on_client(session: Node, p: Node, c: RefCounted, moment: Moment, eye: Vector3) -> bool:
	if moment != Moment.LAND or session.server:
		return false
	var met := false
	for i in PELLETS:
		var m: Dictionary = session.client.trace(p, c, eye, way(p, c, i), REACH)
		p.shot.emit(eye, m.to)
		met = met or m.victim != null and damage_at(m.d) > 0.0
	return met
