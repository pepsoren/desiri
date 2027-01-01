extends "res://abilities/ability.gd"
## His ultimate: he sends the creature to a spot he looks at. It runs there, jumps in and all its quills go off: whoever
## of the other crew they reach takes a quarter more damage from everybody for a while. Then it comes back, and until it
## has he can only walk. The run is a Thing from the moment it leaves, so everyone sees where it is going.

const Kit := preload("res://abilities/kit.gd")
const Things := preload("res://abilities/things.gd")
const State := preload("res://abilities/mender_state.gd")
const CaveIn := preload("res://abilities/koshen_cavein.gd")
const Burst := preload("res://abilities/azza_burst.gd")
const Ground := preload("res://abilities/ground.gd")
const Wire := preload("res://net/wire.gd")

const REACH := 22.0 # metres, flat
const RUNS := 13.0 # metres a second
const LEAP := 24 # ticks of the last jump
const LEAP_HIGH := 2.6 # metres
const BACK := 60 # ticks
const RADIUS := 6.0
const DAMAGE := 30
const MORE := 0.25 # of any damage
const LASTS := 6.0 # seconds
const HIGH := 0.8 # metres over the ground its quills leave from
const FAR_STEP := 0.4 # metres, in `extra`: six bits of them, then nine of the way it runs
const TURNS := 512

var _aim := CaveIn.new()


func _init() -> void:
	title = "Fetch"
	attacks = true
	windup = seconds(0.5)
	active = seconds(5.0) # in truth until it is back
	cost = seconds(150)
	on_release = true
	world_look = "res://abilities/mender_view.gd"
	sound = "mender_send"
	_aim.reach = REACH
	_aim.radius = RADIUS


func other_sounds() -> PackedStringArray:
	return ["mender_off", "mender_run", "mender_pounce", "mender_burst", "mender_pierced", "mender_opened", "mender_home"]


func plan(p: Node, yaw: float, pitch: float, things: RefCounted) -> Dictionary:
	return _aim.plan(p, yaw, pitch, things)


func can_start(p: Node, c: RefCounted) -> bool:
	var found := plan(p, c.yaw, c.pitch, p.things)
	p.kit.spot = found.at
	return found.ok


static func run_ticks(metres: float) -> int:
	return LEAP + roundi(maxf(0.0, metres - 4.0) / RUNS * TICKS)


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func predicted(p: Node, _c: RefCounted, moment: Moment) -> void:
	if moment == Moment.START: # how long it will take is settled as he points: the same on both machines
		p.kit.memory[State.TRIP] = run_ticks(_flat(p.global_position, p.kit.spot)) + BACK


func age(kit: RefCounted) -> void:
	if kit.phase[slot] == Phase.ACTIVE:
		kit.memory[State.TRIP] = maxi(0, kit.memory[State.TRIP] - 1)
	elif kit.phase[slot] != Phase.WINDUP: # broken off
		kit.memory[State.TRIP] = 0


func over(p: Node, _c: RefCounted) -> bool:
	return p.kit.memory[State.TRIP] == 0


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, _eye: Vector3) -> void:
	if moment != Moment.LAND:
		return
	var now: int = server.now()
	var to: Vector3 = p.kit.spot
	var lands: int = now + p.kit.memory[State.TRIP] - BACK
	var t: Things.Thing = p.things.add(p, slot, to, now, lands, lands + BACK)
	var off: Vector3 = to - p.global_position
	var turn := roundi(atan2(-off.x, -off.z) / TAU * TURNS) & TURNS - 1
	p.things.set_extra(t, mini(63, roundi(_flat(to, p.global_position) / FAR_STEP)) << 9 | turn, now)
	server.acted.emit({ability = "fetch", player = p.id, tick = c.tick, at = to, lands = lands})


static func is_run(t: RefCounted) -> bool:
	return t.extra & State.MARK == 0


## Where it left from, on the ground's height unknown: x and z are right.
static func start(t: RefCounted) -> Vector3:
	return t.pos - Basis(Vector3.UP, (t.extra & TURNS - 1) * TAU / TURNS) * Vector3.FORWARD * (t.extra >> 9) * FAR_STEP


## Of a run at `tick`: {at, up, share}. `at` is on the straight line between the two spots, at the target's height; `up`
## is how far over the ground it is in its jump, 0 to 1 `share` how far it has come.
static func place(t: RefCounted, tick: float) -> Dictionary:
	var whole := maxf(1.0, t.lands - t.born)
	var gone := clampf(tick - t.born, 0.0, whole)
	var metres: float = (t.extra >> 9) * FAR_STEP
	var last := minf(4.0, metres) # what the jump covers
	var run := whole - LEAP
	var far := 0.0
	var up := 0.0
	if gone < run:
		far = (metres - last) * gone / run
	else:
		var j := (gone - run) / LEAP
		far = metres - last + last * j
		up = LEAP_HIGH * 4.0 * j * (1.0 - j)
	var from := start(t)
	return {"at": from + (t.pos - from) * (far / maxf(0.01, metres)), "up": up, "share": gone / whole}


# ---- the burst, and who has quills in them

func on_lands(server: RefCounted, t: RefCounted) -> void:
	if not is_run(t):
		return
	var by: Node = server.session().by_slot(t.owner)
	if not by:
		return
	var now: int = server.now()
	var out: Dictionary = Burst.burst(server, by, t.pos + Vector3(0, HIGH, 0), RADIUS, func(_m: float, _d: bool) -> int: return DAMAGE, null, now, now - 1.0, now - 1.0)
	var slots := []
	for id: int in out.hit:
		var q: Node = server.session().players.get(id)
		if q and q.alive and not q.is_safe(now):
			_open(server, by, q)
			slots.append(q.slot)
	server.tell("mender_burst", [t.owner, t.pos, slots])
	server.acted.emit({ability = "burst", player = by.id, tick = now, at = t.pos, hit = out.hit})


func _open(server: RefCounted, by: Node, q: Node) -> void:
	var now: int = server.now()
	for t: RefCounted in by.things.all:
		if t.ability == self and t.owner == by.slot and t.extra == State.MARK | q.slot and t.stands(now):
			by.things.remove(t, now)
	var mark: Things.Thing = by.things.add(by, slot, by.global_position, now, now, now + q.kit.mods.held_for(seconds(LASTS) + by.kit.mods.card_ticks("barbed")))
	by.things.set_extra(mark, State.MARK | q.slot, now)
	mark.mark = q.life


func serve_thing(server: RefCounted, t: RefCounted) -> void:
	if is_run(t):
		return
	var q: Node = server.session().by_slot(t.extra & ~State.MARK)
	if t.stands(server.now()) and (not q or not q.alive or q.life != t.mark):
		server.session().things.remove(t, server.now())


## The share of damage to `p` that is added because of its Thing.
func opens(t: RefCounted, p: Node, _tick: int) -> float:
	return MORE if not is_run(t) and p.crew != t.crew and t.extra == State.MARK | p.slot else 0.0


## Metres round a run that the other crew had better leave.
func thing_danger(t: RefCounted) -> float:
	return RADIUS if is_run(t) and not t.landed else 0.0


## Out of the circle, straight, for those who have noticed it.
func bot_react(p: Node, c: RefCounted, brain: RefCounted, t: RefCounted, move: Vector3) -> Vector3:
	var notice := int((24 + p.slot % 4 * 8 + (30 if brain._target else 0)) * brain.level.notice)
	if not is_run(t) or t.crew == p.crew or c.tick >= t.lands or c.tick - t.born < notice:
		return move
	var off: Vector3 = p.global_position - t.pos
	if absf(off.y) > 3.0:
		return move
	off.y = 0
	if off.length() > RADIUS + 0.6:
		return move if (off + move).length() > RADIUS + 0.6 else Vector3.ZERO
	return off.normalized() if off.length() > 0.05 else Vector3.RIGHT
