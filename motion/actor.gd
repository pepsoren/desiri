extends Node3D
## What the bodies of all heroes share: which of their moves is playing and how far, what has been done to
## them, dying, and the end of a match. A hero's own body (heroes/<key>_body.gd) adds what only they do.

const Kit := preload("res://abilities/kit.gd")
const Ability := preload("res://abilities/ability.gd")
const Figure := preload("res://desiri_look/figure.gd")
const Desiri := preload("res://desiri_look/look.gd")
const Mover := preload("res://motion/mover.gd")
const Keys := preload("res://motion/curve.gd")
const W := Ability.Phase.WINDUP
const A := Ability.Phase.ACTIVE
const R := Ability.Phase.RECOVER

static var won := -1 ## The crew that has won the match, while its end is on screen. See main/view.gd

var player: Node
var figure: Figure
var ending := 0 ## 1: their crew has won and they show it, -1: lost

var _own := false
var stand_in := false ## Set before it is added: the whole figure of the player at this machine, for when their view is out of their eyes.
var _rim := Desiri.FRIEND
var _clip := -1 # the ability whose move plays, on after its end until the body has settled
var _t := 0.0 # seconds into it, from the start of its wind-up
var _clock := 0.0
var _phase := 0
var _done := true # the ability itself is over
var _fast := 1.0 # how much faster than plain the pause after a blow is shown
var _alive := true
var _fallen := 0.0 # seconds since death
var _end_t := 0.0
var _here := {} # slot -> seconds of wind-up and active
var _nudge := 0.0
var flies := {} ## slot -> [seconds at most, metres a second at least]: moves that carry them through the air after the wind-up
var _aloft := 0.0


## `hero`: key. Own arms hang under the head; the whole figure stands in the world by itself, so that
## it can lie where it fell.
func _make(hero: String) -> void:
	_own = player.is_local and not stand_in
	figure = Figure.make(hero, _own)
	figure.player = player
	if _own:
		player.head.add_child(figure)
	else:
		figure.top_level = true
		player.add_child(figure)
		figure.global_transform = player.view.global_transform
	player.hurt.connect(_on_hurt)


func _notification(what: int) -> void: # whoever takes this body away takes the figure too
	if what == NOTIFICATION_PREDELETE and is_instance_valid(figure) and not figure.is_queued_for_deletion():
		figure.queue_free()


func set_rim(rim: Color) -> void:
	_rim = rim
	figure.set_rim(rim)


func _on_hurt(damage: int) -> void:
	if not _alive:
		return
	var hard := clampf(damage / 65.0, 0.12, 1.3)
	if _clock - _nudge < 0.18: # a beam hits ten times a second
		hard *= 0.3
	_nudge = _clock
	if _own:
		var side := 1.0 if randf() < 0.5 else -1.0
		figure.hands.kick(Vector3(side * 0.35, -0.55, 0.45) * hard, Vector3(1.6, side * 1.8, side * 2.4) * hard)
	else:
		figure.mover.jolt(hard)


## The byte everyone may see about them, see Kit.act().
func _act() -> int:
	var mine := _own or stand_in
	var from: Variant = player.get("kit") if mine else player.get("track")
	if from == null:
		return 0
	return from.act() if mine else from.act


func _is_alive() -> bool:
	if _own or stand_in:
		return player.alive
	var track: Variant = player.get("track")
	return track.alive if track != null else player.alive


## First thing every frame. Returns seconds into the move that plays, -1 for none. `ends`: slot -> how many seconds
## the whole move takes with its settling; without one it fades as soon as the ability is over.
func _follow_act(slot: int, phase: int, t: float, dt: float, ends: Dictionary) -> float:
	_clock += dt
	# attack speed: the pause after a blow is shorter, so what is played in it runs that much faster
	if acting_weapon(slot, phase):
		_fast = player.kit.pace_shown(slot)
	elif phase != 0:
		_fast = 1.0
	var acting := slot >= 0 and slot < 6 and phase != 0
	if acting:
		var a: Ability = player.hero.abilities[slot] if player.get("hero") else null
		var before := 0.0
		if a and phase != W:
			before += a.windup / 60.0
		if a and phase == R:
			before += mini(a.active, 6000) / 60.0
		if slot != _clip or phase == W and _phase != W or phase == W and _done:
			_ease(0.10)
		_clip = slot
		_t = before + t * _fast
		_phase = phase
		_done = false
	elif _clip >= 0:
		if not _done and _phase == W and player.get("hero"):
			var a: Ability = player.hero.abilities[_clip]
			if a and _t < a.windup / 60.0 - 0.07: # cut off
				_ease(0.22)
				_clip = -1
				_phase = 0
				_done = true
				return -1.0
		if not _done:
			_aloft = 0.0
		_done = true
		_t += dt * _fast
		if flies.has(_clip) and _is_carried(flies[_clip], dt):
			return _t
		if _t > ends.get(_clip, 0.0):
			_ease(0.26)
			_clip = -1
			_phase = 0
	return _t if _clip >= 0 else -1.0


## Whether this is the pause after a blow or a throw of somebody who has a kit to ask.
func acting_weapon(slot: int, phase: int) -> bool:
	return phase == R and slot >= 0 and slot < 6 and player.get("kit") != null and player.kit.hero != null


## Still in the air by what they did. Nobody is told so: it shows in how they move.
func _is_carried(how: Array, dt: float) -> bool:
	_aloft += dt
	var v: Vector3 = player.velocity if _own else figure.mover.speed
	var down: bool = player.grounded if _own else figure.mover.grounded
	if _aloft > how[0]:
		return false
	if _aloft < 0.2:
		return true
	return v.length() > how[1] if how[1] > 0.0 else not down and v.y > -2.5


func _ease(seconds: float) -> void:
	if _own:
		figure.hands.ease_in(seconds)
	else:
		figure.mover.ease_in(seconds)


## Adds a table of curves (Keys.table) to the pose.
static func _play(c: PackedVector3Array, move: Dictionary, t: float, times := 1.0) -> void:
	for part: int in move:
		c[part] += (move[part] as Keys).at(t) * times


## The same with left and right changed over.
static func _play_left(c: PackedVector3Array, move: Dictionary, t: float) -> void:
	for part: int in move:
		var v := (move[part] as Keys).at(t)
		match part:
			Mover.HR: c[Mover.HL] += Vector3(-v.x, v.y, v.z)
			Mover.HL: c[Mover.HR] += Vector3(-v.x, v.y, v.z)
			Mover.RR: c[Mover.RL] += Vector3(v.x, -v.y, -v.z)
			Mover.RL: c[Mover.RR] += Vector3(v.x, -v.y, -v.z)
			Mover.HIP, Mover.GP: c[part] += Vector3(-v.x, v.y, v.z)
			Mover.WT, Mover.FI: c[part] += Vector3(v.y, v.x, v.z)
			_: c[part] += Vector3(v.x, -v.y, -v.z)


## What has been done to them: staggered, held, slowed.
func _suffer(dt: float) -> void:
	var act := _act()
	var m := figure.mover
	m.daze = move_toward(m.daze, 1.0 if act & Kit.ACT_SILENCE else 0.0, dt * 5.0)
	m.stuck = move_toward(m.stuck, 1.0 if act & Kit.ACT_WHAT == Kit.ACT_HELD else 0.0, dt * 6.0)
	m.drag = move_toward(m.drag, 1.0 if act & Kit.ACT_SLOW else 0.0, dt * 4.0)


## Alive or not, on their feet or down. True while there is a living body to pose. `falls`: how this hero dies.
func _live(dt: float, falls: Dictionary) -> bool:
	var alive := _is_alive()
	if alive and not _alive:
		_fallen = 0.0
		_clip = -1
		if not _own:
			figure.mover.reset()
			figure.set_rim(_rim)
			figure.set_glow(1.0)
		_on_back()
	elif not alive and _alive:
		_fallen = 0.0
		if not _own:
			figure.mover.die(falls)
			figure.set_rim(_rim.darkened(0.72))
			_on_down()
	_alive = alive
	if _own:
		figure.visible = alive or _fallen < 0.55
		if not alive:
			_fallen += dt
		return alive
	if alive:
		figure.global_transform = player.view.global_transform
		figure.visible = player.view.visible
		ending = 0 if won < 0 else 1 if player.crew == won else -1
		_end_t = _end_t + dt if ending != 0 else 0.0
		return true
	_fallen += dt
	figure.set_glow(maxf(0.0, 1.0 - _fallen * 1.4) * (1.0 if fmod(_fallen, 0.16) < 0.1 else 0.35))
	figure.mover.die_step(dt)
	if _fallen > 4.6: # and the ground takes them, before they are back
		figure.position.y -= dt * 0.9
	figure.visible = _fallen < 5.5
	return false


func _on_down() -> void:
	pass


func _on_back() -> void:
	pass


# ---- a small thing they do now and then, when nothing happens

var _quiet := 0.0
var _next := 4.0
var _gesture := -1.0


## Seconds into the gesture, -1 for none. `long`: how many it takes.
func _fidget(dt: float, calm: bool, long: float) -> float:
	if not calm:
		if _gesture >= 0.0:
			_ease(0.2)
		_quiet = 0.0
		_gesture = -1.0
		_next = 3.0 + fmod(player.slot * 1.7, 3.0)
		return -1.0
	if _gesture < 0.0:
		_quiet += dt
		if _quiet > _next:
			_gesture = 0.0
		return -1.0
	_gesture += dt
	if _gesture > long:
		_gesture = -1.0
		_quiet = 0.0
		_next = 5.0 + fmod(_clock * 7.3, 5.0)
	return _gesture


## Standing on the ground with nothing to do.
func _calm() -> bool:
	var m := figure.mover
	return _clip < 0 and ending == 0 and m.grounded and m.gait.going < 0.05 and m.daze + m.stuck < 0.01 and _clock - _nudge > 1.5
