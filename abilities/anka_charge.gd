extends "res://abilities/ability.gd"
## Anka's charge (Q): a wind-up, then a straight level line. The first enemy she runs into is taken along; if the two
## meet a wall, a shut door or something built it hurts them and she stops, else they are shoved off at the end.
## Her own way is her predicted movement and asks only what both machines know: the map, the cart, what was built.
## Who is carried is the server's to say. It gives them one pull along the rest of her way, once, so their own machine is
## corrected once and then moves them by itself, at any ping (as with Moda's shove); whatever moves them ends it.

const State := preload("res://abilities/anka_state.gd")
const Kit := preload("res://abilities/kit.gd")
const Aim := preload("res://abilities/aim.gd")
const Ground := preload("res://abilities/ground.gd")
const Shape := preload("res://abilities/shape.gd")
const Dash := preload("res://abilities/reva_dash.gd")
const Hold := preload("res://abilities/anka_hold.gd")
const Magnet := preload("res://abilities/anka_magnet.gd")
const T := preload("res://sim/tuning.gd")

const WAIT := 11.0 # seconds
const METRES := 11.0
const SPEED := 15.0 # metres a second
const DAMAGE := 30 # to the one she takes along
const SLAM := 60 # more against a wall
const TO_BUILT := 120 # to what was built and stops her
const SHOVE := 2.0 # metres, at the end
const ASIDE := 1.0 # metres, those she brushes
const ASIDE_SPEED := 9.0
const REACH := 0.3 # metres between two bodies at which they touch
const GAP := 1.15 # metres from her middle to the middle of the one before her
const CHEST := 1.0
const LEVEL := 1.7 # metres somebody's feet may be over or under hers
const LOST := 2.6 # metres off the place before her at which she has lost them
const CATCH_UP := 24.0 # metres a second at most, for one who was a little to the side
const BIG := 0.55 # metres high: what was built and is smaller, a spore pod, she runs over
const KNEE := 0.12 # metres up: where a kerb is felt
const KERB := 1.6 # metres as deep as a kerb before a wall may be
const STEP := 0.5 # metres between the places looked at along the way

var _runs := {} # server: her slot -> {way, victim, life, goal, met: {id}, slammed}


func _init() -> void:
	title = "Charge"
	attacks = true
	windup = State.CHARGE_WINDUP
	active = State.CHARGE_TICKS
	recover = State.CHARGE_STOPS
	wait = seconds(WAIT)
	needs_view = true
	braced = true
	takes_along = true
	refusal = ""
	early = 8
	sound = "anka_charge_wind"


func can_start(p: Node, _c: RefCounted) -> bool:
	return p.kit.status[Kit.HELD] == 0 and p.kit.phase[Kit.WEAPON] != Phase.WINDUP


func predicted(p: Node, c: RefCounted, moment: Moment) -> void:
	var m: PackedInt32Array = p.kit.memory
	match moment:
		Moment.START, Moment.BREAK:
			p.kit.memory[State.RUN] = 0
			p.kit.memory[State.CARRIED] = 0
		Moment.LAND:
			p.kit.memory[State.RUN] = 0
			p.kit.memory[State.CARRIED] = 0
			p.kit.memory[State.YAW] = roundi(c.yaw * 65536.0 / TAU) & 0xFFFF
			p.pull_off()
			p.flung = false
			if p.kit.status[Kit.HELD] > 0:
				p.kit.memory[State.RUN] = State.STOPPED
		Moment.END:
			p.velocity = Vector3(0, minf(p.velocity.y, 0.0), 0) if m[State.RUN] & State.STOPPED else State.way_of(p.kit) * p.hero.speed * 0.5


func over(p: Node, _c: RefCounted) -> bool:
	return p.kit.memory[State.RUN] & State.STOPPED != 0 or p.kit.status[Kit.HELD] > 0 or p.kit.status[Kit.SILENCE] > 0


func steers(p: Node, c: RefCounted) -> bool:
	var way := State.way_of(p.kit)
	p.yaw = atan2(-way.x, -way.z) # she cannot turn, and nobody sees her do it
	if p.kit.memory[State.RUN] & State.STOPPED:
		p.velocity = Vector3.ZERO
		return true
	var far: float = GAP + T.PLAYER_RADIUS + SPEED / TICKS if p.kit.memory[State.CARRIED] else p.hero.body_radius + SPEED / TICKS
	if shut(p, p.global_position + way * SPEED / TICKS) or ahead(p, p.global_position, way, far, c.tick)[0] \
			or not p.dash_along(c, way, SPEED, true):
		p.kit.memory[State.RUN] |= State.STOPPED
	return true


## A place she may not be carried to or carry anyone to by this: a room or a base that is not hers, off the map, over a
## ledge with no way back. Someone already in such a place can get out of it.
static func shut(p: Node, at: Vector3) -> bool:
	return Dash._kept_out(p, at) and not Dash._kept_out(p, p.global_position)


## The same for the one she takes along, who may not be shoved home either: every room and both bases are shut.
static func shut_to(q: Node, at: Vector3) -> bool:
	return MapData.kept(at) or Dash._kept_out(q, at)


## What stands before someone whose feet are at `feet`: ["", null], ["wall", null], ["cart", null] or ["built", Thing].
static func ahead(p: Node, feet: Vector3, way: Vector3, far: float, tick: int) -> Array:
	var from := feet + Vector3(0, CHEST, 0)
	var to := from + way * far
	if p.things:
		for t: RefCounted in p.things.walls(tick):
			if Shape.cross_bell(from, to, t.pos, t.ability.thing_radius, t.ability.thing_height) >= 0.0:
				return ["built", t]
		var screen: Array = p.things.screen(p.crew, from, to, tick, tick)
		if screen[1]:
			return ["built", screen[1]]
		for t: RefCounted in p.things.targets(p.crew, tick):
			var shape: Dictionary = t.ability.thing_shape(t, tick)
			if shape.is_empty() or t.ability.thing_foe(t) == t.crew or shape.height < BIG \
					or absf(shape.centre.y - from.y) > shape.height / 2.0 + CHEST - 0.1: # over her head, or down some steps
				continue
			if Shape.cylinder(from, to, Vector3(shape.centre.x, from.y, shape.centre.z), shape.radius, 0.6) >= 0.0:
				return ["built", t]
	if p.cart and p.cart.is_here() and p.cart.blocks(from, to, tick) >= 0.0:
		return ["cart", null]
	var wall := Ground.ray(p.get_world_3d().direct_space_state, from, to)
	return ["wall", null] if wall and wall.normal.y < 0.7 else ["", null]


## Stopped at her feet by a kerb or a ledge: what she meant to hit stands behind it.
static func _over_a_kerb(p: Node, who: Node, way: Vector3, tick: int) -> Array:
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var foot: Vector3 = who.global_position + Vector3(0, KNEE, 0)
	var deep: Vector3 = way * (who.hero.body_radius + 0.5)
	var low := Ground.ray(space, foot, foot + deep)
	if low.is_empty() or low.normal.y >= 0.7: # round at the bottom, she stops at higher ones only
		low = Ground.ray(space, foot + Vector3(0, KNEE * 3.0, 0), foot + Vector3(0, KNEE * 3.0, 0) + deep)
	if low.is_empty() or low.normal.y >= 0.7:
		return ["", null]
	var behind := ahead(p, who.global_position, way, who.hero.body_radius + KERB, tick)
	return behind if behind[0] else ["wall", null]


static func touch_at(p: Node, q: Node) -> float:
	return p.hero.body_radius + q.hero.body_radius + REACH


## Whether she runs into them, with her feet at `hers` and theirs at `theirs`.
static func touches(p: Node, q: Node, hers: Vector3, theirs: Vector3, way: Vector3) -> bool:
	var off := theirs - hers
	var flat := Vector2(off.dot(way), off.dot(way.cross(Vector3.UP)))
	return absf(off.y) <= LEVEL and flat.x >= -0.3 and flat.length() <= touch_at(p, q)


func drawn_at(me: Node, q: Node, was: Vector3) -> Vector3:
	return Hold.place(self, me, q, was)


# ---- server

func carrying(p: Node, q: Node) -> bool:
	var run: Variant = _runs.get(p.slot)
	return run != null and run.victim == q


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, _eye: Vector3) -> void:
	if moment == Moment.LAND:
		_runs[p.slot] = {"way": State.way_of(p.kit), "victim": null, "life": 0, "goal": Vector3.INF, "met": {}}
		server.acted.emit({ability = "charge", player = p.id, tick = c.tick, way = State.way_of(p.kit)})
	elif moment == Moment.END:
		_ends(server, p, c)


func while_active(server: RefCounted, p: Node, c: RefCounted) -> void:
	var run: Variant = _runs.get(p.slot)
	if run == null:
		return
	_carried(server, p, run)
	var seen: float = server.seen_by(p, c)
	var near := []
	for q: Node in server.session().players.values():
		if q.crew == p.crew or not q.alive or q.protected or q.kit.under > 0 or run.met.has(q.id) or server.hidden(p, q):
			continue
		if not q.track.sample(seen) or not q.track.alive or q.track.life != q.life:
			continue
		# where she sees them, and near enough to where they are by now for it to be fair
		if not touches(p, q, p.global_position, q.track.pos, run.way) or q.global_position.distance_to(p.global_position) > touch_at(p, q) + LOST:
			continue
		if Ground.ray(p.get_world_3d().direct_space_state, p.global_position + Vector3(0, CHEST, 0), q.global_position + Vector3(0, CHEST, 0)) \
				or p.things.over(q.global_position, server.now()) != p.things.over(p.global_position, server.now()):
			continue
		near.append([absf((q.track.pos - p.global_position).dot(run.way.cross(Vector3.UP))), q])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for n: Array in near:
		var q: Node = n[1]
		run.met[q.id] = true
		if not run.victim and not run.has("had"):
			_grab(server, p, q, run)
		else:
			_aside(server, p, q, run)


## Takes them along: one pull to where the rest of her way would leave them, there when she is.
func _grab(server: RefCounted, p: Node, q: Node, run: Dictionary) -> void:
	run.had = true
	server.damage(q, DAMAGE, p.id)
	server.acted.emit({ability = "grab", player = p.id, victim = q.id, tick = server.now()})
	server.tell("anka_grab", [p.slot, q.slot, q.global_position + Vector3(0, CHEST, 0)])
	if not q.alive:
		return
	var left: int = maxi(1, p.kit.left[slot])
	var goal := _along(q, q.global_position, p.global_position + run.way * GAP, run.way, SPEED * left / TICKS)
	q.pull(goal, minf(CATCH_UP, maxf(1.0, q.global_position.distance_to(goal) / left * TICKS)))
	if not q.pulled(): # held fast: nothing moves them
		return
	run.victim = q
	run.life = q.life
	run.goal = q.pull_to
	p.kit.memory[State.CARRIED] = q.slot + 1
	p.kit.memory[State.RUN] = p.kit.memory[State.RUN] & State.STOPPED | State.rank(p, q.slot) << State.RANK


## The end of `metres` along `way` from `start`, on the floor there, but not into a place that is shut to them.
static func _along(q: Node, now: Vector3, start: Vector3, way: Vector3, metres: float) -> Vector3:
	var out := now
	var was_shut := shut_to(q, now)
	var far := 0.0
	while true:
		var at := start + way * far
		at.y = _floor_at(q, at, out.y)
		if shut_to(q, at) and not was_shut:
			return out
		out = at
		if far >= metres:
			return out
		far = minf(metres, far + STEP)
	return out


static func _floor_at(q: Node, at: Vector3, y: float) -> float:
	var down := Ground.ray(q.get_world_3d().direct_space_state, Vector3(at.x, y + 0.9, at.z), Vector3(at.x, y - 1.6, at.z))
	return down.position.y if down else y


## Whoever she carries, looked after. They may have left the game since: then there is nobody.
func _carried(server: RefCounted, p: Node, run: Dictionary) -> void:
	if is_instance_valid(run.victim):
		_mind(server, p, run)
	else:
		_let_go(p, run)


## Still with her? A dash, a reel, a hole, a fall, a stagger or a hold takes them out of it.
func _mind(server: RefCounted, p: Node, run: Dictionary) -> void:
	var q: Node = run.victim
	if not q.alive or q.life != run.life:
		_let_go(p, run)
		return
	if q.kit.under > 0 or q.kit.status[Kit.SILENCE] > 0 or q.kit.status[Kit.HELD] > 0 or q.pulled() and q.pull_to != run.goal:
		if q.pulled() and q.pull_to == run.goal:
			q.pull_off()
		_let_go(p, run)
		return
	var place: Vector3 = p.global_position + run.way * GAP
	var off: Vector3 = q.global_position - place
	if not q.pulled():
		var stop := ahead(p, q.global_position, run.way, q.hero.body_radius + 0.45, server.now())
		if stop[0] and off.length() <= LOST: # they were stopped before she was
			p.kit.memory[State.RUN] |= State.STOPPED
		elif off.length() > LOST:
			_let_go(p, run)


func _let_go(p: Node, run: Dictionary) -> void:
	run.victim = null
	p.kit.memory[State.CARRIED] = 0


## Off to the side she passes them on.
func _aside(server: RefCounted, p: Node, q: Node, run: Dictionary) -> void:
	var right: Vector3 = run.way.cross(Vector3.UP)
	var side := right if (q.global_position - p.global_position).dot(right) >= 0.0 else -right
	var to: Vector3 = q.global_position + side * ASIDE
	if shut_to(q, to):
		return
	q.pull(to, ASIDE_SPEED)
	server.tell("anka_aside", [p.slot, q.slot, q.global_position + Vector3(0, CHEST, 0)])
	server.acted.emit({ability = "aside", player = p.id, victim = q.id, tick = server.now()})


func _ends(server: RefCounted, p: Node, c: RefCounted) -> void:
	var run: Variant = _runs.get(p.slot)
	_runs.erase(p.slot)
	if run == null:
		return
	_carried(server, p, run)
	var q: Node = run.victim
	p.kit.memory[State.CARRIED] = 0
	var broken_off: bool = p.kit.status[Kit.SILENCE] > 0 or p.kit.status[Kit.HELD] > 0
	var stop := ["", null]
	if p.kit.memory[State.RUN] & State.STOPPED and not broken_off:
		var far: float = (GAP if q else 0.0) + T.PLAYER_RADIUS + 0.7
		stop = ahead(p, p.global_position, run.way, far, c.tick)
		if q and not stop[0]:
			stop = ahead(p, q.global_position, run.way, q.hero.body_radius + 0.6, c.tick)
		if not stop[0]:
			stop = _over_a_kerb(p, q if q else p, run.way, c.tick)
	if q:
		q.pull_off()
	if stop[0]:
		var at: Vector3 = p.global_position + run.way * (GAP if q else p.hero.body_radius) + Vector3(0, CHEST, 0)
		var chest: Vector3 = p.global_position + Vector3(0, CHEST, 0)
		var wall := Ground.ray(p.get_world_3d().direct_space_state, chest, chest + run.way * (GAP + KERB + 1.0)) if stop[0] == "wall" else {}
		if wall and wall.normal.y < 0.7 and (wall.position - chest).dot(run.way) > (at - chest).dot(run.way): # it cracks where it is
			at = wall.position
		if stop[0] == "built" and stop[1].crew != p.crew:
			server.hurt_thing(stop[1], TO_BUILT, p)
		if q:
			server.damage(q, SLAM + roundi(p.kit.mods.card("hard_wall")), p.id)
		server.tell("anka_slam", [p.slot, q.slot if q else -1, at])
		server.acted.emit({ability = "slam", player = p.id, victim = q.id if q else 0, tick = c.tick, into = stop[0], at = at})
	elif q and not broken_off:
		var goal := _along(q, q.global_position, q.global_position, run.way, SHOVE)
		if goal.distance_to(q.global_position) > 0.05:
			q.pull(goal, Magnet.PUSH_SPEED)
	server.acted.emit({ability = "charge_end", player = p.id, tick = c.tick, at = p.global_position, stopped = stop[0], carried = q.id if q else 0})


## Nobody goes on being carried by someone who is not there.
func _drop(p: Node) -> void:
	var run: Variant = _runs.get(p.slot)
	_runs.erase(p.slot)
	if run != null and is_instance_valid(run.victim) and run.victim.pulled() and run.victim.pull_to == run.goal:
		run.victim.pull_off()


func on_owner_died(_server: RefCounted, p: Node) -> void:
	_drop(p)


func on_owner_left(_server: RefCounted, p: Node) -> void:
	_drop(p)


func on_death(kit: RefCounted) -> void:
	kit.memory[State.RUN] = 0
	kit.memory[State.CARRIED] = 0
	if kit.phase[slot] == Phase.ACTIVE:
		kit.phase[slot] = Phase.WAITING
		kit.left[slot] = kit.mods.wait(self)


func other_sounds() -> PackedStringArray:
	return ["anka_charge", "anka_grab", "anka_slam", "anka_aside"]
