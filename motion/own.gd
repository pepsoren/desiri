extends RefCounted
## The player's own arms, seen from their own eyes. The eyes themselves are never moved: only what is held
## lags, bobs with the steps, sinks on landing, kicks and settles.
## `c` is as in mover.gd, but hands and weapon are counted from the eyes.

const Rig := preload("res://motion/rig.gd")
const Mover := preload("res://motion/mover.gd")
const Springs := preload("res://motion/springs.gd")
const Styles := preload("res://motion/styles.gd")
const Idles := preload("res://motion/idles.gd")

var c := PackedVector3Array()
var rig: Rig
var style: Dictionary
var figure: Node3D
var how: Dictionary ## how lively, see OWN
var weapon := {} ## the hold of a weapon, empty for bare hands
var base := Transform3D() ## of bare arms, from the eyes
var shoulders := [Vector3.INF, Vector3.INF] ## where an arm starts, from the eyes: keeps its cut end out of sight
var elbows := [Vector3(0.6, -0.9, 0.25), Vector3(-0.6, -0.9, 0.25)]
var clock := 0.0
var going := 0.0
var moved := Transform3D() ## all of the liveliness, from the eyes
var steps := 0

const FAST := 11.0 # metres a second: more than this the hands do not feel
const OWN := { # bob: side, up, turn;  lag: of turning (damp: 1 = never swings past; most: radians), drift: of moving;  rate: swings a second it settles with;  thump of a step
	# back: how fast a kick swings home;  carry, carry_turn: how it is held at a run
	"sunday": {"breath": 0.20, "bob": Vector3(0.045, 0.045, 0.06), "lag": 1.35, "drift": 1.5, "rate": 1.9, "thump": 0.60, "dip": 1.15, "back": 3.0, "carry": Vector3(0, -0.02, 0.02), "carry_turn": Vector3.ZERO},
	"ines": {"breath": 0.26, "bob": Vector3(0.026, 0.022, 0.05), "lag": 0.95, "drift": 1.1, "rate": 2.7, "thump": 0.20, "dip": 0.95, "back": 3.4, "carry": Vector3(-0.015, -0.030, 0.015), "carry_turn": Vector3(-0.07, 0.13, 0.16)},
	"koshen": {"breath": 0.36, "bob": Vector3(0.045, 0.055, 0.07), "lag": 1.1, "drift": 1.3, "rate": 2.5, "thump": 0.45, "dip": 1.1, "back": 3.6, "carry": Vector3(0, 0.0, 0.0), "carry_turn": Vector3.ZERO},
	"merjensy": {"breath": 0.17, "bob": Vector3(0.030, 0.040, 0.045), "lag": 1.1, "drift": 1.2, "rate": 2.6, "thump": 0.42, "dip": 1.1, "back": 3.4, "carry": Vector3(0, 0.0, 0.0), "carry_turn": Vector3.ZERO},
	"moda": {"breath": 0.17, "bob": Vector3(0.030, 0.040, 0.040), "lag": 1.5, "drift": 1.4, "rate": 1.7, "thump": 0.60, "dip": 1.2, "back": 2.8, "carry": Vector3(0, -0.02, 0.0), "carry_turn": Vector3.ZERO},
	"morra": {"breath": 0.30, "bob": Vector3(0.030, 0.032, 0.075), "lag": 1.1, "drift": 1.3, "rate": 2.8, "thump": 0.18, "dip": 1.0, "back": 3.2, "carry": Vector3(-0.01, -0.02, 0.01), "carry_turn": Vector3(0.05, 0.10, 0.18)},
	"reva": {"breath": 0.26, "bob": Vector3(0.020, 0.006, 0.040), "lag": 1.0, "drift": 1.1, "rate": 2.9, "thump": 0.10, "dip": 0.62, "back": 3.5, "carry": Vector3(0, -0.012, 0.012), "carry_turn": Vector3.ZERO},
	"azza": {"breath": 0.17, "bob": Vector3(0.016, 0.014, 0.028), "lag": 1.0, "drift": 1.0, "rate": 1.9, "thump": 0.14, "dip": 0.9, "back": 2.4, "carry": Vector3(0.010, -0.012, 0.010), "carry_turn": Vector3.ZERO},
	"korda": {"breath": 0.20, "bob": Vector3(0.018, 0.006, 0.034), "lag": 1.0, "drift": 1.0, "rate": 2.4, "thump": 0.10, "dip": 0.80, "back": 3.2, "carry": Vector3(0, -0.012, 0.010), "carry_turn": Vector3.ZERO},
	"anka": {"breath": 0.20, "bob": Vector3(0.012, 0.004, 0.022), "lag": 1.15, "drift": 1.1, "rate": 1.8, "thump": 0.16, "dip": 0.8, "back": 2.6, "carry": Vector3(0, -0.010, 0.010), "carry_turn": Vector3.ZERO},
	"mender": {"breath": 0.22, "bob": Vector3(0.018, 0.006, 0.030), "lag": 1.0, "drift": 1.0, "rate": 2.2, "thump": 0.10, "dip": 0.80, "back": 3.0, "carry": Vector3(0, -0.010, 0.010), "carry_turn": Vector3.ZERO},
	"bali": {"breath": 0.21, "bob": Vector3(0.011, 0.005, 0.016), "lag": 0.70, "drift": 0.8, "rate": 2.9, "thump": 0.09, "dip": 0.70, "back": 3.4, "carry": Vector3.ZERO, "carry_turn": Vector3.ZERO},
	"lejen": {"breath": 0.19, "bob": Vector3(0.016, 0.010, 0.026), "lag": 0.55, "damp": 0.85, "most": 0.085, "drift": 0.9, "rate": 2.8, "thump": 0.13, "dip": 0.80, "back": 3.0, "carry": Vector3(-0.004, -0.014, 0.012), "carry_turn": Vector3(-0.03, 0.02, 0.03)},
	"sella": {"breath": 0.34, "bob": Vector3(0.018, 0.006, 0.044), "lag": 0.92, "drift": 0.8, "rate": 2.6, "thump": 0.10, "dip": 0.62, "back": 3.2, "carry": Vector3(0, -0.010, 0.010), "carry_turn": Vector3.ZERO},
}

var firm := [0.0, 0.0] ## how far each hand is closed round what it holds: see fist() and grip()
var grips := [Quaternion.IDENTITY, Quaternion.IDENTITY] ## and how it is turned then
var more := {} ## bones only this hero's hands have: number -> its turn, set anew by whoever moves them
var bound := 0.0 ## 1: the left hand holds what the right one does, and swings with it instead of in turn

var _arms: Array = []
var _hands := [0, 0]
var _fingers := [[], []]
var _closed := [[], []]
var _fists := [[], []]
var _pose: Array[Quaternion] = []
var _off := PackedVector3Array()
var _last := PackedVector3Array()
var _easing := 0.0
var _ease_time := 0.15
var _turn := Springs.Spring.new(2.6, 0.42)
var _move := Springs.Spring.new(2.0, 0.42)
var _dip := Springs.Spring.new(2.2, 0.36)
var _kick := Springs.Spring.new(4.2, 0.40)
var _kick_turn := Springs.Spring.new(4.2, 0.38)
var _seen := Vector2.INF
var _v := Vector3.ZERO
var _grounded := true
var _fell := 0.0
var _time := 0.0
var _busy := 0.0 # seconds before it may be carried again
var _carry := 0.0
var _idle := {} # the small thing they do when nothing happens
var _idle_t := -1.0
var _idle_k := 0.0
var _quiet := 0.0
var _wait := 5.0
var _held := PackedVector3Array() # the pose of the last frame, to see that nothing happens


func _init(f: Node3D, hero: String) -> void:
	figure = f
	style = Styles.ALL[hero]
	how = OWN[hero]
	rig = Rig.new(f.skeleton)
	_idle = Idles.of(hero)
	for s in [c, _off, _last, _held]:
		s.resize(Mover.COUNT)
	_turn.rate = how.rate
	_turn.damp = how.get("damp", _turn.damp)
	_move.rate = float(how.rate) * 0.72
	_dip.rate = float(how.rate) * 0.78
	_kick.rate = how.back
	_kick_turn.rate = how.back
	for i in 2:
		var s: String = ["R", "L"][i]
		_arms.append(rig.joint("upperarm" + s, "forearm" + s, "hand" + s))
		_hands[i] = rig.id["hand" + s]
		for b: String in ["fingers", "tips", "thumb"]:
			_fingers[i].append(rig.id[b + s])


func fresh() -> void:
	c.fill(Vector3.ZERO)


## The pose the arms are in before anything moves them.
func learn(clip: Animation) -> void:
	_pose = rig.learn(clip)
	for i in 2:
		_closed[i] = []
		for b: int in _fingers[i]:
			_closed[i].append(_pose[b])


## A real fist round something, see rig.gd.
func fist(i: int, roll: float, tips: float, across: float, down: float) -> void:
	_fists[i] = rig.fist(i, roll, tips, across, down)


## Holds hand `i` with its knuckles `along` and the little finger to `down`, from the eyes.
func grip(i: int, along: Vector3, down: Vector3) -> void:
	grips[i] = rig.turned(i, along, down)


func learn_hold(clip: Animation) -> void:
	learn(clip)
	var gun: int = rig.id["weapon"]
	rig.slide(gun, rig.learn_place(clip, "weapon") - rig.stem[gun])
	rig.turn = _pose.duplicate()
	rig.run()
	rig.below(0)
	weapon = {"spot": rig.at[gun]}


func ease_in(seconds := 0.12) -> void:
	_easing = seconds
	_ease_time = seconds
	_busy = maxf(_busy, 0.9)


## A push that swings out and settles: metres a second and radians a second.
func kick(move: Vector3, turn := Vector3.ZERO) -> void:
	_kick.v += move
	_quiet = 0.0
	if turn.x > 2.0:
		_busy = 1.1
	_kick_turn.v += turn


func step(player: Node, dt: float, dying := 0.0) -> void:
	if dt <= 0.0:
		return
	_time += dt
	_liven(player, dt)
	_fidget(player, dt)
	if _easing > 0.0:
		if _easing == _ease_time:
			for i in Mover.COUNT:
				_off[i] = _last[i] - c[i]
		_easing = maxf(0.0, _easing - dt)
		var k := smoothstep(0.0, 1.0, _easing / _ease_time)
		for i in Mover.COUNT:
			c[i] += _off[i] * k
	for i in Mover.COUNT:
		_last[i] = c[i]
	var down := dying * dying
	var fall := Transform3D(Basis.from_euler(Vector3(-0.9 * down, 0.3 * down, 0.7 * down)), Vector3(0.05, -0.75, 0.12) * down)
	if weapon.is_empty():
		_bare(fall)
	else:
		_armed(fall)


## After some seconds of nothing at all they do a small thing with what they hold; anything else ends it softly.
func _fidget(player: Node, dt: float) -> void:
	var still: bool = player.grounded and going < 0.05 and _easing <= 0.0
	for i in Mover.COUNT:
		if still and (c[i] - _held[i]).length_squared() > 0.0001:
			still = false
		_held[i] = c[i]
	_quiet = _quiet + dt if still else 0.0
	if _idle_t < 0.0:
		if _quiet < _wait:
			return
		_idle_t = 0.0
	_idle_t += dt
	_idle_k = move_toward(_idle_k, 1.0 if _quiet > 0.3 else 0.0, dt * 7.0)
	if _idle_t > _idle.long or _idle_k <= 0.0:
		_idle_t = -1.0
		_idle_k = 0.0
		_quiet = 0.0
		_wait = 6.0 + fmod(_time * 7.3, 6.0)
		return
	for part: int in _idle.move:
		c[part] += _idle.move[part].at(_idle_t) * _idle_k


func _liven(player: Node, dt: float) -> void:
	var into: Basis = (player.view as Node3D).global_basis.inverse()
	var v: Vector3 = into * (player.velocity as Vector3)
	var flat := Vector3(v.x, 0, v.z)
	if flat.length() > FAST: # a dash or a pull would carry the hands out of sight
		flat = flat.normalized() * FAST
		v = Vector3(flat.x, v.y, flat.z)
	var full := clampf(flat.length() / 7.0, 0.0, 1.1) if player.grounded else 0.0
	going = lerpf(going, full, 1.0 - exp(-10.0 * dt))
	var was := clock
	if full > 0.05:
		clock += lerpf(style.slow, style.fast, clampf((full - 0.25) / 0.75, 0.0, 1.0)) * dt
	elif going < 0.05:
		clock = 0.0
	var look := Vector2(player.view.rotation.y, player.head.rotation.x)
	if _seen == Vector2.INF:
		_seen = look
	var by := Vector2(angle_difference(_seen.x, look.x), look.y - _seen.y) / dt
	_seen = look
	# what is held comes after the eyes, and swings past when they stop
	var lag: float = how.lag
	var goal := Vector3(clampf(-by.y * 0.030 * lag, -0.13, 0.13), clampf(-by.x * 0.030 * lag, -0.16, 0.16), clampf(-by.x * 0.022 * lag, -0.13, 0.13))
	goal = goal.limit_length(how.get("most", 1.0))
	_turn.step(goal, dt)
	var push := v - _v
	_v = v
	var drift: float = how.drift
	_move.v += Vector3(-push.x, 0, -push.z) * 0.030 * drift
	_move.step(Vector3(-flat.x * 0.0028, -absf(flat.z) * 0.0016, -flat.z * 0.0030) * drift, dt)
	# off the ground it sinks, then floats; landing drives it down
	if player.grounded and not _grounded:
		_dip.v.y -= minf(_fell, 14.0) * 0.105 * float(how.dip)
		steps += 1
	elif _grounded and not player.grounded and v.y > 3.0:
		_dip.v.y -= 0.55 * float(how.dip)
	_grounded = player.grounded
	if not _grounded:
		_fell = maxf(0.0, -v.y)
	_dip.step(Vector3(0, 0.0 if _grounded else clampf(-v.y * 0.0055, -0.05, 0.045), 0), dt)
	if going > 0.2 and floorf(clock * 2.0) != floorf(was * 2.0): # a foot comes down
		_dip.v.y -= float(how.thump) * going
		steps += 1
	_kick.step(Vector3.ZERO, dt)
	_kick_turn.step(Vector3.ZERO, dt)
	var bob: Vector3 = how.bob
	var ph := TAU * clock
	_busy = maxf(0.0, _busy - dt)
	_carry = lerpf(_carry, going if _busy <= 0.0 else 0.0, 1.0 - exp(-(5.0 if _busy <= 0.0 else 22.0) * dt))
	var walk := Vector3(sin(ph) * bob.x, -absf(sin(ph)) * bob.y + bob.y * 0.5, cos(ph * 2.0) * bob.y * 0.35) * going
	var rock := Vector3(cos(ph * 2.0) * bob.z * 0.45, sin(ph) * bob.z * 0.6, -sin(ph) * bob.z) * going
	var air := _time * TAU * float(how.get("breath", 0.27))
	var still := 1.0 - clampf(going, 0.0, 1.0)
	var breathe := Vector3(sin(air * 0.5) * 0.006, sin(air) * 0.011, 0) * still
	rock += Vector3(sin(air - 0.7) * 0.014, sin(air * 0.5 - 0.5) * 0.012, sin(air * 0.5) * 0.010) * still
	var spot := walk + breathe + _move.x + _dip.x + _kick.x + Vector3(_turn.x.y * 0.35, -_turn.x.x * 0.30, 0)
	var turn := rock + _turn.x + _kick_turn.x + Vector3(_dip.x.y * -0.9, 0, -flat.x * 0.0075 - _move.x.x * 0.5)
	moved = Transform3D(Basis.from_euler(turn + (how.carry_turn as Vector3) * _carry), spot + (how.carry as Vector3) * _carry)


## The weapon and both arms as one: the hands never leave it, unless the left is asked for (WT.y).
func _armed(fall: Transform3D) -> void:
	var grip: Vector3 = weapon.spot
	var at := c[Mover.GP]
	var place := Transform3D(Basis(Rig.euler(c[Mover.GR])), at)
	place = Transform3D(moved.basis * place.basis, place.origin + moved.origin)
	place = fall * place
	figure.transform = place * Transform3D(Basis.IDENTITY, -grip)
	rig.turn = _pose.duplicate()
	for i in 2:
		_close(i)
	rig.at[0] = rig.home[0]
	rig.shift = Vector3.ZERO
	rig.bent[0] = rig.turn[0]
	rig.below(0)
	var back := figure.transform.affine_inverse()
	var w := c[Mover.WT].y
	if shoulders[1] != Vector3.INF or w > 0.0:
		var hand: int = _hands[1]
		var was := rig.at[hand]
		var held := rig.bent[hand]
		var root: int = _arms[1][0]
		if shoulders[1] != Vector3.INF:
			rig.put(root, back * (shoulders[1] as Vector3))
		var spot := Transform3D(moved.basis.slerp(Basis.IDENTITY, 0.4), moved.origin * 0.7) * c[Mover.HL]
		var goal := was.lerp(back * spot, w)
		_follow(1, goal)
		rig.limb(_arms[1], goal, elbows[1])
		rig.bent[hand] = (held.slerp(back.basis.get_rotation_quaternion() * Rig.euler(c[Mover.RL]) * held, w)).normalized()
		rig.below(hand)
	rig.finish()


func _bare(fall: Transform3D) -> void:
	figure.transform = base
	var back := base.affine_inverse()
	rig.turn = _pose.duplicate()
	for b: int in more:
		rig.turn[b] = more[b]
	for i in 2:
		_close(i)
	rig.bent[0] = rig.turn[0]
	rig.at[0] = rig.home[0]
	rig.below(0)
	for i in 2:
		# they swing in turn, not as one block
		var ph := TAU * clock + (0.0 if i == 0 else PI * (1.0 - bound))
		var bob: Vector3 = how.bob
		var own := Vector3(0, sin(ph) * bob.y * 0.75, cos(ph) * bob.y * 1.5) * going
		own.y += 0.004 * sin(_time * 1.7 + i * 2.0 * (1.0 - bound))
		var spot := fall * (Transform3D(moved.basis, moved.origin) * (c[Mover.HR + i] + own))
		var hand: int = _hands[i]
		var held := rig.bent[hand]
		var turn := c[Mover.RR + i]
		if shoulders[i] != Vector3.INF:
			rig.put(_arms[i][0], back * (shoulders[i] as Vector3))
		_follow(i, back * spot)
		rig.limb(_arms[i], back * spot, elbows[i])
		held = held.slerp(grips[i], firm[i])
		rig.bent[hand] = ((fall.basis * moved.basis).get_rotation_quaternion() * Rig.euler(turn) * held).normalized()
		if firm[i] > 0.0:
			rig.wring(_arms[i][1], hand, 0.5 * float(firm[i]))
		rig.below(hand)
	rig.finish()


## The shoulder comes along when the arm is too short, or the hand would part from its sleeve.
func _follow(i: int, goal: Vector3) -> void:
	var root: int = _arms[i][0]
	var to := goal - rig.at[root]
	var need: float = to.length() - (_arms[i][3] + _arms[i][4]) * 0.96
	if need > 0.0:
		rig.put(root, rig.at[root] + to.normalized() * need)


func _close(i: int) -> void:
	var shut: float = c[Mover.FI].x if i == 0 else c[Mover.FI].y
	if shut == 0.0 and not weapon.is_empty():
		return
	for k in 3:
		var goal: Quaternion = _closed[i][k]
		var turn := Quaternion.IDENTITY.slerp(goal, shut)
		rig.turn[_fingers[i][k]] = turn if firm[i] <= 0.0 else turn.slerp(_fists[i][k], firm[i])
