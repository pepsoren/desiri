extends "res://tests/motion/grip.gd"
## Where her elbows belong for every place of the hammer: tries them all round and prints the best, how far that bends and
## wrings each wrist, and what heroes/anka_own.gd has now.  -- anka

func _go() -> void:
	await process_frame
	var hero: RefCounted = load("res://heroes/anka.gd").make()
	hero.ready(0)
	var p := Film.Stub.new()
	p.is_local = true
	p.hero = hero
	p.view = Node3D.new()
	p.add_child(p.view)
	p.view.add_child(p.head)
	p.head.position.y = hero.eye
	root.add_child(p)
	var body: Node3D = load("res://heroes/anka_body.gd").new()
	body.player = p
	p.view.add_child(body)
	body.set_rim(Color.WHITE)
	for i in 30:
		body.show_act(-1, 0, 0.0, 1.0 / 60)
	arms = body.own.arms
	rig = arms.rig
	var back: Transform3D = arms.base.affine_inverse()
	print("arms: ", arms._arms[0][3], " ", arms._arms[0][4])
	for move: String in body.own.MOVES:
		for key: Array in body.own.MOVES[move]:
			var spot := Vector3(key[1], key[2], key[3])
			var way: Quaternion = body.own.turned(Vector3(key[4], key[5], key[6]))
			var line := "%-7s %.2f yaw %4d pitch %3d |" % [move, key[0], key[4], key[5]]
			for i in 2:
				var grip := spot + way * Vector3(0, key[7] if i == 0 else 0.0, 0)
				var from: Vector3 = arms._side(i, arms.shoulder) + (grip - arms._side(i, Vector3(0.10, -0.30, -0.48))) * 0.24
				var best := [1e9]
				var axis: Vector3 = (grip - from).normalized()
				var side := axis.cross(Vector3.UP).normalized() * (1.0 if i == 0 else -1.0) # out to its own side
				var over := side.cross(axis) * (1.0 if i == 0 else -1.0) # up
				for a in range(-180, 180, 10):
					var pole := side * cos(deg_to_rad(a)) + over * sin(deg_to_rad(a))
					var got := _try(i, back, from, grip, way * Vector3.UP, pole)
					var up := pole.y
					var cost: float = got[0] * got[0] + 0.7 * got[1] * got[1] + 900.0 * maxf(0.0, up - 0.3) + 500.0 * maxf(0.0, -pole.x * (1.0 if i == 0 else -1.0))
					if cost < best[0]:
						best = [cost, a, got[0], got[1], arms._side(i, pole).snappedf(0.01), got[2]]
				var now := _try(i, back, from, grip, way * Vector3.UP, arms._side(i, body.own.elbow(i, way * Vector3.UP)))
				line += " now %d %d," % [now[0], now[1]]
				line += " %s %4d°: bent %2d wrung %3d %s reach %.2f |" % ["RL"[i], best[1], best[2], best[3], best[4], best[5]]
			print(line)
	quit()


func _try(i: int, back: Transform3D, from: Vector3, grip: Vector3, to: Vector3, pole: Vector3) -> Array:
	var g := back * grip
	rig.put(arms._arms[i][0], back * from)
	arms._follow(i, g)
	arms.haft.clear()
	var held: Array = arms.haft.take(i, g, (back.basis * to).normalized(), arms._arms[i], rig.at[arms._arms[i][0]], pole)
	arms._follow(i, held[0])
	rig.limb(arms._arms[i], held[0], pole)
	var fore: int = arms._arms[i][1]
	var axis: Vector3 = (held[0] - rig.at[fore]).normalized()
	var by: Quaternion = ((held[1] as Quaternion) * (rig.bent[fore] as Quaternion).inverse()).normalized()
	var roll := wrapf(2.0 * atan2(Vector3(by.x, by.y, by.z).dot(axis), by.w), -PI, PI)
	return [rad_to_deg(axis.angle_to(by * axis)), rad_to_deg(roll), rig.at[arms._arms[i][0]].distance_to(back * from)]
