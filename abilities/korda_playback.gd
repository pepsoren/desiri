extends "res://abilities/ability.gd"
## Korda's Q on the far side, Playback: a strip of tape that marks the first enemy it touches. An echo of them
## stands where they stood three seconds ago, and Korda's own crew can shoot it: most of what it takes reaches
## the marked one wherever they are, some of it those beside them. At most 100 reaches them.
## The server keeps the places people have been; only places where they were in play and could be seen.

const State := preload("res://abilities/korda_state.gd")
const Flight := preload("res://abilities/flight.gd")
const Kit := preload("res://abilities/kit.gd")
const Ground := preload("res://abilities/ground.gd")
const Things := preload("res://abilities/things.gd")

const WINDUP_TICKS := 18 # 0.3 s
const WAIT := 10.0 # seconds, half of it for a miss
const SPEED := 40.0
const REACH := 25.0
const LASTS := 240 # the mark and the echo, 4 s
const BACK := 180 # ticks: where they stood 3 s ago
const BUDGET := 100 # damage that can reach the marked one
const CARRIED := 0.6 # share of a hit on the echo that reaches them
const BESIDE := 0.3 # and that reaches each of their crew near them
const NEAR := 2.5 # metres
const YAWS := 16 # steps of the way it faces

var _been := {} # server: player slot -> [[tick, place, yaw, life, whether it may be shown]], oldest first
var _last := -1 # the tick they were last written down
var _owed := {} # server: echo id (not the echo: it holds this ability) -> [damage not yet carried, not yet spread, budget left]


func _init() -> void:
	title = "Playback"
	attacks = true
	windup = WINDUP_TICKS
	wait = seconds(WAIT)
	needs_view = true
	sound = "korda_playback_wind"
	shot_radius = 0.25
	shot_from_drawn = true
	shot_left = "korda_playback"
	shot_met = "korda_playback_end"
	shot_met_sound = "korda_playback_wall"
	thing_radius = 0.4
	thing_height = 1.8
	thing_target = true
	thing_view = "res://abilities/korda_view.gd"


func keyed(kit: RefCounted) -> bool:
	return State.far(kit)


func beside(p: Node) -> float:
	return p.kit.left[Kit.ONE] / 60.0 if p.kit.phase[Kit.ONE] == Phase.WAITING else 0.0


static func _shot(p: Node, slot_of: int, c: RefCounted, eye: Vector3) -> Flight.Shot:
	return Flight.make(p, slot_of, c, eye, c.look_direction(), SPEED, REACH)


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, eye: Vector3) -> void:
	if moment != Moment.LAND:
		return
	var shot := _shot(p, slot, c, eye)
	server.flights.fire(server, p, shot, c, 0)
	server.acted.emit({ability = "playback", player = p.id, tick = c.tick, from = shot.from, direction = shot.direction})


func on_client(session: Node, p: Node, c: RefCounted, moment: Moment, eye: Vector3) -> bool:
	if moment == Moment.LAND:
		session.drawn_flights.add(_shot(p, slot, c, eye))
	return false


func shot_node(_color: Color) -> Node3D:
	return preload("res://abilities/korda_shapes.gd").strip()


## The strip hurts nobody and nothing: it marks, or it has missed.
func shot_ends(server: RefCounted, s: RefCounted, _at: Vector3, _off: Vector3, victim: Node, _met: String, _thing: Object) -> bool:
	var shooter: Node = server.session().by_slot(s.owner)
	if not shooter:
		return true
	if victim and _mark(server, shooter, victim):
		return true
	var left: int = shooter.kit.left[slot]
	if shooter.kit.phase[slot] == Phase.WAITING or shooter.kit.phase[slot] == Phase.RECOVER:
		shooter.kit.left[slot] = maxi(1, left - shooter.kit.mods.wait(self) / 2)
	server.acted.emit({ability = "miss", player = shooter.id, tick = server.now()})
	return true


## Into a magnet: a miss like any other.
func shot_caught(server: RefCounted, s: RefCounted) -> void:
	shot_ends(server, s, Vector3.ZERO, Vector3.ZERO, null, "magnet", null)


## The echo that marks `p` at `tick`, or null.
static func marked(things: RefCounted, p: Node, tick: int) -> RefCounted:
	for t in things.all:
		if t.ability.get_script() == load("res://abilities/korda_playback.gd") and t.extra & 0xFFF == p.slot | p.life << 8 and tick < t.gone and t.health > 0:
			return t
	return null


func _mark(server: RefCounted, p: Node, victim: Node) -> bool:
	if not victim.alive or victim.protected or victim.kit.under > 0:
		return false
	var now: int = server.now()
	var was := stood(victim.slot, victim.life, now - BACK)
	if not was:
		return false
	for old: RefCounted in p.things.all: # one at a time
		if old.owner == p.slot and old.ability == self and now < old.gone:
			p.things.remove(old, now)
			_owed.erase(old.id)
	var lands: int = now + p.things.notice
	var t: RefCounted = p.things.add(p, slot, was[1], now, lands, lands + LASTS + p.kit.mods.card_ticks("long_echo"), BUDGET)
	t.extra = victim.slot | victim.life << 8 | (roundi(wrapf(was[2], 0.0, TAU) / TAU * YAWS) % YAWS) << 12
	_owed[t.id] = [0.0, 0.0, float(BUDGET)]
	server.acted.emit({ability = "mark", player = p.id, victim = victim.id, tick = now, at = t.pos, from = was[0]})
	return true


## The first place since `tick` where the one in that slot and life stood in play: [tick, place, yaw], or [].
func stood(who: int, life: int, tick: int) -> Array:
	for at: Array in _been.get(who, []):
		if at[0] >= tick and at[3] == life and at[4]:
			return [at[0], at[1], at[2]]
	return []


## Once a tick, whichever of them is asked first.
func serve(server: RefCounted, _p: Node) -> void:
	var now: int = server.now()
	if now == _last:
		return
	if now < _last: # another game
		_been.clear()
		_owed.clear()
	_last = now
	for q: Node in server.session().players.values():
		var had: Array = _been.get_or_add(q.slot, [])
		var seen: bool = q.alive and not q.protected and q.kit.under == 0 and not q.kit.unseen() \
				and not MapData.in_own_room(q.crew, q.global_position)
		had.append([now, q.global_position, q.yaw, q.life, seen])
		while had[0][0] < now - BACK:
			had.pop_front()


## The crew that made it.
func thing_foe(t: RefCounted) -> int:
	return t.crew


static func of_whom(t: RefCounted) -> Node:
	var p: Node = Session.by_slot(t.extra & 255)
	return p if p and (p.slot | p.life << 8) == t.extra & 0xFFF else null


static func yaw_of(t: RefCounted) -> float:
	return (t.extra >> 12) * TAU / YAWS


## Their own body, standing where they stood.
func thing_shape(t: RefCounted, _tick: float) -> Dictionary:
	var p: Node = Session.by_slot(t.extra & 255)
	if not p:
		return {}
	return {"centre": t.pos + Vector3(0, p.hero.body_height / 2.0, 0), "radius": p.hero.body_radius, "height": p.hero.body_height}


func thing_hit(server: RefCounted, t: RefCounted, amount: int, by: Node) -> bool:
	var session: Node = server.session()
	var now: int = server.now()
	var on: Node = of_whom(t)
	if not on or not on.alive or by.crew != t.crew:
		return true
	# nothing goes into or out of a bell, and nothing reaches someone below ground
	var bell: RefCounted = session.things.over(t.pos + Vector3(0, 0.05, 0), now)
	if session.things.over(on.global_position, now) != bell or on.kit.under > 0 or on.protected:
		return true
	var owed: Array = _owed.get_or_add(t.id, [0.0, 0.0, float(t.health)])
	owed[0] += amount * CARRIED
	var pay := mini(int(owed[0] + 0.001), ceili(owed[2]))
	owed[0] -= pay
	if pay <= 0:
		return true
	var near: Array = session.players.values().filter(func(q: Node) -> bool: return _beside(on, q, now))
	var taken: float = server.damage(on, pay, by.id, false, false, owed[2])
	owed[2] = maxf(0.0, owed[2] - taken)
	owed[1] += pay * BESIDE / CARRIED
	var spread := int(owed[1] + 0.001)
	owed[1] -= spread
	if spread > 0:
		for q: Node in near:
			server.damage(q, spread, by.id, true)
	t.health = ceili(owed[2])
	t.changed = now
	server.tell("korda_echo", [t.id, on.slot, t.pos, roundi(taken)])
	server.acted.emit({ability = "echo", player = by.id, victim = on.id, tick = now, amount = amount, carried = taken,
			spread = spread, beside = near.map(func(q: Node) -> int: return q.id), left = owed[2]})
	if t.health <= 0 or not on.alive:
		session.things.remove(t, now)
		_owed.erase(t.id)
	return true


## One of the marked one's crew close enough to share the hurt: no wall or bell between.
func _beside(on: Node, q: Node, now: int) -> bool:
	if q == on or q.crew != on.crew or not q.alive or q.global_position.distance_to(on.global_position) > NEAR:
		return false
	if on.things.over(q.global_position, now) != on.things.over(on.global_position, now):
		return false
	return not Ground.ray(on.get_world_3d().direct_space_state, on.global_position + Vector3(0, 1.0, 0), q.global_position + Vector3(0, 1.0, 0))


## Gone with the marked one, or with its maker.
func serve_thing(server: RefCounted, t: RefCounted) -> void:
	var session: Node = server.session()
	var on: Node = of_whom(t)
	var maker: Node = session.by_slot(t.owner)
	if not on or not on.alive or not maker or not maker.alive:
		session.things.remove(t, server.now())
		_owed.erase(t.id)


func on_owner_died(server: RefCounted, p: Node) -> void:
	for t: RefCounted in p.things.all:
		if t.owner == p.slot and t.ability == self and server.now() < t.gone:
			p.things.remove(t, server.now())
			_owed.erase(t.id)


## Its own crew shoots it, above all when the one it echoes is out of their sight.
func bot_first(t: RefCounted, p: Node, brain: RefCounted) -> bool:
	var on := of_whom(t)
	# the echo stands still: it is the better mark when the one themselves is hidden, further off or running
	return on != null and (not brain._sees(p, on) or p.global_position.distance_to(on.global_position) > p.global_position.distance_to(t.pos) + 3.0
			or Vector2(on.velocity.x, on.velocity.z).length() > 3.0)


func thing_sounds(t: RefCounted, tick: float) -> Array:
	var out := []
	if tick >= t.lands and tick < t.lands + 20:
		out.append(["korda_echo_on", "on", false])
	if tick >= t.gone and tick < t.gone + 20 and t.gone > t.lands:
		out.append(["korda_echo_off", "off", false])
	return out


func thing_loop(t: RefCounted, tick: float) -> Array:
	return ["korda_echo_hum", 0.0, t.pos] if t.stands(int(tick)) else []


func other_sounds() -> PackedStringArray:
	return ["korda_playback", "korda_playback_wall", "korda_marked", "korda_echo_on", "korda_echo_hum", "korda_echo_hit",
			"korda_echo_sent", "korda_echo_off"]
