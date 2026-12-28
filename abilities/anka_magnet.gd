extends "res://abilities/ability.gd"
## Anka's magnet (right click, held): a flat field before her that takes the other crew's ranged basic attacks out of
## the air, Koshen's rubble among them, for as long as it is up; abilities pass. What it holds is weighed in damage; letting go, or three seconds, blasts the scrap out again in a cone. The server alone
## decides what is caught (Aim.stop, as rewound as the shot itself) and writes it into Kit.memory; the shooter's own
## machine asks the same function about what it sees.

const State := preload("res://abilities/anka_state.gd")
const Kit := preload("res://abilities/kit.gd")
const Deeds := preload("res://abilities/deeds.gd")
const Burst := preload("res://abilities/azza_burst.gd")

const WAIT := 9.0 # seconds from the blast, half of it for an empty one
const WALKS := 0.6 # share of her speed while it is up
const WIDE := 3.4 # metres of the field
const TALL := 2.6
const AHEAD := 1.1
const SLACK := 0.35 # metres behind the field at which a shot is still taken: she walks into it between two ticks
const HAMMER := 1.35 # metres over her feet

const CONE := 40.0 # degrees, all of it
const REACH := 11.0
const DAMAGE := 15
const SHARE := 0.4 # of what was caught
const MENDS := 0.5 # of what goes into the hammer comes back to her as health
const FAR_SHARE := 0.5 # of the damage left at the end of its reach
const PUSH := 2.0 # metres
const PUSH_MORE := 4.0 # and by how full it was
const PUSH_SPEED := 14.0 # as Moda's shotgun


func _init() -> void:
	title = "Magnet"
	windup = State.LIFT
	windup_speed = WALKS
	active = State.HOLD
	recover = State.BLAST_AFTER
	wait = seconds(WAIT)
	catches = true
	braced = true
	needs_view = true
	every_command = true
	refusal = ""
	sound = "anka_magnet_up"


## Not into a swing that has begun: held down, it comes after it.
func can_start(p: Node, _c: RefCounted) -> bool:
	return p.kit.phase[Kit.WEAPON] != Phase.WINDUP


func over(p: Node, c: RefCounted) -> bool:
	return not c.held(Kit.BUTTONS[slot]) or p.kit.status[Kit.SILENCE] > 0


func pace(kit: RefCounted) -> float:
	return minf(1.0, WALKS * (1.0 + kit.mods.card("steady_walk") / 100.0)) if kit.phase[slot] == Phase.ACTIVE else 1.0


func predicted(p: Node, _c: RefCounted, moment: Moment) -> void:
	match moment:
		Moment.START, Moment.BREAK:
			_empty(p.kit)
		Moment.END:
			if p.kit.status[Kit.SILENCE] > 0: # broken off: it all falls to the ground
				_empty(p.kit)
			else:
				p.kit.memory[State.FUSE] = State.BLAST_AFTER + 2


static func _empty(kit: RefCounted) -> void:
	kit.memory[State.LOAD] = 0
	kit.memory[State.FUSE] = 0


## Burns down to 1: with that command it goes off, see on_command(), and with the next the hammer is empty.
func after_move(p: Node, _c: RefCounted) -> void:
	var fuse: int = p.kit.memory[State.FUSE]
	if fuse <= 0:
		return
	if fuse == 1 or p.kit.status[Kit.SILENCE] > 0:
		_empty(p.kit)
		return
	p.kit.memory[State.FUSE] = fuse - 1
	if fuse == 2 and p.kit.memory[State.LOAD] == 0 and p.kit.phase[slot] == Phase.WAITING: # only a puff
		p.kit.left[slot] = maxi(1, p.kit.left[slot] / 2)


## The command it goes off with is judged by what she sees.
func looking(kit: RefCounted) -> bool:
	return kit.memory[State.FUSE] in [2, 3]


func on_death(kit: RefCounted) -> void:
	_empty(kit)


# ---- what it catches

func catching(act: int, _shown: int) -> bool:
	return act & Kit.ACT_WHAT == (slot + 1 | Phase.ACTIVE << 3)


static func front(yaw: float) -> Vector3:
	return Basis(Vector3.UP, yaw) * Vector3.FORWARD


## Where the shot goes through the field from the front. From behind or from the side it does not.
func catch_at(feet: Vector3, yaw: float, from: Vector3, to: Vector3, wide: float) -> float:
	var ahead := front(yaw)
	var before := (from - feet).dot(ahead) - AHEAD
	var after := (to - feet).dot(ahead) - AHEAD
	if after >= before or after > 0.0 or before < -SLACK:
		return -1.0
	var f := maxf(0.0, before) / (maxf(0.0, before) - after) if before > 0.0 else 0.0
	var at := from.lerp(to, f) - feet
	if absf(at.dot(ahead.cross(Vector3.UP))) > WIDE / 2.0 + wide or at.y < -wide or at.y > TALL + wide:
		return -1.0
	return from.distance_to(to) * f


func catch_point(feet: Vector3, yaw: float) -> Vector3:
	return feet + front(yaw) * AHEAD + Vector3(0, HAMMER, 0)


func on_caught(server: RefCounted, p: Node, amount: int, by: Node, from: Vector3) -> void:
	if p.kit.phase[slot] == Phase.ACTIVE: # it can have come down again since the shooter saw it up
		var had: int = p.kit.memory[State.LOAD]
		p.kit.memory[State.LOAD] = mini(State.holds(p.kit), had + maxi(1, amount))
		Deeds.mend(server, p, (p.kit.memory[State.LOAD] - had) * MENDS)
	server.tell("anka_caught", [p.slot, amount, from])
	server.acted.emit({ability = "caught", player = p.id, by = by.id, tick = server.now(), amount = amount, load = p.kit.memory[State.LOAD]})


# ---- the blast

static func damage_of(load_: int) -> float:
	return DAMAGE + SHARE * load_


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, _eye: Vector3) -> void:
	if moment == Moment.END:
		server.acted.emit({ability = "magnet_off", player = p.id, tick = c.tick, load = p.kit.memory[State.LOAD]})


func on_command(server: RefCounted, p: Node, c: RefCounted, eye: Vector3) -> void:
	if p.kit.memory[State.FUSE] == 1:
		_blast(server, p, c, eye)


func _blast(server: RefCounted, p: Node, c: RefCounted, eye: Vector3) -> void:
	var load_: int = p.kit.memory[State.LOAD]
	var force := clampf(load_ / float(State.holds(p.kit)), 0.0, 1.0)
	var aim: Vector3 = c.look_direction()
	var hit := []
	if load_ > 0:
		var seen: float = server.seen_by(p, c)
		var session: Node = server.session()
		for q: Node in session.players.values():
			if q.crew == p.crew or not q.alive or q.protected or q.kit.under > 0 or not q.track.sample(seen) or not q.track.alive or q.track.life != q.life:
				continue
			var middle: Vector3 = q.track.pos + Vector3(0, q.hero.body_height * 0.55, 0)
			var far := Burst.to_body(eye, q.track.pos, q.hero.body_radius, q.hero.body_height)
			if not _within(eye, aim, middle, q.hero.body_radius, far) or not _open(server, p, c, eye, q.track.pos, q.hero.body_height, seen):
				continue
			hit.append(q)
			server.damage(q, roundi(damage_of(load_) * lerpf(1.0, FAR_SHARE, far / REACH)), p.id, true)
			push(p.global_position, q, PUSH + PUSH_MORE * force)
		var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
		for t: RefCounted in session.things.targets(p.crew, c.tick) + session.things.walls(c.tick):
			if t.crew == p.crew and t.ability.thing_foe(t) != p.crew or t.health <= 0:
				continue
			var shape: Dictionary = t.ability.thing_shape(t, t.ability.thing_seen(t, c.tick, seen))
			if shape.is_empty():
				continue
			var far := Burst.to_shape(eye, shape)
			if _within(eye, aim, shape.centre, shape.radius, far) \
					and Burst.between(session, space, p.crew, eye, Burst.surface(eye, shape), c.tick, seen, server.cart_seen(c), t)[0] == "":
				server.hurt_thing(t, roundi(damage_of(load_) * lerpf(1.0, FAR_SHARE, far / REACH)), p)
	server.tell("anka_blast", [p.slot, eye, aim, force, hit.size()])
	server.acted.emit({ability = "scrap", player = p.id, tick = c.tick, load = load_, hit = hit.map(func(q: Node) -> int: return q.id)})


func _within(eye: Vector3, aim: Vector3, middle: Vector3, radius: float, far: float) -> bool:
	var to := middle - eye
	return far <= REACH and (to.length() <= radius or aim.angle_to(to) <= deg_to_rad(CONE / 2.0) + asin(minf(1.0, radius / to.length())))


func _open(server: RefCounted, p: Node, c: RefCounted, eye: Vector3, feet: Vector3, tall: float, seen: float) -> bool:
	for at: Vector3 in Burst.points(feet, tall):
		if Burst.between(server.session(), p.get_world_3d().direct_space_state, p.crew, eye, at, c.tick, seen, server.cart_seen(c))[0] == "":
			return true
	return false


## Straight away from `from`, as far as walls allow. Not someone who is dead, gone under or cannot be harmed.
static func push(from: Vector3, q: Node, metres: float, speed := PUSH_SPEED) -> void:
	if not q.alive or q.protected or q.kit.under > 0:
		return
	var off: Vector3 = (q.global_position - from) * Vector3(1, 0, 1)
	if off.length() > 0.01:
		q.pull(q.global_position + off.normalized() * metres, speed)


func other_sounds() -> PackedStringArray:
	return ["anka_magnet_hum", "anka_caught", "anka_magnet_full", "anka_blast", "anka_puff", "anka_dropped"]
