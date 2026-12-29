extends SceneTree
## Whether a hero's own hands flow: Reva and Sella, as korda_flow.gd has it for Korda. Wrist, elbow and fingertips 120
## times a second through every move and through the chains in which one move cuts another. Fails on a jump in place or
## speed, on a wrist bent or wrung further than one goes, on hands that stand entirely still, on a hand that goes
## through the other one, on fingers that are one block, and on anything over the crosshair, what is held included.
##   tests/motion/rs_flow.sh <hero> [chain;chain] [table]

const Film := preload("res://tests/motion/film.gd")
const HZ := 120
const DT := 1.0 / HZ
const W := 1
const A := 2
const R := 3

# The most a real arm does. Change of speed from one 120th to the next, metres a second: in a strike, and otherwise.
const LIMITS := {"wrist": [1.7, 0.45], "elbow": [1.2, 0.40], "finger": [3.4, 0.95]}
const FASTEST := 11.0 # metres a second, of a wrist
const SWINGS := [1500.0, 800.0] # degrees a second a forearm turns: in a strike, and otherwise
const BENT := 75.0
const WRUNG := 80.0
const STILL := 0.4 # seconds
const MOVES := 0.0025 # metres a second: slower than this is still
const FREE := 0.06 # of the height of the screen round the crosshair
const APART := 0.022 # metres between the middles of any two fingers or arms of different hands
const ALIKE := 0.9 # of the time: fingers all bent alike are one block
const VIEW := 80.0 # degrees: what the hands are squeezed to, ui/apply.gd

var failed := 0
var show_all := false


func _initialize() -> void:
	_run()


func _chains(key: String) -> Dictionary:
	var kit: GDScript = load("res://abilities/kit.gd")
	return _reva(kit) if key == "reva" else _sella(kit)


static func _with(list: Array, more: Dictionary) -> Array:
	return list.map(func(q: Array) -> Array: return [q[0], q[1].merged(more)])


static func _reva(kit: GDScript) -> Dictionary:
	var on := {"move": Vector2(0, 1)}
	var gap := [[0.8, {}]]
	var throws := [[0.12, {"slot": kit.WEAPON, "phase": W, "strike": 0.3}], [1.1, {"out": true}]]
	var caught := [[0.7, {"strike": 0.12}]]
	var dash := [[0.22, {"dashing": true, "strike": 0.55}]]
	var bump := [[0.10, {"dashing": true, "strike": 0.3}], [0.6, {"bumped": true, "strike": 0.35}]]
	var rush := [[1.6, {"rushing": true, "strike": 0.45}]]
	var fade := [[0.5, {"slot": kit.ULTIMATE, "phase": W}]]
	return {
		"rest": [[13.5, {}]],
		"waiting": [[0.12, {"slot": kit.WEAPON, "phase": W, "strike": 0.3}], [6.0, {"out": true}]] + caught,
		"throw and catch": throws + caught,
		"three throws at once": throws + [[0.05, {"strike": 0.2}]] + throws + [[0.05, {"strike": 0.2}]] + throws + caught,
		"dash": dash + gap,
		"dash at a run": _with([[0.6, {}]] + dash + gap, on) + gap,
		"bump": bump + gap,
		"rush": rush + gap,
		"unseen": fade + [[2.0, {}]],
		"unseen cut short": [[0.3, {"slot": kit.ULTIMATE, "phase": W}]] + gap,
		"throw into a dash": [[0.12, {"slot": kit.WEAPON, "phase": W, "strike": 0.3}], [0.1, {"out": true, "strike": 0.2}], [0.22, {"out": true, "dashing": true, "strike": 0.55}], [0.6, {"out": true}]] + caught,
		"dash into a throw": dash + throws + caught,
		"rush in the catch": throws + [[0.1, {"strike": 0.2}]] + rush + gap,
		"throw in the rush, at a run": _with([[0.7, {"rushing": true, "strike": 0.45}], [0.12, {"rushing": true, "slot": kit.WEAPON, "phase": W, "strike": 0.3}], [1.1, {"rushing": true, "out": true}], [0.8, {"rushing": true, "strike": 0.12}]], on) + gap,
		"thrown in the air": [[0.35, {"jump": true}], [0.12, {"slot": kit.WEAPON, "phase": W, "strike": 0.3}], [1.1, {"out": true}]] + caught,
		"running, turning, stopping": [[0.6, on], [0.5, {"move": Vector2(0, 1), "spin": 4.0}], [0.5, {"move": Vector2(1, 0), "spin": -5.0}]] + gap,
	}


static func _sella(kit: GDScript) -> Dictionary:
	var on := {"move": Vector2(0, 1)}
	var gap := [[0.9, {}]]
	var winds := [0.133, {"slot": kit.WEAPON, "phase": W, "strike": 0.32}]
	var toss := [winds, [0.567, {}]]
	var harvest := [[0.05, {"slot": kit.ALT, "phase": R, "strike": 0.65}], [0.95, {}]]
	var sling := [[0.7, {"slot": kit.ONE, "phase": W, "strike": 0.5}], [0.25, {"slot": kit.ONE, "phase": R, "strike": 0.5}], [0.6, {}]]
	var opens := [[1.0, {"slot": kit.ULTIMATE, "phase": W, "strike": 0.3}]]
	var hangs := [[3.0, {"floating": true, "fly": true, "strike": 0.2}], [0.6, {"strike": 0.2}]]
	var steers := [[1.0, {"floating": true, "fly": true, "strike": 0.2, "move": Vector2(1, 0)}], [1.0, {"floating": true, "fly": true, "move": Vector2(-1, 0)}], [0.8, {"floating": true, "fly": true}], [0.8, {"strike": 0.2}]]
	return {
		"rest": [[13.5, {}]],
		"one seed": toss + gap,
		"four seeds at once": toss + toss + toss + toss + gap,
		"filling her bag": [[1.4, {"filling": true}]] + gap,
		"the sixth seed, then filling": toss + [[1.4, {"filling": true}]] + toss + gap,
		"harvest": harvest + gap,
		"sling": sling + gap,
		"sling called off": [[0.45, {"slot": kit.ONE, "phase": W, "strike": 0.2}]] + gap,
		"seed head": opens + hangs + gap,
		"seed head, steering": opens + steers + gap,
		"seed head cut short": [[0.5, {"slot": kit.ULTIMATE, "phase": W}]] + gap,
		"harvest out of a throw": [winds, [0.1, {}]] + harvest + gap,
		"a throw out of the harvest": [[0.05, {"slot": kit.ALT, "phase": R, "strike": 0.35}], [0.3, {}]] + toss + gap,
		"sling out of a throw": [winds, [0.17, {}]] + sling + gap,
		"a throw into the filling": [[0.7, {"filling": true}]] + toss + gap,
		"seeds at a run": _with([[0.6, {}]] + toss + toss + gap, on),
		"thrown in the air": [[0.35, {"jump": true}]] + toss + gap,
		"running, turning, stopping": [[0.6, on], [0.5, {"move": Vector2(0, 1), "spin": 4.0}], [0.5, {"move": Vector2(1, 0), "spin": -5.0}]] + gap,
	}


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	show_all = "table" in args
	var key := args[0]
	var only: PackedStringArray = []
	var parts := [0, 1] # which of how many: korda_flow.sh runs them side by side
	var count := -1
	for a in args.slice(1):
		if a.begins_with("part="):
			parts = [a.substr(5).get_slice("/", 0).to_int(), a.get_slice("/", 1).to_int()]
		elif a != "table":
			only = a.split(";")
	var film := Film.new()
	var hero: RefCounted = load("res://heroes/%s.gd" % key).make()
	hero.ready(0)
	var chains := _chains(key)
	var worst := {}
	for chain: String in chains:
		count += 1
		if only and not only.has(chain) or count % parts[1] != parts[0]:
			continue
		var m := _play(chains[chain], hero, key)
		_judge(chain, m)
		for k: String in m:
			if m[k] is float:
				worst[k] = minf(worst.get(k, 9.0), m[k]) if k in ["near", "held", "apart"] else maxf(worst.get(k, 0.0), m[k])
	if worst:
		print("WORST  " + _line(worst))
	print("RESULT %s" % ("passed" if failed == 0 else "%d of the chains fail" % failed))
	film.free()
	quit(mini(failed, 1))


func _play(chain: Array, hero: RefCounted, key: String) -> Dictionary:
	seed(4)
	var p := Film.Stub.new()
	p.is_local = true
	p.hero = hero
	p.view = Node3D.new()
	p.add_child(p.view)
	p.view.add_child(p.head)
	p.head.position.y = hero.eye
	root.add_child(p)
	var body: Node3D = load("res://heroes/%s_body.gd" % key).new()
	body.player = p
	p.view.add_child(body)
	body.set_rim(Color.WHITE)
	var rig: RefCounted = body.figure.hands.rig
	var ids := []
	for s: String in ["R", "L"]:
		var ends := range(1, 5).map(func(f: int) -> int: return rig.id.get("fingers%s%dc" % [s, f], rig.id["tips" + s])) # all fingers at once, before they had joints
		ids.append([rig.id["hand" + s], rig.id["forearm" + s], ends])
	var m := {"wrist": 0.0, "wrist free": 0.0, "elbow": 0.0, "elbow free": 0.0, "finger": 0.0, "finger free": 0.0, "speed": 0.0,
			"turn": 0.0, "turn free": 0.0, "bent": 0.0, "wrung": 0.0, "still": 0.0, "near": 9.0, "held": 9.0, "apart": 9.0, "block": 0.0, "travel": 0.0, "when": {}}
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
	var alike := 0
	var asked := 0
	for part: Array in [[1.2, {"move": chain[0][1].get("move", Vector2.ZERO)}]] + chain:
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
			for state: String in ["out", "dashing", "rushing", "floating", "filling"]:
				if state in body:
					body.set(state, how.get(state, false))
			if "home" in body: # what is away is back as this part ends
				body.home = (frames - f) * DT if how.get("out", false) else 9.0
			strike = maxf(0.0, strike - DT)
			if how.has("strike") and f == 0:
				strike = maxf(strike, how.strike + part[0] if how.has("slot") else how.strike)
			if how.has("out") and f > frames - 0.28 * HZ:
				strike = maxf(strike, 0.1)
			if how.has("bumped") and f == 0:
				body.bump()
			if how.get("held", false) or how.has("fly"):
				p.grounded = false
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
			var near := _apart(here)
			if near < m.apart:
				m.apart = near
				m.when.apart = at
			for q: Vector3 in _held(body, key):
				q = p.head.global_transform.affine_inverse() * q
				if q.z < -0.05:
					var off := Vector2(q.x, q.y).length() / -q.z / tan(deg_to_rad(VIEW / 2.0)) / 2.0
					if off < m.held:
						m.held = off
						m.when.held = at
			asked += 1
			alike += int(_one_block(rig, ids))
	m.block = float(alike) / maxf(1, asked)
	for i in 2:
		m.travel = maxf(m.travel, (high[i] - low[i]).length())
	p.free()
	return m


## The least distance between the two arms: wrist to elbow and wrist to each fingertip.
static func _apart(here: Array) -> float:
	var least := 9.0
	for a in 5:
		for b in 5:
			var ends_a: Vector3 = here[1 + a]
			var ends_b: Vector3 = here[7 + b]
			var two := Geometry3D.get_closest_points_between_segments(here[0], ends_a, here[6], ends_b)
			least = minf(least, two[0].distance_to(two[1]))
	return least


## What is in the hands, as points in the world.
static func _held(body: Node3D, key: String) -> Array:
	var out := []
	if key == "reva" and body.held.visible:
		var corners := [Vector3(-0.47, 0, 0.29), Vector3(0, 0, -0.16), Vector3(0.47, 0, 0.29)]
		for k in 9:
			out.append(body.held.global_transform * ((corners[0] as Vector3).lerp(corners[1], k / 4.0) if k < 5 else (corners[1] as Vector3).lerp(corners[2], (k - 4) / 4.0)))
	if key == "sella":
		var seed_: Node3D = body.get("held") if "held" in body else body.get("_pod")
		if seed_ and seed_.visible:
			for way: Vector3 in [Vector3.ZERO, Vector3.UP, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD]:
				out.append(seed_.global_transform * (Vector3(0, 0.15, 0) + way * 0.15))
	return out


## All four fingers of both hands bent just as much as each other.
static func _one_block(rig: RefCounted, ids: Array) -> bool:
	for i in 2:
		var first: Quaternion = rig.turn[ids[i][2][0]]
		for bone: int in ids[i][2]:
			if absf(first.get_angle() - (rig.turn[bone] as Quaternion).get_angle()) > 0.03:
				return false
	return true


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
	if m.held < FREE:
		bad.append("what is held %.1f %% from the crosshair at %.2f s" % [m.held * 100.0, m.when.held])
	if m.apart < APART:
		bad.append("the hands meet, %.1f cm at %.2f s" % [m.apart * 100.0, m.when.apart])
	if m.block > ALIKE:
		bad.append("the fingers are one block")
	failed += int(not bad.is_empty())
	print("  %s  %-42s %s" % ["FAIL" if bad else "ok  ", chain, "; ".join(bad)])
	if show_all:
		print("        " + _line(m))


static func _line(m: Dictionary) -> String:
	return "jumps m/s: wrist %.2f / %.2f, elbow %.2f / %.2f, finger %.2f / %.2f (strike / else); forearm %d / %d deg/s; bent %d, wrung %d; still %.2f s; travel %.2f m; crosshair %.1f %%, held %.1f %%; apart %.1f cm" % [
			m.wrist, m["wrist free"], m.elbow, m["elbow free"], m.finger, m["finger free"], m.turn, m["turn free"], m.bent, m.wrung, m.still, m.travel, m.near * 100.0, m.held * 100.0, m.apart * 100.0]
