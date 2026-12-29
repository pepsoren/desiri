extends Node
## What Jubal and Pinto do, made audible, beyond the wind-ups that ui/ears.gd hears from everybody: what the spit and the
## quills meet, a quill in a friend, the two halves of the leap, Pinto's run with the jump and the burst at its end, and
## the small noises he makes when nothing happens. Read from abilities/mender_state.gd, from the Things of his abilities
## and from what the server tells every screen, by the same rules as abilities/mender_view.gd draws it.

const Sound := preload("res://ui/sound.gd")
const Player := preload("res://player/player.gd")
const Kit := preload("res://abilities/kit.gd")
const Ability := preload("res://abilities/ability.gd")
const State := preload("res://abilities/mender_state.gd")
const Quill := preload("res://abilities/mender_quill.gd")
const Fetch := preload("res://abilities/mender_fetch.gd")
const Lob := preload("res://abilities/lob.gd")
const Gun := preload("res://player/gun.gd")
const Shape := preload("res://abilities/shape.gd")
const World := preload("res://ui/ears_world.gd")
const Phase := Ability.Phase

const LATE := 30.0 # ticks after which something is old news
const MINE := [4.0, 0.0, 30.0, 10.0] # metres, dB, metres, dB: what your own shot does far off is yours all the same
const OFF := 0.30 # seconds until his feet are on the ground (0.34) and he runs
const SPLAYED := 0.30 # seconds he stays where he went off, as heroes/mender_buddy.gd
const UP := 0.20 # and before the end he jumps back on
const TAKES := 0.56 # seconds before it may be thrown he pulls at the next quill (out at 0.41, heroes/mender_own.gd)
const BURST_DB := 3.0 # what it all was for is the loudest of it
const ASIDE_DB := -3.5 # and it comes down on somebody else than you
const BACK_DB := -7.0 # he runs home light, with nothing on his back
const NEAR := 2.5 # metres from your head at which a gob counts as aimed at you
const IDLE := [11.0, 26.0] # seconds between two of his small noises
const CALM := 5.0 # seconds without a fight before there is one

var sound: Sound

var _all := {} # slot -> One
var _shots := [] # {slot, born, from, way, start, a, own, crew, quill, end, met, waits, until, near}
var _runs := {} # Thing -> {voice, on, pounced, burst, home}
var _in := {} # Thing of a quill in somebody -> true
var _bed: Node # what you hear while one of them mends you
var _bed_on := 0.0


## What is remembered of one Jubal.
class One:
	var jump := false
	var calm := 0.0 # seconds since he did or suffered anything
	var next := randf_range(IDLE[0], IDLE[1])
	var health := 0
	var empty := false # your own hand


func _ready() -> void:
	process_mode = PROCESS_MODE_PAUSABLE
	_bed = sound.looper(self, "mender_mend")
	Session.told.connect(_on_told)
	Session.left.connect(func(_why: String) -> void: _quiet())


func _quiet() -> void:
	for run: Dictionary in _runs.values():
		run.voice.queue_free()
	_runs.clear()
	_shots.clear()
	_all.clear()
	_in.clear()
	_bed_on = 0.0
	if _bed.has_method("stop"):
		_bed.stop()


func _process(dt: float) -> void:
	if not Session.local:
		return
	var now := World.now()
	for p: Player in Session.players.values():
		if p.hero.key == "mender":
			if not _all.has(p.slot):
				_all[p.slot] = One.new()
				_all[p.slot].health = p.health
			_hear(p, _all[p.slot], dt)
		else:
			_all.erase(p.slot)
	_hear_shots(now)
	_hear_quills(now, dt)
	_hear_runs(now, dt)


static func _chest(p: Player) -> Vector3:
	return p.view.global_position + Vector3(0, 1.0, 0)


## At his chest: your own is then at your ear.
func _say(what: String, p: Player, db := 0.0) -> void:
	sound.heard(what, _chest(p), db, false, p.slot)


## dB more for what your own shot does over there.
func _mine(own: bool, at: Vector3) -> float:
	if not own:
		return 0.0
	return lerpf(MINE[1], MINE[3], clampf((at.distance_to(Session.local.global_position) - MINE[0]) / (MINE[2] - MINE[0]), 0.0, 1.0))


# ---- the two of them

func _hear(p: Player, one: One, dt: float) -> void:
	var there: bool = p.alive and (p.is_local or not Kit.absent(p.track.act))
	var bits: int = State.shown_of(p) if there else 0
	var jump := bits & State.JUMPED != 0
	if jump and not one.jump:
		sound.heard("mender_bound", p.view.global_position + Vector3(0, 0.4, 0), 0.0 if p.is_local else 7.0, false, p.slot) # it is what they must notice
	elif one.jump and not jump and there:
		_say("mender_down", p)
	one.jump = jump
	if p.is_local:
		_take(p, one, bits)
	# his small noises: only when nothing has happened to them for a while
	var act: int = p.kit.act() if p.is_local else p.track.act
	var busy: bool = not there or act & Kit.ACT_WHAT != 0 or bits != 0 or p.health < one.health
	one.health = p.health
	one.calm = 0.0 if busy else one.calm + dt
	if one.calm > CALM:
		one.next -= dt
		if one.next <= 0.0:
			one.next = randf_range(IDLE[0], IDLE[1])
			_say("mender_idle", p)


## The next quill, out of his back into your own hand.
func _take(p: Player, one: One, bits: int) -> void:
	if p.kit.phase[Kit.ALT] == Phase.WAITING and p.kit.left[Kit.ALT] / 60.0 > TAKES:
		one.empty = true
	elif one.empty and p.alive and not bits & State.AWAY:
		one.empty = false
		sound.play("mender_take")
	elif not p.alive:
		one.empty = false


# ---- what flies

func _on_told(what: String, said: Array) -> void:
	if not sound.enabled or not Session.local or not what.begins_with("mender_"):
		return
	match what:
		"mender_spit", "mender_quill":
			var p: Player = Session.by_slot(said[0])
			if p and p.hero.key == "mender":
				var quill := what == "mender_quill"
				_shots.append({slot = p.slot, born = said[1], from = said[2], way = said[3], start = float(said[4]), a = p.hero.abilities[Kit.ALT if quill else Kit.WEAPON],
						speed = float(said[5]), own = p.is_local, crew = p.crew, quill = quill, end = Vector3.INF, met = "", waits = false, until = 0.0, near = false})
		"mender_spit_end", "mender_quill_end":
			for r: Dictionary in _shots:
				if r.slot == said[0] and r.born == said[1] and r.quill == (what == "mender_quill_end"):
					r.end = said[2]
					r.met = said[3]


func _hear_shots(now: float) -> void:
	var theirs: float = Session.client.view_tick if Session.client else now
	_shots = _shots.filter(func(r: Dictionary) -> bool: return _fly(r, (now if r.own else theirs) - r.start))


## False once it is over. Stone is heard as it gets there; whom it met only the server knows.
func _fly(r: Dictionary, age: float) -> bool:
	if age < 0.0:
		return true
	var was := Lob.at(r.from, r.way, r.speed, r.a.gravity, maxf(0.0, age - 1.5))
	var at := Lob.at(r.from, r.way, r.speed, r.a.gravity, age)
	if r.end != Vector3.INF:
		if at.distance_to(r.from) >= r.from.distance_to(r.end) - 0.3 or r.until > 0.0:
			_meets(r, r.end, r.met)
			return false
	if r.until > 0.0: # it stopped here, and nobody has said at what
		return age < r.until
	if age > 240.0 or at.distance_to(r.from) > r.a.reach + 2.0:
		return false
	if not r.quill:
		_aimed(r, was, at)
	r.waits = r.waits or _in_between(r, was, at)
	var stop := Lob.wall(Session.local.get_world_3d().direct_space_state, was, at)
	if stop != at:
		if r.waits or r.end != Vector3.INF:
			r.until = age + 30.0
			return true
		_meets(r, stop, "wall")
		return false
	return true


func _meets(r: Dictionary, at: Vector3, met: String) -> void:
	if r.quill:
		if met and met != "player": # in a friend it is a Thing, see _hear_quills()
			sound.heard("mender_quill_wall", at, _mine(r.own, at), false, r.slot)
	elif met in ["player", "thing"]:
		sound.heard("mender_spit_hit", at, _mine(r.own, at), false, r.slot)
	elif met and met != "magnet": # that one is Anka's to be heard
		sound.heard("mender_spit_wall", at, _mine(r.own, at) * 0.5, false, r.slot)


## Whether anything but stone may have been in its way here.
func _in_between(r: Dictionary, was: Vector3, at: Vector3) -> bool:
	var now := World.now()
	if Session.cart.blocks(was, at, now) >= 0.0 or Session.things.screen(r.crew, was, at, int(now), now)[0] < INF:
		return true
	for t: RefCounted in Session.things.walls(int(now)):
		if Shape.cross_bell(was, at, t.pos, t.ability.thing_radius, t.ability.thing_height) >= 0.0:
			return true
	for q: Player in Session.players.values():
		if q.slot != r.slot and (q.crew == r.crew) == r.quill and q.alive \
				and Gun.body_hit(was, at, q.view.global_position, q.hero.body_radius + 0.3, q.hero.body_height) >= 0.0:
			return true
	return false


## One of theirs close by your head: he is a danger to you.
func _aimed(r: Dictionary, was: Vector3, at: Vector3) -> void:
	var me: Player = Session.local
	if not r.near and r.crew != me.crew and me.alive and Geometry3D.get_closest_point_to_segment(me.center(), was, at).distance_to(me.center()) < NEAR:
		r.near = true
		sound.threat.shot_at(r.slot)


# ---- quills in people

func _hear_quills(now: float, dt: float) -> void:
	var me: Player = Session.local
	var mends := false
	for t: RefCounted in Session.things.all:
		var heals: bool = t.ability is Quill
		if not heals and not (t.ability is Fetch and not Fetch.is_run(t)) or now < t.lands or t.gone <= t.lands:
			continue
		var who: Player = Session.by_slot(t.extra & ~State.MARK)
		if heals and who == me and now < t.gone:
			mends = true
		if _in.has(t):
			continue
		_in[t] = true
		if now - t.lands > LATE or not who:
			continue
		var own: bool = t.owner == me.slot
		if who == me: # what is in you, you know
			sound.play("mender_quill_in" if heals else "mender_opened")
			if heals:
				sound.called.emit("mender_quill_in", t.owner, _chest(who)) # so that he says his word to the one it is for, see ui/hero_voices.gd
		elif heals:
			sound.heard("mender_quill_in", _chest(who), _mine(own, _chest(who)), false, t.owner)
		else:
			sound.heard("mender_pierced", _chest(who), _mine(own, _chest(who)), false, t.owner)
	for t: RefCounted in _in.keys():
		if t not in Session.things.all:
			_in.erase(t)
	# a warm bed, and only while it does you any good
	var on := mends and me.alive and me.health < me.max_health()
	_bed_on = move_toward(_bed_on, 1.0 if on else 0.0, dt / (0.6 if on else 0.4))
	sound.run(_bed, _bed_on)


# ---- Pinto on his own

func _hear_runs(now: float, dt: float) -> void:
	for t: RefCounted in Session.things.all:
		if t.ability is Fetch and Fetch.is_run(t) and t.gone > t.lands and now < t.gone and not _runs.has(t):
			var late: bool = now > t.lands + LATE
			_runs[t] = {voice = sound.looper(self, "mender_run", "orb"), on = 0.0, pounced = late, burst = late, home = false}
	for t: RefCounted in _runs.keys():
		var run: Dictionary = _runs[t]
		var p: Player = Session.by_slot(t.owner)
		if not p or t not in Session.things.all or now >= t.gone or t.gone <= t.lands:
			run.voice.queue_free()
			_runs.erase(t)
			continue
		_run(t, run, p, now, dt)


## Less of it when it is not meant for you: neither yours nor coming down where you stand.
func _aside(p: Player, at: Vector3) -> float:
	return 0.0 if p.is_local or at.distance_to(Session.local.global_position) < Fetch.RADIUS + 1.5 else ASIDE_DB


func _run(t: RefCounted, run: Dictionary, p: Player, now: float, dt: float) -> void:
	var runs := false
	var db: float = 0.0 if p.is_local else Sound.RANKS.ult[sound.threat.rank(p.slot)]
	if now < t.lands:
		var place := Fetch.place(t, now)
		run.voice.global_position = place.at + Vector3(0, 0.4, 0)
		var last: bool = t.lands - now <= Fetch.LEAP
		runs = not last and now - t.born > OFF * 60.0
		if last and not run.pounced:
			run.pounced = true
			sound.heard("mender_pounce", t.pos + Vector3(0, 1.0, 0), _mine(p.is_local, t.pos) * 0.5 + _aside(p, t.pos), false, p.slot)
	else:
		if not run.burst:
			run.burst = true
			sound.heard("mender_burst", t.pos + Vector3(0, Fetch.HIGH, 0), BURST_DB + _mine(p.is_local, t.pos) * 0.5 + _aside(p, t.pos), false, p.slot)
		var since: float = (now - t.lands) / 60.0
		var left: float = (t.gone - now) / 60.0
		var whole: float = (t.gone - t.lands) / 60.0 - SPLAYED
		run.voice.global_position = t.pos.lerp(p.view.global_position, clampf((since - SPLAYED) / whole, 0.0, 1.0)) + Vector3(0, 0.4, 0)
		runs = since > SPLAYED and left > UP and p.alive
		db += BACK_DB
		if left <= UP and not run.home:
			run.home = true
			if p.alive:
				_say("mender_home", p)
	run.on = move_toward(run.on, 1.0 if runs else 0.0, dt / 0.05)
	run.voice.set_meta("mate", p.crew == Session.local.crew and not p.is_local)
	sound.run(run.voice, run.on, db, 1.0, 0.0)
