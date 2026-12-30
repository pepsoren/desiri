extends Node
## What Bali does, made audible, beyond the wind-ups that ui/ears.gd hears from everybody: his blows and what they meet,
## the leap and the vault to their ends, and the way of the spear, out of his hand and back into it. All of it comes from
## abilities/bali_state.gd; what a blow met is guessed on his own machine and said by the server, and heard once.

const Sound := preload("res://ui/sound.gd")
const Player := preload("res://player/player.gd")
const Kit := preload("res://abilities/kit.gd")
const Ability := preload("res://abilities/ability.gd")
const Gun := preload("res://player/gun.gd")
const Shape := preload("res://abilities/shape.gd")
const State := preload("res://abilities/bali_state.gd")
const Thrust := preload("res://abilities/bali_thrust.gd")
const Phase := Ability.Phase
const Spear := State.Spear

const MINE := [4.0, 0.0, 30.0, 10.0] # metres, dB, metres, dB: what your own spear does far off is yours all the same
const HIGH := 0.4 # seconds: a dive longer than this has the long sound
const FREE := 0.15 # seconds before the point is out of the ground it is heard to give
const WAITS := 0.25 # seconds what the server says waits for the blow it belongs to, as this screen shows it
const LATE := 0.12 # and so long after it, it is still part of it
const FALLS := 1.5 # seconds at most from the end of a leap to the ground
const BY := 2.5 # metres from your head at which the spear passes you
const AHEAD := 4.0 # metres before it does: that long the sound takes to arrive (0.09 s)
const FLOOR := 0.3 # metres under his feet that are ground
const LOOPS := {"bali_spear_rush": "blade", "bali_cord_hold": "hum"}
const DROPS_IN := 0.06 # seconds in which they are gone
const PULLED := 0.25 # and in which the cord is heard to be there
const TIGHT := [-18.0, 3.0, 0.94, 1.12] # the cord at first, hardly there, and as the time runs out: dB, dB, pitch, pitch
## Nothing of these goes on when he is struck down or staggered.
const BREAKS := ["bali_sink", "bali_leap", "bali_flying_kick", "bali_plant", "bali_rise", "bali_dive", "bali_dive_short", "bali_throw_wind"]
const LAST := ["bali_thrust", "bali_fist", "bali_kick", "bali_throw", "bali_cord", "bali_grip", "bali_home", "bali_pull_free", "bali_spear_out", "bali_leap_land"]

## Slot -> until when (ms) his feet are not his own: ui/foley.gd says nothing of them.
static var aloft := {}

var sound: Sound

var _all := {} # slot -> One


## What is remembered of one Bali.
class One:
	var seen := State.Watch.new()
	var voices := {} # name -> loop
	var on := {} # name -> 0..1
	var winds := false # a blow is on its way
	var spoken := false # and has been heard
	var struck := 10.0 # seconds since the last one was out
	var said := [] # {what, at, db, left}: what the server says of a blow this screen has not seen yet
	var vault := ""
	var kicks := false # the leap under way is one with the foot
	var falls := -1.0 # seconds since a leap that met nobody was over, until he is on the ground
	var freed := false
	var by := false # the spear in the air has been heard to pass you
	var spear := Spear.HAND
	var at := Vector3.INF # where the spear was last
	var alive := true


var _fell := {} # id -> when they died: the blow that killed them met a body too


func _ready() -> void:
	process_mode = PROCESS_MODE_PAUSABLE
	Session.told.connect(_on_told)
	Session.cleared.connect(_drop.bind(true))
	Session.player_added.connect(_on_player)
	for p: Player in Session.players.values():
		_on_player(p)


func _on_player(p: Player) -> void:
	p.died.connect(func(_killer: int) -> void: _fell[p.id] = Time.get_ticks_msec())
	if p.is_local:
		p.did.connect(_on_did.bind(p))


func _process(dt: float) -> void:
	if not Session.local:
		return
	for p: Player in Session.players.values():
		if p.hero.key == "bali":
			if not _all.has(p.slot):
				_all[p.slot] = _new(p)
			_hear(p, _all[p.slot], dt)
	_drop()


func _new(p: Player) -> One:
	var one := One.new()
	for name: String in LOOPS: # the spear is out there, whoever threw it; the cord is on your own arm
		one.voices[name] = sound.looper(self, name, "" if p.is_local and name == "bali_cord_hold" else LOOPS[name])
		one.on[name] = 0.0
	return one


func _drop(all := false) -> void:
	for slot: int in _all.keys():
		var p: Player = Session.by_slot(slot)
		if all or not p or p.hero.key != "bali":
			for v: Node in _all[slot].voices.values():
				v.queue_free()
			_all.erase(slot)
			aloft.erase(slot)


static func _chest(p: Player) -> Vector3:
	return p.view.global_position + Vector3(0, 1.0, 0)


func _say(what: String, p: Player, db := 0.0) -> void:
	sound.heard(what, _chest(p), db, false, p.slot)


## Out there, where it happens.
func _there(what: String, p: Player, at: Vector3, db := 0.0) -> void:
	if p.is_local:
		db += lerpf(MINE[1], MINE[3], clampf((at.distance_to(p.global_position) - MINE[0]) / (MINE[2] - MINE[0]), 0.0, 1.0))
	sound.heard(what, at, db, false, p.slot)


func _hear(p: Player, one: One, dt: float) -> void:
	var seen := one.seen
	seen.follow(p, State.time_of(p))
	if one.alive and not p.alive:
		for what: String in BREAKS + LAST:
			sound.cut(what, p.slot)
		one.said.clear()
		one.falls = -1.0
	one.alive = p.alive
	if seen.cut:
		for what: String in BREAKS:
			sound.cut(what, p.slot)
	_blows(p, one, dt)
	_leap(p, one, dt)
	_vault(p, one)
	_spear(p, one, dt)


# ---- his blows

func _blows(p: Player, one: One, dt: float) -> void:
	var seen := one.seen
	var winds := seen.what == "thrust" and seen.phase == Phase.WINDUP
	if winds and not one.winds:
		one.spoken = false
	if (winds or seen.struck) and not one.spoken:
		one.spoken = true
		_say({"thrust": "bali_thrust", "kick": "bali_kick"}.get(seen.blow, "bali_fist"), p)
	one.winds = winds
	one.struck = 0.0 if seen.struck else one.struck + dt
	for s: Dictionary in one.said:
		s.left -= dt
		if s.left <= 0.0 or one.struck < LATE:
			s.left = -1.0
			sound.heard(s.what, s.at, 0.0, false, p.slot)
	one.said = one.said.filter(func(s: Dictionary) -> bool: return s.left > 0.0)


## What blow number `blow` sounds like on what it met.
static func _on(blow: int, met: String, wood := false) -> String:
	if met == "player":
		return ["bali_thrust_hit", "bali_fist_hit", "bali_fist_hit", "bali_kick_hit"][blow]
	if blow:
		return "bali_fist_wall"
	return "bali_thrust_built" if met != "wall" else "bali_thrust_wood" if wood else "bali_thrust_wall"


## Boards underfoot: a bridge or a roof has room beneath, the ground has not. As ui/foley.gd tells them.
static func _boards(at: Vector3) -> bool:
	if MapData.terrain:
		return MapData.terrain.floor_below(at - Vector3(0, 0.8, 0), 14.0) > -INF and MapData.terrain.floor_below(at + Vector3(0, 0.3, 0), 0.6) > -INF
	return false


## Your own, at once; what the server says of it is as a rule the same, and heard once.
func _on_did(slot: int, moment: int, met: bool, p: Player) -> void:
	if p.hero.key != "bali" or slot != Kit.WEAPON or moment != Ability.Moment.LAND or not sound.enabled:
		return
	var blow: int = p.kit.memory[State.BLOW] & 3
	var way := Basis.from_euler(Vector3(p.pitch, p.yaw, 0)) * Vector3.FORWARD
	var to: Vector3 = p.eye() + way * Thrust.reach(p, blow)
	if met:
		var short := p.eye() + way * _built(p, p.eye(), to)
		_say(_on(blow, "player" if _somebody(p, p.eye(), short, Thrust.FIST_WIDE if blow else Thrust.WIDE) else "thing"), p)
		return
	var hit := p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p.eye(), to, Sound.WORLD_LAYER))
	if hit:
		_say(_on(blow, "wall", _boards(hit.position)), p)


## Metres to the first bell or screen of the others on that line, or all of it.
static func _built(p: Player, from: Vector3, to: Vector3) -> float:
	var d := from.distance_to(to)
	var tick := int(NetworkTime.tick)
	for t: RefCounted in Session.things.walls(tick):
		if t.crew != p.crew:
			var at: float = Shape.cross_bell(from, to, t.pos, t.ability.thing_radius, t.ability.thing_height)
			if at >= 0.0:
				d = minf(d, at)
	var screen: Array = Session.things.screen(p.crew, from, to, tick, float(tick))
	return minf(d, screen[0]) if screen[1] else d


## Whether one of the others is on that line, or so near to it.
func _somebody(p: Player, from: Vector3, to: Vector3, wide: float) -> bool:
	for q: Player in Session.players.values():
		var killed: bool = not q.alive and Time.get_ticks_msec() - _fell.get(q.id, -1000) < 400
		if q.crew != p.crew and (killed or q.alive and not q.protected and (q.is_local or q.view.visible)) \
				and Gun.body_hit(from, to, q.view.global_position, q.hero.body_radius + wide, q.hero.body_height) >= 0.0:
			return true
	return false


# ---- the leap

func _leap(p: Player, one: One, dt: float) -> void:
	var seen := one.seen
	if seen.leaped:
		one.kicks = seen.empty
		one.falls = -1.0
		_say("bali_flying_kick" if one.kicks else "bali_leap", p)
	if seen.leap == "fly":
		_no_feet(p)
	elif seen.landed and one.vault == "":
		sound.cut("bali_flying_kick" if one.kicks else "bali_leap", p.slot)
		if seen.hit:
			var at := _chest(p)
			if _somebody(p, at, at + seen.leap_way * 3.0, 1.0):
				_say("bali_flying_kick_hit" if one.kicks else "bali_leap_hit", p)
			else:
				_say("bali_fist_wall" if one.kicks else "bali_thrust_built", p, 4.0)
		else:
			one.falls = 0.0
	if one.falls >= 0.0:
		one.falls += dt
		_no_feet(p)
		if _on_ground(p):
			_say("bali_leap_land", p)
			one.falls = -1.0
		elif one.falls > FALLS or seen.vault != "":
			one.falls = -1.0


static func _no_feet(p: Player) -> void:
	aloft[p.slot] = Time.get_ticks_msec() + 200


static func _on_ground(p: Player) -> bool:
	var at: Vector3 = p.view.global_position
	return not p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.3, 0), at - Vector3(0, FLOOR, 0), Sound.WORLD_LAYER)).is_empty()


# ---- the vault: planting it and being lifted are heard by ears.gd, as every wind-up and its end

func _vault(p: Player, one: One) -> void:
	var seen := one.seen
	if seen.vault != "":
		_no_feet(p)
	if seen.vault == "dive" and one.vault != "dive":
		one.freed = false
		sound.cut("bali_rise", p.slot)
		_say("bali_dive" if seen.dive_whole > HIGH else "bali_dive_short", p)
	elif one.vault == "dive" and seen.landed:
		for what: String in ["bali_dive", "bali_dive_short"]:
			sound.cut(what, p.slot)
		var at: Vector3 = seen.mark if seen.mark != Vector3.INF else p.view.global_position
		_say("bali_dive_hit" if seen.hit and _somebody(p, at + Vector3(0, 1.5, 0), at, 1.6) else "bali_dive_ground", p)
	if seen.vault == "stuck" and seen.stuck_left <= FREE and not one.freed:
		one.freed = true
		_say("bali_pull_free", p)
	one.vault = seen.vault


# ---- the spear. Thrown is heard by ears.gd

func _spear(p: Player, one: One, dt: float) -> void:
	var seen := one.seen
	if seen.thrown:
		one.by = p.is_local
	if seen.spear_at != Vector3.INF:
		one.at = seen.spear_at
	elif seen.spear_in:
		one.at = _chest(seen.spear_in)
	if seen.sticks and one.at != Vector3.INF:
		_there({Spear.PERSON: "bali_spear_in", Spear.CART: "bali_spear_cart"}.get(seen.spear, "bali_spear_wall"), p, one.at)
	if seen.gripped:
		_say("bali_grip", p)
	if seen.torn:
		_say("bali_cord", p)
	if seen.home:
		sound.cut("bali_grip", p.slot)
		_say("bali_home" if one.spear != Spear.GRIP else "bali_spear_out", p)
	var flies := seen.spear == Spear.AIR and seen.spear_at != Vector3.INF
	if flies and not one.by:
		_passes(p, one)
	one.spear = seen.spear
	var pulls := seen.spear in [Spear.PERSON, Spear.WORLD, Spear.CART, Spear.GRIP]
	var tight := 0.0 if seen.spear_left == INF else clampf(1.0 - seen.spear_left * 60.0 / State.LASTS, 0.0, 1.0) ** 2
	var in_you := seen.spear_in == Session.local and pulls
	var rank: float = 0.0 if p.is_local or in_you else Sound.RANKS.act[sound.threat.rank(p.slot)]
	for name: String in LOOPS:
		var rush := name == "bali_spear_rush"
		var goal := 1.0 if (flies if rush else pulls) and p.alive else 0.0
		one.on[name] = move_toward(one.on[name], goal, dt / (DROPS_IN if rush or goal == 0.0 else PULLED))
		var v: Node = one.voices[name]
		if v is AudioStreamPlayer3D:
			if rush and seen.spear_at != Vector3.INF:
				v.global_position = seen.spear_at
			elif not rush:
				v.global_position = _chest(Session.local if in_you else p)
			v.set_meta("mate", p.crew == Session.local.crew and not p.is_local)
		if not p.alive:
			one.on[name] = 0.0
		sound.run(v, one.on[name], rank + (0.0 if rush else lerpf(TIGHT[0], TIGHT[1], tight)), 1.0 if rush else lerpf(TIGHT[2], TIGHT[3], tight))


## Somebody else's comes close past your head.
func _passes(p: Player, one: One) -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	var to := camera.global_position - one.seen.spear_at
	var along := to.dot(one.seen.spear_way)
	if along < AHEAD and along > -AHEAD and (to - one.seen.spear_way * along).length() < BY and _chest(p).distance_to(camera.global_position) > AHEAD:
		one.by = true
		sound.heard("bali_spear_fly", camera.global_position - (to - one.seen.spear_way * along), 0.0, false, p.slot)


# ---- what the server says of him

func _on_told(what: String, said: Array) -> void:
	if what != "bali_hit" or not sound.enabled or not Session.local:
		return
	var p: Player = Session.by_slot(said[0])
	if not p or p.hero.key != "bali" or not _all.has(p.slot):
		return
	var name := _on(said[1], said[4], said[4] == "wall" and _boards(said[3]))
	if p.is_local:
		_say(name, p)
	else: # others are shown a moment late: it is heard with the blow it belongs to
		_all[p.slot].said.append({"what": name, "at": said[3], "left": WAITS})
