extends "res://motion/actor.gd"
## Lejen's body: the modelled figure for others, his three arms in his own view (heroes/lejen_own.gd).
## He looks as if nothing were the matter, both hands where they can be seen; the third arm, from under the right one, does
## the work. heroes/lejen_look.gd owns this. How he moves: MOTION.md

const M := Mover
const State := preload("res://abilities/lejen_state.gd")
const Own := preload("res://heroes/lejen_own.gd")
const Grips := preload("res://heroes/lejen_grips.gd")
const Turns := preload("res://motion/turns.gd")
const Rig := preload("res://motion/rig.gd")

const HAND := 0.94 # his hands from outside are this much smaller than the ones he sees
const LOADING := Own.LOADING

# where the pistol is, from the base of his neck (right, up, back), and how it is turned
const READY := [Vector3(0.215, -0.235, -0.530), Vector3(0.0, 0.0, 0.0)]
const CARRIED := [Vector3(0.315, -0.445, -0.300), Vector3(-0.30, 0.10, -0.10)]
const EMPTIED := [Vector3(0.205, -0.420, -0.430), Vector3(0.0, 0.0, 0.10)] # from the hip
const LOADED := [Vector3(0.190, -0.290, -0.450), Vector3(0.22, 0.10, 0.30)]
const WALKED := [Vector3(0.400, -0.165, -0.500), Vector3(0.0, 0.0, -0.10)] # in the walk, held well out from him: the arm is there to be seen, also from behind
const EYE := Vector3(0.0385, 0.122, -0.078) # on the head bone, as modelled: just before the right one
const MIDDLE := [Vector3(0.060, -0.330, -0.560), Vector3(0.0, 0.0, 0.0)] # in All hands
const BESIDE := [Vector3(0.300, -0.170, -0.520), Vector3(0.0, 0.04, -0.12)] # and the right one's

static var _moves := {}
static var _hands := {} # move -> how his right and his left hand are turned
static var _fall := {}

var third: Figure ## the third arm in his own view
var own: Own

var _gun: Node3D
var _guns: Array[Node3D] = []
var _wheels: Array[Node3D] = []
var _arm3 := []
var _grip3 := {}
var _bits := 0
var _reload := 0.0 # seconds into it, 0 none
var _shot := 9.0
var _burst := 0.0
var _raise := 1.0
var _all := 0.0
var _drawing := -1.0
var _putting := 0.0
var _walk := 0.0
var _hip := 0.0
var _load := 0.0
var _folded := 0.0
var _still := 0.0
var _idle := -1.0
var _spin := 0.0
var _spin_to := 0.0
var _fed := 0
var _arms := [[], []] # [where, elbow, how turned, how much] for each hand this frame
var _pistol := Transform3D() # where the third hand's is, in the figure's axes


func _ready() -> void:
	_learn()
	_make("lejen")
	if _own:
		third = Figure.make("lejen_third", true)
		third.player = player
		player.head.add_child(third)
		own = Own.new(figure, third, player)
	else:
		_gun = figure.hold("res://art/lejen_gun.glb")
		_wheels.append(Own.wheel(_gun))
		var m := figure.mover
		for i in 2:
			var bone := "handR" if i == 0 else "handL"
			var one: Node3D = load(Figure.worn("res://art/lejen_gun.glb", player)).instantiate()
			figure.mark(bone).add_child(one)
			one.transform = Own.in_hand(m.rig, bone, Grips.hold(i), HAND)
			one.visible = false
			for mi: MeshInstance3D in one.find_children("*", "MeshInstance3D", true, false):
				mi.set_instance_shader_parameter("figure", 1.0)
			_guns.append(one)
			_wheels.append(Own.wheel(one))
		m.open_hand(0)
		m.open_hand(1)
		m.fist(0, 66, 70, 26, 34)
		m.fist(1, 66, 70, 26, 34)
		var ready_: Array[Quaternion] = m.rig.learn(figure.clip("ready"))
		for bone: String in ["fingers3", "tips3", "thumb3"]:
			_grip3[m.rig.id[bone]] = ready_[m.rig.id[bone]]
		_grip3[m.rig.id["weapon"]] = Grips.hold(2).basis.get_rotation_quaternion().inverse()
		_arm3 = m.rig.joint("upperarm3", "forearm3", "hand3")
		m.hang = _hang
		m.carry = _carry
		m.links.add(m.rig, "ponF", Vector3(0, -0.38, -0.04), 1.9, 0.6, 2.4, 2.4, 0.9)
		m.links.add(m.rig, "ponB", Vector3(0, -0.46, 0.05), 1.25, 0.6, 2.2, 1.8, 1.1, 0.10)
	set_rim(Desiri.FRIEND)
	player.shot.connect(_on_shot)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(third) and not third.is_queued_for_deletion():
		third.queue_free()


func set_rim(rim: Color) -> void:
	super(rim)
	if third:
		third.set_rim(rim)
		own.set_rim(rim)
	for g in _guns:
		Figure.rim_thing("lejen", g, rim)


func _on_hurt(damage: int) -> void:
	var was := _nudge
	super(damage)
	if _own and _alive:
		var hard := clampf(damage / 65.0, 0.12, 1.3) * (0.3 if _clock - was < 0.18 else 1.0)
		third.hands.kick(Vector3(0.2, -0.5, 0.4) * hard, Vector3(1.4, 1.2, -1.6) * hard)


## He is about to be seen again after a while in which nobody posed him.
func wake() -> void:
	figure.global_transform = player.view.global_transform
	figure.mover.reset()
	_shot = 9.0


func _on_shot(_from: Vector3, _to: Vector3) -> void:
	_shot = 0.0
	_spin_to += Grips.SIXTH
	if own:
		own.shoot()
	elif _alive:
		var hard := 0.6 if _hip > 0.5 else 1.6 if _all > 0.5 else 1.0
		figure.mover.shove(Vector3(4.6, -2.2, 0) * hard, 0.26 * hard)


# ---- where things are, in the world

func muzzle() -> Vector3:
	return own.muzzle() if own else _gun.global_transform * Grips.MUZZLE


## Every barrel that fires: the third hand's, and in All hands the right one's and the left one's.
func muzzles() -> Array[Vector3]:
	if own:
		return own.muzzles()
	var out: Array[Vector3] = [muzzle()]
	for g in _guns:
		if g.visible:
			out.append(g.global_transform * Grips.MUZZLE)
	return out


## Where his two eyes are, right and left, and the way his face looks.
func eyes() -> Array[Vector3]:
	return eyes_of(figure)


static func eyes_of(f: Figure) -> Array[Vector3]:
	var t := f.mark("head").global_transform
	return [t * EYE, t * (EYE * Vector3(-1, 1, 1)), -t.basis.z.normalized()]


## His own arms stay before the eye while it goes out of his head and comes back: `eye` is where it is from there.
func keep_before(eye: Transform3D) -> void:
	for f: Figure in [figure, third]:
		f.transform = eye * (f.hands.base as Transform3D)


# ---- every frame

func show_act(slot: int, phase: int, t: float, dt: float) -> void:
	_follow_act(slot, phase, t, dt, {})
	_shot += dt
	_bits = State.bits_of(player)
	_reload = _reload + dt if player.is_reloading() else 0.0
	var alive := _live(dt, _falls())
	if third:
		third.visible = figure.visible
	if not alive:
		_drawing = -1.0
		_reload = 0.0
		for g in _guns:
			g.visible = false
		if _own:
			own.fall(dt, clampf(_fallen * 2.0, 0.0, 1.0))
		return
	if _own:
		own.show(slot, phase, t, _bits, clampf(_reload / _loads_for(), 0.0, 1.0), dt)
	else:
		_seen(slot, phase, t, dt)


## Seconds a whole loading takes with what he has bought: only his own machine knows.
func _loads_for() -> float:
	var hero: RefCounted = player.get("hero")
	var plain: float = hero.gun.reload_ticks / 60.0 if hero and hero.gun else LOADING
	var kit: Variant = player.get("kit")
	if kit != null and kit.hero != null and kit.get("mods") != null:
		return kit.mods.reload(hero.gun) / (1.0 + kit.quick) / 60.0
	return plain


func _seen(slot: int, phase: int, t: float, dt: float) -> void:
	_suffer(dt)
	var m := figure.mover
	var c := m.c
	c.fill(Vector3.ZERO)
	_arms = [[], []]
	var emptying := slot == Kit.ALT and phase in [W, A]
	_burst = _burst + dt if emptying else 0.0
	_hip = move_toward(_hip, float(emptying), dt / (0.12 if emptying else 0.25))
	_walk = move_toward(_walk, float(_bits & State.WALKS != 0), dt / 0.35)
	var share := clampf(_reload / _loads_for(), 0.0, 1.0) # of a loading
	_load = move_toward(_load, float(_reload > 0.0 and share < 0.90), dt / 0.14)
	_draws(slot == Kit.ULTIMATE and phase == W, _bits & State.HANDS != 0, t, dt)
	# the pistol: up when there is something to shoot at, otherwise carried low
	var busy := _shot < 2.2 or _load > 0.0 or _hip > 0.0 or _drawing >= 0.0 or _walk > 0.0
	var up: bool = busy or m.gait.going < 0.45 and _clock - _nudge < 4.0 or player.head.rotation.x > 0.35
	_raise = move_toward(_raise, float(up), dt * (8.0 if up else 2.2))
	_still = _still + dt if _calm() and not busy else 0.0
	_folded = move_toward(_folded, float(_still > 1.2 and ending == 0), dt / (0.55 if _still > 0.0 else 0.18))
	_idle = _fidget(dt, _still > 1.2 and ending == 0, 2.9)
	_third_goal(c)
	_body(c, dt)
	_others(c, share, dt)
	if ending != 0:
		_end_pose(c, smoothstep(0.0, 0.8, _end_t))
	_turn_wheels(share, dt)
	m.step(player.head.rotation.x * (1.0 - 0.5 * _folded), dt)


func _draws(winding: bool, has: bool, t: float, dt: float) -> void:
	if winding:
		_drawing = maxf(t, 0.0)
		_putting = 0.0
	elif has:
		_drawing = maxf(_drawing + dt, Own.DRAWS)
		_putting = 0.0
	elif _drawing >= 0.0:
		_putting += dt
		if _putting > Own.PUTS_UP:
			_drawing = -1.0
	_all = move_toward(_all, float(_drawing > 0.10 and _putting <= 0.0), dt / 0.34)
	for g in _guns:
		g.visible = _drawing > 0.17 and _putting < Own.PUTS_UP - 0.08


static func _mix(a: Array, b: Array, k: float) -> Array:
	return [(a[0] as Vector3).lerp(b[0], k), (a[1] as Vector3).lerp(b[1], k)]


static func _smooth(k: float) -> float:
	return smoothstep(0.0, 1.0, k)


## Where the pistol should be, into c[GP] and c[GR]: the mover blends them. c[WT].z: how far it goes with his eyes.
func _third_goal(c: PackedVector3Array) -> void:
	var at := _mix(CARRIED, READY, _smooth(_raise))
	at = _mix(at, WALKED, _smooth(_walk))
	at = _mix(at, LOADED, _smooth(_load))
	at = _mix(at, EMPTIED, _smooth(_hip))
	at = _mix(at, MIDDLE, _smooth(_all))
	var hard := 0.45 if _hip > 0.5 else 1.0
	var k := exp(-8.0 * _shot) * cos(9.0 * _shot) * smoothstep(-0.012, 0.035, _shot) * hard if _shot < 1.0 else 0.0
	c[M.GP] += (at[0] as Vector3) + Vector3(0.0, 0.075, 0.055) * k
	c[M.GR] += (at[1] as Vector3) + Vector3(0.62, 0.05, -0.06) * k
	c[M.WT].z = maxf(_smooth(_raise), 0.35)


func _body(c: PackedVector3Array, _dt: float) -> void:
	var up := _smooth(_raise) * (1.0 - _smooth(_all))
	# side on behind the pistol; square behind three
	c[M.HT] += Vector3(0, 0.12, 0) * up
	c[M.TW] += Vector3(0.0, 0.20, 0.0) * up
	var hip := _smooth(_hip)
	c[M.HIP] += Vector3(0.0, -0.075, 0.02) * hip
	c[M.TW] += Vector3(-0.12, 0.14, 0.0) * hip
	c[M.HD] += Vector3(-0.05, 0.0, 0.05) * hip
	var all := _smooth(_all)
	c[M.HIP] += Vector3(0.0, -0.055, 0.02) * all
	c[M.TW] += Vector3(-0.07, 0.0, 0.0) * all
	# in the walk he looks out from under the brim and nothing of him hurries
	var walk := _smooth(_walk)
	c[M.HD] += Vector3(-0.16, 0.0, 0.0) * walk
	c[M.TW] += Vector3(0.05, 0.0, 0.0) * walk
	if _load > 0.0:
		c[M.HD] += Vector3(-0.22, -0.10, 0.04) * _smooth(_load)
	var folded := _smooth(_folded)
	c[M.TW] += Vector3(0.05, 0.0, 0.0) * folded
	c[M.HIP] += Vector3(0.030, -0.006, 0.0) * folded # on one leg
	c[M.TW].z += -0.05 * folded
	if _idle >= 0.0:
		_play(c, _moves.tip, _idle)


## What the two ordinary ones do.
func _others(c: PackedVector3Array, share: float, _dt: float) -> void:
	var rig := figure.mover.rig
	c[M.FI] = Vector3(0.22, 0.22, 0)
	var walk := _smooth(_walk)
	if walk > 0.0: # open, a little away from him, still
		for i in 2:
			var side := 1.0 - 2.0 * i
			_arms[i].append([Vector3(side * 0.375, -0.560, -0.130), Vector3(side, -0.2, 0.7), Grips.turned(i, Vector3(side * 0.16, -0.95, -0.24), Vector3(side * 0.90, 0.20, 0.30)), walk * 0.85])
			c[M.FI][i] = lerpf(c[M.FI][i], 0.06, walk)
	var g := figure.mover.gait.going
	if g > 0.0: # running, the right one keeps wide of the third, which has the pistol where it would swing
		var swing := -cos(TAU * figure.mover.gait.clock)
		_arms[0].append([Vector3(0.400, -0.500 + 0.050 * absf(swing), -0.060 - 0.150 * swing), Vector3(1, -0.3, 0.9), Grips.turned(0, Vector3(-0.10, -0.42 - 0.2 * swing, -0.90), Vector3(0.95, 0.15, 0.05)), 0.80 * g * (1.0 - walk)])
	if _folded > 0.0:
		var k := _smooth(_folded)
		var out := Vector3(0, 0.02, -0.13) * sin(k * PI)
		_arms[0].append([Vector3(-0.080, -0.262, -0.300) + out, Vector3(1, -0.7, -0.3), rig.turned(0, Vector3(-0.86, 0.10, 0.12), Vector3(-0.05, -1, 0.10)), k])
		_arms[1].append([Vector3(0.075, -0.305, -0.245) + out, Vector3(-1, -0.7, -0.3), rig.turned(1, Vector3(0.86, 0.12, 0.10), Vector3(-0.05, -1, 0.10)), k])
	if _idle >= 0.0: # two fingers to the brim
		_arms[0].append([c[M.HR], Vector3(1, -0.55, 0.2), _hands.tip.at(_idle), clampf(c[M.WT].x, 0.0, 1.0)])
		c[M.FI].x = 0.45
	if _load > 0.0:
		_loads(c, share * LOADING, _smooth(_load))
	if _hip > 0.0:
		var back := 1.0 - smoothstep(0.02, 0.125, _shot)
		var lift := sin(smoothstep(0.02, 0.125, _shot) * PI) * 0.03
		var turn := Grips.turned(1, Vector3(0.93, -0.12, -0.34 + 0.3 * back), Vector3(0.10, 0.96, 0.26))
		_arms[1].append([Transform3D(Basis(turn), Vector3(-0.088, 0.142 + lift, -0.006 + 0.075 * back)), Vector3(-1, -0.1, 0.5), null, _smooth(_hip)])
		c[M.FI].y = lerpf(c[M.FI].y, 0.08, _hip)
	if _drawing >= 0.0:
		_with_guns(c)


func _loads(c: PackedVector3Array, t: float, k: float) -> void:
	var palm := Vector3(0.045, -0.455, -0.370)
	_arms[0].append([palm, Vector3(1, -0.7, 0.4), Grips.turned(0, Vector3(-0.80, 0.10, -0.60), Vector3(-0.10, -0.96, -0.2)), k])
	var near := 0.0
	for n in 3:
		near = maxf(near, smoothstep(Own.TAKES[n], Own.FEEDS[n] - 0.02, t) * (1.0 - smoothstep(Own.FEEDS[n] + 0.05, (Own.TAKES[n + 1] if n < 2 else 1.3) - 0.02, t)))
	var turn: Quaternion = Own._at_gate()
	_arms[1].append([palm + Vector3(-0.115, 0.055, -0.01), Vector3(-1, -0.7, 0.3), Grips.turned(1, Vector3(0.72, -0.30, -0.62), Vector3(-0.42, 0.72, -0.55)), k])
	_arms[1].append([Transform3D(Basis(turn), Grips.GATE - turn * Grips.pinched(1) * HAND), Vector3(-1, -0.7, 0.3), null, k * near])
	c[M.FI] = c[M.FI].lerp(Vector3(0.30, 0.62, 0), k)


## Down behind him for them, up, and over into the line.
func _with_guns(c: PackedVector3Array) -> void:
	for i in 2:
		var side := 1.0 - 2.0 * i
		var t := _drawing - 0.03 * i
		var from := smoothstep(0.0, 0.14, t) # hands on them
		var up := smoothstep(0.18, 0.50, t)
		var flat := smoothstep(0.30, 0.58, t)
		if _putting > 0.0:
			from = 1.0 - smoothstep(0.26, Own.PUTS_UP, _putting)
			up = 1.0 - smoothstep(0.02, 0.32, _putting)
			flat = 1.0 - smoothstep(0.0, 0.30, _putting)
		var place := Vector3(0.250, -0.560, 0.060).lerp(BESIDE[0], up) + Vector3(0.10, 0.0, 0.0) * sin(up * PI)
		var turn: Vector3 = (BESIDE[1] as Vector3) + Vector3(-1.10, 0.0, 0.0) * (1.0 - up) + Vector3(0.55, 0, 0) * up * (1.0 - flat)
		var hard := exp(-8.0 * _shot) * cos(9.0 * _shot) * smoothstep(-0.012, 0.035, _shot) if _shot < 1.0 and flat > 0.9 else 0.0
		place += Vector3(0, 0.06, 0.05) * hard
		turn += Vector3(0.55, 0, 0) * hard
		if i == 1:
			place.x = -place.x
			turn = Vector3(turn.x, -turn.y, -turn.z)
		var gun := Rig.euler(turn)
		var grip := Grips.hold(i)
		_arms[i].append([place + gun * grip.origin * HAND, Vector3(side, -0.75, 0.35), gun * grip.basis.get_rotation_quaternion(), from])
		c[M.FI][i] = lerpf(c[M.FI][i], 1.0, from)




# ---- called by the mover: before the body is worked out, and once it stands

## The third hand is always shut round its pistol; a knee that comes forward takes the poncho along.
func _hang(m: Mover) -> void:
	var rig := m.rig
	for bone: int in _grip3:
		rig.turn[bone] = _grip3[bone]
	rig.turn[_arm3[0]] = Quaternion.IDENTITY
	rig.turn[_arm3[1]] = Quaternion.IDENTITY
	rig.turn[_arm3[2]] = Quaternion.IDENTITY
	var into := rig.bent[0].inverse()
	var front := 0.0
	var back := 0.0
	for s: String in ["R", "L"]: # as the legs were in the frame before
		var knee: Vector3 = into * (rig.at[rig.id["shin" + s]] - rig.at[rig.id["thigh" + s]])
		var by := atan2(-knee.z, -knee.y)
		front = maxf(front, by)
		back = maxf(back, -by)
	var over := rig.turn[1].inverse()
	rig.turn[rig.id["ponF"]] = (over * Quaternion(Vector3.RIGHT, minf(front * 0.66, 0.70))).normalized()
	rig.turn[rig.id["ponB"]] = Quaternion(Vector3.RIGHT, -back * 0.45)


func _carry(m: Mover, pitch: float) -> void:
	var rig := m.rig
	var neck: Vector3 = rig.at[3]
	var c := m.c
	var g := m.gait.going
	var ph := TAU * m.gait.clock
	# the pistol, and the third arm to it
	var look := Quaternion(Vector3.RIGHT, pitch * c[M.WT].z)
	var jog := Vector3(sin(ph) * 0.010, -absf(sin(ph)) * 0.014, cos(ph) * 0.014) * g
	var shaken := m._unsteady
	var turn := (look * Rig.euler(c[M.GR] + Vector3(sin(ph * 2.0) * 0.03, sin(ph) * 0.03, 0) * g + shaken)).normalized()
	_pistol = Transform3D(Basis(turn), neck + look * c[M.GP] + jog + Vector3(shaken.y * -0.12, shaken.x * 0.2, 0))
	var grip := Grips.hold(2)
	var wrist: Vector3 = _pistol * grip.origin
	var root: int = _arm3[0]
	var short: float = (wrist - rig.at[root]).length() - (_arm3[3] + _arm3[4]) * 0.96
	if short > 0.0: # it comes out of him a little further
		rig.at[root] += (wrist - rig.at[root]).normalized() * minf(short, 0.05)
	rig.limb(_arm3, wrist, Vector3(0.85, -0.75, 0.30))
	rig.bent[_arm3[2]] = (turn * grip.basis.get_rotation_quaternion()).normalized()
	rig.wring(_arm3[1], _arm3[2], 0.5)
	rig.below(_arm3[2])
	# and the others
	var eyes := Quaternion(Vector3.RIGHT, pitch * 0.92)
	for i in 2:
		for its: Array in _arms[i]:
			if its[3] <= 0.001:
				continue
			if its[0] is Transform3D: # on the pistol
				var on := _pistol * (its[0] as Transform3D)
				_bend(m, i, on.origin, its[1], on.basis.get_rotation_quaternion(), its[3])
			else:
				_bend(m, i, neck + eyes * (its[0] as Vector3), its[1], eyes * (its[2] as Quaternion), its[3])


func _bend(m: Mover, i: int, goal: Vector3, pole: Vector3, turned: Quaternion, k: float) -> void:
	var hand: int = m._hands[i]
	m._reach(i, m.rig.at[hand].lerp(goal, k), pole, m.rig.bent[hand].slerp(turned, k))
	m.rig.wring(m._arms[i][1], hand, 0.5 * k)
	m.rig.below(hand)


func _turn_wheels(share: float, dt: float) -> void:
	var fed := 0
	for n in 3:
		if share * LOADING > Own.FEEDS[n] + 0.03:
			fed = n + 1
	if _reload <= 0.0:
		_fed = 0
	elif fed > _fed:
		_fed = fed
		_spin_to += Grips.SIXTH if fed < 3 else Grips.SIXTH * 7.0
	var left := _spin_to - _spin
	_spin += minf(left, dt * maxf(9.0, left * 9.0))
	for w in _wheels:
		if w:
			w.rotation.z = fmod(_spin, TAU)


static func _learn() -> void:
	if _moves:
		return
	_moves = {"tip": Keys.table({
		M.WT: [[0, 0, 0, 0], [0.35, 1, 0, 0], [2.1, 1, 0, 0], [2.8, 0, 0, 0]],
		M.HR: [[0, 0.02, -0.26, -0.42], [0.55, 0.255, 0.105, -0.330], [0.80, 0.245, 0.128, -0.335], [1.05, 0.250, 0.085, -0.345], [1.55, 0.250, 0.085, -0.345], [1.75, 0.245, 0.120, -0.340], [2.1, 0.27, 0.02, -0.40], [2.8, 0.02, -0.26, -0.42]],
		M.HD: [[0, 0, 0, 0], [0.55, -0.02, -0.10, 0.0], [1.05, -0.24, -0.12, 0.05], [1.55, -0.24, -0.12, 0.05], [1.85, 0.05, -0.08, 0], [2.6, 0, 0, 0]],
		M.TW: [[0, 0, 0, 0], [0.55, 0.02, 0.06, 0], [1.05, -0.07, 0.06, 0], [1.55, -0.07, 0.06, 0], [2.4, 0, 0, 0]]})}
	_hands = {"tip": _tip_turns()}


static func _tip_turns() -> RefCounted:
	var c: RefCounted = Turns.new()
	for k: Array in [[0.0, Vector3(-0.86, 0.10, 0.12), Vector3(0.1, 0.1, -1)], [0.5, Vector3(-0.44, 0.60, -0.12), Vector3(0.62, 0.30, -0.70)], [1.05, Vector3(-0.52, 0.50, -0.06), Vector3(0.62, 0.30, -0.70)],
			[1.6, Vector3(-0.52, 0.50, -0.06), Vector3(0.62, 0.30, -0.70)], [2.8, Vector3(-0.86, 0.10, 0.12), Vector3(0.1, 0.1, -1)]]:
		var q := Grips.turned(0, k[1], k[2])
		if not c._q.is_empty() and c._q[-1].dot(q) < 0.0:
			q = -q
		c._t.append(k[0])
		c._q.append(q)
	return c


## Won: he has already folded his arms, and the pistol is let sink. Lost: the brim comes down over his face.
func _end_pose(c: PackedVector3Array, k: float) -> void:
	_folded = maxf(_folded, k if ending > 0 else 0.0)
	c[M.GP] = c[M.GP].lerp((CARRIED[0] as Vector3) + Vector3(0.0, 0.05 if ending > 0 else -0.10, 0.02), k)
	c[M.GR] = c[M.GR].lerp(Vector3(0.45, 0.05, -0.10) if ending > 0 else Vector3(-0.85, 0.10, -0.05), k)
	c[M.WT].z = lerpf(c[M.WT].z, 0.2, k)
	if ending > 0:
		c[M.HD] += Vector3(0.08 + 0.02 * sin(_end_t * 1.2), 0.12, 0.04) * k
	else:
		c[M.HD] += Vector3(-0.46, 0.05, 0) * k
		c[M.TW] += Vector3(-0.16, 0, 0) * k
		c[M.HIP] += Vector3(0.02, -0.02, 0) * k


## Struck, he straightens as if it had not been him; then his knees go and he lies back.
func _falls() -> Dictionary:
	if _fall or _own:
		return _fall
	var held := {}
	for bone: int in _grip3: # the pistol stays in his hand
		var v := (_grip3[bone] as Quaternion).get_euler() * (180.0 / PI)
		held[figure.skeleton.get_bone_name(bone)] = [[0, v.x, v.y, v.z]]
	_fall = Keys.table({
		"place": [[0, 0, 0, 0], [0.16, 0, 0.0, 0.05], [0.50, 0, -0.10, 0.08], [0.85, 0, -0.46, 0.16], [1.15, 0.02, -0.84, 0.34], [1.35, 0.02, -0.945, 0.42], [1.45, 0.02, -0.925, 0.43], [1.6, 0.02, -0.945, 0.43]],
		"hips": [[0, 0, 0, 0], [0.16, 8, 0, 0], [0.50, 4, 4, 0], [0.85, 18, 8, 3], [1.15, 58, 10, 5], [1.35, 84, 12, 6], [1.45, 80, 12, 6], [1.6, 84, 12, 6]],
		"spine": [[0, 0, 0, 0], [0.14, 10, 0, 0], [0.50, -4, 0, 0], [0.85, -14, 0, 0], [1.2, -10, 0, 0], [1.4, 2, 0, 0]],
		"chest": [[0, 0, 0, 0], [0.12, 14, -8, 0], [0.50, 0, 0, 0], [0.85, -16, 4, 0], [1.2, -8, 4, 0], [1.4, 4, 4, 0]],
		"neck": [[0, 0, 0, 0], [0.14, -10, 0, 0], [0.50, 4, 0, 0], [0.9, -12, 0, 0], [1.3, -14, 6, 0], [1.5, -8, 10, 0]],
		"head": [[0, 0, 0, 0], [0.14, -14, 0, 0], [0.50, 6, 0, 0], [0.9, -16, 0, 0], [1.3, -16, 8, 4], [1.5, -10, 16, 6]],
		"thighR": [[0, 0, 0, 0], [0.2, 6, 0, 0], [0.50, 16, -4, 0], [0.85, 46, -6, 4], [1.2, 30, -10, 8], [1.45, 12, -12, 10]],
		"shinR": [[0, 0, 0, 0], [0.2, -8, 0, 0], [0.50, -34, 0, 0], [0.85, -104, 0, 0], [1.2, -78, 0, 0], [1.45, -34, 0, 0]],
		"thighL": [[0, 0, 0, 0], [0.2, 12, 0, 0], [0.50, 24, 4, 0], [0.85, 58, 6, -4], [1.2, 52, 10, -8], [1.45, 40, 14, -12]],
		"shinL": [[0, 0, 0, 0], [0.2, -14, 0, 0], [0.50, -40, 0, 0], [0.85, -112, 0, 0], [1.2, -104, 0, 0], [1.45, -78, 0, 0]],
		"footR": [[0, 0, 0, 0], [0.5, 10, 0, 0], [0.85, 34, 0, 0], [1.45, -22, 0, 0]],
		"footL": [[0, 0, 0, 0], [0.5, 10, 0, 0], [0.85, 34, 0, 0], [1.45, 6, 0, 0]],
		"upperarmR": [[0, 0, 0, 0], [0.18, 26, 0, 22], [0.5, 10, 0, 10], [0.9, 34, 0, 30], [1.35, -30, 0, 52], [1.6, -30, 0, 54]],
		"forearmR": [[0, 0, 0, 0], [0.18, 40, 0, 0], [0.9, 24, 0, 0], [1.45, 26, 0, 0]],
		"upperarmL": [[0, 0, 0, 0], [0.18, 30, 0, -20], [0.5, 34, 0, 4], [0.9, 38, 0, 6], [1.35, 6, 0, 10], [1.6, 4, 0, 10]],
		"forearmL": [[0, 0, 0, 0], [0.18, 50, 0, 20], [0.5, 80, 0, 44], [0.9, 76, 0, 46], [1.45, 58, 0, 62]],
		"upperarm3": [[0, 0, 0, 0], [0.18, 46, 0, 6], [0.5, 22, 0, 2], [0.9, 30, 0, 14], [1.35, -10, 0, 34], [1.6, -8, 0, 36]],
		"forearm3": [[0, 0, 0, 0], [0.18, 40, 0, 0], [0.5, 16, 0, 0], [1.45, 12, 0, 0]],
	}.merged(held))
	return _fall
