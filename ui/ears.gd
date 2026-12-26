extends Node
## What people do, made audible: wind-ups as they start, what follows when they land and silence when they
## are broken off, blows that meet somebody, beams, lamps, falls, holes, and for you alone your ultimate
## getting ready, your heart when you are nearly dead and what holds or staggers you.
## Nothing here is sent: each machine makes it from what it sees, like foley.gd. Sounds of things that
## stand in the world are ears_world.gd.

const Sound := preload("res://ui/sound.gd")
const Player := preload("res://player/player.gd")
const Kit := preload("res://abilities/kit.gd")
const Ability := preload("res://abilities/ability.gd")
const Swing := preload("res://abilities/swing.gd")
const Lamp := preload("res://abilities/merjensy_lamp.gd")
const Kite := preload("res://abilities/morra_kite.gd")
const Minigun := preload("res://abilities/moda_minigun.gd")
const Shots := preload("res://abilities/ines_shots.gd")
const World := preload("res://ui/ears_world.gd")
const Shape := preload("res://abilities/shape.gd")
const Phase := Ability.Phase

const USUAL := ["swing", "alt", "ring_windup", "bell_throw", "move", "toll_windup"] # for an ability that names none
## What is heard as a wind-up lands, by the sound of the wind-up.
const LANDS := {"ride_windup": "ride_up", "every_light_buzz": "every_light_on", "ines_recall": "ines_volley", "ines_ult": "ines_ult_go",
		"moda_shotgun_wind": "moda_shotgun", "moda_wall_slam": "moda_wall_up", "moda_rally_roar": "moda_rally_on"}
## Heard in place of a sound that has no file yet: a warning that is missed is worse than a borrowed one.
const STAND_IN := {"moda_spin_up": "overload_whine", "moda_shotgun_wind": "rubble_lift", "moda_shotgun": "rubble_throw",
		"moda_wall_slam": "bell_land", "moda_rally_roar": "cave_start", "moda_overheat": "ines_reload"}
const ALSO := {"cave_start": "cave_rumble", "dig_scrape": "dig_under", "bell_throw": "bell_fall"} # stops with it
const MEETS := {"claw_swing": "claw_hit"} # what a blow sounds like when it meets someone, else swing_hit
const SMALL := 12 # damage: up to here it is a burn
const SEAR := 0.42 # seconds between two bites of the fire
const LOW := 0.3 # share of health at which the heart is heard
const LAMPS := 2 # heard at once
const LAMP_NEAR := 9.0 # metres
const SAILS := 2 # heard at once
const SAIL_NEAR := 30.0
const RING := 4.5 # metres: inside a friend's bell
const UP_AGAIN := 0.45 # seconds after you are back before you are told your ultimate is ready
const THUMP := 7.0 # dB: the first beats of the heart are the loud ones
const BEAM := ["beam_loop", "beam_burn", "beam_heal"] # the light itself, and what it does to what it meets
const TAIL := 0.13 # seconds a beam is still on after its last tick

var sound: Sound

var _seen := {} # slot -> {act, slot, sound, from, windup}
var _shown := {} # slot -> what everyone could see of their abilities
var _beams := {} # slot -> {voices, levels, until, on}
var _lamps: Array[AudioStreamPlayer3D] = []
var _sails := {} # Thing -> its hum, and how much of it
var _kites := {} # Thing -> whether it is spread
var _heart: AudioStreamPlayer
var _burning: AudioStreamPlayer
var _burnt := 0.0 # seconds left in which it still burns
var _burn := 0.0
var _seared := 0.0 # seconds until it bites again
var _reloads := {} # slot -> whether they were at it
var _spins := {} # slot of a Moda -> his minigun's shown() bits
var _misses := {} # slot of an Ines -> {born: true} of her shots hanging in the air
var _full := false
var _held := false
var _beat := 0.0
var _back := 10.0 # seconds since you came back
var _thump := 0.0 # dB


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	if not sound.enabled:
		set_process(false)
		return
	var world := World.new()
	world.sound = sound
	add_child(world)
	_heart = sound.looper(self, "low_health")
	_burning = sound.looper(self, "hurt_burn")
	for i in LAMPS:
		var v: AudioStreamPlayer3D = sound.looper(self, "lamp_hum", "hum")
		_lamps.append(v)
	Session.player_added.connect(_on_player)
	for p: Player in Session.players.values():
		_on_player(p)
	Session.player_died.connect(func(id: int, _by: int) -> void: _on_died(id))
	Session.left.connect(func(_why: String) -> void: _quiet())


func _on_player(p: Player) -> void:
	if p.is_local:
		p.did.connect(_on_did.bind(p))
		p.hurt.connect(_on_hurt)


func _process(dt: float) -> void:
	if not Session.local:
		return
	for p: Player in Session.players.values():
		_listen(p)
		_hear_shown(p)
		if p.hero.key == "ines":
			_hear_ines(p)
		elif p.hero.key == "moda":
			_hear_moda(p)
	_hear_beams(dt)
	_hear_lamps(dt)
	_hear_kites(dt)
	_hear_self(dt)


func _quiet() -> void:
	_seen.clear()
	_shown.clear()
	_kites.clear()
	for s: Dictionary in _sails.values():
		s.voice.queue_free()
	_sails.clear()
	_misses.clear()
	_spins.clear()
	for b: Dictionary in _beams.values():
		for v: Node in b.voices.values():
			v.queue_free()
	_beams.clear()
	for v in _lamps:
		v.stop()
	_heart.stop()
	_burning.stop()


## A blow is one sound; what eats at you ten times a second is one that goes on.
func _on_hurt(damage: int) -> void:
	if damage <= SMALL:
		_burnt = 0.3
		if _seared <= 0.0:
			_seared = SEAR
			_from_them("sear", 0.0)
	else:
		var me: Player = Session.local
		var db := clampf((damage - 35) * 0.12, -3.0, 5.0) + (3.0 if me and me.health < me.hero.health * 0.35 else 0.0) # and worse when it is nearly over
		_from_them("hurt", db)


## Half of it at your own ear, half from the side of whoever does it.
func _from_them(what: String, db: float) -> void:
	var me: Player = Session.local
	var who: Player = sound.threat.culprit(me) if me else null
	if who:
		var eye := me.global_position + Vector3(0, me.hero.eye, 0)
		var to := who.view.global_position - me.global_position
		sound.play_at(what, eye + Vector3(to.x, 0, to.z).normalized() * 1.6, db - 1.0, -1, "big" if what == "hurt" else "act") # a fire does not push the fight back all the time
		db -= 5.0
	sound.play(what, db)


static func _mouth(p: Player) -> Vector3:
	return p.view.global_position + Vector3(0, 1.0, 0)


static func _name(a: Ability) -> String:
	if a.sound == "none":
		return "ines_recall" if a.slot == Kit.ONE else "ines_ult"
	return a.sound if a.sound else USUAL[a.slot]


# ---- what somebody starts doing

func _listen(p: Player) -> void:
	var act: int = p.kit.act() if p.is_local else p.track.act
	var s: Dictionary = _seen.get(p.slot, {})
	if s.is_empty():
		s = {act = act, sound = "", from = 0, windup = 0, ability = null}
		_seen[p.slot] = s
		return
	var was: int = s.act
	if act == was:
		return
	s.act = act
	var slot := (act & Kit.ACT_SLOT) - 1
	var phase := (act & Kit.ACT_PHASE) >> 3
	var a: Ability = p.hero.abilities[slot] if slot >= 0 and slot < p.hero.abilities.size() else null
	if act & Kit.ACT_WHAT != was & Kit.ACT_WHAT:
		if s.sound: # it was winding up, and no longer is
			if not a or a != s.ability or phase != Phase.WINDUP:
				_ended(p, s, a == s.ability)
		if a and phase == Phase.WINDUP:
			s.sound = _name(a)
			s.ability = a
			s.windup = a.windup
			s.from = Time.get_ticks_msec()
			_say(s.sound, p, a.sound_everywhere)
			if s.sound == "ines_recall": # and from every shot that will come
				for m: Dictionary in _hanging(p):
					sound.heard("ines_line", m.at, 0.0, false, p.slot)
	if act & Kit.ACT_WHAT == Kit.ACT_UNDER and was & Kit.ACT_WHAT != Kit.ACT_UNDER:
		_say("hole_in", p)
	elif was & Kit.ACT_WHAT == Kit.ACT_UNDER and act & Kit.ACT_WHAT != Kit.ACT_UNDER and p.alive:
		_say("hole_out", p)
	if act & Kit.ACT_WHAT == Kit.ACT_HELD and was & Kit.ACT_WHAT != Kit.ACT_HELD and not p.is_local:
		_say("held", p)
	if act & Kit.ACT_SHIELD and not was & Kit.ACT_SHIELD:
		var over_me: bool = not p.is_local and p.crew == Session.local.crew and p.view.global_position.distance_to(Session.local.global_position) < RING
		sound.heard("ring_up", _mouth(p), 7.0 if over_me else 0.0, false, p.slot) # a friend's, but you stand in it
	if was & Kit.ACT_SHIELD and not act & Kit.ACT_SHIELD:
		sound.cut("ring_up", p.slot)
		_say("ring_down", p)
	if act & Kit.ACT_SILENCE and not was & Kit.ACT_SILENCE and p.is_local: # it rings in your own ears and nobody else's
		_say("staggered", p)


## What begins and ends without a wind-up: the abilities say what that sounds like (Ability.sounds).
## Nothing of somebody who is not there to be seen.
func _hear_shown(p: Player) -> void:
	var now: int = p.kit.shown() if p.is_local else p.track.shown
	var was: int = _shown.get(p.slot, now)
	_shown[p.slot] = now
	if now == was or not p.alive or not p.is_local and Kit.absent(p.track.act):
		return
	for slot: int in p.hero.used:
		for what: String in p.hero.abilities[slot].sounds(was, now):
			_say(what, p)


func _say(what: String, p: Player, everywhere := false) -> void:
	if not sound.has(what):
		what = STAND_IN.get(what, what)
	sound.heard(what, _mouth(p), 0.0, everywhere, p.slot)


## His minigun: coming up to speed is for everyone to hear, and so is running down and boiling over.
func _hear_moda(p: Player) -> void:
	var shown: int = (p.kit.shown() if p.is_local else p.track.shown) if p.alive else 0
	var was: int = _spins.get(p.slot, 0)
	_spins[p.slot] = shown
	if shown & Minigun.SPINNING and not was & Minigun.SPINNING:
		_say("moda_spin_up", p)
	elif was & Minigun.SPINNING and not shown & Minigun.SPINNING:
		sound.cut("moda_spin_up" if sound.has("moda_spin_up") else STAND_IN.moda_spin_up, p.slot)
		if not shown & Minigun.STEAMING:
			_say("moda_spin_down", p)
	if shown & Minigun.STEAMING and not was & Minigun.STEAMING:
		_say("moda_overheat", p)


## The wind-up is over. Others are only told so much: one that lasted nearly its whole time has landed.
## For your own, did() says it.
func _ended(p: Player, s: Dictionary, same: bool) -> void:
	var landed: bool = same or p.alive and Time.get_ticks_msec() - s.from >= s.windup / 60.0 * 1000.0 - 70.0
	if not p.is_local:
		if landed:
			_landed(p, s.sound, s.ability)
		else:
			_broken(p, s.sound)
	s.sound = ""


func _landed(p: Player, what: String, a: Ability) -> void:
	if LANDS.has(what):
		_say(LANDS[what], p)
	if a is Swing and not p.is_local and _would_meet(p, a):
		_say(MEETS.get(what, "swing_hit"), p)


func _broken(p: Player, what: String) -> void:
	sound.cut(what, p.slot)
	if ALSO.has(what):
		sound.cut(ALSO[what], p.slot)
	if what == "ines_recall":
		sound.cut("ines_line", p.slot)


## Your own, at once.
func _on_did(slot: int, moment: int, met: bool, p: Player) -> void:
	var a: Ability = p.hero.abilities[slot]
	if moment == Ability.Moment.LAND:
		_landed(p, _name(a), a)
		if a is Swing and met:
			_say(MEETS.get(a.sound, "swing_hit"), p)
	elif moment == Ability.Moment.BREAK:
		_broken(p, _name(a))


## Whether somebody else's blow looks like it met an enemy of theirs. Only for the ear.
func _would_meet(p: Player, a: Swing) -> bool:
	if not p.track.sample(p.track.newest):
		return false
	var way := Basis.from_euler(Vector3(p.track.pitch, p.track.yaw, 0)) * Vector3.FORWARD
	var eye: Vector3 = p.view.global_position + Vector3(0, p.hero.eye, 0)
	for q: Player in Session.players.values():
		if q.crew == p.crew or not q.alive or not q.view.visible and not q.is_local:
			continue
		var to: Vector3 = q.view.global_position + Vector3(0, minf(q.hero.body_height * 0.6, p.hero.eye), 0) - eye
		if to.length() - q.hero.body_radius < a.reach and (to.length() < 1.0 or way.angle_to(to) < a.half_angle + 0.15):
			return true
	for t in Session.things.walls(int(NetworkTime.tick)):
		if t.crew != p.crew and Shape.cross_bell(eye, eye + way * a.reach, t.pos, t.ability.thing_radius, t.ability.thing_height) >= 0.0:
			return true
	return false


func _on_died(id: int) -> void:
	var p: Player = Session.players.get(id)
	if p:
		var fall := "fall_" + p.hero.key
		if p.is_local:
			sound.play("down")
		sound.heard(fall if sound.has(fall) else "fall_gun", p.view.global_position + Vector3(0, 0.3, 0), 4.0 if p.is_local else 0.0, false, p.slot)


# ---- what goes on

## Her shots that hang in the air: [{at, born}]. Her own machine knows them before the server answers.
static func _hanging(p: Player) -> Array:
	var now: int = Session.local._tick
	if p.is_local:
		return Shots.marks(p, now).filter(func(m: Dictionary) -> bool: return m.hanging)
	return Shots.live(p, now).filter(func(t: RefCounted) -> bool: return t.extra & Shots.HANGING != 0 and now >= t.lands and now - t.lands < Shots.LIFE) \
			.map(func(t: RefCounted) -> Dictionary: return {at = t.pos, born = t.lands})


## A miss that stops in the air, and others' reload: close by it is worth knowing.
func _hear_ines(p: Player) -> void:
	var old: Dictionary = _misses.get(p.slot, {})
	var new := {}
	for m: Dictionary in _hanging(p):
		new[m.born] = true
		if not old.has(m.born) and Session.local._tick - m.born < 30:
			sound.heard("ines_miss", m.at, 0.0, false, p.slot)
	_misses[p.slot] = new
	var reloading: bool = p.is_reloading() and p.alive
	if reloading and not _reloads.get(p.slot, false) and not p.is_local: # your own: foley.gd
		_say("ines_reload", p)
	_reloads[p.slot] = reloading


func _hear_beams(dt: float) -> void:
	var now := Time.get_ticks_msec() * 0.001
	for p: Player in Session.players.values():
		if p.hero.key != "merjensy":
			continue
		var act: int = p.kit.act() if p.is_local else p.track.act
		if p.alive and (act & Kit.ACT_SLOT) - 1 == Kit.WEAPON:
			if not _beams.has(p.slot):
				var voices := {}
				for part: String in BEAM:
					voices[part] = sound.looper(self, part, "" if p.is_local else "beam")
				_beams[p.slot] = {voices = voices, levels = {}, until = 0.0, on = false}
			_beams[p.slot].until = now + TAIL
	for slot: int in _beams.keys():
		var b: Dictionary = _beams[slot]
		var p: Player = Session.by_slot(slot)
		if not p or p.hero.key != "merjensy":
			for v: Node in b.voices.values():
				v.queue_free()
			_beams.erase(slot)
			continue
		var on: bool = now < b.until
		if on != b.on:
			b.on = on
			_say("beam_on" if on else "beam_off", p)
		var look: Node3D = p.look_node()
		var does: String = look.get("beam_on") if look and look.get("beam_on") != null else ""
		var db: float = -2.0 if p.is_local else Sound.RANKS.act[sound.threat.rank(slot)]
		for part: String in BEAM:
			var v: Node = b.voices[part]
			var want := on and (part == "beam_loop" or part == does)
			b.levels[part] = move_toward(b.levels.get(part, 0.0), 1.0 if want else 0.0, dt / (0.08 if want else 0.15))
			if v is AudioStreamPlayer3D:
				v.global_position = _mouth(p)
				v.set_meta("mate", p.crew == Session.local.crew)
			sound.run(v, b.levels[part], db - (3.0 if part == "beam_loop" and does and on else 0.0))


## The lamps nearest to you hum: louder when they shine further, higher while the beam is on them.
func _hear_lamps(dt: float) -> void:
	var me := Session.local.global_position
	var near := []
	for t in Session.things.all:
		if t.ability is Lamp and t.health > 0 and t.stands(int(NetworkTime.tick)) and t.pos.distance_to(me) < LAMP_NEAR:
			near.append(t)
	near.sort_custom(func(a: RefCounted, b: RefCounted) -> bool: return a.pos.distance_squared_to(me) < b.pos.distance_squared_to(me))
	for i in LAMPS:
		var v := _lamps[i]
		var t: RefCounted = near[i] if i < near.size() else null
		if t:
			v.global_position = t.pos + Vector3(0, 0.5, 0)
			var pitch := 1.25 if t.extra & Lamp.FED else 1.0
			v.pitch_scale = move_toward(v.pitch_scale, pitch, dt * 2.0)
			sound.run(v, 1.0, 4.0 if t.extra & Lamp.BIG else 0.0, v.pitch_scale)
		else:
			v.stop()


## The big sail: one crack as it stands open. And every sail near you hums on its rope, so that you know who is up there.
func _hear_kites(dt: float) -> void:
	var near := []
	for t in Session.things.all:
		if t.ability is Kite:
			if Kite.mode(t) in [Kite.SMALL, Kite.FULL] and t.health > 0 and t.pos.distance_to(Session.local.global_position) < SAIL_NEAR:
				near.append(t)
			var open: bool = Kite.is_ult(t)
			if open and not _kites.get(t, false):
				sound.heard("sail_open", t.pos, 0.0, true, t.owner)
			_kites[t] = open
	for t: RefCounted in _kites.keys():
		if not Session.things.all.has(t):
			_kites.erase(t)
	near.sort_custom(func(a: RefCounted, b: RefCounted) -> bool: return _claim(a) < _claim(b))
	near.resize(mini(near.size(), SAILS))
	for t: RefCounted in near:
		if not _sails.has(t):
			_sails[t] = {voice = sound.looper(self, "sail_hum", "sail"), on = 0.0, strain = 0.0}
	for t: RefCounted in _sails.keys():
		var s: Dictionary = _sails[t]
		var on: bool = t in near
		s.on = move_toward(s.on, 1.0 if on else 0.0, dt / 0.35)
		if s.on <= 0.0:
			s.voice.queue_free()
			_sails.erase(t)
			continue
		var p: Player = Session.by_slot(t.owner)
		var hangs := _hangs(p, t)
		s.strain = move_toward(s.strain, 1.0 if hangs or Kite.is_ult(t) else 0.0, dt / 0.3) # the rope has somebody to carry
		s.voice.global_position = t.pos
		var mate: bool = p != null and p.crew == Session.local.crew
		s.voice.set_meta("mate", mate and not p.is_local)
		var db: float = -7.0 if p and p.is_local else -11.0 if mate else 0.0
		sound.run(s.voice, s.on, db + lerpf(-6.0, 4.0, s.strain) + (2.5 if s.strain > 0.5 and t.pos.distance_to(Session.local.global_position) < 10.0 and not (p and p.is_local) else 0.0), (0.8 if Kite.is_ult(t) else 1.0) + 0.12 * s.strain)


## Which sails are heard first: theirs before ours, then the nearer.
func _claim(t: RefCounted) -> float:
	return t.pos.distance_to(Session.local.global_position) + (15.0 if t.crew == Session.local.crew else 0.0)


## Whether she hangs under it.
func _hangs(p: Player, t: RefCounted) -> bool:
	if not p or not p.alive:
		return false
	var at: Vector3 = p.view.global_position
	return at.distance_to(t.pos - Vector3(0, p.hero.body_height + 1.0, 0)) < 1.5


# ---- you alone

func _hear_self(dt: float) -> void:
	var me: Player = Session.local
	var full: bool = me.hero.charge > 0 and me.kit.charge >= me.hero.charge
	_back = _back + dt if me.alive else 0.0
	var up: bool = me.alive and _back > UP_AGAIN
	if full and not _full and up:
		sound.play("ult_ready")
	if up or not full: # it filled while you lay there: you are told as you get up
		_full = full
	var held: bool = me.kit.status[Kit.HELD] > 0
	if held and not _held:
		sound.play("held")
	_held = held
	var share: float = float(me.health) / me.hero.health
	var low: bool = me.alive and share < (LOW + 0.05 if _beat > 0.0 else LOW)
	if low and _beat <= 0.0:
		_beat = 1.0 # at once, and from its first beat
		_thump = THUMP
	_beat = move_toward(_beat, 1.0 if low else 0.0, dt / 0.4)
	_thump = move_toward(_thump, 0.0, dt * THUMP / 2.5)
	sound.run(_heart, _beat, _thump)
	_burnt -= dt
	_seared -= dt
	_burn = move_toward(_burn, 1.0 if _burnt > 0.0 and me.alive else 0.0, dt / 0.12)
	sound.run(_burning, _burn)

