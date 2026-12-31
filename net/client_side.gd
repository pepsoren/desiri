extends RefCounted
## A client's half: moves its own player at once, checks that guess against the server,
## and draws everyone else a moment in the past where their positions are really known.

const Command := preload("res://net/command.gd")
const Wire := preload("res://net/wire.gd")
const Kit := preload("res://abilities/kit.gd")
const Gun := preload("res://player/gun.gd")
const Aim := preload("res://abilities/aim.gd")
const Heroes := preload("res://heroes/list.gd")
const Rooms := preload("res://sim/rooms.gd")
const Cart := preload("res://sim/cart.gd")

const KEEP := 128
const MARGIN := 1.0 # ticks behind the slowest recent snapshot, so one lost packet does not show
const WINDOW := 90.0 # ticks of arrivals the drawing delay is based on

var view_tick := -1.0 ## The server tick other players are drawn at.
var newest := -1 ## Newest snapshot.
var kit_fixes := 0 ## Times the server's word on abilities, status or charge differed from the guess.
var muted := false ## Tests: go quiet without disconnecting.

var _drawn_shots := {} # shooter and number -> when it was drawn here: each is told twice
var _session: Node
var _sent: Array[Command] = [] # not confirmed yet
var _guess := [] # tick % KEEP -> [tick, state]
var _truth := [] # [ack, state], waiting for the next tick
var _ack := -1
var _arrivals: Array[Vector2] = [] # (when, tick - when), in ticks


func _init(session: Node) -> void:
	_session = session
	_guess.resize(KEEP)
	_guess.fill([-1, []])


static func _clock() -> float:
	return Time.get_ticks_usec() * 0.000001 * Gun.TICKS


# ---- snapshots in

func receive(b: PackedByteArray) -> void:
	if b.size() < 5 or b.size() < 5 + b[4] * Wire.PLAYER_BYTES + 1 + Wire.OWN_BYTES:
		return
	var tick := b.decode_u32(0)
	var latest := tick > newest
	newest = maxi(newest, tick)
	var when := _clock()
	_arrivals.append(Vector2(when, tick - when))
	var o := 5
	for i in b[4]:
		var p: Node = _session.by_slot(b[o])
		if p:
			_read_player(p, b, o, tick, latest)
		o += Wire.PLAYER_BYTES
	o = _session.things.read(b, o, tick, latest, Heroes.all())
	if latest and o > 0 and b.size() >= o + Rooms.BYTES + Wire.OWN_BYTES:
		_session.rooms.read(b, o, tick)
		o = _session.cart.read(b, o + Rooms.BYTES, tick, latest)
		if o < 0 or b.size() < o + Wire.OWN_BYTES:
			return
		_truth = [b.decode_s32(o), Wire.read_own(b, o)]


func _read_player(p: Node, b: PackedByteArray, o: int, tick: int, latest: bool) -> void:
	var flags := b[o + 1]
	var alive := flags & Wire.ALIVE != 0
	if not p.is_local:
		var pos := Vector3(b.decode_s16(o + 2), b.decode_s16(o + 4), b.decode_s16(o + 6)) * Wire.POS_STEP
		if b[o + 12] == Kit.ACT_GONE: # no place was sent: what was last known stays, unseen
			p.track.put(tick, p.global_position, p.yaw, p.pitch, alive, flags >> 4, b[o + 12], 0)
		else:
			p.track.put(tick, pos, b.decode_u16(o + 8) * Wire.TURN, b.decode_s8(o + 10) / 127.0 * PI / 2, alive, flags >> 4, b[o + 12], b[o + 13])
	if not latest:
		return
	if not p.is_local:
		p.alive = alive
		p.grounded = flags & Wire.GROUNDED != 0
		p.reloading_seen = flags & Wire.RELOADING != 0
	p.protected = flags & Wire.PROTECTED != 0
	var health := mini(b[o + 11] * p.hero.health_step, p.max_health())
	var lost: int = p.health - health
	p.health = health
	if lost > 0:
		p.hurt.emit(lost)


func receive_shots(b: PackedByteArray) -> void:
	for o in range(0, b.size() - 25, 26):
		var key := b[o] << 8 | b[o + 25]
		if _drawn_shots.get(key, -1000) > NetworkTime.tick - 60:
			continue
		_drawn_shots[key] = NetworkTime.tick
		var p: Node = _session.by_slot(b[o])
		if p and not p.is_local: # the shooter saw its own already
			p.shot.emit(Vector3(b.decode_float(o + 1), b.decode_float(o + 5), b.decode_float(o + 9)),
					Vector3(b.decode_float(o + 13), b.decode_float(o + 17), b.decode_float(o + 21)))


# ---- own player

## A change of hero overtakes a state still waiting to be read, which would put the old one back.
func hero_changed() -> void:
	_truth = []


func tick(now: int) -> void:
	var p: Node = _session.local
	_session.things.prune(now)
	if not p:
		return
	if _truth:
		_check(p, _truth[0], _truth[1])
		_truth = []
	if _sent and now <= _sent[-1].tick or now <= _ack:
		return # the clock was set back; wait for it
	var c := Command.new()
	c.tick = now
	c.view = p.drawn_tick
	c.frac = p.drawn_frac
	if p.brain.is_valid():
		p.brain.call(p, c)
		if not _session.keyboard:
			p.look = Vector2(c.yaw, c.pitch)
	if p.kit.needs_view():
		c.buttons |= Command.LOOKING
	Wire.round_command(c)
	var muzzle: Vector3 = p.eye(c.frac)
	if p.step(c):
		_show_shot(p, c, muzzle)
	for m: Array in p.kit.moments:
		p.did.emit(m[0], m[1], p.hero.abilities[m[0]].on_client(_session, p, c, m[1], muzzle))
	_guess[now % KEEP] = [now, p.save()]
	_sent.append(c)
	if _sent.size() > KEEP:
		_sent.pop_front()
	if not muted:
		_session.commands.rpc_id(1, Wire.write_commands(_sent.slice(-Wire.MAX_COMMANDS)))


## The server's state after command `ack` against what this machine guessed for it.
## Equal: nothing happens. Different: take it and run the commands since then again.
func _check(p: Node, ack: int, truth: Array) -> void:
	_ack = maxi(_ack, ack)
	p.acked = _ack
	while _sent and _sent[0].tick <= ack:
		_sent.pop_front()
	var guess: Array = _guess[ack % KEEP]
	var known: bool = ack >= 0 and guess[0] == ack
	var same: bool = known and _same(guess[1], truth)
	var same_kit: bool = known and guess[1].slice(8) == truth.slice(8)
	if same and same_kit:
		return
	var was: Vector3 = p.global_position
	var life: int = p.life
	var lived: bool = p.alive
	p._tick = ack
	p.load_state(truth)
	_guess[ack % KEEP] = [ack, truth]
	for c in _sent:
		p.step(c)
		_guess[c.tick % KEEP] = [c.tick, p.save()]
	if p.life != life:
		p._smooth = Vector3.ZERO
		return
	if not known:
		return
	if lived and not p.alive: # not a wrong guess, only news
		p.smooth_over(was - p.global_position)
		return
	kit_fixes += int(not same_kit)
	if not same or was.distance_to(p.global_position) > 0.001:
		p.smooth_over(was - p.global_position)
		p.corrected.emit(was.distance_to(p.global_position))


static func _same(a: Array, b: Array) -> bool:
	return a[0].distance_squared_to(b[0]) < 0.00001 and a[1].distance_squared_to(b[1]) < 0.0004 \
			and a.slice(2, 8) == b.slice(2, 8)


func _show_shot(p: Node, c: Command, muzzle: Vector3) -> void:
	var direction := Gun.spread(c.look_direction(), p.slot, c.tick, p.hero.gun_spread(p))
	var shot := trace(p, c, muzzle, direction, p.hero.gun_now(p).max_range)
	p.shot.emit(muzzle, shot.to)
	p.hero.on_own_shot(_session, p, c, muzzle, direction, shot.to, shot.victim, shot.met, shot.thing if shot.met not in ["ring", "magnet"] else null)


## The same as ServerSide.trace(), by the picture on this screen. Decides nothing.
func trace(p: Node, c: Command, muzzle: Vector3, direction: Vector3, reach: float, basic := true) -> Dictionary:
	var end := Gun.wall_point(p.get_world_3d().direct_space_state, muzzle, direction, reach)
	var met := Aim.stop(_session, p, muzzle, end, c.tick, c.view, Cart.picture(c), true, basic)
	var nearest: float = met[0]
	var victim: Node = null
	for q in _session.players.values():
		if q.crew != p.crew and q.view.visible:
			var d := Gun.body_hit(muzzle, end, q.view.global_position if q.hero.carrier and p.pulled() else q.global_position, q.hero.body_radius, q.hero.body_height)
			if d >= 0 and d < nearest:
				nearest = d
				victim = q
	var to := muzzle + direction * nearest if nearest < INF else end
	if met[1] == "magnet" and not victim: # it bends into it
		to = met[2].hero.catcher.catch_point(met[2].track.pos, met[2].track.yaw)
	return {"to": to, "d": nearest, "victim": victim, "met": "" if victim else met[1], "thing": null if victim else met[2], "seen": c.view}


# ---- drawing

func draw(dt: float) -> void:
	_advance_view(dt)
	var at := minf(view_tick, newest) # when snapshots run late, say what was really drawn
	var frac := Engine.get_physics_interpolation_fraction()
	for p in _session.players.values():
		if p.is_local:
			p.draw_local(at, frac, dt)
		else:
			p.draw_remote(at, true)


## As close to now as the connection allows: just behind the latest any recent snapshot has been.
## Speeds up or slows down by at most a tenth, so nobody jumps when the connection changes.
func _advance_view(dt: float) -> void:
	var now := _clock()
	while _arrivals and _arrivals[0].x < now - WINDOW:
		_arrivals.pop_front()
	if _arrivals.is_empty():
		return
	var slowest := INF
	for a in _arrivals:
		slowest = minf(slowest, a.y)
	var target := now + slowest - MARGIN
	if view_tick < 0 or absf(target - view_tick) > 15:
		view_tick = target
	else:
		view_tick += dt * Gun.TICKS * (1.0 + clampf((target - view_tick) * 0.1, -0.1, 0.1))
