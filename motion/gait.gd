extends RefCounted
## Legs. A foot that is down stays where it is in the world until it is lifted, so it cannot slide; a lifted
## one flies to where the body will be when it lands. How fast the steps come follows from the real speed.
## Everything is kept in the space of what the hero stands on: the world, or the cart they ride.

const Rig := preload("res://motion/rig.gd")
const STEP := 0.24 # seconds of a step that only puts a foot back in place


class Foot:
	var right := 1.0 # -1 for the left one
	var joint: Array
	var bone := 0
	var ankle := Vector3.ZERO # from the ball of the foot, standing flat
	var thigh := Vector3.ZERO # where the leg starts, in the model
	var long := 1.0
	var down := true
	var spot := Vector3.ZERO # the ball of the foot
	var yaw := 0.0
	var from := Vector3.ZERO
	var from_yaw := 0.0
	var s := 1.0 # how far through the air, 0 to 1
	var began := 0.0 # on the clock of the steps
	var land := 0.0
	var lift := 0.0
	var heel := 0.0 # how far it is raised, radians
	var from_heel := 0.0
	var up := 0.0 # metres off the floor
	var ground := INF # height of the floor where it is going to land, INF: not looked yet
	var turned := false # they set off or stopped in the middle of this step
	var off := Vector3.ZERO # what is left of where it was going before that


var style: Dictionary
var feet: Array[Foot] = []
var clock := 0.0 ## counts strides: the right foot lands at whole numbers, the left halfway
var going := 0.0 ## 0 standing .. 1 full speed, eased
var duty := 0.6
var stride := 1.0 # strides a second now
var walking := false
var aloft := false ## off the ground in the picture before
var steps := 0 ## feet put down so far
var landed := 0.0 ## how hard the last one came down, for this frame only
var hips := 0.0 ## which way the hips point, in the world
var bob := 0.0
var sway := 0.0
var roll := 0.0
var twist := 0.0
var pivot := [Vector2.ZERO, Vector2.ZERO] ## right, left: how far a planted foot is turned on its ball, and its heel up, radians


func _init(rig: Rig, how: Dictionary) -> void:
	style = how
	for s: String in ["R", "L"]:
		var f := Foot.new()
		f.right = 1.0 if s == "R" else -1.0
		f.joint = rig.joint("thigh" + s, "shin" + s, "foot" + s, Vector3.FORWARD)
		f.bone = rig.id["foot" + s]
		var a := rig.home[f.bone]
		f.thigh = rig.home[rig.id["thigh" + s]]
		f.ankle = Vector3(0, a.y, style.get("ball", 0.12))
		f.long = f.joint[3] + f.joint[4]
		feet.append(f)


## Where a foot belongs when nothing else is asked, on the floor, from the middle of the body.
func _own(f: Foot, facing: float, still: float) -> Vector3:
	var wide: float = lerpf(style.narrow, style.wide, still)
	var stagger: float = style.stagger * -f.right * still
	return Basis(Vector3.UP, facing) * Vector3(f.right * wide, 0, -stagger - f.ankle.z + 0.02)


func plant(body: Vector3, yaw: float) -> void:
	hips = yaw + style.turned
	walking = false
	going = 0.0
	for f in feet:
		f.down = true
		f.s = 1.0
		f.heel = 0.0
		f.up = 0.0
		f.ground = INF
		f.spot = body + _own(f, hips, 1.0)
		f.yaw = hips - f.right * style.toes


## `body`: the feet of the player; `v` how they move over the floor; `yaw` where they look.
func step(body: Vector3, v: Vector3, yaw: float, dt: float, floor_at: Callable, hurry := 1.0) -> void:
	landed = 0.0
	aloft = false
	var speed := Vector2(v.x, v.z).length()
	var full := clampf(speed / 7.0, 0.0, 1.15)
	going = lerpf(going, full, 1.0 - exp(-11.0 * dt))
	stride = lerpf(style.slow, style.fast, clampf((full - 0.25) / 0.75, 0.0, 1.0)) * hurry
	var reach: float = lerpf(style.reach * 0.8, style.reach, full)
	duty = clampf(reach * stride / maxf(speed, 0.1), 0.2, 0.62)
	var was := walking
	walking = speed > (0.45 if walking else 0.8)
	var way := Vector3(v.x, 0, v.z) / maxf(speed, 0.01)

	# the hips turn towards where they walk; going back they stay ahead
	var side := angle_difference(yaw, atan2(-v.x, -v.z)) if walking else 0.0
	if walking:
		var limit: float = style.get("open", 1.02)
		if absf(side) > (1.75 if hips_back else 1.95):
			hips_back = true
		elif absf(side) < 1.45:
			hips_back = false
		if hips_back:
			side = angle_difference(PI, side)
		side = clampf(side, -limit, limit)
	else:
		hips_back = false
		var mean := lerp_angle(feet[0].yaw + style.toes, feet[1].yaw - style.toes, 0.5)
		side = clampf(angle_difference(yaw, mean) * 0.6 + style.turned * 0.4, -0.75, 0.75)
	hips = yaw + clampf(angle_difference(yaw, hips), -1.3, 1.3)
	hips = lerp_angle(hips, yaw + side, 1.0 - exp(-(13.0 if walking else 8.0) * dt))

	if walking and not was: # the foot that is further behind goes first
		var first := 0
		if (feet[0].spot - body).dot(way) > (feet[1].spot - body).dot(way):
			first = 1
		if feet[1 - first].down and feet[first].down:
			clock = floorf(clock) + 1.0 + (0.0 if first == 0 else 0.5) - (1.0 - duty) * 0.75
			feet[first].lift = clock
			feet[1 - first].lift = clock + 0.5
		elif not (feet[0].down and feet[1].down): # one is still on its way down: the clock follows it, it lands as it was going to
			var i := 0 if not feet[0].down and (feet[1].down or feet[0].s >= feet[1].s) else 1
			var f := feet[i]
			var other := feet[1 - i]
			f.land = floorf(clock) + 1.0 + 0.5 * i
			f.lift = f.land + duty
			f.began = f.land - (1.0 - duty)
			clock = f.land - (1.0 - f.s) * (1.0 - duty)
			if other.down:
				other.lift = maxf(clock, f.land + duty - 0.5)
			else:
				other.land = f.land + 0.5
				other.lift = other.land + duty
				other.began = clock - other.s / maxf(0.01, 1.0 - other.s) * (other.land - clock)
	if walking != was:
		for f in feet:
			f.turned = not f.down
	if walking:
		clock += stride * dt
	elif was:
		clock = fmod(clock, 64.0)
		for f in feet:
			f.lift = 0.0
			f.land = 0.0 # was told on the clock before: kept, a foot still in the air would aim 64 strides away

	for f in feet:
		var other := feet[1] if f == feet[0] else feet[0]
		if f.down:
			_stand(f, other, body, v, speed, yaw, dt)
		if not f.down:
			_swing(f, body, v, speed, way, dt, floor_at)

	# the body over the feet
	var mid := clock - duty * 0.5
	var c := cos(TAU * mid)
	bob = -cos(TAU * 2.0 * mid) * style.bob * going
	sway = c * style.sway * going
	roll = c * style.roll * going
	twist = cos(TAU * (clock + 0.02)) * style.twist * going * (-1.0 if hips_back else 1.0)


var hips_back := false


func _stand(f: Foot, other: Foot, body: Vector3, v: Vector3, speed: float, yaw: float, dt: float) -> void:
	var root := body + Basis(Vector3.UP, hips) * Vector3(f.thigh.x, 0, 0)
	var off := Vector2(f.spot.x - root.x, f.spot.z - root.z)
	if walking:
		var far: float = f.long * 1.02
		var trailing := off.x * v.x + off.y * v.z < 0.0
		if clock >= f.lift or trailing and off.length() > minf(far * 0.93, float(style.reach) * 0.64) or off.length() > far * 1.12:
			_lift(f, (0.0 if f.right > 0.0 else 0.5))
			return
		# the heel comes up as the body passes over it
		var u := 1.0 - (f.lift - clock) / maxf(duty, 0.01)
		var goal: float = style.push * smoothstep(0.45, 1.0, u) * (0.45 + 0.55 * going)
		if hips_back:
			goal = style.push * 0.7 * (1.0 - smoothstep(0.0, 0.45, u))
		f.heel = lerpf(f.heel, goal, 1.0 - exp(-30.0 * dt))
		return
	f.heel = lerpf(f.heel, 0.0, 1.0 - exp(-14.0 * dt))
	var ought := body + _own(f, yaw + style.turned, 1.0)
	var wrong := Vector2(f.spot.x - ought.x, f.spot.z - ought.z).length()
	var turned := absf(angle_difference(f.yaw, yaw + style.turned - f.right * style.toes))
	var worst := wrong + turned * 0.28
	if (other.down and worst > 0.17 or worst > 0.75) and speed < 0.8:
		f.down = false
		f.ground = INF
		f.off = Vector3.ZERO
		f.s = 0.0
		f.from = f.spot
		f.from_yaw = f.yaw
		f.from_heel = f.heel
		f.land = 0.0


func _lift(f: Foot, half: float) -> void:
	f.down = false
	f.ground = INF
	f.off = Vector3.ZERO
	f.s = 0.0
	f.from = f.spot
	f.from_yaw = f.yaw
	f.from_heel = f.heel
	f.began = clock
	f.land = ceilf(clock + 0.16 - half) + half
	f.lift = f.land + duty


func _swing(f: Foot, body: Vector3, v: Vector3, speed: float, way: Vector3, dt: float, floor_at: Callable) -> void:
	var left := 0.0
	if walking:
		if f.land <= clock - 1.0 or f.land == 0.0: # was only being put back in place
			f.land = ceilf(clock + 0.1 - (0.0 if f.right > 0.0 else 0.5)) + (0.0 if f.right > 0.0 else 0.5)
			f.began = clock - f.s / maxf(0.01, 1.0 - f.s) * (f.land - clock)
			f.lift = f.land + duty
		f.s = clampf((clock - f.began) / maxf(f.land - f.began, 0.01), f.s, 1.0)
		left = clampf(f.land - clock, 0.0, 1.0) / stride
	else:
		f.s = minf(1.0, f.s + dt / STEP)
		left = (1.0 - f.s) * STEP
	var still := 0.0 if walking else 1.0
	var facing: float = hips if walking else hips_goal(f)
	var goal := body + v * left + _own(f, facing, still)
	if walking:
		goal += Vector3(v.x, clampf(v.y, -speed, speed), v.z) * (duty / stride * 0.46) # on a slope along it
	var s := f.s
	var smooth := s * s * (3.0 - 2.0 * s)
	var e := lerpf(s, smooth, style.snap if walking else 1.0)
	var here := f.from.lerp(goal, e)
	f.yaw = lerp_angle(f.from_yaw, facing - f.right * style.toes, smooth)
	# down to where it lands from the first moment, on stairs too: a height found on the way would throw the leg up
	var floor_: float = floor_at.call(goal, body.y)
	f.ground = floor_ if f.ground == INF or s >= 1.0 else lerpf(f.ground, floor_, 1.0 - exp(-30.0 * dt))
	here.y = lerpf(f.from.y, f.ground, smooth)
	if f.turned: # another place to go to: over there bit by bit, not at once
		f.turned = false
		f.off = Vector3(f.spot.x - here.x, 0, f.spot.z - here.z).limit_length(1.0)
	f.off *= exp(-18.0 * dt)
	here += f.off
	var high: float = lerpf(0.07, style.high, going) if walking else 0.075
	if hips_back:
		high *= 0.6
	f.up = high * sin(PI * pow(s, style.get("early", 0.75)))
	# the toes hang, then come up to meet the floor
	var meet: float = (0.25 if hips_back else -style.meet) * going
	f.heel = lerpf(f.from_heel + (style.kick * going if not hips_back else 0.0) * sin(PI * minf(1.0, s * 1.6)), meet, smoothstep(0.25, 0.85, s))
	f.spot = here
	if f.s >= 1.0:
		f.down = true
		f.up = 0.0
		f.ground = INF
		steps += 1
		landed = maxf(landed, 0.35 + 0.65 * going)


func hips_goal(_f: Foot) -> float:
	return _yaw_goal


var _yaw_goal := 0.0


## Off the ground: the legs hang or tuck. `rising` 1 going up .. -1 coming down.
func fly(body: Vector3, yaw: float, v: Vector3, rising: float, dt: float) -> void:
	walking = false
	going = lerpf(going, 0.0, 1.0 - exp(-4.0 * dt))
	bob = lerpf(bob, 0.0, 1.0 - exp(-8.0 * dt))
	sway = lerpf(sway, 0.0, 1.0 - exp(-8.0 * dt))
	roll = lerpf(roll, 0.0, 1.0 - exp(-8.0 * dt))
	twist = lerpf(twist, 0.0, 1.0 - exp(-8.0 * dt))
	hips = lerp_angle(hips, yaw + style.turned * 0.5, 1.0 - exp(-7.0 * dt))
	var r := 0.5 + 0.5 * rising
	var turn := Basis(Vector3.UP, hips)
	for f in feet:
		var tuck: Vector3 = (style.tuck_r if f.right > 0.0 else style.tuck_l) # side, up, ahead
		var drop: Vector3 = style.drop
		var to := Vector3(f.right * lerpf(drop.x, tuck.x, r), lerpf(drop.y, tuck.y, r), -lerpf(drop.z * f.right, tuck.z, r) - f.ankle.z)
		var goal := body + turn * to
		if f.down or not aloft: # leaves from where it stood, or from where it was in the middle of a step
			f.down = false
			f.from = f.spot - body
			f.s = 0.0
		f.s = minf(1.0, f.s + dt * 7.0)
		var rel := f.spot - body - Vector3(v.x, 0, v.z) * dt * 0.0
		if f.s < 1.0 and f.from != Vector3.INF:
			rel = f.from.lerp(goal - body, f.s * f.s * (3.0 - 2.0 * f.s))
		else:
			rel = rel.lerp(goal - body, 1.0 - exp(-14.0 * dt))
		f.spot = body + rel
		f.up = 0.0
		f.heel = lerpf(f.heel, lerpf(0.35, 0.85, r), 1.0 - exp(-10.0 * dt))
		f.yaw = lerp_angle(f.yaw, hips - f.right * style.toes, 1.0 - exp(-10.0 * dt))
	aloft = true


## Back on the ground: the feet are put down where they are.
func touch(body: Vector3) -> void:
	for f in feet:
		f.down = true
		f.s = 1.0
		f.spot.y = body.y
		f.up = 0.0
		f.ground = INF
		f.lift = clock + (0.12 if f.right > 0.0 else 0.4)
	steps += 1
	landed = 1.0


func aim_hips(yaw: float) -> void:
	_yaw_goal = yaw + style.turned


## The ankle of a foot, and how the foot is turned, in the space the feet are kept in.
func pose(f: Foot) -> Transform3D:
	var on: Vector2 = pivot[0 if f.right > 0.0 else 1] * (1.0 - going)
	var turn := Basis(Vector3.UP, f.yaw + on.x) * Basis(Vector3.RIGHT, -f.heel - on.y)
	return Transform3D(turn, f.spot + Vector3(0, f.up, 0) + turn * f.ankle)
