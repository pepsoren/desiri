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
const Blade := preload("res://abilities/reva_blade.gd")
const Minigun := preload("res://abilities/moda_minigun.gd")
const Rally := preload("res://abilities/moda_rally.gd")
const Shots := preload("res://abilities/ines_shots.gd")
const Seed := preload("res://abilities/sella_seed.gd")
const Fireball := preload("res://abilities/azza_fireball.gd")
const Drain := preload("res://abilities/azza_drain.gd")
const World := preload("res://ui/ears_world.gd")
const Anka := preload("res://ui/ears_anka.gd")
const Mender := preload("res://ui/ears_mender.gd")
const Bali := preload("res://ui/ears_bali.gd")
const Lejen := preload("res://ui/ears_lejen.gd")
const Recall := preload("res://abilities/ines_recall.gd")
const Gun := preload("res://player/gun.gd")
const Shape := preload("res://abilities/shape.gd")
const Phase := Ability.Phase

const USUAL := ["swing", "alt", "ring_windup", "bell_throw", "move", "toll_windup"] # for an ability that names none
## What is heard as a wind-up lands, by the sound of the wind-up.
const LANDS := {"ride_windup": "ride_up", "every_light_buzz": "every_light_on", "ines_recall": "ines_volley",
		"moda_shotgun_wind": "moda_shotgun", "moda_wall_slam": "moda_wall_up", "moda_rally_roar": "moda_rally_on",
		"anka_swing": "anka_sweep", "anka_restart": "anka_rise", "mender_send": "mender_off",
		"bali_plant": "bali_rise", "bali_throw_wind": "bali_throw"}
## Heard in place of a sound that has no file yet: a warning that is missed is worse than a borrowed one.
const STAND_IN := {}
const ALSO := {"cave_start": "cave_rumble", "dig_scrape": "dig_under", "bell_throw": "bell_fall"} # stops with it
const MEETS := {"claw_swing": "claw_hit"} # what a blow sounds like when it meets someone, else swing_hit
const MET_THERE := ["anka_swing"] # ui/ears_anka.gd says what these meet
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
const OUT_THERE := 9.0 # dB: what your own blade does far from you is yours all the same
const NICKS := 0.3 # metres round a body that still look like a hit
const SOUND_SPEED := 90.0 # metres a second: a good deal more doppler than there is, or nobody would hear it turn
const HEAT_FROM := 0.25 # of its heat: from here his barrels are heard to glow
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
var _blades := {} # slot of a Reva -> his blade in the air: {voice, on, at, from, back, met}
var _miniguns := {} # slot of a Moda -> {voices, was, spin, fire, fired, steam}
var _seeds := {} # slot of a Sella -> the hum of her seed head: {voice, on}
var _misses := {} # slot of an Ines -> {born: true} of her shots hanging in the air
var _empty := false # as Azza: the core of your staff has not filled again
var _lights := {} # Thing -> whether it is still on its way: stolen life flying to an Azza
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
	var anka := Anka.new()
	anka.sound = sound
	add_child(anka)
	var mender := Mender.new()
	mender.sound = sound
	add_child(mender)
	var bali := Bali.new()
	bali.sound = sound
	add_child(bali)
	var lejen := Lejen.new()
	lejen.sound = sound
	add_child(lejen)
	_heart = sound.looper(self, "low_health")
	_burning = sound.looper(self, "hurt_burn")
	for i in LAMPS:
		var v: AudioStreamPlayer3D = sound.looper(self, "lamp_hum", "hum")
		_lamps.append(v)
	Session.player_added.connect(_on_player)
	for p: Player in Session.players.values():
		_on_player(p)
	Session.player_died.connect(func(id: int, _by: int) -> void: _on_died(id))
	Session.cleared.connect(_quiet)


func _on_player(p: Player) -> void:
	p.hurt.connect(_on_seed_hurt.bind(p))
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
			_hear_moda(p, dt)
		elif p.hero.key == "azza" and p.is_local:
			_hear_core(p)
	_hear_lights()
	_hear_blades(dt)
	_hear_seeds(dt)
	_drop_miniguns()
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
	_lights.clear()
	_drop_miniguns(true)
	for b: Dictionary in _beams.values():
		for v: Node in b.voices.values():
			v.queue_free()
	_beams.clear()
	for b: Dictionary in _blades.values():
		b.voice.queue_free()
	_blades.clear()
	for s: Dictionary in _seeds.values():
		s.voice.queue_free()
	_seeds.clear()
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
		var db := clampf((damage - 35) * 0.12, -3.0, 5.0) + (3.0 if me and me.health < me.max_health() * 0.35 else 0.0) # and worse when it is nearly over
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


## What its wind-up sounds like, or "" if somebody else says it (Bali's blows: ui/ears_bali.gd).
static func _name(a: Ability) -> String:
	if a.sound == "none":
		return "ines_recall" if a is Recall else ""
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
		var held: Ability = p.hero.abilities[(was & Kit.ACT_SLOT) - 1] if (was & Kit.ACT_SLOT) in range(1, Kit.SLOTS + 1) else null
		if held and held.braced and (was & Kit.ACT_PHASE) >> 3 == Phase.ACTIVE: # it charged on, and is over or was stopped
			sound.cut(held.sound, p.slot)
		if a and phase == Phase.WINDUP:
			s.sound = _name(a)
			s.ability = a
			s.windup = a.windup
			s.from = Time.get_ticks_msec()
			if s.sound:
				_say(s.sound, p, a.sound_everywhere)
			if s.sound == "ines_recall": # and from every shot that will come
				for m: Dictionary in _hanging(p):
					sound.heard("ines_line", m.at, 0.0, false, p.slot)
	if a and a.sound_at_once and act & Kit.ACT_SLOT != was & Kit.ACT_SLOT:
		_say(a.sound, p)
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
			if what != "reva_blade_turn": # out there, not at him: _hear_blades()
				_say(what, p)


func _say(what: String, p: Player, everywhere := false) -> void:
	if not sound.has(what):
		sound.unknown[what] = true
		what = STAND_IN.get(what, what)
	sound.heard(what, _mouth(p), 0.0, everywhere, p.slot)


## His minigun. Coming up to speed, boiling over and running down are for everyone to hear; the shots are one
## sound that begins with the first and ends with the last, or eleven a second would eat every voice there is.
func _hear_moda(p: Player, dt: float) -> void:
	var shown: int = (p.kit.shown() if p.is_local else p.track.shown) if p.alive and (p.is_local or not Kit.absent(p.track.act)) else 0
	if not _miniguns.has(p.slot):
		var made := {"moda_barrels": "motor", "moda_heat": "motor", "moda_steam": "motor"}
		if p.is_local:
			made.moda_fire = ""
		else:
			made.moda_fire_near = "gun"
			made.moda_fire_far = "gun"
		for name: String in made:
			made[name] = sound.looper(self, name, "" if p.is_local else made[name])
		_miniguns[p.slot] = {voices = made, was = 0, spin = 0.0, fire = 0.0, fired = 0.0, steam = 0.0}
	var g: Dictionary = _miniguns[p.slot]
	var was: int = g.was
	g.was = shown
	var spinning := shown & Minigun.SPINNING != 0
	var firing := shown & Minigun.FIRING != 0 and spinning
	var steaming := shown & Minigun.STEAMING != 0
	if spinning and not was & Minigun.SPINNING:
		sound.cut("moda_spin_down", p.slot)
		_say("moda_spin_up", p)
	elif was & Minigun.SPINNING and not spinning:
		sound.cut("moda_spin_up", p.slot)
		if p.alive and not steaming:
			_say("moda_spin_down", p)
	if steaming and not was & Minigun.STEAMING:
		_say("moda_overheat", p)
	if firing and g.fired == 0.0:
		g.fire = 1.0 # its first shot is whole
	elif not firing and g.fired > 0.0:
		_say("moda_fire_end", p)
	g.fired = g.fired + dt if firing else 0.0
	if not firing:
		g.fire = move_toward(g.fire, 0.0, dt / 0.04)
	g.spin = move_toward(g.spin, 1.0 if spinning else 0.0, dt / (0.6 if spinning else 0.15))
	g.steam = move_toward(g.steam, 1.0 if steaming else 0.0, dt / 0.3)
	var heat := Minigun.glow(p.kit) if p.is_local else Minigun.glow_shown(shown)
	var hot := clampf((heat - HEAT_FROM) / (1.0 - HEAT_FROM), 0.0, 1.0) if not steaming else 0.0
	var rank: int = sound.threat.rank(p.slot)
	var gun_db := lerpf(0.0, -3.0, clampf(g.fired - 0.8, 0.0, 1.0)) # who goes on firing is no longer news: steps come through
	var motor_db := 0.0
	if not p.is_local:
		gun_db += Sound.RANKS.gun[rank]
		motor_db = Sound.RANKS.act[rank]
	var quick: float = 1.0 + (p.kit.quick if p.is_local else Rally.FASTER if Rally.on(Session.things, p, int(NetworkTime.tick)) else 0.0)
	var ear := get_viewport().get_camera_3d()
	var metres: float = ear.global_position.distance_to(_mouth(p)) if ear else 0.0
	var far := clampf((metres - Sound.GUN_FAR[0]) / (Sound.GUN_FAR[1] - Sound.GUN_FAR[0]), 0.0, 1.0)
	for name: String in g.voices:
		var v: Node = g.voices[name]
		if v is AudioStreamPlayer3D:
			v.global_position = _mouth(p)
			v.set_meta("mate", p.crew == Session.local.crew)
		match name:
			"moda_barrels":
				sound.run(v, g.spin, motor_db, lerpf(0.6, 1.0, g.spin) * quick)
			"moda_heat":
				sound.run(v, hot, motor_db, 0.9 + 0.3 * hot)
			"moda_steam":
				sound.run(v, g.steam * sqrt(heat), motor_db)
			_: # near and far go on together, silent or not, or they would fall out of step
				var share := 1.0 if p.is_local else cos(far * PI / 2) if name == "moda_fire_near" else sin(far * PI / 2)
				sound.run(v, g.fire * maxf(share, 0.002), gun_db, quick)


func _drop_miniguns(all := false) -> void:
	for slot: int in _miniguns.keys():
		var p: Player = Session.by_slot(slot)
		if all or not p or p.hero.key != "moda":
			for v: Node in _miniguns[slot].voices.values():
				v.queue_free()
			_miniguns.erase(slot)


## Reva's blade where the screen has it (heroes/reva_look.gd draws it by the same rule): chopping the air as it comes and goes, turning round or
## cracking against what stopped it, and biting whom it passes through, once each way.
func _hear_blades(dt: float) -> void:
	for p: Player in Session.players.values():
		if p.hero.key != "reva":
			continue
		var shown: int = p.kit.shown() if p.is_local else p.track.shown
		var b: Dictionary = _blades.get(p.slot, {})
		if not p.alive or not shown & Blade.OUT or not p.is_local and Kit.absent(p.track.act):
			if b:
				b.at = Vector3.INF
			continue
		if b.is_empty():
			b = {voice = sound.looper(self, "reva_blade_loop", "blade"), on = 0.0, at = Vector3.INF, back = false, met = {}, pitch = 1.0, age = 0.0}
			_blades[p.slot] = b
		var back := shown & Blade.COMING != 0
		var blade: Ability = p.hero.abilities[Kit.WEAPON]
		if b.at == Vector3.INF or b.back and not back: # just thrown
			b.from = p.eye() if p.is_local else p.view.global_position + Vector3(0, p.hero.eye, 0)
			b.at = b.from
			b.back = false
			b.met = {}
			b.age = 0.0
			b.way = Basis.from_euler(Vector3(p.track.pitch, p.track.yaw, 0)) * Vector3.FORWARD
			b.far = b.from.distance_to(Gun.wall_point(p.get_world_3d().direct_space_state, b.from, b.way, blade.reach))
		b.age += dt
		var at: Vector3
		if p.is_local:
			at = Blade.take(p.kit, Blade.AT)
		elif back:
			at = b.at.move_toward(p.view.global_position + Vector3(0, Blade.HAND, 0), blade.back_speed * dt)
		else:
			at = b.from + b.way * minf(b.far, blade.speed * b.age)
		if back and not b.back:
			b.back = true
			b.met = {}
			sound.heard("reva_blade_wall" if b.from.distance_to(at) < blade.reach - 2.0 else "reva_blade_turn", at, OUT_THERE if p.is_local else 0.0, false, p.slot)
		for q: Player in Session.players.values():
			if q.crew == p.crew or not q.alive or b.met.has(q.id) or not q.is_local and not q.view.visible:
				continue
			if Gun.body_hit(b.at, at, q.view.global_position, q.hero.body_radius + NICKS, q.hero.body_height) >= 0.0:
				b.met[q.id] = true
				sound.heard("reva_blade_hit", at, OUT_THERE if p.is_local else 0.0, false, p.slot)
		var ear := get_viewport().get_camera_3d()
		if ear and dt > 0.0:
			var closing: float = (b.at.distance_to(ear.global_position) - at.distance_to(ear.global_position)) / dt
			b.pitch = lerpf(b.pitch, clampf(1.0 + closing / SOUND_SPEED, 0.75, 1.35), minf(1.0, dt * 20.0))
		b.at = at
		b.voice.global_position = at
	for slot: int in _blades.keys():
		var b: Dictionary = _blades[slot]
		var p: Player = Session.by_slot(slot)
		if not p or p.hero.key != "reva":
			b.voice.queue_free()
			_blades.erase(slot)
			continue
		b.on = move_toward(b.on, 1.0 if b.at != Vector3.INF else 0.0, dt / 0.06)
		b.voice.set_meta("mate", p.crew == Session.local.crew and not p.is_local)
		sound.run(b.voice, b.on, -3.0 if p.is_local else Sound.RANKS.act[sound.threat.rank(slot)], b.pitch)


## The seed head over a Sella who floats: it hums from where it is, for as long as it holds her up.
func _hear_seeds(dt: float) -> void:
	for p: Player in Session.players.values():
		var shown: int = p.kit.shown() if p.is_local else p.track.shown
		if p.hero.key == "sella" and p.alive and shown & (Seed.SHOWN_UP | Seed.SHOWN_DOWN) and not _seeds.has(p.slot):
			_seeds[p.slot] = {voice = sound.looper(self, "sella_seed_hum", "" if p.is_local else "point"), on = 0.0}
	for slot: int in _seeds.keys():
		var s: Dictionary = _seeds[slot]
		var p: Player = Session.by_slot(slot)
		var shown: int = (p.kit.shown() if p.is_local else p.track.shown) if p and p.hero.key == "sella" and p.alive else 0
		var up := shown & (Seed.SHOWN_UP | Seed.SHOWN_DOWN) != 0 and (p.is_local or not Kit.absent(p.track.act))
		s.on = move_toward(s.on, 1.0 if up else 0.0, dt / (0.5 if up else 0.12))
		if s.on <= 0.0 and not up:
			s.voice.queue_free()
			_seeds.erase(slot)
			continue
		if s.voice is AudioStreamPlayer3D and p:
			s.voice.global_position = p.view.global_position + Vector3(0, 2.0, 0)
			s.voice.set_meta("mate", p.crew == Session.local.crew)
		sound.run(s.voice, s.on, -3.0 if p and p.is_local else Sound.RANKS.warn[sound.threat.rank(slot)])


## A shot into it: she takes the damage, the seed head is what is heard.
func _on_seed_hurt(_damage: int, p: Player) -> void:
	if p.hero.key == "sella" and p.alive and (p.kit.shown() if p.is_local else p.track.shown) & Seed.SHOWN_UP:
		sound.heard("sella_seed_hit", p.view.global_position + Vector3(0, 2.0, 0), 0.0, false, p.slot)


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
	if a is Swing and not what in MET_THERE and not p.is_local and _would_meet(p, a):
		_say(MEETS.get(what, "swing_hit"), p)


func _broken(p: Player, what: String) -> void:
	if not what:
		return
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
		if a is Swing and met and not a.sound in MET_THERE:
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


## The core of your own staff, full again: you may throw.
func _hear_core(p: Player) -> void:
	var empty: bool = Fireball.full(p.kit) < 1.0
	if _empty and not empty and p.alive:
		_say("azza_core", p)
	_empty = empty


## Stolen life that has reached the one it flies to. It goes when it arrives, and also when she dies or it
## meets a bell: only the first is heard, told apart by how far it can have come.
func _hear_lights() -> void:
	for t in Session.things.all:
		if t.ability is Drain and not _lights.has(t):
			_lights[t] = true
	for t: RefCounted in _lights.keys():
		if Session.things.all.has(t) and t.gone > int(NetworkTime.tick):
			continue
		var flew: bool = _lights[t]
		_lights[t] = false # its Thing stays a while after it is gone
		if not Session.things.all.has(t):
			_lights.erase(t)
		if not flew:
			continue
		var p: Player = Session.by_slot(t.owner)
		if p and p.alive and t.pos.distance_to(_mouth(p)) <= (NetworkTime.tick - t.born) * Drain.BACK / 60.0 + 3.0:
			_say("azza_drain_back", p)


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
	var share: float = float(me.health) / me.max_health()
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

