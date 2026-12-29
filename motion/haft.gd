extends RefCounted
## A long haft in two fists: a hammer, an axe. Whoever poses it says where the haft is; how each hand lies on it follows
## from where its forearm comes from, so a wrist is never bent more than a real one: the knuckles go on the way the
## forearm goes, both thumbs lie towards the head, and what is left over is taken up by the haft lying across the palm.
## Then the upper hand carries it from below and the lower one holds it from above, as people hold such things.

const Rig := preload("res://motion/rig.gd")
const Springs := preload("res://motion/springs.gd")
const LIES := 0.14 # radians the haft crosses the palm, at ease
const MOST := [-0.30, 0.55] # and at least and at most
const TAKES := 0.70 # how much of a slanting forearm the palm takes up
const COCKED := 0.16 # radians a gripping hand is bent back at the wrist

var rig: Rig
var seat := [Vector2(0.079, 0.055), Vector2(0.079, 0.059)] ## the middle of the haft in each hand: along the fingers, into the palm
var bends := [0.0, 0.0] ## how far each wrist was bent last, radians
var sides := [0.0, 0.0] ## how much of the bend goes to the side
var elbows := [Vector3.ZERO, Vector3.ZERO] ## where the arm of each has its elbow by lay()
var rolls := [0.0, 0.0] ## how far lay() rolled each forearm, radians
var lies := [LIES, LIES] ## how far aslant it lay across each palm last, radians
var _stands: Array[Basis] = [Basis.IDENTITY, Basis.IDENTITY] # each hand in the model: along the fingers, into the palm, to the little finger

var _flat := [Vector3.ZERO, Vector3.ZERO] # which way round it each hand went last
var _fore := [Vector3.ZERO, Vector3.ZERO]
var _swing := [Springs.Spring.new(6.0, 0.9), Springs.Spring.new(6.0, 0.9)] # x: round the haft, y: across the palm


func _init(r: Rig) -> void:
	rig = r
	for i in 2:
		_stands[i] = rig.palm(i)
		var s := "RL"[i]
		if rig.id.has("fingers%s1a" % s): # it has knuckles: those say it better
			var along := Vector3.ZERO
			for f in 4:
				along += (rig.home[rig.id["fingers%s%db" % [s, f + 1]]] - rig.home[rig.id["fingers%s%da" % [s, f + 1]]]).normalized()
			along = along.normalized()
			var small: Vector3 = rig.home[rig.id["fingers%s4a" % s]] - rig.home[rig.id["fingers%s1a" % s]]
			small = (small - along * small.dot(along)).normalized()
			_stands[i] = Basis(along, along.cross(small) * (1.0 if i == 0 else -1.0), small)


## Hand `i`, or both, goes straight to where it belongs next time, without turning there.
func clear(i := -1) -> void:
	for n in 2:
		if i < 0 or n == i:
			_flat[n] = Vector3.ZERO


## Hand `i` round the haft at `spot`, its head to `up`, the arm (Rig.joint) from `root`, its elbow to `pole`:
## [where the wrist goes, how the hand is turned]. A hand turns round the haft on a spring, `rate` swings a second:
## where the forearm comes along the haft the best way to hold it can change in no time, and no hand does.
func take(i: int, spot: Vector3, up: Vector3, arm: Array, root: Vector3, pole: Vector3, dt := 0.0, rate := 6.0) -> Array:
	var side := 1.0 if i == 0 else -1.0
	var before: Vector3 = _flat[i] - up * (_flat[i] as Vector3).dot(up)
	var fresh := before.length_squared() < 0.0001
	before = before.normalized()
	var fore: Vector3 = (spot - root).normalized() if fresh else _fore[i]
	var flat := Vector3.ZERO
	var across := 0.0
	var got := []
	for n in 5:
		flat = fore - up * fore.dot(up)
		# a forearm that comes along the haft says little about the way round it: then the elbow does, and how it was held
		var from_elbow := pole - up * pole.dot(up)
		var vague := 1.0 - flat.length()
		flat = flat - from_elbow.normalized() * 0.12 * vague + (Quaternion(up, -COCKED * side) * before * 0.80 * vague if not fresh else Vector3.ZERO)
		flat = Quaternion(up, COCKED * side) * flat.normalized()
		var slant := asin(clampf(fore.dot(up), -1.0, 1.0))
		across = clampf(LIES + (slant - LIES) * TAKES, MOST[0], MOST[1])
		got = _held(i, spot, up, flat, across, arm, root, pole)
		fore = fore.lerp(got[2], 0.75).normalized()
	var s: Springs.Spring = _swing[i]
	if fresh:
		s.v = Vector3.ZERO
		s.x = Vector3(0, across, 0)
	else:
		var left := -before.signed_angle_to(flat, up)
		if absf(left - s.x.x) > PI: # half round: it goes on the way it went
			left += TAU * signf(s.x.x - left)
		s.x.x = left
		if dt > 0.0: # and not the same moment once more
			s.rate = rate * (1.0 + 1.5 * smoothstep(0.85, 1.4, bends[i])) # sooner when the wrist hurts
			s.step(Vector3(0, across, 0), dt)
	flat = Quaternion(up, s.x.x) * flat
	got = _held(i, spot, up, flat, s.x.y, arm, root, pole)
	_flat[i] = flat
	_fore[i] = fore
	var hand: Basis = got[1]
	bends[i] = (got[2] as Vector3).angle_to(hand.x)
	lies[i] = s.x.y
	return [got[0], (hand * _stands[i].inverse()).get_rotation_quaternion()]


## The same for a thin shaft that is thrust along the forearm as often as it is held across it: no spring and no memory,
## so the same arm always holds it the same way. The forearm rolls to it as far as one does, then the shaft lies aslant in
## the palm as far as it may, and the wrist bends for what is left.
func lay(i: int, spot: Vector3, up: Vector3, arm: Array, root: Vector3, pole: Vector3, slants := [-0.40, 0.66]) -> Array:
	var hold: Vector2 = seat[i]
	var fore := (spot - root).normalized()
	var wrist := spot - fore * hold.x
	var hand := Basis.IDENTITY
	var flat := hand
	var elbow := root
	for n in 4:
		var a: float = arm[3]
		var b: float = arm[4]
		var way := wrist - root
		var far := clampf(way.length(), absf(a - b) + 0.03, (a + b) * 0.998)
		way = way.normalized()
		var out := pole - way * pole.dot(way)
		out = out.normalized() if out.length_squared() > 0.0001 else Vector3.UP.cross(way).normalized()
		var on := (a * a - b * b + far * far) / (2.0 * far)
		elbow = root + way * on + out * sqrt(maxf(0.0, a * a - on * on))
		fore = (root + way * far - elbow).normalized()
		hand = Rig._frame(fore, out) * (arm[6] as Basis) * (_stands[i] as Basis)
		flat = hand
		var aside := up - fore * up.dot(fore)
		var thumb := -hand.z - fore * (-hand.z).dot(fore)
		var roll := thumb.signed_angle_to(aside, fore) * smoothstep(0.08, 0.45, aside.length())
		hand = Basis(fore, clampf(roll, -1.5, 1.5)) * hand
		var across := clampf(atan2(up.dot(hand.x), up.dot(-hand.z)), slants[0], slants[1])
		var lies_so := -hand.z * cos(across) + hand.x * sin(across)
		if lies_so.dot(up) > -0.999:
			hand = Basis(Quaternion(lies_so.normalized(), up.normalized())) * hand
		lies[i] = across
		wrist = wrist.lerp(spot - hand.x * hold.x - hand.y * hold.y, 0.85 if n < 3 else 1.0)
	bends[i] = fore.angle_to(hand.x)
	sides[i] = asin(clampf(fore.dot(hand.z), -1.0, 1.0))
	elbows[i] = elbow
	var by := (hand * flat.inverse()).get_rotation_quaternion()
	rolls[i] = wrapf(2.0 * atan2(Vector3(by.x, by.y, by.z).dot(fore), by.w), -PI, PI)
	return [wrist, (hand * _stands[i].inverse()).get_rotation_quaternion()]


## [the wrist, the hand, the way of the forearm] of a hand whose knuckles go to `flat`, the haft `across` its palm.
func _held(i: int, spot: Vector3, up: Vector3, flat: Vector3, across: float, arm: Array, root: Vector3, pole: Vector3) -> Array:
	var along := flat * cos(across) + up * sin(across)
	var thumb := up * cos(across) - flat * sin(across)
	var palm := along.cross(-thumb) * (1.0 if i == 0 else -1.0)
	var wrist := spot - along * (seat[i] as Vector2).x - palm * (seat[i] as Vector2).y
	# the elbow, as Rig.limb() will have it
	var a: float = arm[3]
	var b: float = arm[4]
	var way := wrist - root
	var far := clampf(way.length(), absf(a - b) + 0.03, (a + b) * 0.998)
	way = way.normalized()
	var out := pole - way * pole.dot(way)
	out = out.normalized() if out.length_squared() > 0.0001 else Vector3.UP.cross(way).normalized()
	var on := (a * a - b * b + far * far) / (2.0 * far)
	var elbow := root + way * on + out * sqrt(maxf(0.0, a * a - on * on))
	return [wrist, Basis(along, palm, -thumb), (wrist - elbow).normalized()]


## The way of a haft whose head points `up`, its striking faces to `face`: its axes as the model of it has them, x through the faces, y to the head.
static func frame(up: Vector3, face: Vector3) -> Basis:
	var y := up.normalized()
	var x := (face - y * face.dot(y)).normalized()
	return Basis(x, y, x.cross(y))


## The same, the faces the way it goes in a level sweep, rolled on by `roll` radians.
static func swept(up: Vector3, roll := 0.0) -> Basis:
	var y := up.normalized()
	var x := Vector3.UP.cross(y)
	x = x.normalized() if x.length_squared() > 0.0025 else Vector3.LEFT
	return Basis(y, roll) * Basis(x, y, x.cross(y))
