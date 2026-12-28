extends SceneTree
## Works out how the fingers of two hands lie round a haft that crosses the palm more or less slantwise, for the tables
## of motion/haft.gd's users, and for a thin thing held in the fist: tests/motion/grip.gd <hero> <radius of the haft> [along] [deep] [slants, 0.8,1.0]. Prints them, and how far each joint is from its middle.
const Film := preload("res://tests/motion/film.gd")
var LIES := [-0.25, 0.0, 0.2, 0.4, 0.55]
const THICK := [[0.0145, 0.0135, 0.0110], [0.0165, 0.0155, 0.0125]] # half a finger at its joints and its end, right and left, a little pressed in
const THUMB := [[0.0165, 0.0150, 0.0130], [0.0180, 0.0165, 0.0145]]

var arms: RefCounted
var rig: RefCounted
var on := Vector3.ZERO
var up := Vector3.UP
var seat_at := 0.0
var deep := 0.0


func _initialize() -> void:
	_go()


func off(q: Vector3) -> float:
	return (q - on - up * (q - on).dot(up)).length()


## What is wrong with a piece of a finger from a to b: in the haft, or away from it.
func piece(a: Vector3, b: Vector3, ra: float, rb: float, pole: float, near: float) -> float:
	var worst := 0.0
	var least := 1.0
	for k in 5:
		var d := off(a.lerp(b, k / 4.0)) - pole - lerpf(ra, rb, k / 4.0)
		least = minf(least, d)
		worst += 6.0 * d * d if d < 0.0 else 0.0
	return worst + near * maxf(0.0, least) * maxf(0.0, least)


func _go() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var pole := args[1].to_float()
	if args.size() > 2:
		seat_at = args[2].to_float()
	if args.size() > 3:
		deep = args[3].to_float()
	if args.size() > 4:
		LIES = Array(args[4].split_floats(","))
	var hero: RefCounted = load("res://heroes/%s.gd" % args[0]).make()
	hero.ready(0)
	var p := Film.Stub.new()
	p.is_local = true
	p.hero = hero
	p.view = Node3D.new()
	p.add_child(p.view)
	p.view.add_child(p.head)
	p.head.position.y = hero.eye
	root.add_child(p)
	var body: Node3D = load("res://heroes/%s_body.gd" % args[0]).new()
	body.player = p
	p.view.add_child(body)
	body.set_rim(Color.WHITE)
	for i in 30:
		body.show_act(-1, 0, 0.0, 1.0 / 60)
	arms = body.own.arms
	rig = arms.rig
	for i in 2:
		print("\t[ # ", ["the right hand", "the left"][i])
		for lies: float in LIES:
			_hand(i, lies, pole)
		print("\t],")
		if "FIST" in body.own:
			_fist(i, body.own.FIST)
	quit()


## Where the thumb of a closed fist lies: across the middle joints of the first two fingers.
func _fist(i: int, its: Array) -> void:
	var t: Array = arms._thumb[i]
	var ends := []
	for f in 4:
		var k: Array = arms._knuckles[i][f]
		for part in 3:
			rig.turn[k[0][part]] = Quaternion(k[1], deg_to_rad([its[f * 2], its[f * 2 + 1], its[f * 2 + 1] * arms.tips[i]][part]))
		rig._work_out(k[0][2])
		ends.append([rig.at[k[0][1]], rig.at[k[0][2]], arms.pad(i, f)])
	var stands: Basis = Basis(rig.bent[rig.id["hand" + "RL"[i]]]) * arms.haft._stands[i]
	var goal: Vector3 = (ends[1][0] + ends[1][1]) / 2 + stands.y * 0.030
	var best := [9.0]
	for a in range(-40, 61, 5):
		for b in range(-40, 81, 5):
			for c in range(0, 76, 5):
				rig.turn[t[0][0]] = Quaternion(t[1], deg_to_rad(a)) * Quaternion(t[2], deg_to_rad(b * 0.65))
				rig.turn[t[0][1]] = Quaternion(t[2], deg_to_rad(b * 0.35)) * Quaternion(t[3], deg_to_rad(c * 0.7))
				rig.turn[t[0][2]] = Quaternion(t[3], deg_to_rad(c))
				rig._work_out(t[0][2])
				var q: Array = [rig.at[t[0][1]], rig.at[t[0][2]], arms.pad(i, 4)]
				var cost := pow((q[2] as Vector3).distance_to(goal), 2) + 1e-8 * (a * a + b * b + c * c)
				for e: Array in ends:
					for k in 2:
						for s: float in [0.0, 0.5, 1.0]:
							for m in 2:
								var at: Vector3 = (q[m] as Vector3).lerp(q[m + 1], s)
								cost += 4.0 * pow(maxf(0.0, 0.031 - Geometry3D.get_closest_point_to_segment(at, e[k], e[k + 1]).distance_to(at)), 2)
				if cost < best[0]:
					best = [cost, a, b, c, (q[2] as Vector3).distance_to(goal)]
	print("# fist, thumb: ", best)


func _hand(i: int, lies: float, pole: float) -> void:
	var hand: int = rig.id["hand" + "RL"[i]]
	var stands: Basis = Basis(rig.bent[hand]) * (arms.haft._stands[i] if "haft" in arms else rig.palm(i))
	var seat: Vector2 = arms.haft.seat[i] if "haft" in arms else Vector2(seat_at, deep)
	if seat_at > 0.0:
		seat.x = seat_at
	on = rig.at[hand] + stands.x * seat.x + stands.y * seat.y
	up = stands.x * sin(lies) - stands.z * cos(lies)
	var table := []
	var said := ""
	for f in 4:
		var its: Array = arms._knuckles[i][f]
		var b: Array = its[0]
		var best := [9.0]
		var fan := deg_to_rad(0.0)
		for pass_ in 2:
			var around: Array = [40, 60, 48, 50, 8] if pass_ == 0 else [best[1], best[2], 7, 7, 2]
			for r in range(maxi(-15, around[0] - around[2]), mini(84, around[0] + around[2]) + 1, around[4]):
				for m in range(maxi(0, around[1] - around[3]), mini(96, around[1] + around[3]) + 1, around[4]):
					rig.turn[b[0]] = Quaternion(its[2], fan) * Quaternion(its[1], deg_to_rad(r))
					rig.turn[b[1]] = Quaternion(its[1], deg_to_rad(m))
					rig.turn[b[2]] = Quaternion(its[1], deg_to_rad(m * arms.tips[i]))
					rig._work_out(b[2])
					var q: Array = [rig.at[b[0]], rig.at[b[1]], rig.at[b[2]], arms.pad(i, f)]
					var t: Array = THICK[i]
					var cost := piece(q[0], q[1], t[0] * 1.1, t[0], pole, 0.6) + piece(q[1], q[2], t[0], t[1], pole, 1.0) + piece(q[2], q[3], t[1], t[2], pole, 1.5)
					cost += 2e-9 * ((r - m * 0.9) * (r - m * 0.9)) # both joints alike
					if cost < best[0]:
						best = [cost, r, m, off(q[1]), off(q[2]), off(q[3])]
		table.append_array([best[1], best[2]])
		said += "%.3f %.3f %.3f %s| " % [best[3], best[4], best[5], "BAD " if best[0] > 3e-4 else ""]
		rig.turn[b[0]] = Quaternion(its[2], fan) * Quaternion(its[1], deg_to_rad(best[1]))
		rig.turn[b[1]] = Quaternion(its[1], deg_to_rad(best[2]))
		rig.turn[b[2]] = Quaternion(its[1], deg_to_rad(best[2] * arms.tips[i]))
		rig._work_out(b[2])
	var t: Array = arms._thumb[i]
	var ends := []
	for f in 2:
		var b: Array = arms._knuckles[i][f][0]
		ends.append([rig.at[b[1]], rig.at[b[2]], arms.pad(i, f)])
	var thumb := [9.0]
	for pass_ in 2:
		var around: Array = [10, 0, 35, 60, 90, 35, 10] if pass_ == 0 else [thumb[1], thumb[2], thumb[3], 9, 9, 9, 3]
		for a in range(around[0] - around[3], around[0] + around[3] + 1, around[6]):
			for b in range(around[1] - around[4], around[1] + around[4] + 1, around[6]):
				for c in range(maxi(0, around[2] - around[5]), around[2] + around[5] + 1, around[6]):
					rig.turn[t[0][0]] = Quaternion(t[1], deg_to_rad(a)) * Quaternion(t[2], deg_to_rad(b * 0.65))
					rig.turn[t[0][1]] = Quaternion(t[2], deg_to_rad(b * 0.35)) * Quaternion(t[3], deg_to_rad(c * 0.7))
					rig.turn[t[0][2]] = Quaternion(t[3], deg_to_rad(c))
					rig._work_out(t[0][2])
					var q: Array = [rig.at[t[0][1]], rig.at[t[0][2]], arms.pad(i, 4)]
					var w: Array = THUMB[i]
					var cost := piece(q[0], q[1], w[0], w[1], pole, 1.0) + piece(q[1], q[2], w[1], w[2], pole, 2.0)
					for e: Array in ends: # not through the fingers
						for k in 2:
							for s: float in [0.0, 0.5, 1.0]:
								var at: Vector3 = (q[1] as Vector3).lerp(q[2], s)
								cost += 5.0 * pow(maxf(0.0, w[1] + THICK[i][1] - Geometry3D.get_closest_point_to_segment(at, e[k], e[k + 1]).distance_to(at)), 2)
					cost += 0.10 * pow(maxf(0.0, (q[2] as Vector3).distance_to((ends[0][1] + ends[0][2]) / 2) - 0.040), 2) # over the end of the index finger
					cost += 1.2e-8 * (a * a * 0.6 + b * b * 0.5 + (c - 25) * (c - 25))
					if cost < thumb[0]:
						thumb = [cost, a, b, c, off(q[0]), off(q[1]), off(q[2]), rad_to_deg((q[2] - q[1]).angle_to(up))]
	table.append_array([0, thumb[1], thumb[2], thumb[3]])
	print("\t\t%s, # %.2f: %sthumb %.3f %.3f %.3f, %d degrees to the haft, %.5f" % [table, lies, said, thumb[4], thumb[5], thumb[6], thumb[7], thumb[0]])
