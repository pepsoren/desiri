extends "res://abilities/ability.gd"
## His ultimate: he plants the butt of the spear, the shaft carries him up and over, and from up there he dives point first at the
## place he looks at. Plant is the wind-up; everything after it is ACTIVE, part by part (State.Stage). All of it is his own
## predicted movement. He comes down only where players can stand anyway: see _legal().

const State := preload("res://abilities/bali_state.gd")
const Stage := State.Stage
const Kit := preload("res://abilities/kit.gd")
const Command := preload("res://net/command.gd")
const Line := preload("res://abilities/bali_line.gd")
const Leap := preload("res://abilities/bali_leap.gd")
const Dash := preload("res://abilities/reva_dash.gd")
const Burst := preload("res://abilities/azza_burst.gd")
const Ground := preload("res://abilities/ground.gd")
const Shape := preload("res://abilities/shape.gd")
const T := preload("res://sim/tuning.gd")

const HIGH := 5.5
const ON := 4.0 # metres forward in the rise
const PUSH := 0.12 # seconds of the rise in which the shaft pushes him, see kits/BALI-MOVES.md
const STEER := 3.0 # metres a second
const LETS := 0.40 # seconds into the rise from which it carries him on less and less,
const EASES := 14.0 # so many metres a second less every second,
const GLIDES := 2.8 # down to this at the top
const SINKS := 9.0 # and how he begins to fall up there, an arc and no halt,
const SINKING := 3.2 # no faster than this
const BRAKES := 90.0 # an early dive takes the rest of the rise out of him in a tenth of a second,
const TIPS := 1.5 # and he goes once he is no faster upwards than this
const LEAST_HIGH := 3.0 # metres up before a click counts
const REACH := 14.0
const LEAST := 1.5 # metres below him
const TURN := deg_to_rad(70.0) # to either side of the way he planted: up there he cannot turn round
const HARM := 220
const NEAR_HARM := 90
const NEAR := 3.2
const MEETS := 1.2 # metres from the end of the line to a body
const SHORT := 0.9 # metres before the point that his feet come down
const BUTT := 1.1 # metres ahead of him that it is planted
const ROOM := 2.1 # metres over his head there have to be
const LONGEST := State.RISE + State.WAITS + 60 + State.STUCK
const RINGS: Array[float] = [T.PLAYER_RADIUS + 0.06, T.PLAYER_RADIUS - 0.02, T.PLAYER_RADIUS / 2.0] # the more of them, the further he is over it
const CITY_TOP := Leap.CITY_TOP

var is_balis_vault := true
var _was := {} # server: slot -> the stage at his last command


func _init() -> void:
	title = "Vault"
	attacks = true
	windup = State.PLANT
	active = LONGEST
	cost = seconds(150)
	needs_view = true
	still_windup = true
	braced = true
	ends_on_death = true
	early = 10
	sound = "bali_plant"


func other_sounds() -> PackedStringArray:
	return ["bali_rise", "bali_dive", "bali_dive_hit", "bali_dive_ground", "bali_pull_free"]


# ---- whether, and where

func why_not(p: Node) -> String:
	if p.kit.status[Kit.HELD] > 0:
		return "HELD"
	return "NO SPEAR" if State.empty(p.kit) else "" if not p.grounded else "NO ROOM"


func usable(p: Node) -> bool:
	return not State.empty(p.kit)


func can_start(p: Node, _c: RefCounted) -> bool:
	if p.kit.status[Kit.HELD] > 0 or State.empty(p.kit) or not p.grounded:
		return false
	var head: Vector3 = p.global_position + Vector3(0, T.PLAYER_HEIGHT - 0.1, 0)
	return Ground.ray(p.get_world_3d().direct_space_state, head, head + Vector3(0, ROOM, 0)).is_empty()


func looking(kit: RefCounted) -> bool:
	return kit.phase[slot] == Phase.ACTIVE and State.stage(kit) == Stage.DIVE


func reach(p: Node) -> float:
	return REACH + p.kit.mods.card("long_dive")


## Where a dive would come down that he aims this way: {ok, at: the point, feet: his feet}. Along the line first, then nearer
## and nearer to straight below him. Asks only the map, the cart and what was built, so both machines find the same.
func plan(p: Node, yaw: float, pitch: float) -> Dictionary:
	var ahead := State.yaw_of(p.kit)
	var way := State.way_from(ahead + clampf(wrapf(yaw - ahead, -PI, PI), -TURN, TURN), pitch)
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var feet: Vector3 = p.global_position
	var eye := feet + Vector3(0, p.hero.eye, 0)
	var end := eye + way * (reach(p) + 2.0)
	var hit := Ground.ray(space, eye, end, true)
	if hit:
		end = hit.position + hit.normal * 0.05
		if hit.normal.y < 0.7: # a wall: in front of it
			end += Vector3(hit.normal.x, 0, hit.normal.z).normalized() * 0.5
	if p.cart and p.cart.is_here():
		var met: Array = p.cart.meet(eye, end, p._tick)
		if met[0] >= 0.0:
			end = eye.move_toward(end, met[0]) + Vector3(met[1].x, 0, met[1].z).normalized() * (T.PLAYER_RADIUS + 0.3)
	var under := Vector3(feet.x, end.y, feet.z)
	var far := Vector2(end.x - feet.x, end.z - feet.z).length()
	for i in ceili(far) + 1:
		var at := _floor(space, end.move_toward(under, float(i)), feet.y)
		var found := _try_at(p, space, feet, at)
		if found:
			return found
	return {"ok": false, "at": Vector3.INF, "feet": Vector3.INF}


static func _floor(space: PhysicsDirectSpaceState3D, at: Vector3, top: float) -> Vector3:
	var hit := Ground.ray(space, Vector3(at.x, minf(at.y + 0.3, top), at.z), Vector3(at.x, top - 40.0, at.z), true)
	return hit.position if hit and hit.normal.y > 0.7 else Vector3.INF


func _try_at(p: Node, space: PhysicsDirectSpaceState3D, from: Vector3, at: Vector3) -> Dictionary:
	if at == Vector3.INF or not _legal(p, from, at):
		return {}
	var back := Vector3(from.x - at.x, 0, from.z - at.z)
	if back.length() > 1.0:
		var short := _floor(space, at + back.normalized() * SHORT + Vector3(0, 0.4, 0), from.y)
		if short != Vector3.INF and absf(short.y - at.y) < 0.6 and _legal(p, from, short) and _way_open(p, from, short):
			return {"ok": true, "at": at, "feet": short}
	return {"ok": true, "at": at, "feet": at} if _way_open(p, from, at) else {}


## Not a place where nobody could come on foot: roofs, rooms that are kept, the other base, off the map, on the cart.
func _legal(p: Node, from: Vector3, at: Vector3) -> bool:
	if from.y - at.y < LEAST or from.distance_to(at) > reach(p) or not open_to(p, at):
		return false
	return not p.cart or not p.cart.is_here() or not p.cart.covers(at + Vector3(0, 0.05, 0), T.PLAYER_RADIUS, T.PLAYER_HEIGHT, p._tick)


## Whether he may be over or on the floor at `at`, going by the floor there.
static func open_to(p: Node, at: Vector3) -> bool:
	if Dash._kept_out(p, at) or MapData.kept(at) != MapData.kept(p.global_position):
		return false
	return MapData.terrain != null or at.y <= maxf(CITY_TOP, _base(p.kit) + 0.1)


## His whole body gets there in a straight line.
static func _way_open(p: Node, from: Vector3, to: Vector3) -> bool:
	var up := Vector3(0, 0.3, 0)
	if p.test_move(Transform3D(Basis.IDENTITY, from), to + up - from):
		return false
	var chest := Vector3(0, 1.0, 0)
	if p.cart and p.cart.blocks(from + chest, to + chest, p._tick, T.PLAYER_RADIUS) >= 0.0:
		return false
	if p.things:
		for t: RefCounted in p.things.walls(p._tick):
			if Shape.cross_bell(from + chest, to + chest, t.pos, t.ability.thing_radius + T.PLAYER_RADIUS, t.ability.thing_height) >= 0.0:
				return false
	return true


static func _base(kit: RefCounted) -> float:
	var word: int = kit.memory[State.BASE]
	return (word - 65536 if word >= 32768 else word) * State.Wire.POS_STEP


# ---- the movement

func _change(p: Node, off: int, on := 0) -> void:
	p.kit.memory[State.FLAGS] = p.kit.memory[State.FLAGS] & ~off | on


func predicted(p: Node, c: RefCounted, moment: Moment) -> void:
	match moment:
		Moment.START:
			_change(p, State.STAGE | State.HIT | State.STOPPED | State.WANTS | State.LEAPING, State.PLANTING)
			p.kit.memory[State.CLOCK] = 0
			p.kit.memory[State.MET] = 0
			p.kit.memory[State.YAW] = State.pack_yaw(c.yaw)
			p.kit.memory[State.BASE] = clampi(roundi(p.global_position.y / State.Wire.POS_STEP), -32768, 32767) & 0xFFFF
			State.note(p, "plant", butt(p))
			State.note(p, "way", State.flat_of(p.kit))
		Moment.LAND:
			p.pull_off()
			p.flung = false
			if p.kit.status[Kit.HELD] > 0: # the plant came to nothing: over() ends it
				_change(p, 0, State.STOPPED)
				return
			_change(p, State.PLANTING)
			State.set_stage(p.kit, Stage.RISE)
		Moment.END:
			var down: bool = State.stage(p.kit) == Stage.STUCK or p.kit.memory[State.FLAGS] & State.STOPPED != 0
			if State.stage(p.kit) not in [Stage.STUCK, Stage.DIVE]: # cut off before the dive costs half, as in the wind-up
				p.kit.charge = maxi(p.kit.charge, p.kit.mods.cost(self) / 2)
			State.set_stage(p.kit, Stage.NONE)
			_change(p, State.STOPPED | State.WANTS)
			if not down and not (p.pulled() and p.pull_slot != slot): # broken off in the air
				p.pull_off()
				p.fling(Vector3.ZERO)
				_change(p, 0, State.DROPS)


## Where the butt of the spear stands: on the ground a step ahead of him.
static func butt(p: Node) -> Vector3:
	var at: Vector3 = p.global_position + State.flat_of(p.kit) * BUTT
	var chest: Vector3 = p.global_position + Vector3(0, 1.0, 0)
	var wall := Ground.ray(p.get_world_3d().direct_space_state, chest, at + Vector3(0, 1.0, 0))
	if wall:
		at = wall.position.move_toward(chest, 0.1) - Vector3(0, 1.0, 0)
	var down := Ground.ray(p.get_world_3d().direct_space_state, at + Vector3(0, 1.0, 0), at - Vector3(0, 1.2, 0))
	return down.position if down else at


## He falls straight down out of a vault that was broken off.
func pace(kit: RefCounted) -> float:
	return 0.0 if kit.memory[State.FLAGS] & State.DROPS else 1.0


func over(p: Node, c: RefCounted) -> bool:
	var now := State.stage(p.kit)
	var flags: int = p.kit.memory[State.FLAGS]
	if flags & State.STOPPED:
		return true
	if now == Stage.STUCK:
		return flags & State.HIT != 0 or p.kit.memory[State.CLOCK] >= State.STUCK - p.kit.mods.card_ticks("loose_point")
	if p.kit.status[Kit.SILENCE] > 0 or p.kit.status[Kit.HELD] > 0 or p.pulled() and p.pull_slot != slot:
		return true
	if now == Stage.DIVE:
		if p.pulled():
			p.kit.memory[State.CLOCK] += 1
			p.pull_speed = State.dive_speed(p.kit.memory[State.CLOCK])
		return not p.pulled()
	for key: int in [Kit.WEAPON, slot]: # a new press of either
		if c.held(Kit.BUTTONS[key]) and not p.kit.held >> key & 1:
			_change(p, 0, State.WANTS)
	if p.kit.memory[State.FLAGS] & State.WANTS and now == Stage.RISE:
		if p.global_position.y - _base(p.kit) >= LEAST_HIGH: # no higher: he slows, tips over and goes
			State.set_stage(p.kit, Stage.TOP)
	elif p.kit.memory[State.FLAGS] & State.WANTS and p.velocity.y <= TIPS:
		_change(p, State.WANTS)
		_dive(p, c)
	elif now == Stage.TOP and p.kit.memory[State.CLOCK] >= State.WAITS:
		return not _dive(p, c)
	return false


func _dive(p: Node, c: RefCounted) -> bool:
	var to := plan(p, c.yaw, c.pitch)
	if not to.ok:
		return false
	State.set_stage(p.kit, Stage.DIVE)
	State.put_mark(p.kit, to.at)
	State.note(p, "from", p.global_position)
	p.pull(to.feet, State.dive_speed(0), slot)
	return true


func steers(p: Node, c: RefCounted) -> bool:
	var ahead := State.yaw_of(p.kit)
	p.yaw = ahead + clampf(wrapf(c.yaw - ahead, -PI, PI), -TURN, TURN) if State.stage(p.kit) != Stage.STUCK else c.yaw
	match State.stage(p.kit):
		Stage.RISE:
			_rise(p, c)
		Stage.TOP:
			p.kit.memory[State.CLOCK] += 1
			_float(p, c)
		Stage.STUCK:
			p.dash_along(c, Vector3.DOWN, 2.0, false)
			p.velocity = Vector3.ZERO
		_:
			p.velocity = Vector3.ZERO
	return true


static func _steered(c: RefCounted) -> Vector3:
	var d: Vector2 = c.direction()
	return (Basis(Vector3.UP, c.yaw) * Vector3(d.x, 0, d.y)).normalized() * STEER


## Metres up and metres on after `n` ticks of the rise: pushed off for 0.12 s, then thrown, slower and slower to the top.
static func height(n: float) -> float:
	var t := clampf(n, 0.0, State.RISE) / TICKS
	return (76.4 * t * t if t < PUSH else 1.1 + 18.33 * (t - PUSH) - 19.1 * (t - PUSH) * (t - PUSH)) * HIGH / 5.5


static func gone(n: float) -> float:
	var t := clampf(n, 0.0, State.RISE) / TICKS
	var whole := float(State.RISE) / TICKS
	var most := (ON + 0.5 * EASES * (whole - LETS) ** 2) / (whole - PUSH / 2.0)
	if t < PUSH:
		return most / PUSH / 2.0 * t * t
	return most * (t - PUSH / 2.0) - 0.5 * EASES * maxf(0.0, t - LETS) ** 2


func _rise(p: Node, c: RefCounted) -> void:
	var n: int = p.kit.memory[State.CLOCK]
	var up := (height(n + 1) - height(n)) * TICKS
	var was: float = p.global_position.y
	_drift(p, c, State.flat_of(p.kit) * (gone(n + 1) - gone(n)) * TICKS + _steered(c), up)
	p.kit.memory[State.CLOCK] = n + 1
	if n + 1 >= State.RISE or n > 2 and p.global_position.y - was < up / TICKS * 0.3 and p.is_on_ceiling(): # done, or under a roof
		State.set_stage(p.kit, Stage.TOP)


## The top: what is left of the rise runs out, on and up, and he begins to sink. Nothing of it stops dead.
func _float(p: Node, c: RefCounted) -> void:
	var flat := Vector3(p.velocity.x, 0, p.velocity.z).move_toward(State.flat_of(p.kit) * GLIDES + _steered(c), EASES / TICKS)
	var up: float = p.velocity.y
	_drift(p, c, flat, maxf(0.0, up - BRAKES / TICKS) if up > 0.0 else maxf(-SINKING, up - SINKS / TICKS))


## Through the air, over no place he may not come down on.
func _drift(p: Node, c: RefCounted, flat: Vector3, up: float) -> void:
	if flat != Vector3.ZERO:
		var now := _shut_under(p, p.global_position)
		if _shut_under(p, p.global_position + flat / TICKS) > now: # along the edge of it, if not over
			var a := Vector3(flat.x, 0, 0)
			var b := Vector3(0, 0, flat.z)
			flat = Vector3.ZERO
			for way: Vector3 in [a, b] if absf(a.x) > absf(b.z) else [b, a]:
				if way != Vector3.ZERO and _shut_under(p, p.global_position + way / TICKS) <= now:
					flat = way
					break
	var by := flat + Vector3.UP * up
	if by.length() < 0.001:
		p.velocity = Vector3.ZERO
	else:
		p.dash_along(c, by.normalized(), by.length(), false)
	if p.grounded:
		p.grounded = false
		p._agree()


## How much of him would be over floor that is not for him: 0 none, more with every side, most with his middle.
static func _shut_under(p: Node, at: Vector3) -> int:
	var out := 0 if _over_open(p, at) else 8
	for wide in RINGS:
		var more := 0
		for off: Vector3 in Leap.SIDES:
			more += int(not _over_open(p, at + off * wide))
		if not more: # nor nearer to his middle
			break
		out += more
	return out


static func _over_open(p: Node, at: Vector3) -> bool:
	var down := Ground.ray(p.get_world_3d().direct_space_state, at + Vector3(0, 1.0, 0), at - Vector3(0, 40, 0))
	return not down.is_empty() and open_to(p, Vector3(at.x, down.position.y, at.z))


## He is down, or something was in the way.
func arrived(p: Node) -> void:
	if State.stage(p.kit) != Stage.DIVE:
		return
	var mark := State.mark_of(p.kit)
	if Vector2(p.global_position.x - mark.x, p.global_position.z - mark.z).length() < SHORT + 0.5 and absf(p.global_position.y - mark.y) < 0.9:
		State.set_stage(p.kit, Stage.STUCK)


func after_move(p: Node, c: RefCounted) -> void:
	if p.kit.memory[State.FLAGS] & State.DROPS and (p.grounded or p.pulled()):
		_change(p, State.DROPS)
	if p.kit.phase[slot] != Phase.ACTIVE or State.stage(p.kit) != Stage.STUCK:
		return
	if p.kit.memory[State.CLOCK] == 0:
		var q := _met(p, c, State.view_of(p, c))
		if q:
			p.kit.memory[State.MET] = q.slot + 1
			_change(p, 0, State.HIT)
	p.kit.memory[State.CLOCK] += 1


## The one the spear meets as he comes down: whose body is nearest to its point, and near enough.
static func _met(p: Node, c: RefCounted, seen: float) -> Node:
	var at := State.mark_of(p.kit) + Vector3(0, 0.4, 0)
	var best: Node = null
	var nearest := MEETS
	for q: Node in Session.players.values():
		if not Line.there(Session, p, q, seen):
			continue
		var feet: Vector3 = q.track.pos
		var d := Burst.to_body(at, feet, q.hero.body_radius, q.hero.body_height)
		if d < nearest and Line.open(Session, p, c, at, feet + Vector3(0, q.hero.body_height * 0.55, 0)):
			nearest = d
			best = q
	return best


func on_death(kit: RefCounted) -> void:
	kit.memory[State.FLAGS] = 0


# ---- server

func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, _eye: Vector3) -> void:
	var now: int = server.now()
	match moment:
		Moment.START:
			var t: RefCounted = p.things.add(p, slot, butt(p), now, now + State.PLANT, now + State.PLANT + State.RISE + 6)
			p.things.set_extra(t, State.KIND_PLANT << 14 | roundi(State.yaw_of(p.kit) * 16384.0 / TAU) & 0x3FFF, now)
			_was[p.slot] = Stage.NONE
			server.acted.emit({ability = "plant", player = p.id, tick = c.tick, at = t.pos})
		Moment.BREAK, Moment.END:
			_clear(p, now)
			if moment == Moment.END:
				server.acted.emit({ability = "vault_end", player = p.id, tick = c.tick, at = p.global_position, cut = p.kit.memory[State.FLAGS] & State.DROPS != 0})


func _clear(p: Node, now: int) -> void:
	_was.erase(p.slot)
	for t: RefCounted in p.things.all:
		if t.owner == p.slot and t.slot == slot and t.ability == self:
			p.things.remove(t, now)


func on_owner_died(server: RefCounted, p: Node) -> void:
	_clear(p, server.now())


func on_owner_left(server: RefCounted, p: Node) -> void:
	_clear(p, server.now())


func while_active(server: RefCounted, p: Node, c: RefCounted) -> void:
	var stage := State.stage(p.kit)
	var was: int = _was.get(p.slot, Stage.NONE)
	_was[p.slot] = stage
	var now: int = server.now()
	if stage == Stage.RISE and was != stage:
		server.acted.emit({ability = "rise", player = p.id, tick = c.tick})
	if stage == Stage.DIVE and was != stage:
		for t: RefCounted in p.things.all:
			if t.owner == p.slot and t.slot == slot and t.ability == self:
				p.things.remove(t, now)
		var mark := State.mark_of(p.kit)
		var whole := State.dive_ticks(p.global_position.distance_to(p.pull_to))
		var t: RefCounted = p.things.add(p, slot, mark, now, now + whole, now + whole + State.STUCK + 6)
		var packed := State.pack_dive(p.global_position - mark)
		t.health = packed[1]
		p.things.set_extra(t, packed[0], now)
		server.acted.emit({ability = "dive", player = p.id, tick = c.tick, at = mark, from = p.global_position, feet = p.pull_to})
	if stage == Stage.STUCK and p.kit.memory[State.CLOCK] == 1:
		_land(server, p, c)


func _land(server: RefCounted, p: Node, c: RefCounted) -> void:
	var met: Node = server.session().by_slot(p.kit.memory[State.MET] - 1) if p.kit.memory[State.MET] else null
	var mark := State.mark_of(p.kit)
	var at := mark + Vector3(0, 0.5, 0)
	var out := Burst.burst(server, p, at, NEAR, func(_m: float, direct: bool) -> int: return HARM if direct else NEAR_HARM, met,
			c.tick, server.seen_by(p, c), server.cart_seen(c))
	var beside: Array = out.hit.filter(func(id: int) -> bool: return not met or id != met.id)
	server.tell("bali_land", [p.slot, mark, met.slot if met else -1, beside.map(func(id: int) -> int: return server.session().players[id].slot if server.session().players.has(id) else -1)])
	server.acted.emit({ability = "land", player = p.id, tick = c.tick, at = mark, met = met.id if met else 0, hit = out.hit, things = out.objects})


# ---- for bots

func thing_danger(t: RefCounted) -> float:
	return NEAR if t.extra >> 14 == State.KIND_DIVE and not t.landed else 0.0


## Off the mark of a dive, for those quick enough: it is a third of a second away.
func bot_react(p: Node, c: RefCounted, brain: RefCounted, t: RefCounted, move: Vector3) -> Vector3:
	if t.crew == p.crew or t.extra >> 14 != State.KIND_DIVE or c.tick >= t.lands or c.tick - t.born < int((9 + p.slot % 4 * 5) * brain.level.notice):
		return move
	var off: Vector3 = p.global_position - t.pos
	if absf(off.y) > 3.0:
		return move
	off.y = 0
	if off.length() > NEAR + 0.6:
		return move if (off + move).length() > NEAR + 0.6 else Vector3.ZERO
	return off.normalized() if off.length() > 0.05 else Vector3.RIGHT
