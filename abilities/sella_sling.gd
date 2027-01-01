extends "res://abilities/ability.gd"
## Sella's Q, the mycelium sling: she draws a strand out between her hands with one big pod in it, whirls it round
## and lets it fly. It bursts on whatever it meets and breaks into three of her usual pods, which are flung out
## round the place, take hold and ripen like those she throws (sella_pod.gd). They go past people on their way.
## Shot down by nothing, stopped by what stops a throw. Only the server decides what it meets.

const Lob := preload("res://abilities/lob.gd")
const Burst := preload("res://abilities/azza_burst.gd")
const Kit := preload("res://abilities/kit.gd")
const Pod := preload("res://abilities/sella_pod.gd")
const Sling := preload("res://abilities/sella_sling.gd")

const WINDUP_TICKS := 42 # 0.7 s: drawn out, once round and over
const SPEED := 26.0
const RADIUS := 0.24
const DIRECT := 50
const NEAR := 30
const WIDE := 2.6 # metres its burst reaches
const PIECES := 3
const OUT := 3.1 # metres a second a piece is flung to its side
const UP := 5.4 # and off the surface: they come down about 2.4 m away

# the seventh thing told of a flying pod: what it is
const SEED := 0
const BIG := 1
const PIECE := 2


func _init() -> void:
	title = "Mycelium sling"
	attacks = true
	windup = WINDUP_TICKS
	recover = seconds(0.25)
	wait = seconds(12.0)
	early = 8
	needs_view = true
	sound = "sella_sling"
	not_while = [Kit.ULTIMATE]
	refusal = ""


static func speed_of(kit: RefCounted) -> float:
	return SPEED * (1.0 + kit.mods.card("far_lob") / 100.0)


static func hurts(kit: RefCounted, direct: bool) -> int:
	return (DIRECT if direct else NEAR) + int(kit.mods.card("heavy_pod"))


func other_sounds() -> PackedStringArray:
	return ["sella_sling_throw", "sella_sling_burst"]


class Slung extends Lob.Shot:
	var sling: RefCounted # the ability, this script

	func _init() -> void:
		basic = false

	func ends(server: RefCounted, thrower: Node, stop: Vector3, met: String, who: Variant, a: Vector3, b: Vector3) -> void:
		sling.burst(server, self, thrower, stop, met, who, a, b)


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, eye: Vector3) -> void:
	if moment != Moment.LAND:
		return
	var shot := Slung.new()
	shot.sling = self
	shot.owner = p.slot
	shot.by = p.id
	shot.crew = p.crew
	shot.from = eye
	shot.direction = c.look_direction()
	shot.speed = speed_of(p.kit)
	shot.gravity = Pod.GRAVITY
	shot.radius = RADIUS
	shot.reach = Pod.REACH
	shot.damage = hurts(p.kit, true)
	shot.launched = server.now()
	shot.born = c.tick
	shot.behind = server.now() - server.seen_by(p, c)
	shot.picture = server.cart_seen(c)
	shot.news = "sella_pod"
	server.flying.append(shot)
	var others: Array = server.session().players.keys().filter(func(id: int) -> bool: return id != p.id)
	if others:
		server.tell("sella_pod", [p.slot, c.tick, eye, shot.direction, shot.launched, shot.speed, BIG], others)
	server.acted.emit({ability = "sella_sling", player = p.id, tick = c.tick, from = eye, way = shot.direction})


func on_client(session: Node, p: Node, c: RefCounted, moment: Moment, eye: Vector3) -> bool:
	if moment == Moment.LAND:
		session.told.emit("sella_pod", [p.slot, c.tick, eye, c.look_direction(), c.tick, speed_of(p.kit), BIG])
	return false


## Server: the big one has come to the end of its way on the piece `a`->`b` of it.
func burst(server: RefCounted, s: RefCounted, by: Node, stop: Vector3, met: String, who: Variant, a: Vector3, b: Vector3) -> void:
	var way := (b - a).normalized()
	var normal := Vector3.UP
	var now: int = server.now()
	match met:
		"wall":
			var on: Dictionary = Pod.surface(by.get_world_3d().direct_space_state, a, b)
			normal = on.normal if on else -way
			if on:
				stop = on.position
		"cart":
			var hit: Array = server.session().cart.meet(a, b + way * 0.3, s.picture + s.age, 0.0)
			if hit[0] >= 0.0:
				stop = a + way * hit[0]
				normal = hit[1]
		"screen", "bell", "ring":
			normal = -way
	var at := stop + normal * 0.2
	if met in ["screen", "bell", "ring"]:
		at = stop - way * 0.2
	if met == "" or MapData.kept(at): # nowhere, or where nobody may be hurt
		server.tell("sella_pod_end", [s.owner, s.born, stop, "", normal])
		server.acted.emit({ability = "sella_sling_end", player = by.id, tick = s.born, met = met if met else "nothing", at = stop, hit = [], pieces = 0})
		return
	var direct: Object = null
	match met:
		"player", "thing", "bell":
			direct = who
		"screen": # a shield takes the pod itself
			server.hurt_thing(who, hurts(by.kit, true), by)
		"ring":
			who.kit.earn(hurts(by.kit, true) * who.hero.charge_per_stopped)
	server.tell("sella_pod_end", [s.owner, s.born, at, "sling", normal])
	var got := Burst.burst(server, by, at, WIDE, func(_far: float, hit: bool) -> int: return hurts(by.kit, hit),
			direct, now, s.launched - s.behind + s.age, s.picture + s.age)
	for i in PIECES:
		_fling(server, s, by, at, normal, i)
	server.acted.emit({ability = "sella_sling_end", player = by.id, tick = s.born, met = met, at = at, hit = got.hit, objects = got.objects, pieces = PIECES})


## Which way piece `i` goes off a surface facing `normal`: evenly round it, turned a little by which throw it was.
static func piece_way(normal: Vector3, i: int, born: int) -> Vector3:
	var side := normal.cross(Vector3.RIGHT if absf(normal.x) < 0.8 else Vector3.BACK).normalized()
	return normal * UP + side.rotated(normal, TAU * (i / float(PIECES) + fposmod(born * 0.381966, 1.0))) * OUT


func _fling(server: RefCounted, s: RefCounted, by: Node, at: Vector3, normal: Vector3, i: int) -> void:
	var velocity := piece_way(normal, i, s.born)
	var shot := Pod.Flying.new()
	shot.pod = by.hero.abilities[Kit.WEAPON]
	shot.piece = true
	shot.past = true
	shot.basic = false
	shot.owner = s.owner
	shot.by = s.by
	shot.crew = s.crew
	shot.from = at
	shot.direction = velocity.normalized()
	shot.speed = velocity.length()
	shot.gravity = Pod.GRAVITY
	shot.radius = Pod.RADIUS
	shot.reach = Pod.REACH
	shot.launched = server.now()
	shot.born = s.born + 1 + i # nothing else of hers is thrown so soon after
	shot.behind = s.behind
	shot.picture = s.picture + s.age
	shot.flown = s.age
	shot.news = "sella_pod"
	server.flying.append(shot)
	server.tell("sella_pod", [shot.owner, shot.born, at, shot.direction, shot.launched, shot.speed, PIECE])
