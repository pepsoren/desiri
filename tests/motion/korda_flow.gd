extends SceneTree
## Whether Korda's own arms flow: wrist, elbow and fingertips 120 times a second through every move and through the
## chains in which one move cuts another. Fails on a jump in place or speed, on a wrist bent or wrung further than
## one goes, on hands that stand entirely still, and on anything over the crosshair.
##   tests/motion/korda_flow.sh [chain;chain] [table]

const Film := preload("res://tests/motion/film.gd")
const HZ := 120
const DT := 1.0 / HZ
const W := 1
const R := 3
const FAR := {"far": true}

# The most a real arm does. Change of speed from one 120th to the next, metres a second: in a strike, and otherwise.
const LIMITS := {"wrist": [1.7, 0.45], "elbow": [1.2, 0.40], "finger": [3.4, 0.95]}
const FASTEST := 11.0 # metres a second, of a wrist
const SWINGS := [1500.0, 800.0] # degrees a second a forearm turns: in a strike, and otherwise
const BENT := 75.0
const WRUNG := 80.0
const STILL := 0.4 # seconds
const MOVES := 0.0025 # metres a second: slower than this is still
const FREE := 0.06 # of the height of the screen round the crosshair
const VIEW := 80.0 # degrees: what the hands are squeezed to, ui/apply.gd

var failed := 0
var show_all := false


func _initialize() -> void:
	_run()


func _chains() -> Dictionary:
	var kit: GDScript = load("res://abilities/kit.gd")
	var act := func(slot: int, seconds: float, far := false, after := 0.0) -> Array:
		var out := [[seconds, {"slot": slot, "phase": W, "far": far, "hits": seconds}]]
		if after > 0.0:
			out.append([after, {"slot": slot, "phase": R, "far": far, "strike": 0.12}])
		return out
	var lash: Array = act.call(kit.WEAPON, 7 / 60.0, true, 31 / 60.0)
	var to_far: Array = act.call(kit.ALT, 0.2)
	var to_first: Array = act.call(kit.ALT, 0.2, true)
	var on := Vector2(0, 1)
	var run := func(list: Array) -> Array: return list.map(func(q: Array) -> Array: return [q[0], q[1].merged({"move": on})])
	var needles := [[1.4, {"needle": true}]]
	var gap := [[0.7, {}]]
	var far_gap := [[0.9, FAR]]
	return {
		"rest": [[13.5, {}]],
		"far rest": [[13.5, FAR]],
		"needles": needles + gap,
		"one needle": [[0.1, {"needle": true}], [0.9, {}], [0.1, {"needle": true}], [0.9, {}]],
		"lash": lash + lash + lash + far_gap,
		"one lash": lash + far_gap,
		"flips": to_far + far_gap + to_first + gap,
		"loop": act.call(kit.ONE, 0.3) + gap + gap,
		"playback": act.call(kit.TWO, 0.3, true) + far_gap + far_gap,
		"rewind": [[1.4, {"winding": true}]] + gap,
		"far rewind": [[1.4, {"winding": true, "far": true}]] + far_gap,
		"last reel": act.call(kit.ULTIMATE, 1.5) + [[1.4, FAR]],
		"needles, flip, lash, lash, flip, needles": needles + to_far + [[0.05, FAR]] + lash + lash + to_first + [[0.05, {}]] + needles + gap,
		"loop at a run": run.call([[0.6, {}]] + act.call(kit.ONE, 0.3) + gap) + gap,
		"playback cut short": [[0.3, FAR]] + act.call(kit.TWO, 0.15, true) + far_gap,
		"landing in needles": [[1.35, {"jump": true, "needle": true}]] + gap,
		"landing in the lash": [[0.05, {"jump": true, "far": true}], [0.7, FAR]] + lash + far_gap,
		"last reel broken off": act.call(kit.ULTIMATE, 0.75) + gap + gap,
		"flip in a rewind": [[0.5, {"winding": true}]] + to_far + far_gap,
		"running, turning, stopping": [[0.6, {"move": on}], [0.5, {"move": on, "spin": 4.0}], [0.5, {"move": Vector2(1, 0), "spin": -5.0}]] + gap,
	}


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	show_all = "table" in args
	var only: PackedStringArray = []
	var parts := [0, 1] # which of how many: korda_flow.sh runs them side by side
	var count := -1
	for a in args:
		if a.begins_with("part="):
			parts = [a.substr(5).get_slice("/", 0).to_int(), a.get_slice("/", 1).to_int()]
		elif a != "table":
			only = a.split(";")
	var film := Film.new()
	var hero: RefCounted = load("res://heroes/korda.gd").make()
	hero.ready(0)
	var chains := _chains()
	var worst := {}
	for chain: String in chains:
		count += 1
		if only and not only.has(chain) or count % parts[1] != parts[0]:
			continue
		var m := _play(chains[chain], hero)
		_judge(chain, m)
		for k: String in m:
			if m[k] is float:
				worst[k] = minf(worst.get(k, 9.0), m[k]) if k in ["near", "tape"] else maxf(worst.get(k, 0.0), m[k])
	print("WORST  " + _line(worst))
	print("RESULT %s" % ("passed" if failed == 0 else "%d of the chains fail" % failed))
	film.free()
	quit(mini(failed, 1))


func _play(chain: Array, hero: RefCounted) -> Dictionary:
	seed(4)
	var p := Film.Stub.new()
	p.is_local = true
	p.hero = hero
	p.view = Node3D.new()
	p.add_child(p.view)
	p.view.add_child(p.head)
	p.head.position.y = hero.eye
	root.add_child(p)
	var body: Node3D = load("res://heroes/korda_body.gd").new()
	body.player = p
	p.view.add_child(body)
	body.set_rim(Color.WHITE)
	var rig: RefCounted = body.figure.hands.rig
	var ids := []
	for s: String in ["R", "L"]:
		ids.append([rig.id["hand" + s], rig.id["forearm" + s], range(1, 5).map(func(f: int) -> int: return rig.id["fingers%s%dc" % [s, f]])])
	var m := {"wrist": 0.0, "wrist free": 0.0, "elbow": 0.0, "elbow free": 0.0, "finger": 0.0, "finger free": 0.0, "speed": 0.0,
			"turn": 0.0, "turn free": 0.0, "bent": 0.0, "wrung": 0.0, "still": 0.0, "near": 9.0, "tape": 9.0, "lost": 0.0, "travel": 0.0, "when": {}}
	var was := []
	var v := []
	var fore := [Vector3.ZERO, Vector3.ZERO]
	var low := [Vector3.INF, Vector3.INF]
	var high := [-Vector3.INF, -Vector3.INF]
	var still := 0.0
	var strike := 0.0
	var spin := 0.0
	var y := 0.0
	var vy := 0.0
	var n := 0
	var time := 0.0
	var needles := 0
	for part: Array in [[1.2, {"far": chain[0][1].get("far", false), "move": chain[0][1].get("move", Vector2.ZERO)}]] + chain:
		var how: Dictionary = part[1]
		var frames := roundi(part[0] * HZ)
		for f in frames:
			var want: Vector2 = how.get("move", Vector2.ZERO)
			spin = move_toward(spin, how.get("spin", 0.0), 70.0 * DT) # as a wrist turns a mouse
			p.view.rotation.y += spin * DT
			var flat := Vector3(p.velocity.x, 0, p.velocity.z).move_toward(p.view.basis * Vector3(want.x, 0, -want.y) * 7.0, (70.0 if y <= 0.0 else 20.0) * DT)
			if how.has("jump") and f == 0:
				vy = 7.0
			vy -= 15.0 * DT
			y += vy * DT
			if y <= 0.0:
				y = 0.0
				vy = 0.0
			p.grounded = y <= 0.0
			p.velocity = Vector3(flat.x, vy, flat.z)
			p.position += flat * DT
			p.position.y = y
			body.winding = how.get("winding", false)
			if body.far != how.get("far", false):
				body.turn_to(how.get("far", false))
			strike = maxf(0.0, strike - DT)
			if how.has("needle") and f % (HZ / 6) == 0:
				body.muzzle()
				strike = 0.12
				needles += 1
			if how.has("strike") and f == 0:
				strike = how.strike
			if how.has("hits") and (f < 0.13 * HZ or f > frames - 0.08 * HZ):
				strike = maxf(strike, 0.16) # what it lets go of goes on for a while
			body.show_act(how.get("slot", -1), how.get("phase", 0), f * DT, DT)
			if n == 40: # two pictures of one moment happen, and must not leave anything broken
				body.show_act(how.get("slot", -1), how.get("phase", 0), f * DT, 0.0)
			n += 1
			time += DT
			var here := [] # wrist, elbow, four fingertips, of the right and the left, from the eyes
			var to: Transform3D = body.figure.transform
			for i in 2:
				here.append(to * rig.at[ids[i][0]])
				here.append(to * rig.at[ids[i][1]])
				for bone: int in ids[i][2]:
					rig._work_out(bone)
					here.append(to * (rig.at[bone] + rig.bent[bone] * (rig.stem[bone] as Vector3) * 0.8))
			if n < HZ: # settled first
				was = here
				v = here.map(func(_q: Vector3) -> Vector3: return Vector3.ZERO)
				for i in 2:
					fore[i] = (here[i * 6] - here[i * 6 + 1]).normalized()
				continue
			var free := strike <= 0.0
			var at := time - 1.2
			var most := 0.0
			for k in here.size():
				var now: Vector3 = (here[k] - was[k]) / DT
				var kind: String = ["wrist", "elbow", "finger", "finger", "finger", "finger"][k % 6]
				if n > HZ + 1:
					_most(m, kind + (" free" if free else ""), (now - v[k]).length(), at)
				if kind == "wrist":
					_most(m, "speed", now.length(), at)
				most = maxf(most, now.length() if kind != "elbow" else 0.0)
				v[k] = now
			was = here
			still = still + DT if most < MOVES else 0.0
			_most(m, "still", still, at)
			for i in 2:
				var wrist: Vector3 = here[i * 6]
				low[i] = low[i].min(wrist)
				high[i] = high[i].max(wrist)
				var along: Vector3 = (wrist - (here[i * 6 + 1] as Vector3)).normalized()
				_most(m, "turn" + (" free" if free else ""), rad_to_deg(along.angle_to(fore[i])) / DT, at)
				fore[i] = along
				var by: Quaternion = (rig.bent[ids[i][0]] * (rig.bent[ids[i][1]] as Quaternion).inverse()).normalized()
				var axis: Vector3 = to.basis.inverse() * along
				var roll := wrapf(2.0 * atan2(Vector3(by.x, by.y, by.z).dot(axis), by.w), -PI, PI)
				_most(m, "wrung", rad_to_deg(absf(roll)), at)
				_most(m, "bent", rad_to_deg(axis.angle_to(by * axis)), at)
				for k in 5:
					var end: Vector3 = here[i * 6 + 1 + k] if k > 0 else wrist
					for step in 4:
						var q := wrist.lerp(end, step / 3.0)
						if q.z < -0.05:
							var off := Vector2(q.x, q.y).length() / -q.z / tan(deg_to_rad(VIEW / 2.0)) / 2.0
							if off < m.near:
								m.near = off
								m.when.near = at
								m.when.who = "%s %s at %s" % [["right", "left"][i], ["wrist", "index", "middle", "ring", "little"][k], q.snappedf(0.001)]
			if body.get("own"): # and the tape between them
				var tape: PackedVector3Array = body.own.tape.at
				for q in tape:
					q = to * q
					if not q.is_finite():
						m.lost = 1.0
					if q.z < -0.05:
						var off := Vector2(q.x, q.y).length() / -q.z / tan(deg_to_rad(VIEW / 2.0)) / 2.0
						if off < m.tape:
							m.tape = off
							m.when.tape = at
	for i in 2:
		m.travel = maxf(m.travel, (high[i] - low[i]).length())
	p.free()
	return m


static func _most(m: Dictionary, what: String, how: float, at: float) -> void:
	if how > m[what]:
		m[what] = how
		m.when[what] = at


func _judge(chain: String, m: Dictionary) -> void:
	var bad: PackedStringArray = []
	for kind: String in LIMITS:
		for free in 2:
			var what := kind + (" free" if free else "")
			if m[what] > LIMITS[kind][free]:
				bad.append("%s jumps by %.2f m/s at %.2f s%s" % [kind, m[what], m.when[what], "" if free else " in a strike"])
	for free in 2:
		var what := "turn" + (" free" if free else "")
		if m[what] > SWINGS[free]:
			bad.append("forearm turns at %d degrees/s at %.2f s%s" % [m[what], m.when[what], "" if free else " in a strike"])
	if m.speed > FASTEST:
		bad.append("wrist at %.1f m/s at %.2f s" % [m.speed, m.when.speed])
	if m.bent > BENT:
		bad.append("wrist bent %d degrees at %.2f s" % [m.bent, m.when.bent])
	if m.wrung > WRUNG:
		bad.append("wrist wrung %d degrees at %.2f s" % [m.wrung, m.when.wrung])
	if m.still > STILL:
		bad.append("everything still for %.1f s until %.2f s" % [m.still, m.when.still])
	if m.near < FREE:
		bad.append("%.1f %% from the crosshair at %.2f s: %s" % [m.near * 100.0, m.when.near, m.when.who])
	if m.lost:
		bad.append("the tape is lost")
	if m.tape < FREE:
		bad.append("the tape %.1f %% from the crosshair at %.2f s" % [m.tape * 100.0, m.when.tape])
	failed += int(not bad.is_empty())
	print("  %s  %-42s %s" % ["FAIL" if bad else "ok  ", chain, "; ".join(bad)])
	if show_all:
		print("        " + _line(m))


static func _line(m: Dictionary) -> String:
	return "jumps m/s: wrist %.2f / %.2f, elbow %.2f / %.2f, finger %.2f / %.2f (strike / else); forearm %d / %d deg/s; bent %d, wrung %d; still %.2f s; travel %.2f m; crosshair %.1f %%, tape %.1f %%" % [
			m.wrist, m["wrist free"], m.elbow, m["elbow free"], m.finger, m["finger free"], m.turn, m["turn free"], m.bent, m.wrung, m.still, m.travel, m.near * 100.0, m.tape * 100.0]
