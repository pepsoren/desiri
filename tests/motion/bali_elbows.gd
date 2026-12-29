extends SceneTree
## Where Bali's elbows belong: plays every move, tries them all round the arm in every picture and takes the row of places
## that bends and wrings the wrists least, stays out of the body and does not hurry. Writes heroes/bali_elbows.gd.
##   tests/motion/bali_elbows.sh [write] [play ...]: some only, the others stay as they are

const DT := 1.0 / 60.0
const ROUND := 48
const Haft := preload("res://motion/haft.gd")

var plays := {
	"thrust": func(b: RefCounted) -> void: b.thrust(1),
	"leap": func(b: RefCounted) -> void: b.leap(false, 0.0, 14),
	"leap_hit": func(b: RefCounted) -> void: b.leap(true, 0.0, 14),
	"vault": func(b: RefCounted) -> void: b.vault(),
	"freed": func(b: RefCounted) -> void: b.vault(5.0, true, 1.1, 30, 0),
	"high": func(b: RefCounted) -> void:
		b.vault(5.0, true, 1.1, 30, 0)
		while not b.idle():
			b.step()
		b.thrust(1),
	"leaphigh": func(b: RefCounted) -> void:
		b.vault(5.0, true, 1.1, 30, 0)
		while not b.idle():
			b.step()
		b.leap(false, 0.0, 14),
	"throwhigh": func(b: RefCounted) -> void:
		b.vault(5.0, true, 1.1, 30, 0)
		while not b.idle():
			b.step()
		b.ult(["right"], "cord"),
	"throw": func(b: RefCounted) -> void: b.ult(["right", "left", "kick"], "cord"),
	"grip": func(b: RefCounted) -> void: b.ult([], "grip"),
	"jumpkick": func(b: RefCounted) -> void: b.throws(); b.jumpkick(false); b.back("cord"),
}


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var Puppet: GDScript = load("res://tests/motion/bali_puppet.gd")
	var hero: RefCounted = load("res://heroes/bali.gd").make()
	hero.ready(0)
	var world := Node3D.new()
	root.add_child(world)
	Puppet.floor_under(world)
	await physics_frame
	var out := {}
	var only := Array(OS.get_cmdline_user_args()).filter(func(a: String) -> bool: return plays.has(a))
	for name_: String in plays:
		if only and not name_ in only:
			continue
		var b: RefCounted = Puppet.new(world, hero)
		for i in 60:
			b.step()
		plays[name_].call(b)
		var rows := [[], []]
		var marks := []
		var idle := 0
		while idle < 50:
			b.step()
			idle = idle + 1 if b.idle() else 0
			marks.append(["throwhigh" if b.body.move == "throw" and b.body._raised else b.body.move, b.body.at])
			for i in 2:
				rows[i].append(_tries(b.body, i))
		for i in 2:
			var best := _through(rows[i])
			for n in marks.size():
				var move: String = marks[n][0]
				if move == "" or out.has(move) and out[move].by != name_ or (name_ == "freed" or name_.ends_with("high")) and move != name_:
					continue
				if not out.has(move):
					out[move] = {"by": name_, "at": [[], []]}
				var list: Array = out[move].at[i]
				var t: float = marks[n][1]
				if list and t <= list[-1][0] + 0.001:
					continue
				var e: Vector3 = rows[i][n][best[n]][1]
				list.append([snappedf(t, 0.001), snappedf(e.x, 0.001), snappedf(e.y, 0.001), snappedf(e.z, 0.001)])
		b.p.free()
	var text := FileAccess.get_file_as_string("res://heroes/bali_elbows.gd").get_slice("const AT", 0) + "const AT := {\n"
	for move: String in out:
		if move in ["dive"]: # by how steep it is, not by time
			continue
		text += "\t\"%s\": [\n" % move
		for i in 2:
			var list: Array = out[move].at[i]
			var thin := []
			for n in list.size(): # every second is enough
				if n % 2 == 0 or n == list.size() - 1:
					thin.append("[%s]" % ", ".join((list[n] as Array).map(func(x: float) -> String: return str(x))))
			text += "\t\t[%s],\n" % ", ".join(thin)
		text += "\t],\n"
	var was := FileAccess.get_file_as_string("res://heroes/bali_elbows.gd").split("\t\"", false).slice(1)
	for one: String in was if only else []:
		if not out.has(one.get_slice("\"", 0)):
			text += "\t\"" + one.trim_suffix("}\n")
	text += "}\n"
	if "write" in OS.get_cmdline_user_args():
		FileAccess.open("res://heroes/bali_elbows.gd", FileAccess.WRITE).store_string(text)
	quit()


## All round the arm: [cost, the place as the tables count it, the place in the figure].
func _tries(body: Node3D, i: int) -> Array:
	var m: RefCounted = body.figure.mover
	var rig: RefCounted = m.rig
	var arm: Array = m._arms[i]
	var root_: Vector3 = rig.at[arm[0]]
	var hand: Vector3 = rig.at[m._hands[i]]
	var on: bool = body._on[i] > 0.6
	var grip: Vector3 = body._grip[i] if on else hand
	var way: Vector3 = body._spot.basis.y * (-1.0 if i == 0 and body._round else 1.0)
	var hip: Vector3 = rig.at[0] + body.HIP
	var mid: Vector3 = (rig.at[m._arms[0][0]] + rig.at[m._arms[1][0]]) * 0.5
	var base: Vector3 = hip.lerp(rig.at[m._arms[0][0]], body._pose[body.Moves.MORE].x)
	var turned: Basis = body._turned
	var axis := (grip - root_).normalized()
	var u := axis.cross(Vector3.UP).normalized()
	var v := u.cross(axis)
	var middle := (root_ + grip) * 0.5
	var hips: Vector3 = rig.at[0]
	var neck: Vector3 = rig.at[rig.id["neck"]]
	var chest: Basis = Basis(rig.bent[rig.id["chest"]])
	var haft := Haft.new(rig)
	haft.seat = body._haft.seat
	var keep: Array = [rig.at.duplicate(), rig.bent.duplicate()]
	var wanted: Vector3 = mid + turned * (base + body._pose[body.Moves.ER + i] - mid)
	var out := []
	for n in ROUND:
		var pole := u * cos(TAU * n / ROUND) + v * sin(TAU * n / ROUND)
		var goal := hand
		var held: Quaternion = rig.bent[m._hands[i]]
		if on:
			var its: Array = haft.lay(i, grip, way, arm, root_, pole, body.SLANTS)
			goal = its[0]
			held = its[1]
		rig.limb(arm, goal, pole)
		var elbow: Vector3 = rig.at[arm[1]]
		var fore := (goal - elbow).normalized()
		var cost := 0.0
		if on:
			var frame: Basis = Basis(held) * (haft._stands[i] as Basis)
			var bent := rad_to_deg(fore.angle_to(frame.x))
			var by: Quaternion = (held * (rig.bent[arm[1]] as Quaternion).inverse()).normalized()
			var roll := absf(rad_to_deg(wrapf(2.0 * atan2(Vector3(by.x, by.y, by.z).dot(fore), by.w), -PI, PI)))
			cost += pow(maxf(0.0, bent - 29.0) / 10.0, 2.0) + pow(maxf(0.0, roll - 50.0) / 11.0, 2.0)
		else:
			cost += pow(elbow.distance_to(wanted) / 0.07, 2.0)
		var inside := 0.165 - Geometry3D.get_closest_point_to_segment(elbow, hips, neck - (neck - hips).normalized() * 0.06).distance_to(elbow)
		cost += pow(maxf(0.0, inside) / 0.011, 2.0)
		cost += pow(elbow.distance_to(wanted) / 0.22, 2.0)
		# in the chest's own axes: an elbow goes behind the back and across the chest only so far
		var local := chest.inverse() * (elbow - root_) / float(arm[3])
		var side := local.x * (1.0 if i == 0 else -1.0)
		cost += pow(maxf(0.0, -0.45 - side) / 0.12, 2.0) + pow(maxf(0.0, local.z - 0.80) / 0.1, 2.0) + pow(maxf(0.0, local.y - 0.30) / 0.2, 2.0)
		# said so that the same comes out of it again: a good way out from the middle of the arm
		var far := middle + (elbow - middle).normalized() * maxf(0.16, elbow.distance_to(middle))
		far = middle + pole * maxf(0.16, (elbow - middle).dot(pole))
		out.append([cost, turned.inverse() * (far - mid) + mid - base, elbow, held.normalized()])
		rig.at = keep[0].duplicate()
		rig.bent.assign(keep[1])
	return out


## The cheapest way through all pictures, where hurrying costs as well.
func _through(rows: Array) -> Array:
	var cost: Array = rows[0].map(func(q: Array) -> float: return q[0])
	var from := []
	for n in range(1, rows.size()):
		var now := []
		var by := []
		for k in ROUND:
			var best := INF
			var its := 0
			for d in range(-9, 10):
				var j := posmod(k + d, ROUND)
				var c: float = cost[j] + pow((rows[n][k][2] as Vector3).distance_to(rows[n - 1][j][2]) / 0.045, 2.0) * 0.5 + pow(d / 3.0, 2.0) * 0.6 + pow((rows[n][k][3] as Quaternion).angle_to(rows[n - 1][j][3]) / 0.22, 2.0)
				if c < best:
					best = c
					its = j
			now.append(best + rows[n][k][0])
			by.append(its)
		cost = now
		from.append(by)
	var k := cost.find(cost.min())
	var out := [k]
	for n in range(from.size() - 1, -1, -1):
		k = from[n][k]
		out.append(k)
	out.reverse()
	return out
