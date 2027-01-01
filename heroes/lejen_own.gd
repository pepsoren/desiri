extends RefCounted
## What Lejen sees of himself. The third arm has the pistol, always, coming up from under the right one. The other two
## are out of sight until there is something to do: they load it while it stays up, the left one strikes the hammer as he
## empties it, in the walk they hang open at his sides, and in All hands each has a pistol of its own.
## This says only where hands and pistols should be; motion/gun_arms.gd and arms.gd take them there on springs.
## Places are metres from his eyes (right, up, back), or, where it says so, in the pistol's own axes from its grip.

const Kit := preload("res://abilities/kit.gd")
const Ability := preload("res://abilities/ability.gd")
const State := preload("res://abilities/lejen_state.gd")
const Mover := preload("res://motion/mover.gd")
const Keys := preload("res://motion/curve.gd")
const Acting := preload("res://motion/acting.gd")
const Rig := preload("res://motion/rig.gd")
const Grips := preload("res://heroes/lejen_grips.gd")
const Pair := preload("res://heroes/lejen_pair.gd")
const Third := preload("res://heroes/lejen_third.gd")
const Look := preload("res://desiri_look/look.gd")

const REST := Vector3(0.150, -0.172, -0.420)
const REST_TURN := Vector3(0.025, 0.012, 0.0)
const MIDDLE := Vector3(0.030, -0.228, -0.460) # in All hands
const MIDDLE_TURN := Vector3(0.035, 0.004, 0.0)
const BESIDE := Vector3(0.265, -0.205, -0.430) # and the right one's; the left one's is the same on its side
const BESIDE_TURN := Vector3(0.020, 0.018, -0.10)
const LOADED := Vector3(0.012, -0.004, 0.0) # where it is held to be loaded, from REST
const LOADED_TURN := Vector3(0.16, 0.15, 0.40)
const HIP := Vector3(-0.010, -0.120, -0.070) # and to be emptied
const HIP_TURN := Vector3(0.050, 0.0, 0.08)
const DOWN := [Vector3(0.235, -0.470, -0.250), Vector3(-0.235, -0.470, -0.250)] # out of sight
const THIRD_FROM := Vector3(0.207, -0.535, 0.124) # its shoulder: low and behind, so its wrist is hardly bent
const THIRD_ELBOW := Vector3(-0.105, -0.229, 0.968) # where its elbow points
const THIRD_MIDDLE := Vector3(0.170, -0.530, 0.090)

const LOADING := 1.4 # seconds the table below is written for
const TAKES := [0.20, 0.56, 0.90] # a cartridge out of the palm
const FEEDS := [0.40, 0.75, 1.08] # and into the gun
const DRAWS := 0.6 # seconds: abilities/lejen_hands.gd
const PUTS_UP := 0.42 # and away again

const EASY := [14, 22, 18, 26, 22, 30, 26, 34, 3, 2, 8, -8]
const OPEN := [4, 14, 6, 16, 9, 20, 12, 26, 7, -6, 6, -10]
const CUPPED := [20, 26, 22, 28, 26, 30, 32, 36, 1, 6, 6, 4]
const FLAT := [2, 8, 3, 9, 5, 12, 8, 16, 2, 8, 12, -6]

var pair: Pair
var third: Third
var acting: Acting
var spin := 0.0 ## radians the cylinder has turned

var _player: Node
var _gun: Node3D
var _guns: Array[Node3D] = [] # in the right hand and the left one
var _wheels: Array[Node3D] = []
var _clock := 0.0
var _shot := 9.0
var _alive := false
var _all := 0.0 # how far All hands is on for the third arm
var _drawing := -1.0 # seconds since the others went for theirs, -1: they have none
var _putting := 0.0 # seconds since they began to put them away
var _burst := 0.0
var _walk := 0.0
var _emptying := 0.0
var _loading := 0.0
var _spin_to := 0.0
var _fed := 0
var _rounds: Array[MeshInstance3D] = [] # [between his fingers, three in his palm]
var _ammo := 6


func _init(figure: Node3D, other: Node3D, player: Node) -> void:
	_player = player
	pair = Pair.new(figure, "lejen")
	figure.hands = pair
	third = Third.new(other, "lejen")
	other.hands = third
	for a: RefCounted in [pair, third]:
		a.base = Transform3D(Basis.IDENTITY, Vector3(0, -player.hero.eye, 0.04))
		a.soften = 0.022
	pair.stands = Vector3(0.225, -0.300, 0.080)
	pair.middle = [Vector3(0.24, -0.28, -0.36), Vector3(-0.24, -0.28, -0.36)]
	third.stands = THIRD_FROM
	third.hangs = THIRD_ELBOW
	third.middle[0] = REST
	acting = Acting.new(pair, {})
	_gun = other.hold("res://art/lejen_gun.glb")
	_wheels.append(wheel(_gun))
	for i in 2:
		var one: Node3D = load(other.worn("res://art/lejen_gun.glb", player)).instantiate()
		figure.mark("handR" if i == 0 else "handL").add_child(one)
		one.transform = in_hand(pair.rig, "handR" if i == 0 else "handL", Grips.hold(i))
		one.visible = false
		_guns.append(one)
		_wheels.append(wheel(one))
	for i in 4:
		_rounds.append(cartridge())
		figure.mark("handL" if i == 0 else "handR").add_child(_rounds[i])


## A pistol on a hand's bone: where it is there, held so.
static func in_hand(rig: RefCounted, bone: String, held: Transform3D, times := 1.0) -> Transform3D:
	var way := (rig.rest[rig.id[bone]] as Quaternion).inverse() * held.basis.get_rotation_quaternion().inverse()
	return Transform3D(Basis(way), way * -(held.origin * times))


static func wheel(gun: Node3D) -> Node3D:
	return gun.find_child("Cylinder*", true, false)


func set_rim(rim: Color) -> void:
	for g in _guns:
		(load("res://desiri_look/figure.gd") as GDScript).rim_thing("lejen", g, rim, true)


## A brass one with a dull lead nose, pointing up.
static func cartridge() -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	for part: Array in [[0.0062, 0.0060, 0.028, 0.0, "b08a48"], [0.0074, 0.0074, 0.002, -0.0145, "8d6f3c"], [0.0056, 0.0022, 0.012, 0.020, "6d6e78"]]:
		var c := CylinderMesh.new()
		c.bottom_radius = part[0]
		c.top_radius = part[1]
		c.height = part[2]
		c.radial_segments = 12
		c.rings = 1
		var a := c.get_mesh_arrays()
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		for n in v.size():
			v[n].y += part[3]
		a[Mesh.ARRAY_VERTEX] = v
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		mesh.surface_set_material(mesh.get_surface_count() - 1, Look.own(Color(part[4]), Color("7d79a4")))
	var out := MeshInstance3D.new()
	out.mesh = mesh
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.visible = false
	return out


# ---- where shots leave, from the eyes

func muzzle() -> Vector3:
	return _gun.global_transform * Grips.MUZZLE


func muzzles() -> Array[Vector3]:
	var out: Array[Vector3] = [muzzle()]
	for g in _guns:
		if g.visible:
			out.append(g.global_transform * Grips.MUZZLE)
	return out


func shoot() -> void:
	_shot = 0.0
	_spin_to += Grips.SIXTH
	var way := Vector3(0.10, 0.62, 3.1)
	var turn := Vector3(5.6, 0.5, -1.4)
	if _emptying > 0.5:
		way *= 0.62
		turn *= 0.55
	kick(way, turn)
	if has_all(): # each a little its own way
		for i in 2:
			pair.shove(i, Vector3(0, 0.25, 0.9), Vector3(2.2, (0.5 - i) * -1.6, 0))


func kick(way: Vector3, turn: Vector3) -> void:
	pair.kick(way, turn)
	third.kick(way, turn)


func has_all() -> bool:
	return _drawing >= DRAWS - 0.05


# ---- every frame

## `bits`: what everyone is told of him; `slot`, `phase`, `t`: his ability and how far it is; `reload`: 0..1 of loading, 0 none.
func show(slot: int, phase: int, t: float, bits: int, reload: float, dt: float) -> void:
	_clock += dt
	_shot += dt
	if not _alive:
		_alive = true
		third.take_hold()
		third.tied[0] = 1.0
		acting.forget()
		third.settle()
		_drawing = -1.0
	var emptying := slot == Kit.ALT and phase in [Ability.Phase.WINDUP, Ability.Phase.ACTIVE]
	_burst = _burst + dt if emptying else 0.0
	_emptying = move_toward(_emptying, float(emptying), dt / (0.13 if emptying else 0.30))
	_walk = move_toward(_walk, float(bits & State.WALKS != 0), dt / 0.35)
	_loading = reload
	_draws(slot == Kit.ULTIMATE and phase == Ability.Phase.WINDUP, bits & State.HANDS != 0, t, dt)
	_third()
	for i in 2:
		_hand(i, dt)
	_wheels_turn(dt)
	third.step(_player, dt)
	pair.step(_player, dt)
	_cartridges()


## Whether the other two have pistols, and since when.
func _draws(winding: bool, has: bool, t: float, dt: float) -> void:
	if winding:
		_drawing = maxf(t, 0.0)
		_putting = 0.0
	elif has:
		_drawing = maxf(_drawing + dt, DRAWS)
		_putting = 0.0
	elif _drawing >= 0.0:
		_putting += dt
		if _putting > PUTS_UP:
			_drawing = -1.0
	var on := _drawing >= 0.0 and _putting <= 0.0
	_all = move_toward(_all, float(on and _drawing > 0.12), dt / 0.34)


func _third() -> void:
	var c := third.c
	c.fill(Vector3.ZERO)
	pair.c.fill(Vector3.ZERO)
	var all := smoothstep(0.0, 1.0, _all)
	var empties := smoothstep(0.0, 1.0, _emptying)
	var loads := smoothstep(0.0, 0.14, _loading) * (1.0 - smoothstep(0.86, 1.0, _loading))
	c[Mover.GP] = REST.lerp(MIDDLE, all) + HIP * empties + LOADED * loads
	c[Mover.GR] = REST_TURN.lerp(MIDDLE_TURN, all) + HIP_TURN * empties + LOADED_TURN * loads
	# in the walk it rides a little lower and stiller
	c[Mover.GP] += Vector3(-0.006, -0.010, 0.006) * smoothstep(0.0, 1.0, _walk) * (1.0 - all)
	for f: float in FEEDS: # it gives as a cartridge goes in
		var k := exp(-pow((_loading * LOADING - f - 0.02) / 0.030, 2.0)) * float(_loading > 0.0)
		c[Mover.GP] += Vector3(0.002, -0.004, -0.007) * k
		c[Mover.GR] += Vector3(-0.030, -0.015, 0.02) * k
	third.stands = THIRD_FROM.lerp(THIRD_MIDDLE, all)
	third.pull = smoothstep(0.0, 0.02, _shot) * (1.0 - smoothstep(0.10, 0.26, _shot))
	third.goal[0] = c[Mover.GP]
	third.facing[0] = Rig.euler(c[Mover.GR]) * Grips.hold(2).basis.get_rotation_quaternion()
	third.quick[0] = 1.0
	third.tied[0] = 1.0


## The third hand's pistol as it is now, before all liveliness.
func _at_gun() -> Transform3D:
	return Transform3D(Basis(third.gun_turn.x), third.gun.x)


func _hand(i: int, dt: float) -> void:
	var side := 1.0 - 2.0 * i
	var held := _idle(i, side)
	var doing := "rest"
	var into := 0.0
	var fast := 0.25
	var clasp := 0.0
	var pinch := 0.0
	if _loading > 0.0:
		doing = "load"
		into = _loading * LOADING
		held = _loads(i, into, held)
		fast = 0.9
		if i == 1:
			pinch = smoothstep(0.02, 0.14, into) * (1.0 - smoothstep(FEEDS[2] + 0.06, FEEDS[2] + 0.18, into))
	if _emptying > 0.0 and i == 1:
		doing = "empty"
		into = _burst
		held = Acting.between(held, _fans(), smoothstep(0.0, 0.8, _emptying))
		fast = 1.0
		pinch = 0.0
	if _drawing >= 0.0:
		doing = "draw" if _putting <= 0.0 else "put"
		into = _drawing if _putting <= 0.0 else _putting
		held = _with_gun(i, side)
		fast = 1.0
		clasp = 1.0
	pair.quick[i] = move_toward(pair.quick[i], fast, dt * (14.0 if fast > pair.quick[i] else 4.0))
	pair.clasp[i] = move_toward(pair.clasp[i], clasp, dt * 9.0)
	pair.pinch[i] = move_toward(pair.pinch[i], pinch, dt * 7.0)
	acting.go(i, held, doing, into, dt, 0.34)
	_guns[i].visible = _drawing > 0.14 and not (_putting > PUTS_UP - 0.06)


## Out of sight; in the walk they hang open where they can be seen.
func _idle(i: int, side: float) -> Array:
	var k := smoothstep(0.0, 1.0, _walk)
	var place: Vector3 = (DOWN[i] as Vector3).lerp(Vector3(0.345 if i == 0 else -0.290, -0.262, -0.405), k)
	var turn := Grips.turned(i, Vector3(side * 0.10, -0.42, -0.90), Vector3(side * 0.86, 0.46, -0.10))
	return [place, turn, Acting.mix(EASY, OPEN, k), 0.15]


# ---- loading

## The left one takes a cartridge out of the palm of the right one and puts it in, three times; the last leaves a push
## at the cylinder that sets it running.
func _loads(i: int, t: float, idle: Array) -> Array:
	var gun := _at_gun()
	var away := smoothstep(1.22, LOADING, t)
	if i == 0:
		var turn := Grips.turned(0, Vector3(-0.82, 0.10, -0.56), Vector3(-0.10, -0.96, -0.26))
		var palm: Vector3 = _palm() + Vector3(0, 0.006 * sin(t * 9.0), 0)
		var wrist: Vector3 = palm - turn * (Grips.rest(0) * Vector3(0.082, 0.004, -0.030))
		var held := [wrist, turn, CUPPED, 0.1]
		return Acting.between(held, idle, maxf(1.0 - smoothstep(0.0, 0.17, t), smoothstep(1.00, 1.30, t)))
	var at_gate: Quaternion = gun.basis.get_rotation_quaternion() * _at_gate()
	var gate: Vector3 = gun * Grips.GATE - at_gate * Grips.pinched(1)
	var take_turn := Grips.turned(1, Vector3(0.66, -0.42, -0.62), Vector3(-0.42, 0.72, -0.55))
	var take: Vector3 = _palm() + Vector3(-0.004, 0.026, 0.0) - take_turn * Grips.pinched(1)
	var k := 0.0 # 1: at the gate
	var in_ := 0.0
	for n in 3:
		k = maxf(k, smoothstep(TAKES[n] + 0.02, FEEDS[n] - 0.03, t) * (1.0 - smoothstep(FEEDS[n] + 0.05, (TAKES[n + 1] if n < 2 else 1.30) - 0.03, t)))
		in_ = maxf(in_, exp(-pow((t - FEEDS[n] - 0.02) / 0.034, 2.0)))
	var held := [take.lerp(gate, k) + Vector3(-0.030, 0.034, 0.0) * sin(k * PI), take_turn.slerp(at_gate, k), CUPPED, 0.35 + 0.35 * k]
	held[0] += gun.basis * Vector3(0.004, -0.002, -0.014) * in_
	# the push at the cylinder: over it and down
	var push := smoothstep(1.13, 1.19, t) * (1.0 - smoothstep(1.24, 1.34, t))
	held[0] += gun.basis * Vector3(-0.012, 0.030 - 0.075 * smoothstep(1.16, 1.25, t), -0.020) * push
	return Acting.between(held, idle, maxf(1.0 - smoothstep(0.0, 0.18, t), away))


## How it is turned at the gate, in the pistol's axes.
static func _at_gate() -> Quaternion:
	return Grips.turned(1, Vector3(0.66, 0.40, -0.64), Vector3(-0.60, 0.72, -0.12))


## Where the cartridges lie, from his eyes.
func _palm() -> Vector3:
	return Vector3(0.012, -0.262, -0.392)


func _cartridges() -> void:
	var t := _loading * LOADING
	var fed := 0
	var has := false
	for n in 3:
		if t > FEEDS[n] + 0.03:
			fed = n + 1
		has = has or t > float(TAKES[n]) - 0.01 and t < FEEDS[n] + 0.03
	if _loading <= 0.0:
		_fed = 0
	elif fed > _fed:
		_fed = fed
		_spin_to += Grips.SIXTH if fed < 3 else Grips.SIXTH * 7.0
	var rig := pair.rig
	_rounds[0].visible = _loading > 0.0 and has
	if _rounds[0].visible:
		var hand := rig.place(rig.id.handL)
		var turned: Quaternion = (hand.basis.get_rotation_quaternion() * (rig.rest[rig.id.handL] as Quaternion).inverse()).normalized()
		var spot: Vector3 = hand.origin + turned * Grips.pinched(1)
		var close := 1.0 - clampf(absf(t - FEEDS[mini(fed, 2)]) * 6.0, 0.0, 1.0)
		var way := (Vector3(0.45, 0.10, -0.88)).lerp(third.gun_at.basis * Vector3(0.10, 0.02, -1), close).normalized()
		_rounds[0].transform = hand.affine_inverse() * Transform3D(Basis(Quaternion(Vector3.UP, way)), spot)
	for n in 3:
		var one := _rounds[n + 1]
		one.visible = t > 0.04 and t < 1.25 and n >= (fed + int(has))
		if one.visible:
			var lies := Vector3(0.070 + 0.011 * n, 0.010 - 0.010 * n, -0.031)
			var back := (rig.rest[rig.id.handR] as Quaternion).inverse()
			one.transform = Transform3D(Basis(back * Quaternion(Vector3.UP, Grips.rest(0) * Vector3(0.35, 0.94, 0.05))), back * (Grips.rest(0) * lies))


# ---- emptying it: the left one goes over the hammer, back with every shot

func _fans() -> Array:
	var gun := _at_gun()
	var back := 1.0 - smoothstep(0.02, 0.125, _shot)
	var ready_ := smoothstep(0.0, 0.10, _burst)
	var lift := sin(smoothstep(0.02, 0.125, _shot) * PI) * 0.020
	# from behind on the left, so that the barrel stays in sight; the first joints of the fingers meet the hammer
	var wrist := Vector3(-0.092, 0.118 + lift + 0.05 * (1.0 - ready_), 0.094 + 0.052 * back)
	var turn := Grips.turned(1, Vector3(0.78, 0.06 + 0.12 * back, -0.60 + 0.22 * back), Vector3(0.12, 0.96, 0.22))
	return [gun * wrist, gun.basis.get_rotation_quaternion() * turn, FLAT, 0.95]


# ---- All hands

## With a pistol in it: down for it, up with the barrel high, over into the line and still.
func _with_gun(i: int, side: float) -> Array:
	var t := _drawing - 0.035 * i
	var up := smoothstep(0.16, 0.47, t)
	var flat := smoothstep(0.30, 0.56, t)
	var past := exp(-pow((t - 0.52) / 0.07, 2.0))
	if _putting > 0.0:
		up = 1.0 - smoothstep(0.05, PUTS_UP - 0.04, _putting)
		flat = 1.0 - smoothstep(0.0, 0.30, _putting) * 0.75
		past = 0.0
	var place := Vector3(0.205, -0.560, -0.230).lerp(BESIDE, up) + Vector3(0.030, 0.0, 0.05) * sin(up * PI)
	var turn := BESIDE_TURN + Vector3(1.05, 0.10, -0.25) * (1.0 - flat) + Vector3(-0.06, 0, 0) * past
	if i == 1:
		place.x = -place.x
		turn = Vector3(turn.x, -turn.y, -turn.z)
	place += Vector3(0, 0.0016 * sin(_clock * 2.1 + i * 2.2), 0)
	var gun := Rig.euler(turn)
	var grip := Grips.hold(i)
	return [place + gun * grip.origin, gun * grip.basis.get_rotation_quaternion(), EASY, 0.30]


func _wheels_turn(dt: float) -> void:
	if _loading <= 0.0 and _player.get("ammo") != null: # a kill has filled it: it runs round by itself
		if _player.ammo > _ammo and _ammo < 6 and _drawing < 0.0:
			_spin_to += Grips.SIXTH * 12.0
		_ammo = _player.ammo
	var left := _spin_to - spin
	spin += minf(left, dt * maxf(9.0, left * 9.0))
	for w in _wheels:
		if w:
			w.rotation.z = fmod(spin, TAU)


## Down, and dying.
func fall(dt: float, dying: float) -> void:
	_alive = false
	_drawing = -1.0
	_loading = 0.0
	for g in _guns:
		g.visible = false
	for r in _rounds:
		r.visible = false
	if third.c[Mover.GP] == Vector3.ZERO:
		third.c[Mover.GP] = REST
	third.step(_player, dt, dying)
	pair.step(_player, dt, dying)
