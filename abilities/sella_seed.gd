extends "res://abilities/ability.gd"
## Sella's E, the seed head: it opens over her, carries her 6 m up (less under a ceiling), and she floats
## for 5 s, steering, while pods rain by themselves where she looks. Enough damage to her while she is up
## tears it, and she comes down softly; so does pressing E again. The flight is part of Player.step(); the
## rain and the tearing are the server's.

const Kit := preload("res://abilities/kit.gd")
const Command := preload("res://net/command.gd")
const Pod := preload("res://abilities/sella_pod.gd")
const Lob := preload("res://abilities/lob.gd")
const Dash := preload("res://abilities/reva_dash.gd")
const Gun := preload("res://player/gun.gd")
const Shape := preload("res://abilities/shape.gd")

const WINDUP_TICKS := 60
const RISE := 6.0 # metres
const RISE_TICKS := 42
const RISE_SPEED := 10.0 # metres a second at most
const FLOAT := 300 # 5 s
const LIFT := 38.0 # metres a second, each second: it takes her up, it does not jerk her
const STEER := 6.8
const STEER_ACCEL := 17.0 # she hangs under something light: it gathers way, and drifts on when she lets go
const DRIFT := 6.5
const BOB := 0.35 # metres it sinks and comes up again as it hangs there
const BOB_TICKS := 150
const SINK := 3.5 # metres a second on the way down
const SINK_GAIN := 6.0 # metres a second, each second, up to that
const LAST := 720 # the longest it can take, all told
const TEAR := 120 # damage to her while up; 250 by the first rules, which her 180 health never lived to take
const CITY_TOP := 6.6 # metres her feet go no higher in the city, or she would see over its wall and leave it

const EVERY := 15 # 4 pods a second
const RAIN := 75
const RAIN_WIDE := 3.0
const AFTER_FIRST := 40 # one person, every hit after their first
const FALL_TIME := 0.6 # seconds a rained pod is on its way
const SCATTER := 1.3 # metres round where she looks
const LOOK := 40.0

# Kit.memory, after the pod's two
const T := 2 # commands since it opened
const FLAGS := 3
const FROM := 4 # the height she rose from, see _height()
const HURT := 5 # damage taken while up, counted by the server

const DOWN := 1 # on the way down
const TORN := 2
const LET_GO := 4 # the key has been up since it opened

# shown(), see sella_pod.gd for bit 1
const SHOWN_UP := 2
const SHOWN_DOWN := 4
const SHOWN_TORN := 8

var _struck := {} # server: owner slot -> {victim id: true}, of the rain that is falling


func _init() -> void:
	title = "Seed head"
	attacks = true
	windup = WINDUP_TICKS
	active = LAST
	cost = seconds(150.0)
	sound = "sella_seed_windup"
	ends_on_death = true


static func float_ticks(kit: RefCounted) -> int:
	return FLOAT + kit.mods.card_ticks("long_float")


static func up(kit: RefCounted) -> bool:
	return kit.phase[Kit.ULTIMATE] == Phase.ACTIVE and not kit.memory[FLAGS] & DOWN


static func _height(word: int) -> float:
	return (word - 32768) / 128.0


func predicted(p: Node, _c: RefCounted, moment: Moment) -> void:
	if moment == Moment.LAND:
		p.kit.memory[T] = 0
		p.kit.memory[FLAGS] = 0
		p.kit.memory[HURT] = 0
		p.kit.memory[FROM] = clampi(roundi(p.global_position.y * 128.0) + 32768, 0, 65535)


## The whole of her movement while it holds her.
func steers(p: Node, c: RefCounted) -> bool:
	var kit: RefCounted = p.kit
	var t: int = kit.memory[T]
	kit.memory[T] = t + 1
	if not c.held(Command.ULTIMATE):
		kit.memory[FLAGS] |= LET_GO
	elif kit.memory[FLAGS] & LET_GO and not kit.memory[FLAGS] & DOWN:
		kit.memory[FLAGS] |= DOWN
	if t >= RISE_TICKS + float_ticks(kit):
		kit.memory[FLAGS] |= DOWN
	var d: Vector2 = c.direction()
	var wish := (Basis(Vector3.UP, c.yaw) * Vector3(d.x, 0, d.y)).normalized() * STEER
	if kit.status[Kit.HELD] > 0:
		wish = Vector3.ZERO
	elif kit.status[Kit.SLOW] > 0:
		wish *= kit.slow_to / 100.0
	var step := 1.0 / 60.0
	var flat := Vector3(p.velocity.x, 0, p.velocity.z).move_toward(wish, (STEER_ACCEL if wish != Vector3.ZERO else DRIFT) * step)
	# never over an edge, into a room of theirs or out of the map: she must be able to walk on from where she lands
	if flat != Vector3.ZERO and _out(p, p.global_position + flat * 0.1):
		var along := [Vector3(flat.x, 0, 0), Vector3(0, 0, flat.z)].filter(func(v: Vector3) -> bool:
			return v != Vector3.ZERO and not _out(p, p.global_position + v * 0.1))
		flat = along[0] if along else Vector3.ZERO
	# on the way down it gathers speed: whoever only learns from the server that it is torn is barely moved
	var rise := maxf(-SINK, minf(p.velocity.y, 0.0) - SINK_GAIN * step)
	if not kit.memory[FLAGS] & DOWN:
		var top := _height(kit.memory[FROM]) + RISE
		if not MapData.terrain:
			top = minf(top, CITY_TOP)
		if t > RISE_TICKS:
			top -= BOB * (0.5 - 0.5 * cos(TAU * (t - RISE_TICKS) / BOB_TICKS))
		rise = move_toward(p.velocity.y, clampf((top - p.global_position.y) * 5.0, -2.0, RISE_SPEED), LIFT * step)
	p.velocity = flat + Vector3.UP * rise
	var walls: Array = p._bells(c.tick)
	for w: RefCounted in walls:
		p.velocity = Shape.limit(p.global_position, p.velocity, w.pos, w.ability.thing_radius, w.ability.thing_height)
	p.move_and_slide()
	p.grounded = p.is_on_floor()
	for w: RefCounted in walls:
		p._beside(w)
	p.flung = false
	return true


static func _out(p: Node, at: Vector3) -> bool:
	return Dash._kept_out(p, at) and not Dash._kept_out(p, p.global_position)


func over(p: Node, _c: RefCounted) -> bool:
	return p.kit.memory[FLAGS] & DOWN != 0 and p.grounded and p.kit.memory[T] > 1


func shown(kit: RefCounted) -> int:
	if kit.phase[slot] != Phase.ACTIVE:
		return 0
	if kit.memory[FLAGS] & TORN:
		return SHOWN_TORN
	return SHOWN_DOWN if kit.memory[FLAGS] & DOWN else SHOWN_UP


func sounds(was: int, now: int) -> PackedStringArray:
	var out := PackedStringArray()
	if now & SHOWN_UP and not was & SHOWN_UP:
		out.append("sella_seed_open")
	if now & SHOWN_DOWN and not was & SHOWN_DOWN:
		out.append("sella_seed_down")
	if now & SHOWN_TORN and not was & SHOWN_TORN:
		out.append("sella_seed_tear")
	if was & (SHOWN_UP | SHOWN_DOWN | SHOWN_TORN) and not now & (SHOWN_UP | SHOWN_DOWN | SHOWN_TORN):
		out.append("sella_seed_land")
	return out


func other_sounds() -> PackedStringArray:
	return ["sella_seed_open", "sella_seed_hum", "sella_seed_down", "sella_seed_tear", "sella_seed_land", "sella_rain_pod", "sella_rain_pop", "sella_seed_hit"]


## Server: damage to her while she is up tears it.
func on_damaged(server: RefCounted, p: Node, amount: float) -> void:
	if not up(p.kit):
		return
	p.kit.memory[HURT] = mini(65535, p.kit.memory[HURT] + roundi(amount))
	if p.kit.memory[HURT] >= TEAR:
		p.kit.memory[FLAGS] |= DOWN | TORN
		server.acted.emit({ability = "seed_torn", player = p.id, tick = server.now()})


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, _eye: Vector3) -> void:
	if moment == Moment.LAND:
		_struck[p.slot] = {}
		server.acted.emit({ability = "seed", player = p.id, tick = c.tick})


## The rain: from under the head, at what she looks at.
func serve(server: RefCounted, p: Node) -> void:
	var kit: RefCounted = p.kit
	if not p.alive or not up(kit):
		return
	var t: int = kit.memory[T]
	if t < RISE_TICKS or server.now() % EVERY != 0:
		return
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var eye: Vector3 = p.eye()
	var way := Basis.from_euler(Vector3(p.pitch, p.yaw, 0)) * Vector3.FORWARD
	var at := _aimed(server, p, space, eye, way)
	# scattered, the same way for the same tick
	var rng := RandomNumberGenerator.new()
	rng.seed = server.now() * 131 + p.slot
	var around := rng.randf() * TAU
	at += Vector3(cos(around), 0, sin(around)) * sqrt(rng.randf()) * SCATTER
	var from: Vector3 = eye + Vector3(cos(around + 2.0) * 0.6, 0.9, sin(around + 2.0) * 0.6)
	if space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, from, Gun.WORLD_LAYER)):
		from = eye
	var velocity := (at - from) / FALL_TIME + Vector3(0, 0.5 * Pod.GRAVITY * FALL_TIME, 0)
	var shot := Rained.new()
	shot.seed = self
	shot.owner = p.slot
	shot.by = p.id
	shot.crew = p.crew
	shot.from = from
	shot.direction = velocity.normalized()
	shot.speed = velocity.length()
	shot.gravity = Pod.GRAVITY
	shot.radius = Pod.RADIUS
	shot.reach = 80.0
	shot.damage = RAIN
	shot.launched = server.now()
	shot.born = -server.now()
	shot.picture = server.now()
	shot.news = "sella_rain"
	server.flying.append(shot)
	server.tell("sella_pod", [p.slot, shot.born, from, shot.direction, shot.launched, shot.speed])


## The first thing along her look: stone, or an enemy.
func _aimed(server: RefCounted, p: Node, space: PhysicsDirectSpaceState3D, eye: Vector3, way: Vector3) -> Vector3:
	var end := eye + way * LOOK
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, end, Gun.WORLD_LAYER | MapData.ALL_BARRIERS))
	if hit:
		end = hit.position
	for q: Node in server.session().players.values():
		if q.crew == p.crew or not q.alive:
			continue
		var d := Gun.body_hit(eye, end, q.global_position, q.hero.body_radius + 0.4, q.hero.body_height)
		if d >= 0.0:
			return q.global_position + Vector3(0, q.hero.body_height * 0.5, 0)
	if not hit: # the open sky: down to the floor under the far end
		var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(end, end + Vector3(0, -30, 0), Gun.WORLD_LAYER))
		if down:
			end = down.position
	return end


class Rained extends Lob.Shot:
	var seed: RefCounted

	func _init() -> void:
		basic = false

	func ends(server: RefCounted, thrower: Node, stop: Vector3, met: String, who: Variant, a: Vector3, b: Vector3) -> void:
		seed.pop(server, self, thrower, stop, met, who, (b - a).normalized())


## Server: a rained pod pops where it comes down, ripe. Whoever has been struck by this rain before takes
## less from every one after.
func pop(server: RefCounted, s: RefCounted, by: Node, stop: Vector3, met: String, who: Variant, way: Vector3) -> void:
	if met:
		var now: int = server.now()
		var at := stop - way * 0.15
		var direct: Object = who if met in ["player", "thing", "bell"] else null
		if met == "screen": # a shield takes the pod itself
			server.hurt_thing(who, RAIN, by)
		elif met == "ring":
			who.kit.earn(RAIN * who.hero.charge_per_stopped)
		var struck: Dictionary = _struck.get_or_add(s.owner, {})
		var got := Pod.reached(server, by, at, RAIN_WIDE, now, direct)
		var hit := {}
		for q: Node in got.people:
			hit[q.id] = AFTER_FIRST if struck.has(q.id) else RAIN
			if server.damage(q, hit[q.id], by.id, true) > 0.0:
				struck[q.id] = true
		for t: RefCounted in got.things + got.screens:
			server.hurt_thing(t, RAIN, by)
		for q: Node in got.rings:
			q.kit.earn(RAIN * q.hero.charge_per_stopped)
		server.acted.emit({ability = "sella_rain_pop", player = by.id, tick = now, at = at, hit = hit})
	server.tell("sella_pod_end", [s.owner, s.born, stop, met, -way])
