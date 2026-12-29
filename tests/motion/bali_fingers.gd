extends SceneTree
## How Bali's fingers close round his spear however it lies across the palm, for heroes/bali_grip.gd. The model's own grip
## is the measure: there every finger touches a shaft that lies MADE aslant, and each piece of it is to be as far from the
## middle of the shaft at every other slant.
##   ../../../tools/gate.sh timeout 60 godot --headless --path . --script res://tests/motion/bali_fingers.gd -- [write]

const MADE := 0.24
const LIES := [-0.20, 0.0, 0.24, 0.4, 0.53, 0.66]
const SEAT := Vector3(0.089, 0.0435, 0)

var rig: RefCounted
var stands: Basis
var held: Array
var hinge: Vector3


func _initialize() -> void:
	_run()


## Points along a finger, in the hand's own axes: its joints, the middles between them and its end.
func _points(finger: String, more: Array) -> Array:
	var over := Quaternion.IDENTITY
	var at := Vector3.ZERO
	var out := []
	var stem: Vector3 = rig.stem[rig.id[root_bone_of(finger)]]
	at = stem
	for j in 3:
		var bone: int = rig.id[finger + "abc"[j]]
		var next := at + over * (rig.stem[bone] as Vector3)
		if j > 0:
			out.append((at + next) * 0.5)
		at = next
		out.append(at)
		var turn: Quaternion = held[bone]
		if j == 0 and more.size() > 3:
			turn = Quaternion(across_of(finger), more[3]) * turn
		over = over * Quaternion(hinge_of(finger, j), more[j]) * turn
	var last := over * (rig.stem[rig.id[finger + "c"]] as Vector3)
	out.append(at + last * 0.45)
	out.append(at + last * 0.85)
	return out.map(func(p: Vector3) -> Vector3: return stands.inverse() * p)


func root_bone_of(finger: String) -> String:
	return finger if finger.begins_with("thumb") else finger.left(8)


func hinge_of(finger: String, _j: int) -> Vector3:
	if finger.begins_with("thumb"):
		return (held[rig.id[finger + "a"]] as Quaternion).get_axis().normalized()
	return hinge


func across_of(finger: String) -> Vector3:
	return hinge_of(finger, 0).cross((rig.stem[rig.id[finger + "b"]] as Vector3).normalized()).normalized()


static func _off(p: Vector3, lies: float) -> float:
	var up := Vector3(sin(lies), 0, -cos(lies))
	var q := p - SEAT
	return (q - up * q.dot(up)).length()


func _wrong(finger: String, more: Array, lies: float, wants: Array) -> float:
	var sum := 0.0
	var points := _points(finger, more)
	for n in points.size():
		var d: float = (_off(points[n], lies) - wants[n]) * 1000.0
		sum += d * d * (2.5 if d < 0.0 else 1.0) * (0.3 if n == 0 else 1.0)
	for k in more.size(): # and fingers stay side by side
		sum += more[k] * more[k] * (14.0 if k < 3 else 40.0 if finger.begins_with("thumb") else 250.0)
	return sum


func _run() -> void:
	await process_frame
	var world := Node3D.new()
	root.add_child(world)
	var hero: RefCounted = load("res://heroes/bali.gd").make()
	hero.ready(0)
	var b: RefCounted = load("res://tests/motion/bali_puppet.gd").new(world, hero)
	rig = b.body.figure.mover.rig
	var text := "extends RefCounted\n## How much further Bali's fingers are bent than in the model's own grip, in radians, by how his spear lies across the\n## palm. For each hand and slant: index, middle, ring, little finger and thumb, three joints each and the first one sideways.\n## Worked out by tests/motion/bali_fingers.gd, not written by hand.\nconst LIES := %s\nconst AT := [\n" % [LIES]
	for i in 2:
		held = rig.learn(b.body.figure.clip(["grip_rear", "grip_lead"][i]))
		stands = b.body._haft._stands[i]
		hinge = (held[rig.id["fingers%s3b" % "RL"[i]]] as Quaternion).get_axis().normalized()
		text += "\t[\n"
		for lies: float in LIES:
			var row := []
			var line := ""
			for f in 5:
				var finger: String = ("fingers%s" + str(f + 1) if f < 4 else "thumb%s") % "RL"[i]
				var wants := _points(finger, [0.0, 0.0, 0.0, 0.0]).map(func(p: Vector3) -> float: return _off(p, MADE))
				var more := [0.0, 0.0, 0.0, 0.0]
				var least := _wrong(finger, more, lies, wants)
				var step := 0.2
				while step > 0.004:
					var better := false
					for k in 4:
						for way: float in [-step, step]:
							var tries := more.duplicate()
							tries[k] = clampf(tries[k] + way, (-0.9 if k < 3 else -0.35) * (1.4 if f == 4 else 1.0), (0.7 if k < 3 else 0.35) * (1.4 if f == 4 else 1.0))
							var its := _wrong(finger, tries, lies, wants)
							if its < least - 0.0001:
								least = its
								more = tries
								better = true
					if not better:
						step *= 0.5
				row.append_array(more.map(func(x: float) -> float: return snappedf(x, 0.01)))
				var off := _points(finger, more).map(func(p: Vector3) -> int: return roundi(_off(p, lies) * 1000.0))
				if lies == LIES[2]:
					line += " %s" % [off]
				else:
					var before := _points(finger, [0.0, 0.0, 0.0, 0.0])
					var was := 0.0
					var now := 0.0
					for n in range(1, wants.size()):
						was = maxf(was, absf(_off(before[n], lies) - wants[n]) * 1000.0)
						now = maxf(now, absf(off[n] - wants[n] * 1000.0))
					line += "  %4.1f -> %4.1f" % [was, now]
			print("  ", "RL"[i], " lies %5.2f, mm off at the worst joint: " % lies, line)
			text += "\t\t[%s],\n" % ", ".join(row.map(func(x: float) -> String: return str(x)))
		text += "\t],\n"
	if "write" in OS.get_cmdline_user_args():
		FileAccess.open("res://heroes/bali_grip.gd", FileAccess.WRITE).store_string(text + "]\n")
	quit()
