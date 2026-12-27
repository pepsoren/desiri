extends "res://abilities/ability.gd"
## Korda's left click, by the side of the tape. First side, Thread: needles off the fingertips, and the fourth
## in a row on one enemy ties a thread to them. Far side, Lash: a stiff blade of tape that tears. Each side has
## its own tape, wound back when it runs out. The needles are shots of this ability; the Lash, and what both
## leave on people, are korda_marks.gd's.

const State := preload("res://abilities/korda_state.gd")
const Marks := preload("res://abilities/korda_marks.gd")
const Flight := preload("res://abilities/flight.gd")
const Gun := preload("res://player/gun.gd")
const Kit := preload("res://abilities/kit.gd")
const Command := preload("res://net/command.gd")

const DAMAGE := 13 # a needle
const SPEED := 70.0 # metres a second
const REACH := 35.0
const SPREAD := 0.5 # degrees
const EVERY := 10 # ticks, 6 a second

const LASH_DAMAGE := 55
const LASH_SPEED := 45.0
const LASH_REACH := 18.0
const LASH_WINDUP := 7 # 0.12 s
const LASH_EVERY := 38 # 0.63 s
const LASH_EVERY_BOOSTED := 29 # 30 % more often, in their own dome

const HITS := 4 # that tie a thread
const WITHIN := 60 # ticks: each within this of the last

var _counts := {} # server: [Korda's slot, victim's slot, victim's life] -> [hits, tick of the last]


func _init() -> void:
	title = "Thread"
	weapon = true
	needs_view = true
	windup = LASH_WINDUP # what windup_ticks() says, for who only asks whether there is one
	sound = "korda_lash_wind"
	refusal = ""
	shot_from_drawn = true
	shot_left = "korda_needle"
	shot_met = "korda_needle_end"
	shot_met_sound = "korda_needle_wall"
	shot_met_body = "korda_needle_hit"
	shot_passes = "korda_needle_by"
	world_look = "res://abilities/korda_world.gd"


func windup_ticks(kit: RefCounted) -> int:
	return LASH_WINDUP if State.far(kit) else 0


func recover_ticks(kit: RefCounted) -> int:
	if not State.far(kit):
		return EVERY
	return (LASH_EVERY_BOOSTED if State.boosted(kit) else LASH_EVERY) - LASH_WINDUP


# ---- the tape

## [shots left, shots on a full tape], for the number beside the health.
func ammo(p: Node) -> Array:
	var full := State.tape(p.kit)
	if State.boosted(p.kit):
		return [full, full]
	return [0 if p.kit.memory[State.REWIND] > 0 else maxi(0, full - p.kit.memory[State.SPENT]), full]


## How far the rewinding has got, 0..1, or -1.
func filling(p: Node) -> float:
	var left: int = p.kit.memory[State.REWIND]
	return 1.0 - left / float(State.rewind_ticks(p.kit)) if left > 0 else -1.0


func can_start(p: Node, _c: RefCounted) -> bool:
	return State.boosted(p.kit) or p.kit.memory[State.REWIND] == 0 and p.kit.memory[State.SPENT] < State.tape(p.kit)


## The moment this side's shot leaves.
static func leaves(kit: RefCounted, moment: Moment) -> bool:
	return moment == (Moment.LAND if State.far(kit) else Moment.START)


func predicted(p: Node, _c: RefCounted, moment: Moment) -> void:
	if leaves(p.kit, moment) and not State.boosted(p.kit):
		p.kit.memory[State.SPENT] += 1


func age(kit: RefCounted) -> void:
	if kit.memory[State.REWIND] > 0:
		kit.memory[State.REWIND] -= 1
		if kit.memory[State.REWIND] == 0:
			kit.memory[State.SPENT] = 0
	if kit.memory[State.DOME] > 0:
		kit.memory[State.DOME] -= 1


## An empty tape winds back on the trigger, any that is not full on the reload key. In the dome none runs out.
func after_move(p: Node, c: RefCounted) -> void:
	var m: PackedInt32Array = p.kit.memory
	if State.boosted(p.kit):
		State.wind(p.kit)
	elif m[State.REWIND] == 0 and m[State.SPENT] > 0 and (c.held(Command.RELOAD) and p.kit.phase[slot] != Phase.WINDUP \
			or m[State.SPENT] >= State.tape(p.kit) and c.held(Command.FIRE)):
		p.kit.memory[State.REWIND] = State.rewind_ticks(p.kit)


func on_death(kit: RefCounted) -> void:
	kit.memory[State.SIDE] = 0 # every life begins on the first side
	kit.memory[State.DOME] = 0
	State.wind(kit)


func shown(kit: RefCounted) -> int:
	return (State.SHOWN_FAR if State.far(kit) else 0) | (State.SHOWN_WINDING if kit.memory[State.REWIND] > 0 else 0)


## The key's face is the side's.
func face(p: Node) -> Dictionary:
	return {"title": "Lash", "icon": "korda-lash"} if State.far(p.kit) else {}


## The tape winding back, heard at them.
func sounds(was: int, now: int) -> PackedStringArray:
	if now & State.SHOWN_WINDING and not was & State.SHOWN_WINDING:
		return ["korda_rewind"]
	if was & State.SHOWN_WINDING and not now & State.SHOWN_WINDING:
		return ["korda_rewound"]
	return []


# ---- the shot

static func _shot(p: Node, slot_of: int, c: RefCounted, eye: Vector3) -> Flight.Shot:
	if State.far(p.kit):
		var lash := Flight.make(p, Kit.MOVE, c, eye, c.look_direction(), LASH_SPEED, LASH_REACH)
		if State.boosted(p.kit):
			lash.set_meta("boost", true)
		return lash
	return Flight.make(p, slot_of, c, eye, Gun.spread(c.look_direction(), p.slot, c.tick, SPREAD), SPEED, REACH)


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, eye: Vector3) -> void:
	if not leaves(p.kit, moment):
		return
	var shot := _shot(p, slot, c, eye)
	var damage := LASH_DAMAGE if State.far(p.kit) else DAMAGE
	server.flights.fire(server, p, shot, c, damage)
	server.acted.emit({ability = "lash" if State.far(p.kit) else "needle", player = p.id, tick = c.tick, damage = damage, from = shot.from, direction = shot.direction})


func on_client(session: Node, p: Node, c: RefCounted, moment: Moment, eye: Vector3) -> bool:
	if leaves(p.kit, moment):
		session.drawn_flights.add(_shot(p, slot, c, eye))
	return false


func shot_ends(server: RefCounted, s: RefCounted, _at: Vector3, _off: Vector3, victim: Node, _met: String, _thing: Object) -> bool:
	var shooter: Node = server.session().by_slot(s.owner)
	if not victim or not shooter:
		return false
	if server.damage(victim, s.damage, shooter.id, false, true) > 0.0 and victim.alive:
		_count(server, shooter, victim)
	return true


## A needle of `p`'s has gone home. While they are tied none counts towards the next.
func _count(server: RefCounted, p: Node, victim: Node) -> void:
	var now: int = server.now()
	var key := [p.slot, victim.slot, victim.life]
	if Marks.of(server.session().things, Marks.TIE, victim, now):
		_counts.erase(key)
		return
	var had: Array = _counts.get(key, [0, -100000])
	var hits: int = had[0] + 1 if now >= had[1] and now - had[1] <= WITHIN else 1
	if hits >= HITS:
		_counts.erase(key)
		Marks.tie(server, p, victim)
	else:
		_counts[key] = [hits, now]


func shot_node(_color: Color) -> Node3D:
	return preload("res://abilities/korda_shapes.gd").needle()


func other_sounds() -> PackedStringArray:
	return ["korda_needle", "korda_needle_wall", "korda_needle_hit", "korda_needle_by"]
