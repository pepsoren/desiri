extends RefCounted
## What Ines's own hands do in her own view: the rifle in both, the left one free to call her shots back, to throw the
## line of a Reel and to load. This says only where hands, fingers and rifle should be; motion/gun_arms.gd takes them
## there on springs. heroes/ines_body.gd tells it what she does. Places in metres from the eyes (right, up, back), or,
## where it says so, in the rifle's own axes from its grip.

const Kit := preload("res://abilities/kit.gd")
const Keys := preload("res://motion/curve.gd")
const Arms := preload("res://motion/gun_arms.gd")
const Acting := preload("res://motion/acting.gd")
const Mover := preload("res://motion/mover.gd")
const Look := preload("res://desiri_look/look.gd")

const REST := Vector3(0.17, -0.235, -0.42) # where her own view wants the rifle
const LOADS := 0.47 # seconds into a reload the round is over the lock

# Fingers, in degrees more than the model has them. For index, middle, ring and little finger: the knuckle and the
# middle joint; then how far they are spread; and the thumb: to the index finger, under the palm, bent.
const STOCK := [4, 16, 62, 62, 66, 64, 70, 62, 1, 12, 46, 50] # round the wrist of the stock, one along the trigger
const PULL := [8, 40, 64, 63, 68, 65, 72, 63, 1, 12, 47, 51]
const FORE := [50, 50, 52, 52, 56, 54, 60, 54, 2, 4, 22, 22] # under the fore-end, round it
const LIFTED := [22, 26, 28, 30, 36, 34, 42, 38, 5, -2, 14, -14] # and off it
const OPEN := [2, 12, 5, 14, 9, 18, 12, 24, 7, -8, 8, -12]
const WIDE := [-14, 4, -10, 4, -8, 6, -12, 8, 13, -18, -6, 0]
const GATHER := [22, 48, 30, 58, 40, 66, 48, 70, 4, 14, 24, -34] # closing on what comes in, the little finger first
const FIST := [76, 88, 78, 90, 80, 90, 82, 88, 0, 38, 30, -66]
const COCK := [36, 60, 40, 64, 46, 66, 50, 66, 2, 20, 28, -40]
const PINCH := [44, 46, 40, 50, 46, 56, 52, 58, 1, 22, 30, -34]
const PRESS := [34, 40, 36, 44, 42, 50, 48, 54, 2, 14, 40, -10]
const HOOK := [30, 70, 34, 72, 44, 70, 50, 66, 2, 4, 30, -24]

# How each hand holds the rifle: [wrist, knuckles, thumb's side, fingers, elbow out], in its axes.
const GRIP := [
	[Vector3(0.057, -0.020, 0.104), Vector3(-0.05, -0.16, -0.98), Vector3(0.02, 0.98, -0.16), STOCK, 0.45],
	[Vector3(-0.044, -0.062, -0.250), Vector3(0.70, 0.16, -0.70), Vector3(-0.66, 0.42, -0.62), FORE, 0.15]]

const MOVES := {
	# Recall: the hand goes out open to all that hangs there, closes on it as it comes taut, and tears it in to her
	Kit.ONE: [null,
		[[0.15, 0.86, 1.14], 0.80, [
			[0.0, Vector3(0.050, -0.300, -0.590), Vector3(0.40, 0.30, -0.87), Vector3(0.10, 0.90, 0.30), LIFTED, 0.2],
			[0.13, Vector3(-0.180, -0.215, -0.460), Vector3(0.10, 0.62, -0.78), Vector3(0.86, 0.42, 0.28), OPEN, 0.5],
			[0.27, Vector3(-0.232, -0.140, -0.560), Vector3(-0.05, 0.66, -0.75), Vector3(0.95, 0.18, 0.10), WIDE, 0.6],
			[0.36, Vector3(-0.226, -0.128, -0.552), Vector3(-0.02, 0.58, -0.81), Vector3(0.90, 0.38, 0.20), WIDE, 0.6],
			[0.50, Vector3(-0.204, -0.134, -0.505), Vector3(0.16, 0.44, -0.88), Vector3(0.60, 0.74, 0.30), GATHER, 0.6],
			[0.585, Vector3(-0.206, -0.122, -0.515), Vector3(0.20, 0.42, -0.88), Vector3(0.46, 0.82, 0.32), FIST, 0.7],
			[0.655, Vector3(-0.128, -0.205, -0.335), Vector3(0.70, 0.34, -0.62), Vector3(0.10, 0.88, 0.46), FIST, 0.9],
			[0.76, Vector3(-0.138, -0.238, -0.318), Vector3(0.74, 0.26, -0.62), Vector3(0.00, 0.90, 0.42), FIST, 0.8],
			[0.92, Vector3(-0.110, -0.250, -0.400), Vector3(0.60, 0.26, -0.75), Vector3(0.00, 0.92, 0.36), OPEN, 0.4]]]],
	# Reel: drawn back to the shoulder, the line thrown out after the bullet, caught, and hung on as it takes her along
	Kit.TWO: [null,
		[[0.13, 9.0, 9.1], 0.55, [
			[0.0, Vector3(0.050, -0.300, -0.590), Vector3(0.40, 0.30, -0.87), Vector3(0.10, 0.90, 0.30), LIFTED, 0.2],
			[0.165, Vector3(-0.200, -0.195, -0.405), Vector3(0.22, 0.62, -0.75), Vector3(0.46, 0.66, 0.59), COCK, 0.8],
			[0.275, Vector3(-0.232, -0.146, -0.350), Vector3(0.18, 0.68, -0.71), Vector3(0.50, 0.58, 0.64), COCK, 0.9],
			[0.355, Vector3(-0.170, -0.112, -0.600), Vector3(0.00, 0.06, -1.00), Vector3(0.62, 0.78, 0.10), WIDE, 0.4],
			[0.42, Vector3(-0.166, -0.124, -0.615), Vector3(0.00, 0.00, -1.00), Vector3(0.56, 0.82, 0.06), OPEN, 0.4],
			[0.53, Vector3(-0.146, -0.112, -0.560), Vector3(0.16, 0.34, -0.93), Vector3(0.36, 0.86, 0.34), FIST, 0.5],
			[0.66, Vector3(-0.140, -0.106, -0.590), Vector3(0.14, 0.28, -0.95), Vector3(0.34, 0.88, 0.32), FIST, 0.4],
			[1.50, Vector3(-0.150, -0.118, -0.550), Vector3(0.16, 0.34, -0.92), Vector3(0.32, 0.88, 0.34), FIST, 0.5],
			[2.60, Vector3(-0.156, -0.126, -0.530), Vector3(0.18, 0.36, -0.91), Vector3(0.32, 0.88, 0.34), FIST, 0.5]]]],
	# Loading: down to the belt for a round,
	"fetch": [null,
		[[0.20, 0.44, 0.62], 1.0, [
			[0.0, Vector3(0.070, -0.310, -0.600), Vector3(0.50, 0.10, -0.86), Vector3(-0.20, 0.90, 0.10), LIFTED, 0.1],
			[0.19, Vector3(-0.100, -0.345, -0.410), Vector3(0.36, -0.20, -0.91), Vector3(0.20, 0.96, -0.10), OPEN, 0.2],
			[0.29, Vector3(-0.160, -0.390, -0.310), Vector3(0.30, -0.50, -0.81), Vector3(0.40, 0.80, -0.40), PINCH, 0.3],
			[0.40, Vector3(-0.140, -0.295, -0.335), Vector3(0.46, 0.20, -0.86), Vector3(0.40, 0.84, 0.30), PINCH, 0.4],
			[0.50, Vector3(-0.060, -0.180, -0.400), Vector3(0.66, 0.16, -0.73), Vector3(0.40, 0.60, 0.66), PINCH, 0.6]]]],
	# over the lock with it, in and home with the thumb, the cock back, and under the fore-end again; in the rifle's axes
	"load": [null,
		[[0.30, 0.62, 0.90], 0.60, [
			[0.0, Vector3(-0.150, 0.110, -0.020), Vector3(0.74, -0.10, -0.66), Vector3(0.40, 0.55, 0.70), PINCH, 0.8],
			[0.13, Vector3(-0.082, 0.112, -0.090), Vector3(0.76, -0.42, -0.50), Vector3(0.44, 0.20, 0.86), PINCH, 0.9],
			[0.22, Vector3(-0.070, 0.086, -0.098), Vector3(0.74, -0.46, -0.50), Vector3(0.44, 0.16, 0.88), PRESS, 0.9],
			[0.30, Vector3(-0.072, 0.092, -0.096), Vector3(0.76, -0.40, -0.52), Vector3(0.44, 0.20, 0.86), PRESS, 0.9],
			[0.39, Vector3(-0.050, 0.112, -0.052), Vector3(0.84, -0.26, -0.48), Vector3(0.36, 0.30, 0.86), HOOK, 0.9],
			[0.47, Vector3(-0.078, 0.120, 0.002), Vector3(0.80, -0.10, -0.60), Vector3(0.40, 0.44, 0.78), HOOK, 0.9],
			[0.60, Vector3(-0.130, 0.070, -0.060), Vector3(0.66, 0.06, -0.75), Vector3(0.10, 0.80, 0.50), OPEN, 0.6],
			[0.78, Vector3(-0.110, -0.060, -0.170), Vector3(0.66, 0.16, -0.73), Vector3(-0.50, 0.66, -0.40), LIFTED, 0.3]]]],
}

var arms: Arms
var acting: Acting

var _player: Node
var _grips := []
var _guns := {}
var _clock := 0.0
var _round: MeshInstance3D
var _shot := 9.0
var _alive := false
var _low := 0.0 # 1: rifle and hands are under the picture
var _lowering := false


func _init(figure: Node3D, player: Node) -> void:
	_player = player
	arms = Arms.new(figure, "ines")
	figure.hands = arms
	arms.base = Transform3D(Basis.IDENTITY, Vector3(0, -player.hero.eye, 0.04))
	arms.soften = 0.028
	acting = Acting.new(arms, MOVES)
	for i in 2:
		_grips.append(acting.pose(i, GRIP[i]))
		arms.hold_at(i, GRIP[i][0], GRIP[i][1], GRIP[i][2])
		arms.middle[i] = REST + (GRIP[i][0] as Vector3)
	# what the rifle does meanwhile: moved, and turned
	_guns = {
		Kit.ONE: Keys.table({
			Mover.GP: [[0, 0, 0, 0], [0.12, 0.010, -0.022, 0.012], [0.30, 0.046, -0.050, 0.045], [0.55, 0.052, -0.056, 0.052], [0.64, 0.004, 0.012, 0.050], [0.80, 0.004, -0.012, 0.006], [1.1, 0, 0, 0]],
			Mover.GR: [[0, 0, 0, 0], [0.14, 0.05, -0.02, -0.08], [0.30, 0.10, -0.06, -0.30], [0.55, 0.12, -0.06, -0.34], [0.65, 0.15, 0.04, 0.10], [0.84, -0.03, 0.0, 0.0], [1.1, 0, 0, 0]]}),
		Kit.TWO: Keys.table({
			Mover.GP: [[0, 0, 0, 0], [0.16, 0.020, -0.030, 0.060], [0.34, 0.085, -0.090, 0.085], [0.50, 0.075, -0.080, 0.070], [1.5, 0.082, -0.090, 0.080]],
			Mover.GR: [[0, 0, 0, 0], [0.16, 0.06, -0.10, 0.04], [0.34, -0.08, -0.14, -0.40], [0.52, 0.02, -0.12, -0.32], [1.5, -0.02, -0.12, -0.36]]}),
		"reload": Keys.table({
			Mover.GP: [[0, 0, 0, 0], [0.26, -0.050, -0.026, 0.050], [0.62, -0.055, -0.022, 0.050], [0.70, -0.055, -0.046, 0.054], [0.80, -0.055, -0.020, 0.048], [0.90, -0.055, -0.022, 0.044], [0.96, -0.052, -0.010, 0.066], [1.14, -0.045, -0.026, 0.040], [1.42, 0.0, 0.014, 0.012], [1.60, 0, -0.006, 0], [1.8, 0, 0, 0]],
			Mover.GR: [[0, 0.000, 0, 0], [0.26, 0.208, 0.22, 0.52], [0.62, 0.216, 0.22, 0.58], [0.70, 0.168, 0.22, 0.60], [0.80, 0.224, 0.22, 0.56], [0.90, 0.216, 0.22, 0.54], [0.96, 0.264, 0.20, 0.46], [1.14, 0.192, 0.16, 0.34], [1.42, -0.040, -0.01, -0.06], [1.60, 0.012, 0, 0.01], [1.8, 0.000, 0, 0]]}),
	}
	_round = _make_round()
	arms.rig.mark("handL").add_child(_round)


## The round she loads: brass, with her light in its tip.
func _make_round() -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	for part: Array in [[0.0052, 0.0052, 0.024, 0.0, Look.own(Color("b98d4c"), Color("7d79a4"))], [0.0050, 0.0012, 0.013, 0.0185, Look.glow(Color("ffd9ec"), 1.5)]]:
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
		mesh.surface_set_material(mesh.get_surface_count() - 1, part[4])
	var out := MeshInstance3D.new()
	out.mesh = mesh
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.visible = false
	return out


## Rifle and hands out of her view, or up into it again.
func lower(yes: bool) -> void:
	_lowering = yes


func shoot() -> void:
	_shot = 0.0


## Adds what the rifle does to the pose, see motion/own.gd: before anything else of a frame.
func _place(slot: int, into: float, reload: float) -> void:
	var c := arms.c
	c[Mover.GP] += REST
	var its: Variant = slot if into >= 0.0 and _guns.has(slot) else "reload" if reload > 0.0 else null
	if its != null:
		var t := (into if its is int else reload) + 0.03
		c[Mover.GP] += _guns[its][Mover.GP].at(t)
		c[Mover.GR] += _guns[its][Mover.GR].at(t)


## `into`: seconds into the move of `slot`, -1 for none; `reload`: into loading, 0 for none.
func show(slot: int, into: float, reload: float, dt: float) -> void:
	_clock += dt
	_shot += dt
	if not _alive:
		_alive = true
		arms.take_hold()
		acting.forget()
	_place(slot, into, reload)
	_low = move_toward(_low, float(_lowering), dt / (0.10 if _lowering else 0.34))
	var low := smoothstep(0.0, 1.0, _low)
	arms.c[Mover.GP] += Vector3(0.05, -0.42, 0.10) * low
	arms.c[Mover.GR] += Vector3(-0.35, 0.10, 0.25) * low
	var acts: bool = into >= 0.0 and acting.has(slot, 1)
	var loads := reload > 0.0 and not acts
	for i in 2:
		var haste: float = arms.quick[i]
		arms.quick[i] = move_toward(haste, 0.0, dt * 4.0)
		var grip: Array = _grips[i]
		var held := [arms.on_gun(grip[0]), arms.gun_turn.x * (grip[1] as Quaternion), grip[2], grip[3]]
		if arms._fresh:
			held[0] = arms.c[Mover.GP] + (grip[0] as Vector3)
			held[1] = grip[1]
		if i == 0: # one finger is for the trigger
			held[2] = Acting.mix(STOCK, PULL, smoothstep(0.0, 0.02, _shot) * (1.0 - smoothstep(0.07, 0.22, _shot)))
			acting.go(i, held, "rest", 0.0, dt)
			arms.tied[i] = 1.0
			continue
		var on := true
		if acts:
			on = acting.share(slot, i, into) < 0.02
			held = acting.in_move(slot, i, into, held)
			if slot == Kit.ONE: # it comes taut before it gives
				held[0] += _tremble() * smoothstep(0.34, 0.56, into) * (1.0 - smoothstep(0.58, 0.62, into)) * 0.0040
			elif into > 0.45: # and here she hangs on it
				held[0] += _tremble() * 0.0030 + Vector3(sin(_clock * 5.1) * 0.010, sin(_clock * 7.3) * 0.008, sin(_clock * 6.1 + 1.0) * 0.012)
		elif loads:
			held = acting.in_move("fetch", i, reload, held)
			var on_gun := Transform3D(Basis(arms.gun_turn.x), arms.gun.x)
			if reload > LOADS:
				held = acting.in_move("load", i, reload - LOADS, held, on_gun)
			on = reload < 0.02 or reload > LOADS + 0.62
		arms.quick[i] = minf(arms.quick[i], haste + dt * 16.0) # cut short, it does not start with a jerk
		arms.let_go(i, on, held, grip[0], LIFTED, Vector3(-0.030, -0.035, 0.010), dt)
		acting.go(i, held, slot if acts else "reload" if loads else "rest", into if acts else reload if loads else 0.0, dt, 0.42)
	_round.visible = loads and reload > 0.28 and reload < LOADS + 0.22
	if _round.visible:
		var rig := arms.rig
		var spot := (arms.pad(1, 0) + arms.pad(1, 4)) * 0.5
		var place := rig.place(rig.id.handL).affine_inverse()
		var gun_down := -(arms.gun_at.basis.y) if reload > LOADS else Vector3(0.3, 0.6, -0.7)
		var up := (place.basis * (-gun_down if reload <= LOADS else gun_down)).normalized()
		_round.transform = Transform3D(Basis(Quaternion(Vector3.UP, up)), place * spot)
	arms.step(_player, dt)


func _tremble() -> Vector3:
	return Vector3(sin(_clock * 53.0), sin(_clock * 61.0 + 1.0), sin(_clock * 43.0 + 2.0))


## Down, and dying.
func fall(dt: float, dying: float) -> void:
	_alive = false
	_round.visible = false
	arms.c[Mover.GP] = REST if arms.c[Mover.GP] == Vector3.ZERO else arms.c[Mover.GP]
	arms.step(_player, dt, dying)
