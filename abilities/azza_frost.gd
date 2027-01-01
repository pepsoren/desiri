extends "res://abilities/ability.gd"
## Azza's right click, the cold field: aimed at a spot on the floor like the bell. Frost creeps out over
## it and holds; enemies in it are slowed and can do everything else. It goes through the slow in kit.gd,
## so it wears off like any: after 3 s on end someone is free of it for a while.

const Ground := preload("res://abilities/ground.gd")
const Kit := preload("res://abilities/kit.gd")

const WINDUP_TICKS := 24
const CREEP := 24 # ticks the frost takes to spread
const HOLD := 4.0 # seconds
const THROW := 18.0 # metres
const RADIUS := 4.0
const SLOW_TO := 55 # percent of normal speed
const LINGER := 19 # commands the slow is set for: 0.3 s after leaving
const RISE := 1.2 # how far over or under its floor feet may be


func _init() -> void:
	title = "Cold field"
	attacks = true
	windup = WINDUP_TICKS
	wait = seconds(12.0)
	on_release = true
	sound = "azza_frost_windup"
	thing_radius = RADIUS
	refusal = "NO ROOM"
	thing_view = "res://abilities/azza_view.gd"


## The floor spot the aim names, or INF. Only the middle needs room: frost goes round things.
static func aim(p: Node, direction: Vector3, tick: int) -> Vector3:
	return Ground.find(p.get_world_3d().direct_space_state, p.eye(), direction, THROW, 0.35, 1.2, p.cart, tick - 1.0)


func can_start(p: Node, c: RefCounted) -> bool:
	p.kit.spot = aim(p, c.look_direction(), c.tick)
	return p.kit.spot != Vector3.INF


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, _eye: Vector3) -> void:
	var now: int = server.now()
	match moment:
		Moment.START:
			var lands := now + windup + CREEP
			var t = p.things.add(p, slot, p.kit.spot, now, lands, lands + seconds(HOLD + p.kit.mods.card("long_frost")))
			p.things.set_extra(t, roundi((RADIUS + p.kit.mods.card("wide_frost")) * 100.0), now)
			server.acted.emit({ability = "frost", player = p.id, tick = c.tick, at = t.pos, lands = t.lands})
		Moment.BREAK:
			p.things.cancel(p.things.of(p.slot, slot, now), now)


static func radius_of(t: RefCounted) -> float:
	return t.extra / 100.0 if t.extra else RADIUS


## Whether someone with their feet at `feet` stands in this frost.
func covers(t: RefCounted, p: Node, feet: Vector3, tick: int) -> bool:
	var flat := Vector2(feet.x - t.pos.x, feet.z - t.pos.z).length()
	if flat > radius_of(t) or absf(feet.y - t.pos.y) > RISE + (flat * 0.35 if MapData.terrain else 0.0):
		return false
	# nothing goes into or out of a bell, and it does not creep through a wall or a barrier
	if p.things.over(feet, tick) != p.things.over(t.pos + Vector3(0, 0.05, 0), tick):
		return false
	return not Ground.ray(p.get_world_3d().direct_space_state, t.pos + Vector3(0, 1.1, 0), feet + Vector3(0, 1.1, 0))


func touch(t: RefCounted, p: Node, c: RefCounted, _last: int) -> void:
	if t.ability != self or p.crew == t.crew or t.gone <= t.lands or not t.stands(c.tick):
		return
	if p.kit.under > 0 or p.is_safe(c.tick) or not covers(t, p, p.global_position, c.tick):
		return
	# a harder slow that still has longer to run stays as hard
	var to := mini(SLOW_TO, p.kit.slow_to) if p.kit.status[Kit.SLOW] > LINGER else SLOW_TO
	p.kit.affect(Kit.SLOW, LINGER, to)


## Out of an enemy's frost, straight.
func bot_react(p: Node, c: RefCounted, brain: RefCounted, t: RefCounted, move: Vector3) -> Vector3:
	if t.ability != self or p.crew == t.crew or brain.firm or t.gone <= c.tick or c.tick - t.born < int((24 + p.slot % 4 * 6) * brain.level.notice):
		return move
	var off: Vector3 = p.global_position - t.pos
	if absf(off.y) > RISE + 1.0:
		return move
	off.y = 0
	var wide := radius_of(t)
	if off.length() >= wide + 0.6:
		return move if (off + move * 0.6).length() >= wide + 0.3 else Vector3.ZERO
	if off.length() > wide:
		return move
	return off.normalized() if off.length() > 0.05 else Vector3.RIGHT


func thing_sounds(t: RefCounted, tick: float) -> Array:
	var out := []
	if t.gone <= t.lands:
		return out
	var creeps: int = t.born + windup
	if tick >= creeps and tick < creeps + 30:
		out.append(["azza_frost_creep", "creep", false])
	if tick >= t.gone - 18 and tick < t.gone:
		out.append(["azza_frost_thaw", "thaw", false])
	return out


func thing_loop(t: RefCounted, tick: float) -> Array:
	return ["azza_frost_loop", radius_of(t), t.pos] if tick >= t.lands and tick < t.gone - 12 else []


func other_sounds() -> PackedStringArray:
	return ["azza_frost_creep", "azza_frost_loop", "azza_frost_step", "azza_frost_thaw"]
