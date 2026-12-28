extends "res://motion/arms.gd"
## Your own arms round something long and heavy: the thing goes on springs of its own, slower at its far end, and the
## hands go where it is. A hand may let go of it (`hold`), slide along it (`on`), and then moves as arms.gd has it.

const Haft := preload("res://motion/haft.gd")

var haft: Haft
var thing: Node3D ## the heavy thing, a child of the head
var spot := Vector3.ZERO ## where its lower grip should be, from the eyes
var way := Quaternion.IDENTITY ## and how it is turned: y to its head
var hold := [1.0, 1.0] ## how much each hand is on it
var on := [0.55, 0.0] ## metres up the haft from the lower grip
var off := [Vector3.ZERO, Vector3.ZERO] ## how far a hand is lifted off it on its way past the other one, from the eyes
var zero := 0.0 ## where the lower grip is on the model of the thing
var speed := 0.0 ## 1: as fast as it goes, 0: coming to rest
var regrip := 5.0 ## how soon a hand comes round the haft in a quick move, swings a second
var slack := 0.35 ## 1: it swings far past
var shoulder := Vector3(0.245, -0.300, -0.030) ## the right one
var wings := [Vector3(0.75, -0.62, 0.30), Vector3(0.75, -0.62, 0.30)] ## where the elbows point, both said of the right one
var sink := Vector3.ZERO ## all of it together, shoulders too, from where it belongs: taken up from below
var pose := Transform3D() ## where the thing is, from the eyes

var _at := Springs.Spring.new(9.0, 0.8)
var _turned := Swivel.new()
var _on := [0.55, 0.0]
var _slid := [Springs.Spring.new(3.0, 0.95), Springs.Spring.new(3.0, 0.95)]
var _wing := [Springs.Spring.new(4.5, 0.85), Springs.Spring.new(4.5, 0.85)]
var _there := [Springs.Spring.new(4.0, 0.9), Springs.Spring.new(4.0, 0.9)] # the shoulders of arms that hold it
var _pull := Vector3.ZERO
var _twist := Vector3.ZERO
var _aim := Vector3.ZERO # `spot` as muscles follow it


func _init(f: Node3D, hero: String) -> void:
	super(f, hero)
	haft = Haft.new(rig)
	tips = [1.0, 1.0]
	softness = 0.065


## A blow on the thing itself, metres a second and radians a second.
func strike(by: Vector3, turn := Vector3.ZERO) -> void:
	_pull += by
	_twist += turn


func _bare(fall: Transform3D) -> void:
	var dt := _dt
	_at.rate = lerpf(lerpf(2.6, 2.1, slack), 12.0, speed)
	_at.damp = lerpf(0.78, 0.60, slack)
	if _fresh:
		_at.x = spot
		_at.v = Vector3.ZERO
		_turned.x = way
		_turned.v = Vector3.ZERO
		_aim = spot
		_pull = Vector3.ZERO
		_twist = Vector3.ZERO
		_on = on.duplicate()
		haft.clear()
		for i in 2:
			_slid[i].x = Vector3(on[i], 0, 0)
			_slid[i].v = Vector3.ZERO
		for i in 2:
			_wing[i].x = _side(i, wings[i])
			_wing[i].v = Vector3.ZERO
			_there[i].x = _side(i, shoulder)
			_there[i].v = Vector3.ZERO
	_aim = _aim.lerp(spot, 1.0 - exp(-dt / LEAD))
	var part := 1.0 - exp(-dt / PUSH)
	_at.v += _pull * part
	_turned.v += _twist * part
	_pull *= 1.0 - part
	_twist *= 1.0 - part
	_at.step(_aim, dt)
	_turned.step(way, lerpf(lerpf(2.3, 1.9, slack), 10.0, speed), lerpf(0.70, 0.50, slack), dt)
	# it rides with the steps: down on every foot, from side to side on every second
	var ph := TAU * clock
	var ride := Vector3(sin(ph) * pump * 0.45, -absf(cos(ph)) * pump * 0.55 + pump * 0.3, cos(ph * 2.0) * pump * 0.25) * going
	var rock := Quaternion.from_euler(Vector3(cos(ph * 2.0 - 0.7) * 0.8, sin(ph - 0.6) * 1.1, -sin(ph - 0.5) * 1.3) * pump * going)
	var turn := Basis(moved.basis.get_rotation_quaternion() * rock * _turned.x)
	pose = fall * Transform3D(turn, moved * (_at.x + ride + sink))
	for i in 2:
		_slid[i].rate = lerpf(2.6, 9.0, speed)
		_on[i] = _slid[i].step(Vector3(on[i], 0, 0), dt).x
	super(fall)
	if thing:
		thing.transform = pose * Transform3D(Basis.IDENTITY, Vector3(0, -zero, 0))


func _arm(i: int, fall: Transform3D, back: Transform3D, dt: float) -> void:
	var k: float = hold[i]
	if k < 1.0:
		super(i, fall, back, dt)
	else: # it is taken along, so that it lets go from where it is
		place[i].x = goal[i]
		place[i].v = Vector3.ZERO
		swivel[i].x = facing[i]
		swivel[i].v = Vector3.ZERO
		_led[i] = goal[i]
		_spot[i] = Vector3.INF
		_same(_root[i], _there[i])
		_same(_pole[i], _wing[i])
	if k <= 0.0: # and takes hold again from where the free arm is
		_same(_there[i], _root[i])
		_same(_wing[i], _pole[i])
		haft.clear(i)
		return
	var hand: int = _hands[i]
	var goes := smoothstep(0.0, 1.0, k)
	var free := [rig.at[hand], rig.bent[hand], rig.at[_arms[i][0]]]
	var grip := pose * Vector3(0, _on[i], 0) + (off[i] as Vector3)
	# the shoulder goes with it, a part of the way; and the body leans after a far reach
	var root := _side(i, shoulder)
	root += (grip - sink - _side(i, Vector3(0.10, -0.30, -0.48))) * 0.24
	var from: Vector3 = back * ((_there[i] as Springs.Spring).step(root, dt) + moved.origin * 0.3 + sink)
	var pole: Vector3 = _wing[i].step(_side(i, wings[i]), dt)
	var g := back * grip
	rig.put(_arms[i][0], from)
	_follow(i, g)
	from = rig.at[_arms[i][0]]
	if k < 1.0:
		from = (free[2] as Vector3).lerp(from, goes)
		pole = (_pole[i].x as Vector3).lerp(pole, goes)
	var held := haft.take(i, g, (back.basis * pose.basis.y).normalized(), _arms[i], from, pole, dt, lerpf(3.8, regrip, speed))
	var to: Vector3 = (free[0] as Vector3).lerp(held[0], goes) if k < 1.0 else held[0]
	rig.put(_arms[i][0], from)
	_follow(i, to)
	if k < 1.0: # the free arm has done so already
		rig.put(_arms[i][0], from.lerp(rig.at[_arms[i][0]], goes))
	rig.limb(_arms[i], to, pole)
	var turn := ((free[1] as Quaternion).slerp(held[1], goes) if k < 1.0 else held[1] as Quaternion).normalized()
	rig.bent[hand] = turn
	rig.wring(_arms[i][1], hand, FORE_TURNS)
	rig.below(hand)


## A shoulder that comes forward after a far reach goes down as well: it is never in sight.
func _follow(i: int, to: Vector3) -> void:
	var root: int = _arms[i][0]
	for n in 2:
		super(i, to)
		var at: Vector3 = figure.transform * rig.at[root]
		var most := -0.30 - 0.55 * maxf(0.0, -at.z - 0.03) + sink.y
		at.y = most - 0.04 * log(1.0 + exp((most - at.y) / 0.04))
		rig.put(root, figure.transform.affine_inverse() * at)


static func _same(a: Springs.Spring, b: Springs.Spring) -> void:
	a.x = b.x
	a.v = b.v
