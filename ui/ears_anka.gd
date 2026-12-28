extends Node
## What Anka does, made audible, beyond the wind-ups that ui/ears.gd hears from everybody: what her hammer meets, the
## hum of her magnet and what it catches, the charge and what it runs into, and the four seconds in which she can be
## started again. All of it comes from abilities/anka_state.gd and from what the server tells every screen.

const Sound := preload("res://ui/sound.gd")
const Player := preload("res://player/player.gd")
const Kit := preload("res://abilities/kit.gd")
const Shape := preload("res://abilities/shape.gd")
const State := preload("res://abilities/anka_state.gd")
const Hammer := preload("res://abilities/anka_hammer.gd")
const Phase := State.Phase

const HUMS := {"anka_magnet_hum": 0.12, "anka_magnet_load": 0.25} # and seconds until each is all there
const DROPS_IN := 0.05 # seconds in which they are gone
const BEAT := 0.9 # seconds between two beats, as the light in her chest (heroes/anka_look.gd)
const BIG := 0.5 # of what the magnet can hold: from here on the great blast is heard
const RATTLE := 1.5 # dB: each further shot caught is that much softer
const RATTLES := 5.0 # so many at most count
const FORGETS := 5.0 # of them a second
const WAITS := 0.12 # seconds after a charge in which it may still turn out to have been a wall
const SOFTLY := 0.15 # of it: less in the magnet is nothing worth dropping

var sound: Sound

var _all := {} # slot -> One


## What is remembered of one Anka.
class One:
	var seen := State.Watch.new()
	var voices := {} # name -> loop
	var on := {} # name -> 0..1
	var was := "" # what she did last
	var phase := 0
	var load := 0.0
	var full := false
	var ready := true # as she joins or comes back it is no news
	var down := State.Down.UP
	var beats := 0
	var rattle := 0.0
	var brakes := -1.0 # seconds until she is heard to have met nothing
	var slammed := 10.0 # seconds since the last wall
	var key := false # her own right mouse button


func _ready() -> void:
	process_mode = PROCESS_MODE_PAUSABLE
	Session.told.connect(_on_told)
	Session.left.connect(func(_why: String) -> void: _drop(true))


func _process(dt: float) -> void:
	if not Session.local:
		return
	var now := Time.get_ticks_usec() * 0.00006
	for p: Player in Session.players.values():
		if p.hero.key == "anka":
			if not _all.has(p.slot):
				_all[p.slot] = _new(p)
			_hear(p, _all[p.slot], now, dt)
	_drop()


func _new(p: Player) -> One:
	var one := One.new()
	for name: String in HUMS:
		one.voices[name] = sound.looper(self, name, "" if p.is_local else "motor")
		one.on[name] = 0.0
	return one


func _drop(all := false) -> void:
	for slot: int in _all.keys():
		var p: Player = Session.by_slot(slot)
		if all or not p or p.hero.key != "anka":
			for v: Node in _all[slot].voices.values():
				v.queue_free()
			_all.erase(slot)


static func _chest(p: Player) -> Vector3:
	return p.view.global_position + Vector3(0, 1.0, 0)


func _say(what: String, p: Player, db := 0.0, everywhere := false) -> void:
	sound.heard(what, _chest(p), db, everywhere, p.slot)


func _hear(p: Player, one: One, now: float, dt: float) -> void:
	var seen := one.seen
	seen.follow(p, now)
	var there := p.is_local or not Kit.absent(p.track.act)
	_magnet(p, one, dt, there)
	if one.was == "hammer" and one.phase == Phase.WINDUP and p.alive and (seen.what != "hammer" or seen.phase != Phase.WINDUP) and seen.phase != 0:
		_meets(p)
	_charge(p, one, dt)
	_heart(p, one)
	if p.is_local:
		_not_yet(p, one)
	one.was = seen.what
	one.phase = seen.phase


# ---- the hammer

## The blow as this screen sees it, at once; what the server says of it comes to the same and is heard once.
func _meets(p: Player) -> void:
	var way := Basis.from_euler(Vector3(p.pitch, p.yaw, 0) if p.is_local else Vector3(p.track.pitch, p.track.yaw, 0)) * Vector3.FORWARD
	var eye: Vector3 = p.view.global_position + Vector3(0, p.hero.eye, 0)
	for t: RefCounted in Session.things.walls(int(NetworkTime.tick)):
		if t.crew != p.crew and Shape.cross_bell(eye, eye + way * Hammer.REACH, t.pos, t.ability.thing_radius, t.ability.thing_height) >= 0.0:
			_say("anka_hit_built", p)
			return
	for q: Player in Session.players.values():
		if q.crew == p.crew or not q.alive or q.protected or not q.view.visible and not q.is_local:
			continue
		var to: Vector3 = q.view.global_position + Vector3(0, minf(q.hero.body_height * 0.6, p.hero.eye), 0) - eye
		if to.length() - q.hero.body_radius < Hammer.REACH and (to.length() < 1.0 or way.angle_to(to) < deg_to_rad(Hammer.SWEEP / 2.0)):
			_say("anka_hit", p)
			return
	var ray := PhysicsRayQueryParameters3D.create(eye, eye + way * Hammer.REACH, Sound.WORLD_LAYER)
	if p.get_world_3d().direct_space_state.intersect_ray(ray):
		_say("anka_wall", p)


# ---- the magnet

func _magnet(p: Player, one: One, dt: float, there: bool) -> void:
	var seen := one.seen
	var up := there and p.alive and seen.what == "magnet" and seen.phase in [Phase.ACTIVE, Phase.RECOVER]
	if up and seen.full and not one.full:
		_say("anka_magnet_full", p)
	one.full = up and seen.full
	if seen.dropped:
		_say("anka_dropped" if one.load >= SOFTLY else "anka_puff", p)
	elif seen.blast:
		if seen.force <= 0.0:
			_say("anka_puff", p)
		elif seen.force < BIG:
			_say("anka_blast", p, lerpf(-4.0, 0.0, seen.force / BIG))
		else:
			_say("anka_blast_full", p, lerpf(-3.0, 1.0, (seen.force - BIG) / (1.0 - BIG)))
	if up:
		one.load = seen.load
	elif seen.what != "magnet":
		one.load = 0.0
	one.rattle = move_toward(one.rattle, 0.0, dt * FORGETS)
	var goals := {"anka_magnet_hum": 1.0 if up else 0.0, "anka_magnet_load": sqrt(one.load) if up else 0.0}
	var let_go := up and seen.phase == Phase.RECOVER # it draws itself up before it goes off
	var db: float = 0.0 if p.is_local else Sound.RANKS.warn[sound.threat.rank(p.slot)]
	for name: String in HUMS:
		one.on[name] = move_toward(one.on[name], goals[name], dt / (HUMS[name] if goals[name] > 0.0 else DROPS_IN))
		var v: Node = one.voices[name]
		if v is AudioStreamPlayer3D:
			v.global_position = _chest(p)
			v.set_meta("mate", p.crew == Session.local.crew)
		sound.run(v, one.on[name], db + (3.0 if let_go else 0.0), 1.0 + 0.06 * one.load)


## Her own key while it is still away: the switch falls back, dead.
func _not_yet(p: Player, one: One) -> void:
	var key: bool = p.alive and p.kit.held >> Kit.ALT & 1 == 1
	if key and not one.key and p.kit.phase[Kit.ALT] == Phase.WAITING:
		sound.play("anka_magnet_dead")
	one.key = key


# ---- the charge

func _charge(p: Player, one: One, dt: float) -> void:
	var seen := one.seen
	var runs := seen.what == "charge" and seen.phase == Phase.ACTIVE
	var ran := one.was == "charge" and one.phase == Phase.ACTIVE
	one.slammed += dt
	if runs and not ran:
		one.brakes = -1.0
		_say("anka_charge", p)
	elif ran and not runs:
		sound.cut("anka_charge", p.slot)
		if p.alive and seen.what == "charge" and one.slammed > 0.6: # else she was struck down, held or staggered in it
			one.brakes = WAITS if p.kit.memory[State.RUN] & State.STOPPED or not p.is_local else 0.0
	if one.brakes >= 0.0:
		one.brakes -= dt
		if one.brakes < 0.0:
			_say("anka_charge_stop", p)


# ---- Restart: pressed and risen are heard by ears.gd, as every ultimate

func _heart(p: Player, one: One) -> void:
	var seen := one.seen
	if seen.ready and not one.ready and not p.is_local: # your own: ult_ready
		_say("anka_ready", p)
	one.ready = seen.ready or not p.alive
	if seen.down != one.down:
		one.down = seen.down
		one.beats = 0
	if p.is_local and seen.down == State.Down.CAN and seen.down_since >= one.beats * BEAT:
		one.beats = int(seen.down_since / BEAT) + 1
		sound.play("anka_beat")


# ---- what the server says of her

func _on_told(what: String, said: Array) -> void:
	if not sound.enabled or not what.begins_with("anka_") or not Session.local:
		return
	var p: Player = Session.by_slot(said[0])
	if not p or p.hero.key != "anka":
		return
	var one: One = _all.get(p.slot)
	match what:
		"anka_hit":
			if said[1] > 0:
				_say("anka_hit", p)
			if said[2] > 0:
				_say("anka_hit_built", p)
		"anka_caught":
			if one:
				_say("anka_caught", p, clampf((said[1] - 25) * 0.06, -3.0, 3.0) - RATTLE * one.rattle)
				one.rattle = minf(RATTLES, one.rattle + 1.0)
		"anka_grab":
			sound.heard("anka_grab", said[2], 0.0, false, p.slot)
		"anka_aside":
			sound.heard("anka_aside", said[2], 0.0, false, p.slot)
		"anka_slam":
			if one:
				one.brakes = -1.0
				one.slammed = 0.0
			sound.cut("anka_charge", p.slot)
			sound.heard("anka_slam" if said[1] >= 0 else "anka_slam_bare", said[2], 0.0, false, p.slot)
