extends SceneTree
## Bali's body by numbers, without a window: every move, every move right after every other, and every move broken off.
##   tests/motion/bali_flow.sh [chain;chain] [table] [worst]
## In every picture: both hands on the shaft unless one is meant to be off, thumbs to the blade, wrists and forearms no
## further than real ones go, elbows and shaft outside of him, the butt where it was planted, the point where it went in,
## feet that stand do not slide or sink, and nothing jumps from one picture to the next.

const Wrist := preload("res://tests/motion/bali_wrist.gd")
const DT := 1.0 / 60.0
## what -> the most it may be. Metres, degrees. A thing jumps when for one picture it goes quite another way than in the
## picture before and in the one after; it halts when it only does so once, as a fist that has hit does. Both in metres a picture.
const MOST := {
	"not as drawn": 0.001, "finger off": 0.008, "off the shaft": 0.010, "thumb": 39.0, "wrist": 60.0, "wrist aside": 36.0, "twist": 105.0, "free wrist": 60.0, "free wrist aside": 36.0, "free twist": 105.0,
	"elbow in him": 0.015, "shaft in trunk": 0.012, "shaft in head": 0.012, "shaft in leg": 0.012,
	"butt off": 0.012, "point off": 0.015, "slides": 0.010, "sinks": 0.025, "stretched": 0.012,
	"hand jumps": 0.07, "elbow jumps": 0.09, "head jumps": 0.042, "hips jumps": 0.040, "knee jumps": 0.10, "foot jumps": 0.10,
	"point jumps": 0.20, "butt jumps": 0.15, "shaft jumps": 6.0,
	"hand halts": 0.24, "elbow halts": 0.24, "head halts": 0.11, "hips halts": 0.08, "knee halts": 0.26, "foot halts": 0.32,
	"point halts": 0.40, "butt halts": 0.32, "shaft halts": 16.0,
	"hand turns": 36.0}
const STRIKES := ["thrust", "high", "right", "left", "kick", "jumpkick", "throw"] ## these are fast on purpose
const HITS := 3.5 ## that much more when he comes down out of a flight: from 28 metres a second to none

var failed := 0
var show_all := false
var only: PackedStringArray = []
var Puppet: GDScript
var hero: RefCounted
var world: Node3D
var worst := {}
var watch := Vector2.ZERO ## seconds from-to: everything it measures, in every picture
var _line := {}


func _initialize() -> void:
	_run()


## name -> what is done with the puppet, one after the other: each begins when the one before is over.
func _chains() -> Dictionary:
	var acts := {
		"thrust": func(b: RefCounted) -> void: b.thrust(1),
		"thrusts": func(b: RefCounted) -> void: b.thrust(3),
		"leap": func(b: RefCounted) -> void: b.leap(),
		"leap hits": func(b: RefCounted) -> void: b.leap(true, 0.0, 14),
		"vault": func(b: RefCounted) -> void: b.vault(),
		"vault hits": func(b: RefCounted) -> void: b.vault(5.0, true, 1.1, 30, 0),
		"cord": func(b: RefCounted) -> void: b.ult(["right", "left", "kick"], "cord"),
		"grip": func(b: RefCounted) -> void: b.ult(["right"], "grip"),
		"jump": func(b: RefCounted) -> void:
			b.jump()
			b._wait(20),
	}
	var out := {}
	for a: String in acts:
		out[a] = {"does": [acts[a]]}
		out[a + ", running"] = {"does": [acts[a]], "walk": Vector2(0, 1)}
		out[a + ", to the side"] = {"does": [acts[a]], "walk": Vector2(-1, 0)}
		for b: String in acts:
			var both := [acts[a], acts[b]]
			if a.left(4) == b.left(4) and a.left(4) in ["leap", "vaul"]: # those he cannot do twice: 8 and 13 seconds
				both.insert(1, func(p: RefCounted) -> void: p._wait(90))
			out["%s > %s" % [a, b]] = {"does": both}
		if a != "jump":
			for part: float in [0.05, 0.1, 0.14, 0.18, 0.2, 0.22, 0.25, 0.28, 0.32, 0.35, 0.38, 0.41, 0.45, 0.5, 0.57, 0.65, 0.72, 0.8, 0.88, 0.95, 1.02, 1.05, 1.1, 1.18, 1.26, 1.3, 1.34, 1.38, 1.42, 1.5, 1.6, 1.7]:
				out["%s cut at %.2f" % [a, part]] = {"does": [acts[a]], "cut": part}
			for part: float in [0.1, 0.4, 0.9]:
				out["%s dies at %.1f" % [a, part]] = {"does": [acts[a]], "dies": part}
	var more := {
		"rest": {"does": [], "after": 14.0}, "walk": {"does": [], "walk": Vector2(0, 0.33), "after": 2.5}, "run": {"does": [], "walk": Vector2(0, 1), "after": 2.5},
		"back": {"does": [], "walk": Vector2(0, -1), "after": 2.0}, "side": {"does": [], "walk": Vector2(1, 0), "after": 2.0},
		"start and stop": {"does": [func(b: RefCounted) -> void: b.walk = Vector2(0, 1); b._wait(50), func(b: RefCounted) -> void: b.walk = Vector2.ZERO; b._wait(50), func(b: RefCounted) -> void: b.walk = Vector2(-1, 0); b._wait(14), func(b: RefCounted) -> void: b.walk = Vector2.ZERO]},
		"turning": {"does": [func(b: RefCounted) -> void: b.spin = 3.0; b._wait(60), func(b: RefCounted) -> void: b.spin = -3.0; b._wait(60), func(b: RefCounted) -> void: b.spin = 0.0]},
		"looking up and down": {"does": [func(b: RefCounted) -> void: b.pitch = 1.2; b._wait(50), func(b: RefCounted) -> void: b.pitch = -1.2; b._wait(60), func(b: RefCounted) -> void: b.pitch = 0.0]},
		"thrusts up": {"does": [acts.thrusts], "pitch": 0.8}, "thrusts down": {"does": [acts.thrusts], "pitch": -0.7},
		"throw up": {"does": [acts.cord], "pitch": 0.6}, "throw down": {"does": [acts.cord], "pitch": -0.6},
		"leap up": {"does": [func(b: RefCounted) -> void: b.leap(false, 0.7, 24)], "pitch": 0.7}, "leap down": {"does": [func(b: RefCounted) -> void: b.leap(false, -0.5, 12)], "pitch": -0.5},
		"vault at a wall": {"does": [func(b: RefCounted) -> void: b.vault(3.0, false, 0.45)]}, "vault, wall at 0.7": {"does": [func(b: RefCounted) -> void: b.vault(3.0, false, 0.7)]},
		"vault, under his feet": {"does": [func(b: RefCounted) -> void: b.vault(0.8, false, 1.1, 36, 4, 0.0, 0.0)]},
		"vault far": {"does": [func(b: RefCounted) -> void: b.vault(11.0, false, 1.1, 36, 21)]}, "vault early": {"does": [func(b: RefCounted) -> void: b.vault(4.0, false, 1.1, 29, 0)]},
		"vault, turned": {"does": [func(b: RefCounted) -> void: b.vault(5.0, false, 1.1, 36, 10, 0.8)]},
		"vault, short": {"does": [func(b: RefCounted) -> void: b.vault(5.0, false, 1.1, 36, 10, 0.0, 0.45)]},
		"stuck, turning": {"does": [func(b: RefCounted) -> void: b.vault(); b.after = 1]},
		"throw, blows, flying kick, cord": {"does": [func(b: RefCounted) -> void: b.throws(); b.thrust(4, ["right", "left", "kick"]); b.jumpkick(); b.back("cord")]},
		"throw, flying kick, grip": {"does": [func(b: RefCounted) -> void: b.throws(10); b.jumpkick(true); b.back("grip", 4)]},
		"grip, out of a wall": {"does": [func(b: RefCounted) -> void: b.ult([], "grip", 20, 1.62)]}, "grip, high up": {"does": [func(b: RefCounted) -> void: b.ult([], "grip", 20, 2.5)], "pitch": 0.3},
		"grip, out of the floor": {"does": [func(b: RefCounted) -> void: b.ult([], "grip", 20, 0.1)], "pitch": -0.5},
		"throw, cord at once": {"does": [func(b: RefCounted) -> void: b.throws(2); b.back("cord", 1)]},
		"blows at a run": {"does": [func(b: RefCounted) -> void: b.throws(); b.thrust(6, ["right", "left", "kick"]); b.back("cord")], "walk": Vector2(0, 1)},
	}
	out.merge(more)
	return out


func _run() -> void:
	await process_frame
	Puppet = load("res://tests/motion/bali_puppet.gd")
	hero = load("res://heroes/bali.gd").make()
	hero.ready(0)
	world = Node3D.new()
	root.add_child(world)
	Puppet.floor_under(world)
	await physics_frame
	var parts := [0, 1]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("part="):
			parts = [a.substr(5).get_slice("/", 0).to_int(), a.get_slice("/", 1).to_int()]
		elif a.begins_with("watch="):
			watch = Vector2(a.substr(6).get_slice("-", 0).to_float(), a.get_slice("-", 1).to_float())
		elif a == "table":
			show_all = true
		else:
			only = a.split(";")
	var chains := _chains()
	var n := -1
	var played := 0
	for name_: String in chains:
		n += 1
		if only and not name_ in only or n % parts[1] != parts[0]:
			continue
		played += 1
		_judge(name_, _play(chains[name_]))
	for what: String in worst:
		print("WORST %-15s %7.3f of %6.3f  %s" % [what, worst[what][0], MOST[what], worst[what][1]])
	print("RESULT %d chains, %s" % [played, "passed" if failed == 0 and (played or only) else "%d fail" % failed])
	quit(mini(failed, 1))


func _judge(chain: String, m: Dictionary) -> void:
	var bad := []
	if not m.has("wrist") and not m.has("free wrist"): # his script did not load: that is no pass
		bad.append("nothing was measured")
	for what: String in m:
		var it: Array = m[what]
		if not worst.has(what) or it[0] > worst[what][0]:
			worst[what] = [it[0], "%s at %.2f (%s)" % [chain, it[1], it[2]]]
		if it[0] > MOST[what]:
			bad.append("%s %.3f at %.2f (%s)" % [what, it[0], it[1], it[2]])
	if bad:
		failed += 1
		print("  FAIL  %s: %s" % [chain, "; ".join(bad)])
	elif show_all:
		print("  ok    %s" % chain)


func _most(m: Dictionary, what: String, much: float, t: float, by: String) -> void:
	if watch.y > 0.0:
		var its := by.get_slice(" ", by.get_slice_count(" ") - 1)
		_line["%s%s" % [what, " " + its if its in ["R", "L"] else ""]] = maxf(much, _line.get("%s%s" % [what, " " + its if its in ["R", "L"] else ""], -9.0))
	if not m.has(what) or much > m[what][0]:
		m[what] = [much, t, by]


static func _gap(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> float:
	var q := Geometry3D.get_closest_points_between_segments(a, b, c, d)
	return q[0].distance_to(q[1])


func _play(chain: Dictionary) -> Dictionary:
	seed(4)
	var b: RefCounted = Puppet.new(world, hero)
	var body: Node3D = b.body
	var rig: RefCounted = body.figure.mover.rig
	var haft: RefCounted = body._haft
	var m := {}
	b.walk = chain.get("walk", Vector2.ZERO)
	b.pitch = chain.get("pitch", 0.0)
	for i in 70:
		b.step()
	var row: Array = chain.does.duplicate()
	var hit := 9.0 # seconds since he came down out of a flight of his: he is stopped from 28 metres a second to none
	var down := 9.0 # and since he came down at all
	var t := 0.0
	var idle := 0.0
	var struck := -9.0
	var was := {}
	var fast := {}
	var last := ""
	var turns := {}
	var soles := [Vector3.INF, Vector3.INF]
	var slid := [0.0, 0.0]
	var ids := []
	for s: String in ["R", "L"]:
		ids.append([rig.id["hand" + s], rig.id["forearm" + s], rig.id["upperarm" + s], rig.id["shin" + s], rig.id["thigh" + s], rig.id["foot" + s]])
	while t < 16.0:
		if b.idle():
			if row:
				(row.pop_front() as Callable).call(b)
			else:
				idle += DT
				if idle > chain.get("after", 0.9):
					break
		if chain.has("cut") and t >= chain.cut and b.p.alive:
			b.cut()
			struck = t
			chain = chain.duplicate()
			chain.erase("cut")
		if chain.has("dies") and t >= chain.dies and b.p.alive:
			b.die()
			break
		if b.after == 1 and b.seen.vault == "stuck":
			b.spin = 2.5 if b.seen.vault_since < 0.4 else 0.0
		b.step()
		hit = 0.0 if b.seen.landed else hit + DT
		down = down + DT if b.p.grounded else 0.0
		var hard := HITS if hit < 0.06 or body.move == "dive" and b.seen.dive_share > 0.85 else 1.7 if body.move in STRIKES else 1.4 if body.move == "vault" and body.at < 0.2 else 1.0
		if t - struck < 0.12: # and what stuns him throws him about
			hard = maxf(hard, 1.7)
		t += DT
		var by: String = "%s %.2f" % [body.move, body.at]
		var to: Transform3D = body.figure.global_transform.affine_inverse()
		# ---- the hands
		var way: Vector3 = body._spot.basis.y
		var held: bool = body.spear.visible
		var here := {}
		for i in 2:
			var hand: Vector3 = rig.at[ids[i][0]]
			var elbow: Vector3 = rig.at[ids[i][1]]
			var turn: Quaternion = rig.bent[ids[i][0]]
			var frame: Basis = Basis(turn) * (haft._stands[i] as Basis)
			var on: bool = body._on[i] > 0.97 and held
			var called: String = by + " " + "RL"[i]
			var real := Wrist.of(rig, haft._stands[i], body.figure.mover._arms[i])
			_most(m, "wrist" if on else "free wrist", absf(real.x), t, called)
			_most(m, "wrist aside" if on else "free wrist aside", -real.y if real.y < 0.0 else real.y * Wrist.ASIDE[0] / -Wrist.ASIDE[1], t, called)
			_most(m, "twist" if on else "free twist", absf(real.z), t, called)
			for bone: int in ids[i]: # what is measured here is what is on the screen
				_most(m, "not as drawn", (rig.skeleton.get_bone_global_pose(bone).origin as Vector3).distance_to(rig.at[bone]), t, called)
			if on:
				_most(m, "finger off", _fingers_off(rig, i, body._spot, body), t, called)
				var seat: Vector2 = haft.seat[i]
				var middle := hand + frame.x * seat.x + frame.y * seat.y
				var best := INF
				var spear: Transform3D = to * body.spear.global_transform
				for k in range(-3, 4):
					var s: float = (middle - body._spot.origin).dot(way) + k * 0.004
					best = minf(best, middle.distance_to(spear * (Vector3(0, s, 0) + body._bow_shape(s))))
				_most(m, "off the shaft", best, t, called)
				_most(m, "thumb", rad_to_deg((-frame.z).angle_to(-way if i == 0 and body._round else way)), t, called)
			here["hand " + "RL"[i]] = hand
			here["elbow " + "RL"[i]] = elbow
			here["knee " + "RL"[i]] = rig.at[ids[i][3]]
			here["foot " + "RL"[i]] = rig.at[ids[i][5]]
			var hips: Vector3 = rig.at[0]
			var neck: Vector3 = rig.at[rig.id["neck"]]
			var trunk := (neck - hips).normalized()
			_most(m, "elbow in him", 0.135 - Geometry3D.get_closest_point_to_segment(elbow, hips, neck - trunk * 0.10).distance_to(elbow), t, called)
			var full: float = body.figure.mover._arms[i][3] + body.figure.mover._arms[i][4]
			_most(m, "stretched", (rig.at[ids[i][2]] as Vector3).distance_to(hand) - full, t, called)
		if held:
			var hips: Vector3 = rig.at[0]
			var neck: Vector3 = rig.at[rig.id["neck"]]
			var from: Vector3 = to * body.butt()
			var tip: Vector3 = to * body.point()
			var skull: Vector3 = rig.at[rig.id["head"]] + (rig.bent[rig.id["head"]] as Quaternion) * Vector3(0, 0.10, -0.01)
			_most(m, "shaft in trunk", 0.125 - _gap(from, tip, hips - Vector3(0, 0.02, 0), neck - (neck - hips).normalized() * 0.09), t, by)
			_most(m, "shaft in head", 0.120 - _gap(from, tip, skull, skull + Vector3(0, 0.001, 0)), t, by)
			for i in 2:
				_most(m, "shaft in leg", 0.090 - _gap(from, tip, rig.at[ids[i][4]], rig.at[ids[i][3]]), t, by + " thigh " + "RL"[i])
				_most(m, "shaft in leg", 0.072 - _gap(from, tip, rig.at[ids[i][3]], rig.at[ids[i][5]]), t, by + " shin " + "RL"[i])
			here["point"] = tip
			here["butt"] = from
			if b.seen.plant.is_finite() and body.move == "vault" and body.at > 0.18 and body.at < (Puppet.State.PLANT + Puppet.State.LIFTS) / 60.0 - 0.001:
				_most(m, "butt off", body.butt().distance_to(b.seen.plant), t, by)
			if body.move == "stuck" and body.at < 0.27 and b.seen.mark.is_finite() and not b.seen.hit:
				_most(m, "point off", maxf(0.0, _off_line(b.seen.mark, body.butt(), body.point())), t, by)
		here["head"] = rig.at[rig.id["head"]]
		here["hips"] = rig.at[0]
		for what: String in here:
			if was.has(what):
				var v: Vector3 = here[what] - was[what]
				var kind: String = what.get_slice(" ", 0)
				if fast.has(what):
					var other: float = v.distance_to(fast[what][0]) / (maxf(hard, 1.6) if down < 0.1 and kind in ["foot", "knee"] else hard) # a foot that meets the ground at a run goes with it
					_most(m, kind + " halts", other, t, "%s %s" % [by, what])
					_most(m, kind + " jumps", minf(other, fast[what][1]), t - DT, "%s %s" % [last, what])
					fast[what] = [v, other]
				else:
					fast[what] = [v, 0.0]
			else:
				fast.erase(what)
		if not held:
			was.erase("point")
			was.erase("butt")
			fast.erase("point")
			fast.erase("butt")
			turns.erase("way")
			turns.erase("rate")
		was = here
		if held:
			if turns.has("way"):
				var turned := rad_to_deg(way.angle_to(turns.way))
				if turns.has("rate"):
					var other := absf(turned - turns.rate) / hard
					_most(m, "shaft halts", other, t, by)
					_most(m, "shaft jumps", minf(other, turns.other), t - DT, last)
					turns.other = other
				else:
					turns.other = 0.0
				turns.rate = turned
			turns.way = way
		for i in 2:
			var q: Quaternion = rig.bent[ids[i][0]]
			if turns.has(i):
				_most(m, "hand turns", rad_to_deg(q.angle_to(turns[i])) / (1.4 if body.move in STRIKES else 1.0), t, by + " " + "RL"[i])
			turns[i] = q
		if watch.y > 0.0 and t >= watch.x and t <= watch.y:
			var text := "%.2f %-16s on %.1f %.1f " % [t, by, body._on[0], body._on[1]]
			for what: String in _line:
				var much: float = _line[what]
				if not only[-1].begins_with("*") or what in only:
					text += "| %s %s " % [what, ("%.0f" if absf(much) > 5 else "%.3f") % much]
			print("  ok    " + text)
		_line.clear()
		# ---- the feet
		for i in 2:
			var sole: Vector3 = body.foot(i == 0)
			var stands: bool = b.p.grounded and body.figure.mover.gait.feet[i].down and sole.y - b.height < 0.012 and body._pose[body.Moves.TOES].z < 0.05
			_most(m, "sinks", b.height - sole.y if b.p.grounded else 0.0, t, by + " " + "RL"[i])
			var skids: bool = (hit < 0.45 or t - struck < 0.45) and Vector2(b.velocity.x, b.velocity.z).length() > 0.3 # out of a leap, or stunned in the middle of one, he slides on
			if stands and not skids and (soles[i] as Vector3).is_finite():
				_most(m, "slides", Vector2(sole.x - soles[i].x, sole.z - soles[i].z).length(), t, by + " " + "RL"[i])
			soles[i] = sole if stands else Vector3.INF
		last = by
	b.p.free()
	return m


## How far a finger is from touching the shaft, or in it: the middle and last joints of all five and the ends of the four, as
## the skeleton is drawn. In the model's own grip they are 27 to 34 mm from the middle of it.
func _fingers_off(rig: RefCounted, i: int, spot: Transform3D, body: Node3D) -> float:
	var worst := 0.0
	var sk: Skeleton3D = rig.skeleton
	var spear: Transform3D = body.figure.global_transform.affine_inverse() * body.spear.global_transform
	for f in 5:
		var finger: String = ("fingers%s" + str(f + 1) if f < 4 else "thumb%s") % "RL"[i]
		var c: Vector3 = sk.get_bone_global_pose(rig.id[finger + "c"]).origin
		var b: Vector3 = sk.get_bone_global_pose(rig.id[finger + "b"]).origin
		for p: Vector3 in [c, (b + c) * 0.5] if f < 4 else [c]:
			var s := (p - spot.origin).dot(spot.basis.y)
			var off := p.distance_to(spear * (Vector3(0, s, 0) + body._bow_shape(s)))
			worst = maxf(worst, maxf(0.027 - off, off - 0.038))
	return worst


static func _off_line(p: Vector3, a: Vector3, b: Vector3) -> float:
	return Geometry3D.get_closest_point_to_segment(p, a, b).distance_to(p)
