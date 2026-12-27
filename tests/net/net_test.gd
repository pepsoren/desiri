extends Node3D
## One process of a network test: the server or one scripted client. Started by run.py, which reads
## the RESULT line each prints. The arena has a floor, walls, a ramp up to a platform, and a doorway.

const Command := preload("res://net/command.gd")
const Wire := preload("res://net/wire.gd")
const Gun := preload("res://player/gun.gd")
const T := preload("res://sim/tuning.gd")
const Items := preload("res://abilities/items.gd")

# Where each role starts. Shooters face targets along z; the hider has the big wall in front of it.
const STARTS := {
	shooter = Vector3(0, 0.05, 20), target = Vector3(0, 0.05, 8), hider = Vector3(0, 0.05, -4), dodger = Vector3(0, 0.05, 8),
	mover = Vector3(-6, 0.05, -8), brawler = Vector3(0, 0.05, 15),
}
const PHASES: Array[String] = ["run", "turn", "jump", "wall", "ramp", "door"]
const PHASE_TICKS := 190

var args := {}
var role := ""
var rng := RandomNumberGenerator.new()
var measuring := false
var result := {}

# client
var ticks := {} # phase -> ticks spent
var corrections := {} # phase -> sizes in metres
var phase := "strafe" # the mover goes through PHASES instead
var _first_tick := -1 # its first: the phases count from here, so they always come in the same order
var shot_log := {} # tick -> [kind, id of who it hit on my screen, id of who it was meant for]
var meant := 0
var kind := ""
var aim_trail := {} # tick -> where the target was drawn
var drawn_steps := [0, 0] # ticks watched, ticks in which the target froze or jumped
var last_drawn := Vector3.ZERO
var last_speed := 0.0
var _last_view := Vector3.ZERO # while alive
var last_time := 0.0
var last_view := 0.0
var my_id := 0
var view_age := [0.0, 0]
var way := 0

var deaths := [] # [victim, killer], as told on this machine

# server
var judged := {} # shooter id -> tick -> victim id
var roles := {} # id -> role
var rewound := [0.0, 0]
var trail := {} # id -> positions per tick
var shot_ticks := {} # id -> server ticks of shots


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	role = args.role
	rng.seed = hash(args.get("seed", "1"))
	Engine.max_fps = 120
	_build()
	Session.player_died.connect(func(victim: int, killer: int) -> void:
		if measuring:
			deaths.append([victim, killer]))
	if args.has("haste"):
		NetworkTime.before_tick.connect(func(_delta: float, _tick: int) -> void: _hasten())
	if role in ["server", "host"]:
		_start_server()
	else:
		_start_client()
	get_tree().create_timer(float(args.warm)).timeout.connect(func() -> void:
		measuring = true
		if Session.server:
			Session.server.measure = true
			for k: String in Session.server.counts:
				Session.server.counts[k] = 0)
	get_tree().create_timer(float(args.life)).timeout.connect(_finish)


func _build() -> void:
	_box(Vector3(0, -0.5, 0), Vector3(60, 1, 60))
	for s: float in [-1, 1]:
		_box(Vector3(s * 30.5, 4, 0), Vector3(1, 8, 62))
		_box(Vector3(0, 4, s * 30.5), Vector3(62, 8, 1))
	_box(Vector3(0, 2, 0), Vector3(26, 4, 1)) # between the shooter and the hider
	_box(Vector3(-10, 2, -25.75), Vector3(0.6, 4, 9.5)) # doorway 1.5 m wide at z -21 to -19.5
	_box(Vector3(-10, 2, -15.75), Vector3(0.6, 4, 7.5))
	var ramp := ConvexPolygonShape3D.new()
	ramp.points = PackedVector3Array([Vector3(10, 0, -14), Vector3(14, 0, -14), Vector3(10, 0, -22),
			Vector3(14, 0, -22), Vector3(10, 3, -22), Vector3(14, 3, -22)])
	_solid(ramp, Vector3.ZERO)
	_box(Vector3(12, 1.5, -25), Vector3(4, 3, 6))
	# Tunnel door barriers. The mover is on crew 0: it walks through the one across its running lane, which
	# stops crew 1, and is held by the one in front of the far wall, which stops crew 0.
	_barrier(1, Vector3(-6, 1.3, -16), Vector3(3, 2.6, 0.1))
	_barrier(0, Vector3(0, 4, -28), Vector3(60, 8, 0.1)) # too tall to clear from the ramp


func _barrier(stops: int, at: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	(_solid(shape, at)).collision_layer = MapData.barrier_layer(stops)


func _box(at: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	_solid(shape, at)


func _solid(shape: Shape3D, at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	body.position = at
	add_child(body)
	return body


# ---- server

func _start_server() -> void:
	# Roles come in join order, so the start places match what each client does.
	var order: PackedStringArray = args.order.split(",")
	Session.spawn_point = func(p: Node) -> Transform3D:
		if not roles.has(p.id):
			roles[p.id] = order[roles.size() % order.size()]
			printerr("JOINED ", roles[p.id], " ", p.id) # run.py waits for this before starting the next
		var at: Vector3 = STARTS.get(roles[p.id], STARTS.brawler)
		if roles[p.id] == "brawler":
			at = Vector3((p.slot % 5) * 4 - 8, 0.05, 20 if p.crew == 0 else 8)
		return Transform3D(Basis.IDENTITY, at)
	if role == "host":
		role = "shooter"
		Session.local_brain = _think
		Session.player_added.connect(func(p: Node) -> void:
			if p.is_local:
				my_id = p.id
				p.shot.connect(_on_own_shot))
	if (Session.host if role == "shooter" else Session.serve).call(int(args.port)) != OK:
		print("cannot open port")
		get_tree().quit(1)
	Session.server.respawn_ticks = 90 # more shooting, less waiting
	Session.server.rewind = not args.has("norewind")
	Session.server.judged.connect(_on_judged)
	NetworkTime.after_tick_loop.connect(_watch_server)


func _on_judged(i: Dictionary) -> void:
	for id: int in Session.server._seats: # nobody dies unless the test is about that
		if not args.has("mortal"):
			Session.server._seats[id].hp = 200.0
	if not measuring:
		return
	judged.get_or_add(i.shooter, {})[i.tick] = i.victim
	shot_ticks.get_or_add(i.shooter, []).append(NetworkTime.tick)
	rewound[0] += NetworkTime.tick - i.used
	rewound[1] += 1


var _dressed := {} # id -> true once --haste has given them the item


## --haste: everybody carries the attack speed item at level 3, so that the faster attacks are what the
## owner's machine has to guess right. Each machine dresses its own (the shop's word on who owns what, and
## from which tick, is tests/shop/net.py's to test).
func _hasten() -> void:
	for p: Node in (Session.players.values() if Session.server else [Session.local]):
		if not p:
			continue
		if measuring and _dressed.has(p.id): # what the tick before left them with: the least goes to run.py
			result.haste = minf(result.get("haste", 1.0), p.kit.mods.haste())
		var worn := Items.none()
		worn[0] = Items.code(Items.find("oil"), Items.LEVELS)
		p.kit.mods.own(worn, p.kit.mods.cards)
		_dressed[p.id] = true # somebody who comes in late has nothing before their first tick


func _watch_server() -> void:
	if measuring:
		for p: Node in Session.players.values():
			trail.get_or_add(p.id, PackedVector3Array()).append(p.global_position)


## The most metres (flat) covered between two moments `window` ticks apart.
static func _most(path: PackedVector3Array, window: int) -> float:
	var most := 0.0
	for i in range(window, path.size()):
		most = maxf(most, Vector2(path[i].x - path[i - window].x, path[i].z - path[i - window].z).length())
	return snappedf(most, 0.01)


static func _most_in(times: Array, window: int) -> int:
	var most := 0
	for i in times.size():
		var n := 0
		while i + n < times.size() and times[i + n] - times[i] < window:
			n += 1
		most = maxi(most, n)
	return most


# ---- client

func _start_client() -> void:
	Session.local_brain = _think
	Session.left.connect(func(why: String) -> void:
		result.left = why)
	Session.player_added.connect(func(p: Node) -> void:
		if p.is_local:
			my_id = p.id
			p.shot.connect(_on_own_shot)
			p.hit_landed.connect(func(_v: int, _d: int) -> void: result.confirmed = result.get("confirmed", 0) + 1)
			p.corrected.connect(func(m: float) -> void:
				if measuring:
					corrections.get_or_add(phase if p.alive else "death", []).append(snappedf(m, 0.0001))))
	Session.join("127.0.0.1", int(args.port))
	if args.has("rejoin"):
		get_tree().create_timer(float(args.rejoin)).timeout.connect(func() -> void:
			Session.leave()
			result.gone = Session.players.size()
			await get_tree().create_timer(1.0).timeout
			Session.join("127.0.0.1", int(args.port)))


## The middle of a body as drawn on this screen.
static func _drawn(p: Node) -> Vector3:
	return p.view.global_position + Vector3(0, 0.9, 0)


func _other(wanted_slot: int) -> Node:
	return Session.by_slot(wanted_slot)


func _think(p: Node, c: Command) -> void:
	if measuring:
		ticks[phase] = ticks.get(phase, 0) + 1
		result.rtt = NetworkTimeSynchronizer.rtt * 1000.0
		result.players = Session.players.size()
		view_age[0] += c.tick - p.drawn_tick
		view_age[1] += 1
	match role:
		"shooter": _shooter(p, c)
		"target": _shooter(p, c) # both shoot, for twice the samples
		"hider", "dodger": _dodge(p, c, 8.0)
		"mover": _mover(p, c)
		"brawler": _brawler(p, c)
		_: _cheat(p, c)


## Strafe along x with uneven turns, the way people dodge.
func _dodge(p: Node, c: Command, reach: float) -> void:
	var left := hash(Vector2i(c.tick / 25, p.slot)) % 2 == 0
	if absf(p.global_position.x) > reach:
		left = p.global_position.x > 0
	c.set_direction(Vector2(-1 if left else 1, 0).rotated(c.yaw))


func _walk(p: Node, c: Command, to: Vector3) -> bool:
	var d: Vector3 = to - p.global_position
	c.yaw = atan2(-d.x, -d.z)
	c.buttons |= Command.FORWARD
	return Vector2(d.x, d.z).length() < 0.6


func _mover(p: Node, c: Command) -> void:
	var here: Vector3 = p.global_position
	if phase == "run" and absf(here.x + 6.0) < 1.5:
		result.through = minf(result.get("through", 0.0), here.z)
	if here.z < -20:
		result.stopped = minf(result.get("stopped", 0.0), here.z)
	if _first_tick < 0:
		_first_tick = c.tick
	var at := (c.tick - _first_tick) / PHASE_TICKS % PHASES.size()
	if PHASES[at] != phase:
		phase = PHASES[at]
		way = 0
	var points: Array = []
	match phase:
		"run":
			points = [Vector3(-6, 0, -8), Vector3(-6, 0, -27)]
		"jump":
			points = [Vector3(4, 0, -8), Vector3(4, 0, -27)]
			c.buttons |= Command.JUMP
		"ramp":
			points = [Vector3(7, 0, -9), Vector3(12, 0, -11), Vector3(12, 0, -27), Vector3(12, 0, -11), Vector3(12, 0, -27), Vector3(12, 0, -11)]
		"door": # a little off centre, so it scrapes the frame
			points = [Vector3(-7, 0, -21.2), Vector3(-14, 0, -19.6), Vector3(-7, 0, -19.4), Vector3(-14, 0, -20.9)]
		"turn":
			c.yaw = wrapf(c.tick * 0.05 + sin(c.tick * 0.13), -PI, PI)
			c.buttons |= Command.FORWARD
			return
		"wall": # into the far wall: head on, then sliding both ways, sometimes jumping
			c.yaw = 0.0 if here.z > -26.5 else [0.0, 0.9, -0.9, 0.3][c.tick / 45 % 4]
			c.buttons |= Command.FORWARD | (Command.JUMP if c.tick % 70 < 3 else 0)
			return
	if _walk(p, c, points[way % points.size()]):
		way += 1


## Perfect aim at what is on this screen, with a mix of shots that must and must not count.
func _shooter(p: Node, c: Command) -> void:
	var target := _other(1 if role == "shooter" else 0)
	var hider := _other(3) if role == "shooter" else null
	kind = ""
	if not target:
		return
	meant = hider.id if hider and (c.tick / 10) % 5 == 4 else target.id
	aim_trail[c.tick] = _drawn(target)
	aim_trail.erase(c.tick - 120)
	_dodge(p, c, 8.0)
	var walk := c.direction()
	var eye: Vector3 = p.eye(p.drawn_frac)
	var old: Vector3 = aim_trail.get(c.tick - 30, _drawn(target))
	match (c.tick / 10) % 5:
		0, 1:
			kind = "true"
			c.aim_at(eye, _drawn(target))
		2: # near the edge of the body, about half should hit
			kind = "edge"
			var side := (_drawn(target) - eye).cross(Vector3.UP).normalized() as Vector3
			c.aim_at(eye, _drawn(target) + side * rng.randf_range(-0.8, 0.8))
		3: # where the target was drawn half a second ago
			var line := (old - eye).normalized() # must clear the body by more than the spread
			kind = "old" if (_drawn(target) - eye).cross(line).length() > 1.0 else ""
			c.aim_at(eye, old)
		4:
			kind = "wall" if hider else "true"
			c.aim_at(eye, _drawn(hider) if hider else _drawn(target))
	if kind:
		c.buttons |= Command.FIRE
	c.set_direction(walk.rotated(c.yaw)) # keep strafing along x while looking elsewhere
	c.buttons = c.buttons & ~Command.RELOAD


func _on_own_shot(from: Vector3, _to: Vector3) -> void:
	if not measuring or kind == "":
		return
	var p: Node = Session.local
	var direction := Gun.spread(Basis.from_euler(Vector3(p.pitch, p.yaw, 0)) * Vector3.FORWARD, p.slot, p._tick)
	var end := Gun.wall_point(get_world_3d().direct_space_state, from, direction)
	var seen := 0
	var nearest := INF
	for q: Node in Session.players.values():
		if q.crew != p.crew and q.view.visible:
			# The host's own bodies stand ahead of where they are drawn.
			var d := Gun.body_hit(from, end, q.view.global_position)
			if d >= 0 and d < nearest:
				nearest = d
				seen = q.id
	shot_log[p._tick] = [kind, seen, meant]


## The full load: everyone runs, jumps, turns and shoots at the nearest enemy.
func _brawler(p: Node, c: Command) -> void:
	kind = "true"
	_dodge(p, c, 12.0)
	var walk := c.direction()
	var best: Node = null
	for q: Node in Session.players.values():
		if q.crew != p.crew and (not best or q.center().distance_to(p.center()) < best.center().distance_to(p.center())):
			best = q
	if best:
		c.aim_at(p.eye(p.drawn_frac), best.center())
		c.buttons |= Command.FIRE
	c.set_direction(walk.rotated(c.yaw))
	if hash(c.tick / 40 + p.slot) % 4 == 0:
		c.buttons |= Command.JUMP


## Is the target drawn moving evenly? Looks at each stretch of about one tick.
func _process(_dt: float) -> void:
	if Session.client and Session.local: # how far the view moves when you die
		var me: Node = Session.local
		if me.alive:
			_last_view = me.view.global_position
		elif measuring:
			result.slid = maxf(result.get("slid", 0.0), me.view.global_position.distance_to(_last_view))
	var target := _other(1)
	if not measuring or role != "shooter" or not target or not Session.local:
		return
	var now := Time.get_ticks_usec() * 0.00006
	if now - last_time < 1.0:
		return
	var passed := now - last_time
	var drawn: float = Session.local.drawn_tick - last_view
	var speed: float = target.global_position.distance_to(last_drawn) / passed
	if passed < 3.0:
		drawn_steps[0] += 1
		if drawn < passed * 0.6 or absf(speed - last_speed) > 0.07:
			drawn_steps[1] += 1
	last_time = now
	last_view = Session.local.drawn_tick
	last_drawn = target.global_position
	last_speed = speed


# ---- cheaters. Each also behaves like a real client, so the server cannot just ignore it.

func _cheat(p: Node, c: Command) -> void:
	match role:
		"speeder": # many times as many commands, stamped ahead and behind, in as many packets as the gate lets pass
			_walk(p, c, Vector3(-25 if c.tick / 300 % 2 else 25, 0, 14))
			var extra: Array = []
			for i in Wire.MAX_COMMANDS:
				var e := Command.new()
				e.tick = c.tick + i - 1
				e.yaw = c.yaw
				e.buttons = c.buttons
				extra.append(e)
			Session.commands.rpc_id(1, Wire.write_commands(extra))
		"rapid": # an endless magazine with no pause between shots
			p.ammo = 30
			p.next_fire = 0
			p.reload_end = -1
			c.buttons |= Command.FIRE
		"teleporter": # moves its own body and hopes the server believes it
			c.buttons |= Command.LEFT if c.tick / 60 % 2 else Command.RIGHT
			if c.tick % 60 == 0:
				p.global_position += Vector3(0, 0, -5)
				phase = "teleport"
		"backtracker": # claims to have been looking half a second into the past
			var target := _other(1)
			if target:
				aim_trail[c.tick] = target.center()
				var old: Vector3 = aim_trail.get(c.tick - 30, target.center())
				meant = target.id
				kind = "forged"
				for i in 22: # only when the target has not been back there since
					if old.distance_to(aim_trail.get(c.tick - i, old)) < 1.0:
						kind = ""
				c.aim_at(p.eye(p.drawn_frac), old)
				c.view = p.drawn_tick - 30
				if kind:
					c.buttons |= Command.FIRE
		"lagger": # goes silent for two seconds, then sends everything at once
			_walk(p, c, Vector3(-25 if c.tick / 400 % 2 else 25, 0, 26))
			var quiet: bool = c.tick % 240 < 120
			Session.client.muted = quiet
			if c.tick % 240 == 120:
				var pile: Array = Session.client._sent
				for i in range(0, pile.size(), Wire.MAX_COMMANDS):
					Session.commands.rpc_id(1, Wire.write_commands(pile.slice(i, i + Wire.MAX_COMMANDS)))
		"garbler": # noise and floods
			for i in 40:
				var junk := PackedByteArray()
				junk.resize(rng.randi_range(1, 90))
				for j in junk.size():
					junk[j] = rng.randi() & 255
				if i % 3 == 0 and junk.size() > 5: # plausible header
					junk.encode_u32(0, c.tick)
					junk[4] = rng.randi_range(0, 9)
				Session.commands.rpc_id(1, junk)


# ---- the end

func _finish() -> void:
	result.merge({deaths = deaths, players = Session.players.size(), id = my_id, role = role, shots = shot_log,
			view_age_ms = view_age[0] / maxi(1, view_age[1]) / 60.0 * 1000.0})
	if Session.server:
		var cost := Array(Session.server.usec)
		cost.sort()
		if cost:
			result.tick_ms = {n = cost.size(), mean = cost.reduce(func(a: int, b: int) -> int: return a + b) / 1000.0 / cost.size(),
					p50 = cost[cost.size() / 2] / 1000.0, p99 = cost[cost.size() * 99 / 100] / 1000.0, max = cost[-1] / 1000.0}
		result.counts = Session.server.counts
		result.rewound_ms = rewound[0] / maxi(1, rewound[1]) / 60.0 * 1000.0
		result.judged = judged
		var moved := {}
		for id: int in trail:
			moved[id] = {role = roles[id], in_1_tick = _most(trail[id], 1), in_1_s = _most(trail[id], 60), in_3_s = _most(trail[id], 180),
					shots_in_1_s = _most_in(shot_ticks.get(id, []), 60), shots_in_10_s = _most_in(shot_ticks.get(id, []), 600)}
		result.moved = moved
	else:
		result.ticks = ticks
		result.corrections = corrections
		result.hitches = drawn_steps
	print("RESULT ", JSON.stringify(result))
	Session.leave()
	get_tree().quit()
