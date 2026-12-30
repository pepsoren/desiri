extends RefCounted
## A whole hero in motion, for those who look at them: legs (gait.gd), the body over them, head, arms or the
## weapon in both hands, and all that hangs (springs.gd). It finds out by itself how the hero moves from
## where their figure is, so it is the same for the host, for a client and for bots.
## What a hero does with it comes in through `c`, a few numbers set anew every frame:

enum { HR, HL, ## hands, from the base of the neck, turned the way they look (weight in WT.x, WT.y)
	RR, RL, ## how those hands are turned
	TW, ## the chest: back, left, tilt
	HIP, ## the hips moved: right, up, back
	HT, ## the hips turned
	HD, ## the head turned on top of looking
	FI, ## fists: right, left (0 as it hangs, 1 closed), z: how far the legs follow the hips down
	WT, ## weights: right hand, left hand, and z: the weapon raised (1) or carried (0)
	GP, GR, ## the weapon moved and turned
	COUNT }

const Rig := preload("res://motion/rig.gd")
const Gait := preload("res://motion/gait.gd")
const Springs := preload("res://motion/springs.gd")
const Styles := preload("res://motion/styles.gd")
const Gun := preload("res://player/gun.gd")
const FAR := 28.0 # metres: beyond this 70 poses a second do
const VERY_FAR := 45.0

var c := PackedVector3Array()
var rig: Rig
var gait: Gait
var style: Dictionary
var links: Springs.Links
var figure: Node3D
var speed := Vector3.ZERO ## metres a second in the figure's own axes
var daze := 0.0 ## staggered
var stuck := 0.0 ## held in the ground
var drag := 0.0 ## slowed
var grounded := true
var air := 0.0 ## seconds off the ground
var hit_floor := 0.0 ## how fast they came down, for the frame they land
var clock := 0.0
var holds := {} ## how a weapon is held: "ready", "carry"
var elbows := [Vector3(1.0, -0.35, 0.45), Vector3(-1.0, -0.35, 0.45)]
var grips := [null, null] ## how a hand is turned instead of by its curve, see turns.gd
var hang: Callable ## func(mover): the hero's own way to set the arms before the hands are moved
var carry: Callable ## func(mover, pitch): the hero's own way to move both arms, once the body stands and the shoulders are where they are
var legs: Callable ## func(mover, poses): the hero's own say in where the feet are, before the legs are bent: poses[i] is [ankle, how the foot is turned], in the figure's axes
var world := Transform3D()
var tumble := Transform3D.IDENTITY ## the whole figure turned over by its hero: what hangs feels it

var _arms: Array = []
var _hands := [0, 0]
var _fingers := [[], []]
var _closed := [[], []] # those bones' turns in a fist
var _open := [[], []]
var _joints := PackedInt32Array()
var _off := PackedVector3Array() # what is left of the pose before, see ease_in()
var _last := PackedVector3Array()
var _easing := 0.0
var _lowered := 0.0 # metres the body has come down to its feet
var _dt := 0.0
var afloat := 0.0 ## how much of being in the air is still in the arms, 0 to 1
var _ease_time := 0.15
var _was := Vector3.INF
var _was_v := Vector3.ZERO
var _v := Vector3.ZERO # in the space of the floor
var _wait := 0.0 # time not yet used, when far
var _waits := false
var _count := randi() % 4
var _lean := Springs.Spring.new(1.7, 0.42)
var _sit := Springs.Spring.new(2.4, 0.4)
var _jolt := Springs.Spring.new(3.6, 0.32)
var _look := Vector2.ZERO # pitch and how far the head lags in turning
var _yaw_was := INF
var _raise := 1.0
var _unsteady := Vector3.ZERO # what a stagger or a hold does to the weapon in their hands
var _servo := Vector3.ZERO
var _servo_wait := 0.0
var _servo_spring := Springs.Spring.new(4.5, 0.4)
var _cart_was: Variant = null
const STEP_UP := 0.3 # metres above their way that a foot still steps up to

var _ray := PhysicsRayQueryParameters3D.new()
var _waking := 0.0 # seconds left of getting up, see wake()
var _wake_time := 0.4
var _woken := {}
var _fall := {} # dying: {from turns, from place, t}


func _init(f: Node3D, hero: String) -> void:
	figure = f
	style = Styles.ALL[hero]
	rig = Rig.new(f.skeleton)
	gait = Gait.new(rig, style)
	links = Springs.Links.new()
	c.resize(COUNT)
	_off.resize(COUNT)
	_last.resize(COUNT)
	_sit.rate = style.sit
	_sit.damp = style.sit_damp
	_ray.collision_mask = Gun.WORLD_LAYER
	for i in 2:
		var s: String = ["R", "L"][i]
		_arms.append(rig.joint("upperarm" + s, "forearm" + s, "hand" + s))
		_hands[i] = rig.id["hand" + s]
		for b: String in ["fingers", "tips", "thumb"]:
			_fingers[i].append(rig.id[b + s])
			_closed[i].append(Quaternion.IDENTITY)
			_open[i].append(Quaternion.IDENTITY)
	fresh()


## Everything as it is when the hero does nothing.
func fresh() -> void:
	c.fill(Vector3.ZERO)


## The hands' turns when closed and when they hang, from a clip of the model.
func learn_fists(clip: Animation, open: Animation) -> void:
	var a := rig.learn(clip)
	var b := rig.learn(open)
	for i in 2:
		for k in 3:
			_closed[i][k] = a[_fingers[i][k]]
			_open[i][k] = b[_fingers[i][k]]


## Hand `i` hangs as the model stands, open: for one whose idle clip has it shut round something.
func open_hand(i: int) -> void:
	_open[i] = [Quaternion.IDENTITY, Quaternion.IDENTITY, Quaternion.IDENTITY]


## A real fist for hand `i` in place of the clip's, see rig.gd.
func fist(i: int, roll: float, tips: float, across: float, down: float) -> void:
	_closed[i] = rig.fist(i, roll, tips, across, down)


## How a clip of the model holds the weapon.
func learn_hold(name: String, clip: Animation) -> void:
	rig.turn = rig.learn(clip)
	rig.run()
	var w: int = rig.id["weapon"]
	var hand: int = _hands[0]
	var turn := rig.bent[w]
	var spot: Vector3 = rig.at[hand] + rig.bent[hand] * rig.learn_place(clip, "weapon")
	var hold := {"chest": rig.bent[rig.id["chest"]], "head": rig.bent[rig.id["head"]], "turn": turn, "from_neck": spot - rig.at[rig.id["neck"]], "spot": spot}
	hold["hands"] = []
	hold["elbows"] = []
	hold["fingers"] = []
	for i in 2:
		var h: int = _hands[i]
		hold.hands.append([turn.inverse() * (rig.at[h] - spot), (turn.inverse() * rig.bent[h]).normalized()])
		var s := rig.at[_arms[i][0]]
		hold.elbows.append((rig.at[_arms[i][1]] - (s + rig.at[h]) * 0.5).normalized())
		var closed := []
		for b: int in _fingers[i]:
			closed.append(rig.turn[b])
		hold.fingers.append(closed)
	holds[name] = hold
	for b in rig.count:
		rig.turn[b] = Quaternion.IDENTITY


## The next pose may be anywhere: what is different fades away over `seconds`.
func ease_in(seconds := 0.16) -> void:
	_easing = seconds
	_ease_time = seconds


## A blow. `hard` 1 is a third of their health.
func jolt(hard: float) -> void:
	var side := 1.0 if randf() < 0.5 else -1.0
	_jolt.v += Vector3(randf_range(3.0, 6.0), side * randf_range(4.0, 7.0), side * randf_range(1.5, 4.0)) * hard / float(style.stiff) * 3.0
	_sit.v.y -= 0.5 * hard


## A push on the body, in its own axes: recoil, a stroke landing.
func shove(turn: Vector3, down := 0.0) -> void:
	_jolt.v += turn
	_sit.v.y -= down


func reset() -> void:
	_was = Vector3.INF
	_fall = {}
	links.reset()
	_jolt.stop()
	_lean.stop()
	_sit.stop()
	air = 0.0
	afloat = 0.0
	_lowered = 0.0
	_easing = 0.0


## Every frame. `pitch`: where they look. False if there was nothing to do yet: they are far off or out of sight.
func step(pitch: float, dt: float) -> bool:
	_count += 1
	_wait += dt
	_waits = _was != Vector3.INF and _fall.is_empty() and _rest_a_while()
	if _waits:
		return false
	dt = minf(_wait, 0.1)
	_wait = 0.0
	if dt <= 0.0:
		return false
	_dt = dt
	clock += dt
	world = figure.global_transform
	var here := _floor_space(dt)
	var body := here.origin
	var yaw := here.basis.get_euler().y
	if _was == Vector3.INF or _was.distance_to(body) > 3.0:
		reset()
		_was = body
		_was_v = Vector3.ZERO
		_v = Vector3.ZERO
		gait.plant(body, yaw)
		_yaw_was = yaw
	var raw := (body - _was) / dt
	_was = body
	_v = _v.lerp(raw, 1.0 - exp(-24.0 * dt))
	var into := Basis(Vector3.UP, -yaw)
	speed = into * _v
	_stand_or_fly(body, yaw, raw, dt)
	_drive(dt)
	var change := into * (_v - _was_v)
	_was_v = _v
	_pose_body(pitch, yaw, change, dt)
	_pose_legs(here)
	_pose_arms(pitch, dt)
	if _waking > 0.0:
		_wake_on(dt)
	if style.has("skirt"):
		_skirt(false)
	links.step(rig, world * tumble, dt)
	if style.has("skirt"):
		_skirt(true)
	rig.finish()
	return true


## A coat's four panels: a leg that comes forward takes the front one along, going back the one behind,
## and a knee that points out pushes both out. Each keeps the room it has over the knee and the shin when
## they stand. `after`: they have swung by themselves, now none may be inside a leg.
func _skirt(after: bool) -> void:
	var into := rig.bent[0].inverse()
	for i in 2:
		var right := 1.0 - 2.0 * i
		var knee: int = rig.id["shin" + "RL"[i]]
		var foot: int = rig.id["foot" + "RL"[i]]
		for front: bool in [true, false]:
			var b: int = rig.id[("coatF" if front else "coatB") + "RL"[i]]
			var need := -INF if front else INF
			var out := 0.0
			for k in 2: # the knee, and halfway down the shin
				var was := rig.home[knee].lerp(rig.home[foot], 0.5 * k) - rig.home[b]
				var is_ := into * (rig.at[knee].lerp(rig.at[foot], 0.5 * k) - rig.at[b])
				var by := angle_difference(atan2(-was.z, -was.y), atan2(-is_.z, -is_.y))
				need = maxf(need, by) if front else minf(need, by)
				out = maxf(out, atan2(is_.x * right, Vector2(is_.y, is_.z).length()) - atan2(was.x * right, Vector2(was.y, was.z).length()))
			var most := maxf(0.0, need) if front else minf(0.0, need)
			if not after:
				rig.turn[b] = Quaternion(Vector3.RIGHT, most * 0.85) * Quaternion(Vector3.BACK, out * right)
				continue
			var now := into * (rig.bent[b] * Vector3.DOWN)
			var angle := atan2(-now.z, -now.y)
			var goal := clampf(angle, need, most + 0.14) if front else clampf(angle, most - 0.65, need)
			if goal != angle:
				rig.spin(b, rig.bent[0] * Quaternion(Vector3.RIGHT, goal - angle) * into)
			var side := asin(clampf(now.x * right, -1.0, 1.0))
			if side < out:
				var axis := Quaternion(Vector3.RIGHT, goal) * Vector3.BACK
				rig.spin(b, rig.bent[0] * Quaternion(axis, (out - side) * right) * into)


## This frame they were left as they were.
func waits() -> bool:
	return _waits


## Far or unseen heroes are not posed on every frame; their legs go on where they left off.
func _rest_a_while() -> bool:
	var camera := figure.get_viewport().get_camera_3d()
	if not camera:
		return false
	var to := figure.global_position + Vector3(0, 1, 0) - camera.global_position
	var far := to.length()
	if far > 4.0 and to.dot(-camera.global_basis.z) < far * 0.45: # behind the eyes: only their shadow may show
		return _wait < 0.09
	if far > VERY_FAR:
		return _count % 3 != 0 and _wait < 0.024
	return far > FAR and _count % 2 != 0 and _wait < 0.013 # at 60 pictures a second everybody gets every one


## The figure's place on what carries it.
func _floor_space(_dt: float) -> Transform3D:
	var cart: Variant = _cart()
	if cart == null:
		if _cart_was != null: # got off: the same feet, in the world again
			_rebase(_cart_was)
		_cart_was = null
		return world
	if _cart_was == null:
		_rebase((cart as Transform3D).affine_inverse())
	_cart_was = cart
	return (cart as Transform3D).affine_inverse() * world


func _rebase(by: Transform3D) -> void:
	var turn := by.basis.get_euler().y
	for f in gait.feet:
		f.spot = by * f.spot
		f.from = by * f.from
		f.off = by.basis * f.off
		f.ground = INF
		f.yaw += turn
		f.from_yaw += turn
	gait.hips += turn
	if _was != Vector3.INF:
		_was = by * _was
		_v = by.basis * _v
		_was_v = by.basis * _was_v


func _cart() -> Variant:
	if not figure.is_inside_tree() or not Session.cart or not Session.cart.is_here():
		return null
	var pose: Transform3D = Session.cart.at_time(_seen_at())
	return pose if Session.cart.carries(world.origin, pose) else null


static func _seen_at() -> float:
	if Session.client:
		return Session.client.view_tick
	return NetworkTime.tick - 1.0 + Engine.get_physics_interpolation_fraction()


func _to_world(p: Vector3) -> Vector3:
	return (_cart_was as Transform3D) * p if _cart_was != null else p


## The height of the floor at a place, in the space the feet are kept in; `level` where there is none to be found: theirs.
## What stands higher than a step beside where they walk is a wall or a box: no foot goes up on that.
func _floor_at(p: Vector3, level: float) -> float:
	if _cart_was != null:
		return level
	_ray.from = p + Vector3(0, 0.55, 0)
	_ray.to = p - Vector3(0, 0.45, 0)
	var hit := figure.get_world_3d().direct_space_state.intersect_ray(_ray)
	if not hit:
		return level
	return hit.position.y if hit.position.y < p.y + STEP_UP else p.y


func _stand_or_fly(body: Vector3, yaw: float, raw: Vector3, dt: float) -> void:
	var player: Node = figure.player
	var told: bool = player != null and player.grounded
	var on := _cart_was != null
	if not on:
		_ray.from = body + Vector3(0, 0.5, 0)
		_ray.to = body - Vector3(0, 0.4, 0)
		var hit := figure.get_world_3d().direct_space_state.intersect_ray(_ray)
		var gap: float = body.y - hit.position.y if hit else 9.0
		# on something steep the middle of a round body is well off the floor, and going up it rises fast: the player knows
		on = raw.y < 5.0 and (gap < 0.07 or grounded and gap < 0.36 and (raw.y < 0.5 or told) or told and gap < 0.2) or told and absf(raw.y) < 0.6
	hit_floor = 0.0
	if on:
		if not grounded:
			hit_floor = maxf(1.0, -_was_v.y)
			if air > 0.12:
				gait.touch(body)
				_sit.v.y -= minf(hit_floor, 13.0) * 0.27
				_jolt.v.x -= minf(hit_floor, 13.0) * 0.30
			else:
				for f in gait.feet:
					f.down = true
					f.s = 1.0
		air = 0.0
		gait.aim_hips(yaw)
		gait.step(body, _v, yaw, dt, _floor_at)
		if gait.landed > 0.0:
			_sit.v.y -= gait.landed * float(style.give) * 7.0
	else:
		if grounded and raw.y > 3.0: # pushed off
			_sit.v.y += 0.5
		air += dt
		gait.fly(body, yaw, _v, clampf(_v.y / 5.0, -1.0, 1.0), dt)
	grounded = on


## Blends what the body asks for with what is left of what it asked before.
func _drive(dt: float) -> void:
	if _easing > 0.0:
		if _easing == _ease_time:
			for i in COUNT:
				_off[i] = _last[i] - c[i]
		_easing = maxf(0.0, _easing - dt)
		var k := _easing / _ease_time
		k = k * k * (3.0 - 2.0 * k)
		for i in COUNT:
			c[i] += _off[i] * k
	for i in COUNT:
		_last[i] = c[i]


func _pose_body(pitch: float, yaw: float, change: Vector3, dt: float) -> void:
	var g := gait.going
	var full: Vector3 = speed / 7.0
	# thrown forward as they set off, back as they stop
	_lean.v += Vector3(change.z, 0, -change.x) * 0.16
	var lean := _lean.step(Vector3(full.z, 0, -full.x) * float(style.lean), dt)
	var sit := _sit.step(Vector3.ZERO, dt)
	var hurt := _jolt.step(Vector3.ZERO, dt)
	var breath: Array = style.breath
	var lung: float = sin(clock * TAU * breath[0]) * breath[1] * (1.0 - g * 0.6)
	afloat = maxf(clampf(air * 3.0, 0.0, 1.0), afloat * exp(-13.0 * dt)) # arms come down after a landing, not with it
	var float_ := afloat
	var wob := Vector3(sin(clock * 5.1) * 0.16 - 0.34, sin(clock * 3.7) * 0.22, sin(clock * 4.4) * 0.26) * daze
	var fight := Vector3(sin(clock * 8.0) * 0.12 - 0.20, sin(clock * 5.5) * 0.46, sin(clock * 6.7) * 0.20) * stuck
	_unsteady = Vector3(-0.42 * daze, 0, 0) + (wob + fight) * 0.55
	var hy := angle_difference(yaw, gait.hips)
	var tw := c[TW] + wob + fight + hurt
	var ph := TAU * gait.clock
	# the hips
	var low := lerpf(style.low, style.low_run, g) + daze * 0.07 + stuck * 0.16 + drag * 0.05
	var hip_turn := c[HT]
	rig.shift = Vector3(0, gait.bob - low + sit.y + lung * 0.3 - 0.03 * float_, 0) + c[HIP] \
			+ Basis(Vector3.UP, hy) * Vector3(gait.sway + sin(clock * 0.9) * 0.012 * (1.0 - g), 0, 0) + Vector3(sin(clock * 4.4) * 0.03 * daze, 0, 0)
	rig.turn[0] = Quaternion(Vector3.UP, hy + gait.twist + hip_turn.y) * Rig.euler(Vector3(lean.x * 0.45 + hip_turn.x + hurt.x * 0.25 - float(style.get("fold", 0.0)) * lerpf(0.45, 0.6, g), 0, lean.z * 0.5 - gait.roll + hip_turn.z + hurt.z * 0.3))
	# the chest
	var chest: Quaternion
	var counter := -cos(ph) * float(style.shoulder) * g
	var heave := sin(ph + 0.5) * float(style.heave) * g
	var over := Vector3(lean.x * 0.75 + lung + tw.x - 0.10 * drag, tw.y + counter, lean.z * 0.8 + heave + tw.z)
	var aims := not holds.is_empty()
	if aims:
		_raise = clampf(c[WT].z, 0.0, 1.0)
		var stance: Quaternion = (holds.carry.chest as Quaternion).slerp(holds.ready.chest, _raise)
		chest = Quaternion(Vector3.UP, over.y) * Quaternion(Vector3.RIGHT, pitch * lerpf(0.45, 1.0, _raise) + over.x) * Quaternion(Vector3.BACK, over.z) * stance
	else:
		chest = Quaternion(Vector3.UP, over.y + hy * 0.12) * Quaternion(Vector3.RIGHT, pitch * float(style.get("bow", 0.62)) + over.x - float(style.get("fold", 0.0))) * Quaternion(Vector3.BACK, over.z)
	var hips := rig.turn[0]
	var mid := hips.slerp(chest, 0.48)
	rig.turn[1] = hips.inverse() * mid
	rig.turn[2] = mid.inverse() * chest
	# the head looks where they look, a little late in turning
	if _yaw_was == INF:
		_yaw_was = yaw
	var turned := angle_difference(_yaw_was, yaw)
	_yaw_was = yaw
	_look.y = clampf((_look.y - turned) * exp(-float(style.look) * dt), -0.7, 0.7)
	var look := Vector3(pitch * float(style.get("nod", 0.92)) + tw.x * 0.25, _look.y + over.y * 0.12, over.z * 0.25) + c[HD] + Vector3(wob.x * 0.8, wob.y * 1.2, wob.z * 1.2)
	look.x -= 0.18 * drag
	if style.has("servo"):
		look = _by_servo(look, dt)
	var head := Quaternion(Vector3.UP, look.y) * Quaternion(Vector3.RIGHT, look.x) * Quaternion(Vector3.BACK, look.z)
	if aims:
		var kept: Quaternion = (holds.carry.head as Quaternion).slerp(holds.ready.head, _raise)
		head = Quaternion(Vector3.UP, look.y + over.y * 0.4) * Quaternion(Vector3.RIGHT, look.x) * Quaternion(Vector3.BACK, look.z) * kept
	var neck := chest.slerp(head, 0.35)
	rig.turn[3] = chest.inverse() * neck
	rig.turn[4] = neck.inverse() * head
	if style.has("spring_y"): # a body on a spring
		rig.slide(2, Vector3(0, clampf(-sit.y * float(style.spring_y), -0.05, 0.05), 0))
	# shoulders and hanging arms
	for i in 2:
		var x := 1.0 if i == 0 else -1.0
		var swing: float = -cos(ph + 0.25) * x * float(style.arm) * g * (float(style.get("load", 1.0)) if i == 0 else 1.0)
		var ahead := maxf(0.0, swing)
		var up_ := float_ * 0.55
		var drop: Array = style.hang if i == 0 else style.get("hang_l", style.hang)
		rig.turn[_arms[i][0] - 1] = Rig.euler(Vector3(0, x * (counter * 0.25), x * (0.05 * sin(ph * 2.0) * g + 0.10 * up_)))
		rig.turn[_arms[i][0]] = Rig.euler(Vector3(drop[0] + swing - 0.25 * lean.x + hurt.x * 0.5, 0, x * (-drop[1] + float(style.arm_out) * g + up_ + stuck * 0.25)))
		rig.turn[_arms[i][1]] = Rig.euler(Vector3(drop[2] + float(style.elbow) * g + ahead * 0.7 + up_ * 0.6, x * 0.17, x * -drop[3]))
		rig.turn[_hands[i]] = Quaternion(Vector3.RIGHT, -swing * 0.35)
		var shut: float = c[FI].x if i == 0 else c[FI].y
		for k in 3:
			var open: Quaternion = _open[i][k]
			rig.turn[_fingers[i][k]] = open.slerp(_closed[i][k], shut) if shut <= 1.0 else Quaternion.IDENTITY.slerp(_closed[i][k], shut)
	if hang.is_valid():
		hang.call(self)
	rig.run()
	if style.has("spring_y"):
		rig.below(1)


## An old motor turns the head: it waits, then turns all at once and settles.
func _by_servo(goal: Vector3, dt: float) -> Vector3:
	_servo_wait -= dt
	if _servo_wait <= 0.0 and _servo.distance_to(goal) > 0.07 or _servo.distance_to(goal) > 0.5:
		_servo = goal
		_servo_wait = 0.22
	return _servo_spring.step(_servo, dt)


func _pose_legs(here: Transform3D) -> void:
	var back := here.affine_inverse()
	var turned := back.basis.get_rotation_quaternion()
	var poses := []
	var lower := 0.0
	for f in gait.feet:
		var pose := gait.pose(f)
		poses.append([back * pose.origin, turned * pose.basis.get_rotation_quaternion()])
	if legs.is_valid():
		legs.call(self, poses)
	for i in 2:
		var f := gait.feet[i]
		if f.down:
			var goal: Vector3 = poses[i][0]
			var hip := rig.at[f.joint[0]]
			var out := Vector2(goal.x - hip.x, goal.z - hip.z).length()
			var most: float = f.long * 0.997
			lower = maxf(lower, hip.y - goal.y - sqrt(maxf(0.0, most * most - out * out)))
	_lowered = lerpf(_lowered, minf(lower, 0.22), 1.0 - exp(-20.0 * _dt)) # not all at once: a foot just leaving the floor would jerk the body down
	if _lowered > 0.0005: # both feet on the floor: the body comes down to them
		rig.shift.y -= _lowered
		rig.run()
		if style.has("spring_y"):
			rig.below(1)
	var hips := rig.bent[0]
	for i in 2:
		var f := gait.feet[i]
		var ahead: Vector3 = Basis(poses[i][1]) * Vector3.FORWARD
		var pole := hips * Vector3(f.right * float(style.get("knees", 0.12)), 0, -1) + Vector3(ahead.x, 0, ahead.z) * 0.5
		rig.limb(f.joint, poses[i][0], pole)
		rig.bent[f.bone] = poses[i][1]


func _pose_arms(pitch: float, dt: float) -> void:
	if not holds.is_empty():
		_hold_weapon(pitch, dt)
		return
	if carry.is_valid():
		carry.call(self, pitch)
		return
	var from := rig.at[3]
	var turn := Quaternion(Vector3.RIGHT, pitch * 0.75)
	for i in 2:
		var w: float = c[WT].x if i == 0 else c[WT].y
		if w <= 0.001:
			continue
		var goal := from + turn * c[HR + i]
		var hand: int = _hands[i]
		var held := turn * (Rig.euler(c[RR + i]) if grips[i] == null else grips[i] as Quaternion)
		_reach(i, rig.at[hand].lerp(goal, w), elbows[i], rig.bent[hand].slerp(held, w))
		if grips[i] != null:
			rig.wring(_arms[i][1], hand, 0.5 * w)
			rig.below(hand)


func _reach(i: int, goal: Vector3, elbow: Vector3, hand_turn: Quaternion) -> void:
	var hand: int = _hands[i]
	# the shoulder goes along a little
	var root: int = _arms[i][0]
	var to := goal - rig.at[root]
	var need: float = to.length() - (_arms[i][3] + _arms[i][4]) * 0.94
	if need > 0.0:
		rig.at[root] += to.normalized() * minf(need, 0.07)
	rig.limb(_arms[i], goal, elbow)
	rig.bent[hand] = hand_turn.normalized()
	rig.below(hand)


## Where the weapon is: at the shoulder, or carried across the body. Both hands follow it.
func _hold_weapon(pitch: float, _dt: float) -> void:
	var a: Dictionary = holds.carry
	var b: Dictionary = holds.ready
	var k := smoothstep(0.0, 1.0, _raise)
	var aim := Quaternion(Vector3.RIGHT, pitch)
	var some := Quaternion(Vector3.RIGHT, pitch * 0.35)
	var g := gait.going
	var ph := TAU * gait.clock
	var pump: float = style.get("pump", 1.0) # how much a carried weapon swings across them in a run
	var jog := Vector3(sin(ph) * 0.028, -absf(sin(ph)) * 0.03, cos(ph) * 0.02) * g * lerpf(pump, 1.0, k) + (style.get("port", Vector3.ZERO) as Vector3) * (1.0 - k)
	var tilt := Vector3(sin(ph * 2.0 - 0.6) * 0.05, sin(ph - 0.4) * 0.09, cos(ph - 0.4) * 0.08) * g * lerpf(pump, 0.25, k) + _unsteady
	var spot: Vector3 = rig.at[3] + Vector3(_unsteady.y * -0.12, _unsteady.x * 0.20, 0) + (some * (a.from_neck as Vector3)).lerp(aim * (b.from_neck as Vector3), k) + aim * c[GP] + jog * (1.0 - 0.6 * k)
	var turn: Quaternion = (some * Rig.euler(tilt) * (a.turn as Quaternion)).slerp(aim * Rig.euler(c[GR] + tilt) * (b.turn as Quaternion), k).normalized()
	for i in 2:
		var w: float = 0.0 if i == 0 else c[WT].y # the left hand may leave it
		var place: Vector3 = (a.hands[i][0] as Vector3).lerp(b.hands[i][0], k)
		var held: Quaternion = (turn * (a.hands[i][1] as Quaternion).slerp(b.hands[i][1], k)).normalized()
		var goal := spot + turn * place
		var elbow: Vector3 = (a.elbows[i] as Vector3).lerp(b.elbows[i], k)
		for n in 3:
			rig.turn[_fingers[i][n]] = (a.fingers[i][n] as Quaternion).slerp(b.fingers[i][n], k)
		if w > 0.0:
			goal = goal.lerp(rig.at[3] + some * c[HL], w)
			held = held.slerp(Rig.euler(c[RL]) * rig.bent[2] * Quaternion(Vector3.RIGHT, 0.6), w)
			elbow = elbow.lerp(elbows[1], w)
		_reach(i, goal, elbow, held)
	var gun: int = rig.id["weapon"]
	rig.bent[gun] = turn
	rig.at[gun] = spot
	var hand: int = _hands[0]
	rig.slide(gun, rig.bent[hand].inverse() * (spot - rig.at[hand]) )


## The weapon as it stands when it is raised, whatever the arms are still doing: shots leave from there.
func raised_weapon(pitch: float) -> Transform3D:
	var b: Dictionary = holds.ready
	var aim := Quaternion(Vector3.RIGHT, pitch)
	return Transform3D(Basis((aim * (b.turn as Quaternion)).normalized()), rig.at[3] + aim * (b.from_neck as Vector3))


# ---- dying

## The way this hero falls: bones -> curves of turns in degrees, "hips" the place of the hips.
func die(way: Dictionary) -> void:
	_fall = {"way": way, "t": 0.0, "from": [], "shift": rig.shift, "slide": Vector3(_v.x, 0, _v.z) * 0.10}
	var into := Basis(Vector3.UP, -world.basis.get_euler().y)
	_fall.slide = into * _fall.slide
	for b in rig.count:
		var p := rig.up[b]
		_fall.from.append(rig.turn[b] if b == 0 or b in rig.loose else (rig.bent[p].inverse() * rig.bent[b]).normalized())
	_fall.from[0] = rig.bent[0]


## On their feet again after a fall: from how they lie or kneel now, over `seconds`.
func wake(seconds: float) -> void:
	_woken = {"shift": rig.shift, "turns": []}
	for b in rig.count:
		var p := rig.up[b]
		_woken.turns.append(rig.turn[b] if b == 0 or b in rig.loose else (rig.bent[p].inverse() * rig.bent[b]).normalized())
	reset()
	_waking = seconds
	_wake_time = seconds


func _wake_on(dt: float) -> void:
	_waking = maxf(0.0, _waking - dt)
	var k := smoothstep(0.0, 1.0, _waking / _wake_time)
	var turns: Array[Quaternion] = []
	for b in rig.count:
		var p := rig.up[b]
		turns.append(rig.turn[b] if b == 0 or b in rig.loose else (rig.bent[p].inverse() * rig.bent[b]).normalized())
	for b in rig.count:
		rig.turn[b] = turns[b].slerp(_woken.turns[b], k)
	rig.shift = rig.shift.lerp(_woken.shift, k)
	rig.run()


func is_dying() -> bool:
	return not _fall.is_empty()


func die_step(dt: float, floor_drop := 0.0) -> void:
	if _fall.is_empty() or dt <= 0.0:
		return
	_fall.t += dt
	var t: float = _fall.t
	world = figure.global_transform
	if t > 4.0 and t < 4.0 + dt * 1.5 or t < 4.0:
		var way: Dictionary = _fall.way
		var k := smoothstep(0.0, 0.22, t)
		for b in rig.count:
			var goal := Quaternion.IDENTITY
			var name_ := rig.skeleton.get_bone_name(b)
			if way.has(name_):
				var d: Vector3 = way[name_].at(t)
				goal = Rig.euler(d * (PI / 180.0))
			elif name_.begins_with("fingers") or name_.begins_with("tips") or name_.begins_with("thumb"):
				var i := 0 if name_.ends_with("R") else 1
				goal = _open[i][(_fingers[i] as Array).find(b)]
			rig.turn[b] = (_fall.from[b] as Quaternion).slerp(goal, k)
		rig.shift = (_fall.shift as Vector3).lerp(way.place.at(t), k) + (_fall.slide as Vector3) * (1.0 - exp(-4.0 * t))
		rig.run()
		var lift := 0.0
		for pair: Array in style.thick:
			lift = maxf(lift, floor_drop + pair[1] - rig.at[rig.id[pair[0]]].y)
		if lift > 0.0:
			rig.shift.y += lift
			rig.run()
		for i in 2: # an arm that comes to lie on the floor: how much, and how far from the shoulder
			var lay: String = "layR" if i == 0 else "layL"
			if way.has(lay):
				var l: Vector3 = way[lay].at(t)
				if l.x > 0.0:
					var root := rig.at[_arms[i][0]]
					var hand: int = _hands[i]
					rig.limb(_arms[i], rig.at[hand].lerp(Vector3(root.x + l.y, floor_drop + 0.05, root.z + l.z), l.x), Vector3(0, 1, 0.3))
					rig.bent[hand] = rig.bent[_arms[i][1]]
					rig.below(hand)
		if way.has("layW"): # and the weapon beside them: how much, which way it points (degrees), how far to the right
			var l: Vector3 = way.layW.at(t)
			var w: int = rig.id["weapon"]
			if l.x > 0.0:
				rig.bent[w] = rig.bent[w].slerp(Quaternion(Vector3.UP, deg_to_rad(l.y)) * Quaternion(Vector3.BACK, PI / 2.0), l.x)
				rig.at[w] = rig.at[w].lerp(Vector3(rig.at[w].x + l.z, floor_drop + 0.05, rig.at[w].z), l.x)
				rig.below(w)
		links.floor_ = world.origin.y + floor_drop + 0.03
		links.step(rig, world, minf(dt, 0.05))
		links.floor_ = -INF
		rig.finish()
