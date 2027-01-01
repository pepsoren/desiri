extends "res://motion/actor.gd"
## Jubal's body, and Pinto on it: the modelled figures for others, his hands and Pinto beside them in his own view.
## He is all calm and long strides; what fights is Pinto. Pinto sits on his left shoulder and holds on, creeps out on
## his arm to spit, is lifted over his head for the leap, which turns the two of them right over, and is let off
## the arm when he is sent. heroes/mender_look.gd owns this and says what is done. How they move: MOTION.md

const M := Mover
const Pinto := preload("res://heroes/mender_creature.gd")
const Own := preload("res://heroes/mender_own.gd")
const Springs := preload("res://motion/springs.gd")
const Fetch := preload("res://abilities/mender_fetch.gd")
const Turns := preload("res://motion/turns.gd")

const REARS := 0.133 # seconds: abilities/mender_spit.gd
const THROWS := 0.15 # abilities/mender_quill.gd
const SENDS := 0.5 # abilities/mender_fetch.gd
const STAYS := 1.7 # seconds Pinto stays out on his arm after the last spit
const FALL := 22.0 # m/s2, as the player falls
const HOPS := 0.40 # seconds on level ground until Pinto's feet are down
const FLIES := 0.78 # and from there until his own are
const SKIDS := 0.20 # both his feet slide with him this long at most,
const BITES := 10.4 # or until he is no faster than this, as it is seen a little late: then they hold, and he comes up over them
const RISES := 0.55 # and he is upright again

static var _spit: Keys ## seconds: how far back Pinto draws, how high he looks, how wide his jaws are
static var _moves := {}
static var _ways := {} # the leap: how far over he is, and where his legs are
static var _hands := {}
static var _fall := {}

var pinto: Pinto
var own: Own ## his own hands, in his own view
var away := false ## Pinto is not with him
var jumped := false ## Pinto has thrown them on
var out := false ## his own view is out of his eyes

var _turner: Node3D # what of the figure is turned over
var _spat := 9.0 # seconds since the last spit began
var _threw := 9.0
var _sent := 9.0
var _aim := 0.0 # how far Pinto is out on his arm
var _lifted := 0.0 # how far he is held up
var _turn := 0.0 # radians the two of them have turned over
var _turn_was := 0.0 # as this part of it began
var _leap := 0.0 # seconds in this part of it
var _at := 0.0 # and where in its curves, which are drawn for level ground
var _slides := false # down, his feet have not got hold yet
var _leaps := 0 # 0 not, 1 over onto Pinto's feet, 2 thrown on, 3 down on his own, 4 broken off
var _ankles := [Vector3.ZERO, Vector3.ZERO] # where his feet are, on the figure's own ground
var _soles := [Vector3.ZERO, Vector3.ZERO] # and Pinto's when they meet it, in the world
var _was_away := false
var _back := 9.0 # seconds since he jumped up again
var _hangs := Springs.Spring.new(2.6, 0.34) # Pinto's weight comes late
var _v := Vector3.ZERO
var _was_slot := -1
var _was_phase := 0
var _idle := -1.0
var _pose: Pinto.Pose
var _arm := [[], []] # [where, elbow, how turned, how much] for each hand this frame


func _ready() -> void:
	_learn()
	_make("mender")
	pinto = Pinto.new(_own)
	pinto.player = player
	if _own:
		player.head.add_child(pinto)
		own = Own.new(self, figure, player, pinto)
	else:
		_turner = figure.get_child(0)
		_turner.add_child(pinto)
		var m := figure.mover
		m.fist(0, 60, 58, 24, 30)
		m.fist(1, 60, 58, 24, 30)
		m.open_hand(0)
		m.open_hand(1)
		m.carry = _carry
		for s: String in ["F", "B", "R", "L"]:
			m.links.add(m.rig, "fringe" + s, Vector3(0, -0.1, 0), 2.4, 0.5, 2.4, 2.4, 0.5)
		m.links.add(m.rig, "tail1", Vector3(-0.04, -0.19, 0), 1.3, 0.6, 2.2, 2.0, 0.9)
		m.links.add(m.rig, "tail2", Vector3(-0.02, -0.24, 0.02), 1.0, 0.6, 2.4, 1.6, 1.1)
	set_rim(Desiri.FRIEND)


## Placed anew: his whole self shows for the leap seen from behind.
func wake() -> void:
	figure.global_transform = player.view.global_transform
	figure.mover.reset()
	_leaps = 0
	_turn = 0.0
	_lifted = 0.0
	_aim = 0.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(pinto) and not pinto.is_queued_for_deletion():
		pinto.queue_free()


func set_rim(rim: Color) -> void:
	super(rim)
	if pinto and pinto.rig:
		pinto.set_rim(rim)


## Where the spit leaves, in the world.
func mouth() -> Vector3:
	return pinto.mouth()


## Whether he is on his way in the world yet: what is told of it comes a moment after he has let go.
func _runs() -> bool:
	if _sent > SENDS + 0.22:
		return true
	var things: Variant = player.get("things")
	if things == null:
		return away
	for t: RefCounted in things.all:
		if t.owner == player.slot and t.ability is Fetch and Fetch.is_run(t) and NetworkTime.tick < t.gone:
			return true
	return false


## His right hand: what is thrown leaves from there.
func hand() -> Vector3:
	return figure.mark("handR").global_position


# ---- what he does

func show_act(slot: int, phase: int, t: float, dt: float) -> void:
	_clock += dt
	for part: Array in [[Kit.WEAPON, "_spat"], [Kit.ALT, "_threw"], [Kit.ULTIMATE, "_sent"]]:
		set(part[1], minf(9.0, float(get(part[1])) + dt * (player.kit.pace_shown(Kit.WEAPON) if part[0] == Kit.WEAPON and _spat > 0.5 and player.get("kit") else 1.0)))
		if slot == part[0] and phase == W and (_was_slot != slot or _was_phase != W):
			set(part[1], t)
			_begins(slot)
		elif slot == part[0] and phase == R and part[0] != Kit.ULTIMATE and (_was_slot != slot or _was_phase == 0): # its start was missed
			set(part[1], t + (REARS if slot == Kit.WEAPON else THROWS))
	if _was_slot == Kit.ULTIMATE and _was_phase == W and not away and not (slot == Kit.ULTIMATE and phase in [W, A]): # called off
		_sent = 9.0
	_leaping(slot == Kit.ONE and phase in [W, A], dt)
	_was_slot = slot
	_was_phase = phase
	if away != _was_away:
		_was_away = away
		if not away:
			_back = 0.0
			pinto.there = 0.0
			if not _own:
				figure.mover.shove(Vector3(1.2, 0.8, -2.0), 0.35)
	_back = minf(9.0, _back + dt)
	pinto.there = move_toward(pinto.there, 1.0, dt * (0.5 if _back > 0.3 else 0.0))
	if not _live(dt, _falls()):
		_leaps = 0
		_turn = 0.0
		_lifted = 0.0
		_aim = 0.0
		if _own:
			own.fall(dt, clampf(_fallen * 2.0, 0.0, 1.0))
			pinto.visible = false
		else:
			_turner.transform = Transform3D.IDENTITY
			_lies(dt)
		return
	if _own:
		own.show(dt)
	else:
		_seen(dt)


func _begins(slot: int) -> void:
	if _own:
		own.does(slot)
	else:
		_ease(0.10)


## Which part of the leap they are in: it goes by what Pinto's feet and his own meet, not by a clock.
func _leaping(over: bool, dt: float) -> void:
	_leap += dt
	var was := _leaps
	if over:
		_leaps = 1
	elif jumped:
		if _leaps != 3 or _leap > 0.25:
			_leaps = 2
	elif _leaps == 2:
		_leaps = 3
	elif _leaps == 1 and _leap > 0.05:
		_leaps = 4
	elif _leaps == 3 and _leap > RISES or _leaps == 4 and _turn <= 0.0:
		_leaps = 0
	if _leaps != was:
		_part(was)
		if _own and _leaps == 1:
			own.does(Kit.ONE)


func _part(was: int) -> void:
	_leap = 0.0
	_at = 0.0
	if _leaps == 1:
		_turn = 0.0
		if not _own:
			_ease(0.06)
	elif _leaps == 2 and was != 1:
		_turn = PI
	_turn_was = _turn
	_slides = _leaps == 3


# ---- as others see them

## Metres and turns of the figure in Blender's way (right, ahead, up), as the pose was first made there.
static func _b(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, z, -y)


func _seen(dt: float) -> void:
	_suffer(dt)
	var m := figure.mover
	_goes_over(m, dt)
	var c := m.c
	c.fill(Vector3.ZERO)
	var wants := 1.0 if (_spat < STAYS or _sent < SENDS + 0.22) and not away and ending == 0 else 0.0
	_aim = move_toward(_aim, wants, dt * (7.5 if wants > _aim else 2.4))
	var aim := smoothstep(0.0, 1.0, _aim)
	var up := smoothstep(0.0, 1.0, _lifted)
	c[M.TW] += Vector3(0.02, -0.52, 0) * aim
	c[M.HT] += Vector3(0, -0.16, 0) * aim
	c[M.HIP] += Vector3(0, -0.055, 0) * aim
	c[M.HD] += Vector3(0, 0.0, -0.07) * (1.0 - aim) # his head leans away from Pinto's, a little
	var plays := ""
	var at := 0.0
	if _threw < 0.62:
		plays = "throw"
		at = _threw
	elif _sent < 1.1:
		plays = "send"
		at = _sent
	elif ending == 0:
		_idle = _fidget(dt, _calm() and _aim <= 0.0 and _lifted <= 0.0 and not away and _back > 2.0, 3.6)
		if _idle >= 0.0:
			plays = "idle"
			at = _idle
	if plays != "":
		_play(c, _moves[plays], at)
	if _spat < 0.7:
		var s := _spit.at(_spat)
		c[M.TW] += Vector3(s.x * 1.2, 0, 0)
		c[M.HIP] += Vector3(0, 0, s.x * 0.6)
	if _leaps in [1, 2, 3]:
		_play(c, _moves[["over", "on", "down"][_leaps - 1]], _at)
	if ending != 0:
		var k := smoothstep(0.0, 0.5, _end_t)
		if ending > 0:
			up = maxf(up, k)
			c[M.HIP] += Vector3(0, 0.02 * sin(_end_t * 7.0), 0) * k
			c[M.HD] += Vector3(0.30, 0, 0) * k
		else:
			c[M.HD] += Vector3(-0.45, 0.15, 0.05) * k
			c[M.TW] += Vector3(-0.16, 0, 0) * k
	c[M.FI] = Vector3(lerpf(0.22, 0.45, up), lerpf(0.20, 0.45, up), 0)
	if plays == "throw":
		c[M.FI].x = lerpf(0.75, 0.05, smoothstep(THROWS - 0.02, THROWS + 0.04, at))
	_hand_poses(plays, at, aim, up)
	var pitch: float = player.head.rotation.x * (1.0 - up) * (0.0 if _leaps in [1, 2] else smoothstep(0.0, 0.3, _leap) if _leaps == 3 else 1.0)
	m.tumble = _turner.transform
	if not m.step(pitch, dt):
		return
	_legs(m)
	_with_pinto(m, pitch, aim, up, dt)


## What both arms are asked to do; _carry() bends them.
func _hand_poses(plays: String, at: float, aim: float, up: float) -> void:
	_arm = [[], []]
	if plays != "":
		var c := figure.mover.c
		_arm[0].append([c[M.HR], Vector3(1.0, -0.35, 0.45), _hands[plays].at(at), clampf(c[M.WT].x, 0.0, 1.0)])
	_arm[1].append([Vector3(-0.285, -0.13, -0.69), Vector3(-0.7, -0.8, 0), figure.mover.rig.turned(1, Vector3(0.02, 0.16, -1), Vector3(-0.8, -0.6, 0.05)), aim])
	var rig := figure.mover.rig
	var arc := _arc(up)
	for i in 2:
		var side := 1.0 - 2.0 * i
		var k := up if i == 1 or _leaps != 2 else 1.0 - smoothstep(0.20, 0.36, _at) # the right one lets go first
		_arm[i].append([Vector3(side * 0.165, 0.42 + _gives(), -0.07) + (arc if i == 1 else Vector3.ZERO), Vector3(side, 0.0, -0.2), rig.turned(i, Vector3(-side * 0.22, 1, 0.05), Vector3(0, 0, -1)), k])
	if _leaps == 2 or _leaps == 3: # and goes wide, to hold his balance
		var t := _at + (FLIES if _leaps == 3 else 0.0)
		var k := smoothstep(0.20, 0.38, t) * (1.0 - smoothstep(FLIES + 0.22, FLIES + RISES, t))
		_arm[0].append([_ways.arm.at(t), Vector3(0.6, -0.3, 0.7), _hands.arm.at(t), k])


## On the way up over his head and down again Pinto goes round it, not through it.
static func _arc(up: float) -> Vector3:
	return Vector3(-0.20, 0.04, -0.16) * sin(up * PI)


## His arms give as Pinto's feet meet the ground, and push.
func _gives() -> float:
	if _leaps == 1:
		return -0.05 * smoothstep(0.34, HOPS, _at)
	if _leaps == 2:
		return -0.10 * exp(-pow((_at - 0.03) / 0.035, 2.0)) + 0.06 * exp(-pow((_at - 0.11) / 0.05, 2.0))
	return 0.0


func _carry(m: Mover, pitch: float) -> void:
	var rig := m.rig
	var neck: Vector3 = rig.at[3]
	var look := Quaternion(Vector3.RIGHT, pitch * 0.85)
	# his left hand lies on Pinto's back, wherever his chest goes
	var hold := 0.0 if away else smoothstep(0.0, 0.25, _back)
	var chest := _moved(rig, "chest")
	if hold > 0.0:
		_bend(m, 1, chest * _b(-0.482, -0.050, 1.560), Vector3(-0.7, -1, -0.5), chest.basis.get_rotation_quaternion() * rig.turned(1, _b(0.30, -0.22, 0.92), -_b(0.15, -0.95, -0.2)), hold)
	for i in 2:
		for its: Array in _arm[i]:
			if its[3] > 0.001:
				_bend(m, i, neck + look * (its[0] as Vector3), its[1], look * (its[2] as Quaternion), its[3])


func _bend(m: Mover, i: int, goal: Vector3, pole: Vector3, turned: Quaternion, k: float) -> void:
	var hand_: int = m._hands[i]
	m._reach(i, m.rig.at[hand_].lerp(goal, k), pole, m.rig.bent[hand_].slerp(turned, k))
	m.rig.wring(m._arms[i][1], hand_, 0.5 * k)
	m.rig.below(hand_)


## How far a bone has carried what hangs on it.
static func _moved(rig: RefCounted, bone: String) -> Transform3D:
	var b: int = rig.id[bone]
	return Transform3D(Basis(rig.bent[b] as Quaternion), rig.at[b]) * Transform3D(Basis.IDENTITY, -(rig.home[b] as Vector3))


## Seconds until what is under them is reached.
func _falls_for(m: Mover) -> float:
	var from: Vector3 = figure.global_position
	var ray := PhysicsRayQueryParameters3D.create(from + Vector3(0, 0.5, 0), from - Vector3(0, 9.0, 0), M.Gun.WORLD_LAYER)
	var hit := figure.get_world_3d().direct_space_state.intersect_ray(ray)
	var gap: float = maxf(0.0, from.y - hit.position.y) if hit else 9.0
	var v := m._v.y
	return (v + sqrt(v * v + 2.0 * FALL * gap)) / FALL


## Seconds until they are down from being thrown on, INF while that is not it.
func down_in() -> float:
	return _falls_for(figure.mover) if _leaps == 2 and _leap > 0.2 else INF


## Where in the curves of this part they are. Onto something higher or lower it goes faster or slower, so that he is
## always round as they come down.
func _on_time(m: Mover, whole: float, dt: float) -> float:
	if _leap < 0.10:
		return _at + dt
	var left := _falls_for(m)
	return minf(_at + dt * clampf((whole - _at) / maxf(left, 0.01), 0.5, 1.8), maxf(_at, whole - minf(left, 0.09)))


## The two of them turned over: quick while he is small, slow while he is long, never quite all the way round, so that
## his feet come down before him.
func _goes_over(m: Mover, dt: float) -> void:
	var way := Vector3(_turn, 1.0, 0)
	match _leaps:
		1, 2:
			_at = _on_time(m, HOPS if _leaps == 1 else FLIES, dt)
			way = _ways["over" if _leaps == 1 else "on"].at(_at)
			if _leaps == 2:
				way.x += (_turn_was - (_ways.on.at(0.0) as Vector3).x) * (1.0 - smoothstep(0.0, 0.16, _at))
		3:
			_at = _leap
			way.x = lerpf(_turn_was, TAU, smoothstep(0.0, 0.17, _leap))
		4: # on round, quickly
			way.x = move_toward(_turn, TAU, dt * 13.0)
		_:
			way.x = 0.0
	_turn = way.x if way.x < TAU - 0.001 else 0.0 if _leaps != 3 else TAU
	match _leaps:
		1: _lifted = smoothstep(0.03, 0.18, _at)
		2: _lifted = 1.0 - smoothstep(0.30, 0.62, _at)
		_: _lifted = move_toward(_lifted, 0.0, dt * 5.0)
	_turner.transform = Transform3D.IDENTITY
	if _turn > 0.0 and _turn < TAU:
		var mid := Vector3(0, way.y, 0)
		var by := Basis(Vector3.BACK, way.z) * Basis(Vector3.RIGHT, -_turn)
		_turner.transform = Transform3D(by, mid - by * mid)


## His legs in the leap: one kicked up behind him and the other after it, thrown over, drawn in, and reached out ahead
## for the ground. Then both slide with him for a moment, and he is up over them.
func _legs(m: Mover) -> void:
	if _leaps == 0:
		return
	var rig := m.rig
	var gait := m.gait
	var into := _turner.transform.affine_inverse()
	if _leap > SKIDS or _leap > 0.03 and Vector2(m._v.x, m._v.z).length() < BITES:
		_slides = false
	for i in 2:
		var side := 1.0 - 2.0 * i
		var f := gait.feet[i]
		var shin: int = f.joint[1]
		if _leaps == 3:
			var flat := Basis(Vector3.UP, -side * float(m.style.toes))
			var goal := rig.at[f.bone]
			if _slides or _leap < 0.01:
				goal = _ankles[i] + Vector3(0, 0, 0.05 * _leap / SKIDS)
				goal.y = lerpf(goal.y, f.ankle.y, smoothstep(0.0, 0.035, _leap))
				var yaw := Basis(Vector3.UP, m._yaw_was)
				f.spot = m._was + yaw * (goal - flat * f.ankle)
				f.spot.y = m._was.y
				f.yaw = m._yaw_was - side * float(m.style.toes)
				f.down = true
				f.s = 1.0
				f.up = 0.0
				f.heel = 0.0
				if i == 0:
					gait.clock = floorf(gait.clock) + 0.5
				f.lift = gait.clock + (0.05 if i == 0 else 0.45) # the right one goes on first
				rig.bent[f.bone] = flat.get_rotation_quaternion()
			var ahead := Basis(rig.bent[f.bone]) * Vector3.FORWARD
			rig.limb(f.joint, into * goal, into.basis * (Vector3(side * 0.12, 0, -1) + ahead * 0.5))
			rig.bent[f.bone] = (into.basis.get_rotation_quaternion() * rig.bent[f.bone]).normalized()
			continue
		var leg := Vector3(0.9, 0.62, 0.4)
		var k := sin(clampf(_turn / TAU, 0.0, 1.0) * PI)
		if _leaps != 4:
			leg = _ways[("over" if _leaps == 1 else "on") + "RL"[i]].at(_at)
			k = smoothstep(0.0, 0.07, _at) if _leaps == 1 else 1.0
		var hip := rig.at[f.joint[0]]
		var way := Vector3(side * 0.09, -cos(leg.x), -sin(leg.x)).normalized()
		rig.limb(f.joint, rig.at[f.bone].lerp(hip + way * f.long * leg.y, k), Vector3(side * 0.22, sin(leg.x), -cos(leg.x)))
		rig.bent[f.bone] = rig.bent[f.bone].slerp((rig.bent[shin] * Quaternion(Vector3.RIGHT, -leg.z)).normalized(), k)
		_ankles[i] = _turner.transform * rig.at[f.bone]
		if _leaps == 2: # the ground finds them where they are
			f.spot = m._was + Basis(Vector3.UP, m._yaw_was) * (_ankles[i] - f.ankle)
	rig.finish()


func _with_pinto(m: Mover, pitch: float, aim: float, up: float, dt: float) -> void:
	pinto.visible = not away or not _runs()
	if not pinto.visible:
		return
	var rig := m.rig
	var hips := _moved(rig, "hips")
	var chest := _moved(rig, "chest")
	# his weight comes a little late in every step and stop
	var v := m.speed + Vector3(0, m.world.basis.y.dot(Vector3.UP) * 0.0, 0)
	_hangs.v += (_v - v).limit_length(6.0) * 0.22
	_v = v
	_hangs.v.y -= m.hit_floor * 0.05
	var late := (_hangs.step(Vector3.ZERO, dt) as Vector3).limit_length(0.10)
	var p := _rides(chest, hips, pitch, late)
	if aim > 0.0:
		p = p.lerped(_aims(m, chest, hips, pitch), aim)
	if _spat < 0.7:
		var s := _spit.at(_spat)
		p.at += Quaternion(Vector3.RIGHT, pitch * 0.85) * Vector3(0, s.x * 0.5, s.x)
		p.gaze = Quaternion(Vector3.RIGHT, s.y) * p.gaze
		p.jaws = Vector2(p.jaws.x + s.z, p.jaws.y + s.z * 0.9)
		p.lay -= s.z * 0.5
	if _threw < 0.5:
		pinto.gone_quill = 6
	elif _threw > 1.4:
		pinto.gone_quill = -1
	if up > 0.0:
		p = p.lerped(_held(m), up)
		p.at += _arc(up)
	if _sent < SENDS + 0.22: # gathers himself on the arm, and is off
		var goes := smoothstep(0.30, SENDS, _sent) + maxf(0.0, _sent - SENDS) * 9.0
		p.at += Quaternion(Vector3.RIGHT, pitch * 0.5) * Vector3(0, 0.30 * sin(minf(goes, 1.4) * PI * 0.6) - 0.05 * smoothstep(0.0, 0.28, _sent), -1.15 * goes + 0.06 * smoothstep(0.0, 0.28, _sent))
		if goes > 0.0:
			var free := pinto.leaping(0.0, _clock).moved(Transform3D(Basis(p.turn.slerp(Quaternion.IDENTITY, minf(goes, 1.0))), p.at) * Transform3D(Basis.IDENTITY, -Pinto.MID))
			p = p.lerped(free, smoothstep(0.0, 0.5, goes))
	if _back < 0.22: # up onto the shoulder with a jump
		var k := 1.0 - smoothstep(0.0, 0.22, _back)
		p = p.moved(Transform3D(Basis.IDENTITY, Vector3(-0.10, -0.25 * k + 0.25 * sin(k * PI), -0.45) * k))
	if m.daze > 0.0:
		p.gaze = Quaternion.from_euler(Vector3(-0.3 + 0.2 * sin(_clock * 4.0), 0.3 * sin(_clock * 3.1), 0.3) * m.daze) * p.gaze
	if ending < 0:
		p.gaze = Quaternion(Vector3.RIGHT, -0.6 * smoothstep(0.0, 0.6, _end_t)) * p.gaze
	_pose = p
	pinto.apply(p, dt)


## On his shoulder: one arm behind his neck onto the far one, the other in front of him, a foot at each hip.
func _rides(chest: Transform3D, hips: Transform3D, pitch: float, late: Vector3) -> Pinto.Pose:
	var p := Pinto.Pose.new()
	var breath := sin(_clock * TAU * 0.27)
	var run: float = figure.mover.gait.going
	var beat: float = sin(TAU * 2.0 * figure.mover.gait.clock - 0.8) * run
	var body := chest.basis.get_rotation_quaternion()
	p.at = chest * _b(-0.315, 0.015 - 0.010 * run, 1.600 + 0.004 * breath + 0.012 * beat) + late * Vector3(0.5, 1, 0.8)
	p.turn = body * Quaternion(Vector3.UP, 0.28) * Quaternion(Vector3.RIGHT, 0.70 + 0.03 * beat + late.z * 1.2) * Quaternion(Vector3.BACK, late.x * 1.5)
	p.bend = Vector3(0, 0, -0.07 - 0.03 * breath)
	# the two of him do not look at the same thing for long
	var wander := (Vector3(sin(_clock * 0.53) * 0.10, sin(_clock * 0.37 + 1.0) * 0.38 + sin(_clock * 0.91) * 0.14, sin(_clock * 0.71) * 0.12)) * (1.0 - 0.75 * run)
	if _idle >= 0.0: # he is being stroked
		wander = wander.lerp(Vector3(0.10, -0.25, -0.30), smoothstep(0.4, 0.9, _idle) * (1.0 - smoothstep(2.8, 3.3, _idle)))
	p.gaze = Quaternion(Vector3.RIGHT, pitch * 0.9) * Quaternion.from_euler(wander + Vector3(0.05 * beat, 0, 0))
	p.jaws = Vector2(3.0 + 2.5 * breath + 5.0 * run, 1.5 + breath + 4.0 * run)
	p.lay = 34.0 + 2.5 * sin(_clock * 1.7) + 6.0 * run + 4.0 * beat + late.z * 60.0
	p.fan = 3.0
	p.paws[0] = [chest * _b(0.120, -0.065, 1.628), body * _b(0, -1, 0.25), body * pinto.hand(0, _b(0.50, 0.76, -0.42), _b(0.25, 0.32, 0.90)), Vector3(26, 30, 0)]
	p.paws[1] = [chest * _b(-0.250, 0.285, 1.385 + 0.006 * breath), body * _b(-1, 0.25, -0.7), body * pinto.hand(1, _b(0.62, 0.10, -0.72), _b(0.25, 0.92, 0.25)), Vector3(24, 26, 5)]
	_feet(p, hips, Vector3(-0.215, 1.165, 0.075), Vector3(0.020, 1.150, 0.170))
	return p


func _feet(p: Pinto.Pose, hips: Transform3D, left: Vector3, right: Vector3) -> void:
	var low := hips.basis.get_rotation_quaternion()
	p.feet[1] = [hips * left, low * _b(-1, 0.4, 0.1), low * pinto.foot(1, _b(0.24, 0.74, -0.60), _b(-0.80, 0.35, 0.45)), Vector3(34, 0, 0)]
	p.feet[0] = [hips * right, low * _b(-0.2, -1, 0.1), low * pinto.foot(0, _b(0.84, 0.42, -0.25), _b(0.35, -0.80, 0.40)), Vector3(34, 0, 0)]


## Crept forward, both front hands round his outstretched arm, the heads over it.
func _aims(m: Mover, _chest: Transform3D, hips: Transform3D, pitch: float) -> Pinto.Pose:
	var rig := m.rig
	var look := Quaternion(Vector3.RIGHT, pitch * 0.85)
	var p := Pinto.Pose.new()
	var breath := sin(_clock * TAU * 0.6)
	p.at = rig.at[3] + look * Vector3(-0.345, 0.150 + 0.004 * breath, -0.215)
	p.turn = look * Quaternion(Vector3.UP, 0.03) * Quaternion(Vector3.RIGHT, 0.62)
	p.bend = Vector3(-0.05, 0, 0)
	p.gaze = Quaternion(Vector3.RIGHT, pitch) * Quaternion.from_euler(Vector3(0, 0.03 * sin(_clock * 1.9), 0.05 * sin(_clock * 1.3)))
	p.jaws = Vector2(6 + 2 * breath, 5)
	p.lay = 6.0 + 3.0 * breath
	p.fan = 9.0
	var elbow: Vector3 = rig.at[m._arms[1][1]]
	var wrist: Vector3 = rig.at[m._hands[1]]
	p.paws[0] = [elbow.lerp(wrist, 0.22) + look * Vector3(0.075, 0.060, 0.02), look * _b(1, -0.2, -0.1), look * pinto.hand(0, _b(-0.40, 0.80, -0.40), _b(0.62, 0.45, 0.60)), Vector3(42, 48, 30)]
	p.paws[1] = [elbow.lerp(wrist, 0.62) + look * Vector3(-0.070, 0.055, 0.02), look * _b(-1, -0.2, -0.1), look * pinto.hand(1, _b(0.40, 0.80, -0.40), _b(-0.62, 0.45, 0.60)), Vector3(42, 48, 30)]
	_feet(p, hips, Vector3(-0.205, 1.180, 0.050), Vector3(0.0, 1.180, 0.180))
	return p


## Upside down over his head, his legs to the sky: his front hands hold on to the arms that hold him. They reach for
## the ground, stand on it a moment whatever the two of them do, and are off it with a kick.
func _held(m: Mover) -> Pinto.Pose:
	var rig := m.rig
	var p := Pinto.Pose.new()
	var reach := smoothstep(0.18, 0.36, _at) if _leaps == 1 else 1.0 if _leaps == 2 else 0.0
	var push := smoothstep(0.02, 0.09, _at) * (1.0 - smoothstep(0.16, 0.40, _at)) if _leaps == 2 else 0.0
	var stands := 1.0 - smoothstep(0.03, 0.10, _at) if _leaps == 2 else 0.0
	var kick := sin(_clock * 11.0) * 0.05 * (1.0 - reach)
	p.at = Vector3.ZERO
	p.lay = lerpf(58.0, 18.0, push)
	p.jaws = Vector2(20, 14)
	p.bend = Vector3(0.10 + 0.25 * push - 0.15 * stands, 0.08, 0)
	p.gaze = Quaternion(Vector3.RIGHT, 0.25)
	for i in 2:
		var side := 1.0 - 2.0 * i
		var in_ := Vector3(side * 0.13, 0.26 + kick * side, 0.10 + kick * side)
		var ready_ := Vector3(side * 0.13, 0.134, 0.22)
		var far := Vector3(side * 0.12, -0.06, 0.34 + 0.06 * side)
		p.feet[i] = [in_.lerp(ready_, reach).lerp(far, push) - Pinto.MID, Vector3(side * 0.4, 0, -1), Quaternion(Vector3.RIGHT, -0.7 * push), Vector3.ZERO]
		p.paws[i] = [Vector3.ZERO, Vector3(side, 0, 0.4), Quaternion.IDENTITY, Vector3(44, 50, 24)]
	var lies := Quaternion(Vector3.RIGHT, PI)
	p = p.moved(Transform3D(Basis(lies), rig.at[3] + Vector3(0, 0.52 + _gives(), -0.07)))
	var space := _turner.global_transform
	for i in 2:
		if _leaps == 1:
			_soles[i] = space * (p.feet[i][0] as Vector3)
		elif stands > 0.0:
			p.feet[i][0] = (p.feet[i][0] as Vector3).lerp(space.affine_inverse() * (_soles[i] as Vector3), stands)
		var elbow: Vector3 = rig.at[m._arms[i][1]]
		var wrist: Vector3 = rig.at[m._hands[i]]
		var side := 1.0 - 2.0 * i
		p.paws[i] = [elbow.lerp(wrist, 0.72) + Vector3(side * 0.045, 0.02, 0.06), Vector3(side, 0.2, 0.7), pinto.hand(i, Vector3(-side * 0.35, -0.8, -0.35), Vector3(side * 0.5, 0.1, 0.85)), Vector3(44, 50, 24)]
	return p


## Dead, Pinto falls beside him.
func _lies(dt: float) -> void:
	pinto.visible = not away and figure.visible
	if away or _fallen > 4.0 and _pose == null:
		return
	var rig := figure.mover.rig
	var k := smoothstep(0.08, 0.62, _fallen)
	var p := _rides(_moved(rig, "chest"), _moved(rig, "hips"), 0.0, Vector3.ZERO)
	var lies := pinto.dead().moved(Transform3D(Basis(Vector3.UP, 0.5), Vector3(-0.78, 0, 0.30)))
	p = p.lerped(lies, k)
	p.at.y += 0.22 * sin(k * PI) * (1.0 - k)
	pinto.apply(p, dt)


func _on_down() -> void:
	_spat = 9.0
	_threw = 9.0
	_sent = 9.0
	_idle = -1.0


func _on_back() -> void:
	pinto.there = 1.0
	_back = 9.0


# ---- the moves

func _learn() -> void:
	if _moves:
		return
	_spit = Keys.through([[0, 0, 0, 0], [0.085, 0.075, 0.34, 6], [0.125, 0.050, 0.26, 18], [0.165, -0.105, -0.12, 42], [0.24, -0.085, -0.08, 36], [0.42, -0.015, 0.0, 9], [0.65, 0, 0, 0]])
	_ways = Keys.table({ # over: radians, the height they turn about, how far they bank; legs: radians ahead of him, how long, toes pointed
		"over": [[0, 0, 1.0, 0], [0.05, 0.05, 1.0, 0], [0.12, 0.42, 1.02, 0.03], [0.20, 1.25, 1.10, 0.05], [0.30, 2.35, 1.22, 0.03], [0.36, 2.85, 1.26, 0], [0.40, 3.12, 1.27, 0], [0.46, 3.50, 1.27, 0]],
		"on": [[-0.06, 2.75, 1.27, 0], [0, 3.12, 1.27, 0], [0.06, 3.50, 1.30, 0], [0.14, 4.0, 1.25, -0.06], [0.24, 4.65, 1.14, -0.13], [0.36, 5.30, 1.05, -0.15], [0.48, 5.70, 1.0, -0.10], [0.62, 5.95, 1.0, -0.04], [0.78, 6.06, 1.0, 0], [0.90, 6.10, 1.0, 0]],
		"overR": [[0, 0.10, 0.96, 0.1], [0.06, -0.35, 0.86, 0.6], [0.13, -0.70, 0.90, 0.9], [0.22, -0.50, 0.97, 1.1], [0.31, -0.15, 0.985, 1.1], [0.40, -0.14, 0.985, 1.15]],
		"overL": [[0, 0.10, 0.96, 0], [0.06, 0.20, 0.90, -0.2], [0.13, 0.35, 0.985, 0.7], [0.22, 1.15, 0.93, 1.0], [0.31, 0.62, 0.93, 1.1], [0.40, 0.02, 0.97, 1.1]],
		"onR": [[0, -0.14, 0.985, 1.15], [0.06, -0.42, 0.96, 1.1], [0.15, -0.05, 0.70, 0.8], [0.25, 0.90, 0.50, 0.6], [0.36, 1.22, 0.46, 0.4], [0.48, 1.12, 0.56, 0.2], [0.60, 0.92, 0.80, -0.1], [0.70, 0.66, 0.92, -0.2], [0.78, 0.30, 0.90, -0.1]],
		"onL": [[0, 0.02, 0.97, 1.1], [0.06, -0.30, 0.96, 1.1], [0.14, 0.10, 0.66, 0.8], [0.23, 1.10, 0.48, 0.5], [0.33, 1.42, 0.47, 0.3], [0.44, 1.40, 0.74, 0], [0.55, 1.20, 0.96, -0.25], [0.68, 0.90, 0.98, -0.25], [0.78, 0.46, 0.96, -0.15]],
		"arm": [[0.20, 0.30, 0.42, -0.08], [0.32, 0.55, 0.30, -0.10], [0.46, 0.68, 0.06, -0.12], [0.62, 0.60, -0.06, -0.32], [0.78, 0.40, -0.22, -0.50], [0.88, 0.44, -0.52, -0.10], [1.00, 0.46, -0.48, 0.38], [1.14, 0.42, -0.55, 0.20], [1.33, 0.34, -0.58, -0.02]]})
	_moves = {
		"over": Keys.table({
			M.TW: [[0, 0, 0, 0], [0.05, -0.34, 0, 0], [0.13, 0.26, 0.10, 0], [0.23, -0.30, 0.06, 0], [0.33, 0.10, 0, 0], [0.40, 0.30, 0, 0]],
			M.HT: [[0, 0, 0, 0], [0.05, -0.22, 0, 0], [0.13, 0.08, -0.12, 0], [0.23, -0.35, -0.06, 0], [0.40, -0.10, 0, 0]],
			M.HIP: [[0, 0, 0, 0], [0.05, 0, -0.17, 0.05], [0.12, 0, 0.05, -0.04], [0.25, 0, 0, 0.03], [0.40, 0, 0.02, 0]],
			M.HD: [[0, 0, 0, 0], [0.05, -0.10, 0, 0], [0.15, 0.10, 0, 0], [0.28, 0.25, 0, 0], [0.40, 0.62, 0, 0]]}),
		"on": Keys.table({
			M.TW: [[0, 0.30, 0, 0], [0.06, 0.46, 0, 0], [0.16, -0.10, -0.12, 0.10], [0.28, -0.62, -0.14, 0.12], [0.42, -0.50, -0.05, 0.06], [0.58, -0.22, 0, 0], [0.78, -0.16, 0.10, 0]],
			M.HT: [[0, -0.10, 0, 0], [0.06, -0.30, 0, 0], [0.18, 0.15, 0, 0], [0.30, 0.35, 0, 0], [0.50, 0.30, 0, 0], [0.78, 0.20, 0, 0]],
			M.HIP: [[0, 0, 0.02, 0], [0.05, 0, -0.04, 0], [0.25, 0, 0.04, 0], [0.60, 0, 0, 0], [0.78, 0, -0.20, 0.04]],
			M.HD: [[0, 0.62, 0, 0], [0.10, 0.45, 0, 0], [0.26, -0.30, 0, 0], [0.45, -0.10, 0, 0], [0.62, 0.05, 0, 0], [0.78, -0.22, 0, 0]]}),
		"down": Keys.table({
			M.TW: [[0, -0.16, 0.10, 0], [0.08, -0.52, 0.12, 0], [0.20, -0.46, 0.06, 0], [0.50, 0, 0, 0]],
			M.HT: [[0, 0.20, 0, 0], [0.10, -0.10, 0, 0], [0.50, 0, 0, 0]],
			M.HIP: [[0, 0, -0.20, 0.04], [0.08, 0, -0.28, 0.05], [0.20, 0, -0.18, 0.0], [0.55, 0, 0, 0]],
			M.HD: [[0, -0.22, 0, 0], [0.10, 0.20, 0, 0], [0.50, 0, 0, 0]]}),
		# takes the quill back past his ear and throws it overhand, his long arm and all of his back behind it
		"throw": Keys.table({
			M.WT: [[0, 0, 0, 0], [0.05, 0.95, 0, 0], [0.09, 1, 0, 0], [0.32, 1, 0, 0], [0.62, 0, 0, 0]],
			M.HR: [[0, 0.34, -0.40, 0.02], [0.05, 0.46, 0.02, 0.18], [0.09, 0.40, 0.18, 0.16], [0.15, 0.20, 0.16, -0.50], [0.20, 0.0, -0.16, -0.64], [0.30, -0.14, -0.42, -0.42], [0.44, 0.10, -0.55, -0.24], [0.62, 0.32, -0.60, -0.06]],
			M.TW: [[0, 0, 0, 0], [0.09, 0.12, -0.48, 0.06], [0.15, -0.14, 0.22, 0], [0.24, -0.30, 0.46, -0.04], [0.40, -0.14, 0.22, 0], [0.62, 0, 0, 0]],
			M.HIP: [[0, 0, 0, 0], [0.08, 0, 0.0, 0.05], [0.20, 0, -0.06, -0.09], [0.62, 0, 0, 0]],
			M.HD: [[0, 0, 0, 0], [0.08, 0.04, 0.26, 0], [0.22, 0.12, -0.20, 0.06], [0.62, 0, 0, 0]]}),
		# shows him where, and leaves his arm there while he goes
		"send": Keys.table({
			M.WT: [[0, 0, 0, 0], [0.14, 0.9, 0, 0], [0.24, 1, 0, 0], [0.80, 1, 0, 0], [1.10, 0, 0, 0]],
			M.HR: [[0, 0.34, -0.50, -0.02], [0.18, 0.10, -0.12, -0.24], [0.34, 0.20, 0.03, -0.66], [0.80, 0.21, 0.02, -0.66], [1.10, 0.34, -0.55, -0.10]],
			M.TW: [[0, 0, 0, 0], [0.20, 0.06, 0.10, 0], [0.38, -0.12, 0.34, 0], [0.80, -0.08, 0.30, 0], [1.10, 0, 0, 0]],
			M.HIP: [[0, 0, 0, 0], [0.24, 0, -0.05, 0.03], [0.46, 0, -0.03, -0.09], [1.10, 0, 0, 0]],
			M.HD: [[0, 0, 0, 0], [0.38, 0.06, -0.10, 0], [1.10, 0, 0, 0]]}),
		# strokes the nearer head with the backs of his fingers
		"idle": Keys.table({
			M.WT: [[0, 0, 0, 0], [0.65, 1, 0, 0], [2.8, 1, 0, 0], [3.6, 0, 0, 0]],
			M.HR: [[0, 0.34, -0.50, -0.02], [0.8, 0.02, 0.05, -0.36], [1.3, -0.02, 0.13, -0.30], [1.75, 0.00, 0.05, -0.36], [2.3, -0.03, 0.13, -0.30], [2.75, 0.01, 0.03, -0.37], [3.6, 0.34, -0.50, -0.02]],
			M.TW: [[0, 0, 0, 0], [0.8, -0.03, 0.12, 0], [2.8, -0.03, 0.12, 0], [3.6, 0, 0, 0]],
			M.HD: [[0, 0, 0, 0], [0.7, 0.02, 0.42, 0.12], [2.6, 0.04, 0.46, 0.14], [3.3, 0, -0.08, 0], [3.6, 0, 0, 0]]}),
	}
	var f := Figure.make("mender") # its hands as they are modelled
	f.player = player
	add_child(f)
	var rig: RefCounted = f.mover.rig
	var says := {
		"throw": [[0, Vector3(0.10, -0.60, -0.80), Vector3(-0.60, 0.70, -0.30)], [0.05, Vector3(0.30, 0.80, 0.10), Vector3(-0.70, 0.10, 0.60)], [0.09, Vector3(0.10, 0.90, 0.40), Vector3(-0.95, 0.10, 0.20)], [0.15, Vector3(-0.05, 0.50, -0.86), Vector3(-0.98, 0.10, 0.10)], [0.20, Vector3(-0.20, -0.40, -0.90), Vector3(-0.90, 0.36, 0.10)], [0.30, Vector3(-0.40, -0.85, -0.30), Vector3(-0.60, 0.40, -0.60)], [0.62, Vector3(0.05, -0.95, -0.30), Vector3(-0.30, 0.10, -0.95)]],
		"send": [[0, Vector3(0.05, -0.95, -0.30), Vector3(-0.30, 0.10, -0.95)], [0.18, Vector3(-0.40, 0.40, -0.80), Vector3(-0.50, 0.80, 0.10)], [0.34, Vector3(-0.05, 0.08, -1.0), Vector3(-0.85, 0.50, 0.0)], [0.80, Vector3(-0.05, 0.04, -1.0), Vector3(-0.85, 0.50, 0.0)], [1.10, Vector3(0.05, -0.95, -0.30), Vector3(-0.30, 0.10, -0.95)]],
		"arm": [[0.20, Vector3(0.1, 1, 0), Vector3(0, 0, -1)], [0.32, Vector3(0.7, 0.7, -0.1), Vector3(0.2, -0.2, 1)], [0.46, Vector3(1, 0.1, -0.2), Vector3(0.2, 0, 1)], [0.62, Vector3(0.8, -0.1, -0.6), Vector3(0.6, 0, 0.8)], [0.78, Vector3(0.2, -0.3, -1), Vector3(0.9, -0.3, 0.2)], [0.88, Vector3(0.3, -1, -0.1), Vector3(0.3, 0, 1)], [1.00, Vector3(0.3, -0.7, 0.7), Vector3(0.2, 0.6, 0.7)], [1.33, Vector3(0.05, -0.95, -0.30), Vector3(-0.30, 0.10, -0.95)]],
		"idle": [[0, Vector3(0.05, -0.95, -0.30), Vector3(-0.30, 0.10, -0.95)], [0.8, Vector3(-0.85, 0.35, 0.20), Vector3(0.20, 0.80, 0.40)], [1.3, Vector3(-0.80, 0.50, 0.30), Vector3(0.30, 0.70, 0.50)], [1.75, Vector3(-0.85, 0.30, 0.20), Vector3(0.20, 0.80, 0.40)], [2.3, Vector3(-0.80, 0.50, 0.30), Vector3(0.30, 0.70, 0.50)], [2.75, Vector3(-0.85, 0.25, 0.10), Vector3(0.20, 0.85, 0.30)], [3.6, Vector3(0.05, -0.95, -0.30), Vector3(-0.30, 0.10, -0.95)]],
	}
	for move: String in says:
		_hands[move] = Turns.through(rig, 0, says[move])
	f.free()


## His knees go, and he sinks over backwards; the hat stays on.
static func _falls() -> Dictionary:
	if _fall:
		return _fall
	_fall = Keys.table({
		"place": [[0, 0, 0, 0], [0.14, 0, -0.04, 0.03], [0.45, 0, -0.38, 0.14], [0.75, 0.05, -0.66, 0.34], [1.05, 0.06, -0.78, 0.44]],
		"hips": [[0, 0, 0, 0], [0.16, -8, 0, -3], [0.45, 10, 0, -6], [0.75, 52, -8, -8], [1.05, 82, -10, -8]],
		"spine": [[0, -4, 0, 0], [0.16, -12, 0, 0], [0.5, 8, 0, -4], [0.85, 8, 0, -4], [1.1, 2, 0, -4]],
		"chest": [[0, 0, 0, 0], [0.16, -10, 0, 0], [0.5, 8, 0, 3], [0.85, 4, 0, 6], [1.1, 0, 0, 6]],
		"neck": [[0, 0, 0, 0], [0.16, 14, 0, -6], [0.55, -10, 0, -8], [0.95, 0, 0, -8], [1.2, -12, 0, -8]],
		"head": [[0, 0, 0, 0], [0.16, 12, 0, -6], [0.55, -14, 0, -8], [0.95, -10, -8, -8], [1.3, -18, -14, -8]],
		"thighR": [[0, 0, 0, 0], [0.45, 62, 0, 6], [0.75, 50, 0, 10], [1.05, 26, 0, 12]],
		"shinR": [[0, 0, 0, 0], [0.45, -96, 0, 0], [0.75, -72, 0, 0], [1.05, -44, 0, 0]],
		"thighL": [[0, 0, 0, 0], [0.45, 48, 0, -8], [0.75, 60, 0, -10], [1.05, 10, 0, -12]],
		"shinL": [[0, 0, 0, 0], [0.45, -88, 0, 0], [0.75, -76, 0, 0], [1.05, -18, 0, 0]],
		"footR": [[0, 0, 0, 0], [0.7, -16, 0, 0], [1.05, -28, 0, 0]],
		"footL": [[0, 0, 0, 0], [0.7, -16, 0, 0], [1.05, -28, 0, 0]],
		"upperarmR": [[0, 10, 0, 20], [0.16, 44, 0, 46], [0.45, 26, 0, 42], [0.8, 4, 0, 60], [1.1, 0, 0, 72]],
		"forearmR": [[0, 16, 0, 0], [0.16, 40, 0, 0], [0.6, 26, 0, 0], [1.1, 18, 0, 0]],
		"upperarmL": [[0, 10, 0, -20], [0.16, 44, 0, -46], [0.45, 26, 0, -30], [0.8, 4, 0, -36], [1.1, 0, 0, -44]],
		"forearmL": [[0, 16, 0, 0], [0.16, 40, 0, 0], [0.6, 30, 0, 0], [1.1, 30, 0, 0]],
	})
	return _fall
