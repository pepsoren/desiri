extends SceneTree
## Whether a hero's own arms flow, in the way of korda_flow.gd: wrist, elbow and fingertips 120 times a second through
## every move and through moves that cut each other. Fails on a jump in place or speed, on a wrist bent or wrung further
## than one goes, on arms that stand stiff in the middle of a move, on the open end of a sleeve or an arm that is gone
## or there from one picture to the next in full sight, and on anything over the crosshair.
##   tests/motion/own_flow.sh <hero> [chain;chain] [table]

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
const STIFF := [0.45, 0.035] # seconds in a move without either wrist going this fast, metres a second
const FREE := 0.06 # of the height of the screen round the crosshair
const VIEW := 80.0 # degrees: what the hands are squeezed to, ui/apply.gd
const WIDE := 16.0 / 9.0
const NEAR := 0.05
const LEAD := 1.2

var failed := 0
var watch := Vector2.ZERO
var sinks := false ## arms that rest out of sight between two blows do not stand stiff there
var show_all := false
var Kit: GDScript


func _initialize() -> void:
	_run()


## The parts of an ability as they come in a match. `more`: what holds through all of it.
func _act(hero: RefCounted, slot: int, more := {}, cut := 9.0) -> Array:
	var a: RefCounted = hero.abilities[slot]
	var out := []
	if not a:
		return out
	var left := cut
	for part: Array in [[W, a.windup], [A, a.active], [R, a.recover]]:
		if part[1] > 0 and not (part[0] == A and a.free_hands) and left > 0.0:
			var seconds := minf(minf(part[1] / 60.0, 4.0), left)
			left -= seconds
			var how := {"slot": slot, "phase": part[0]}
			if part[0] == W:
				how["hits"] = true
			elif part[0] == A or not a.active:
				how["strike"] = 0.14
			out.append([seconds, how.merged(more)])
	return out


static func _with(list: Array, more: Dictionary) -> Array:
	return list.map(func(q: Array) -> Array: return [q[0], q[1].merged(more)])


func _chains(hero: RefCounted) -> Dictionary:
	var gap := [[0.9, {}]]
	var on := {"move": Vector2(0, 1)}
	var one := _act(hero, Kit.ONE)
	var two := _act(hero, Kit.TWO)
	var ult := _act(hero, Kit.ULTIMATE)
	var out := {
		"rest": [[13.5, {}]],
		"running, turning, stopping": [[0.6, on], [0.5, on.merged({"spin": 4.0})], [0.5, {"move": Vector2(1, 0), "spin": -5.0}]] + gap,
		"landing": [[0.05, {"jump": true}], [1.3, {}]] + gap,
		"one": one + gap + gap,
		"one at a run": _with([[0.5, {}]] + one + gap, on),
		"one, broken off": _act(hero, Kit.ONE, {}, (hero.abilities[Kit.ONE].windup if hero.abilities[Kit.ONE] else 0) / 120.0) + gap,
	}
	match hero.key:
		"ines":
			var shot := [[0.75, {"shoot": true, "strike": 0.12}]]
			var reload := [[1.8, {"reload": true}]]
			var fly := [[0.7, {"fly": Vector3(0, 4, -17)}]]
			out.merge({
				"shots": shot + shot + gap,
				"reload": reload + gap,
				"reload at a run": _with([[0.5, {}]] + reload + gap, on),
				"reel": two + fly + gap + gap,
				"reel, then reload": two + fly + reload + gap,
				"recall in the middle of a reload": [[0.6, {"reload": true}]] + one + reload + gap,
				"recall, shot, reload": one + shot + reload + gap,
				"reel, then recall": two + fly + one + gap,
				"reload broken off": [[0.8, {"reload": true}]] + gap,
			})
		"moda":
			var guns := [[1.4, {"shown": 3, "shoot": true}]]
			var alt := _act(hero, Kit.ALT)
			out.merge({
				"minigun": [[0.6, {"shown": 1}]] + guns + gap,
				"shotgun": alt + gap,
				"war cry": ult + gap + gap,
				"war cry at a run": _with([[0.5, {}]] + ult + gap, on),
				"wall, then war cry": one + [[0.1, {}]] + ult + gap,
				"war cry, then wall": ult + one + gap + gap,
				"wall, then shotgun": one + alt + gap,
			})
		"lejen":
			var shot := [[0.55, {"shoot": true, "strike": 0.12}]]
			var reload := [[1.4, {"reload": true}]]
			var burst := [[8.0 / 60.0, {"slot": Kit.ALT, "phase": W, "hits": true, "strike": 0.16}]]
			for i in 6:
				burst.append([10.0 / 60.0, {"slot": Kit.ALT, "phase": A, "shoot": true, "strike": 0.17}])
			var walk := {"shown": 1, "move": Vector2(0, 0.55)}
			var draw := [[0.6, {"slot": Kit.ULTIMATE, "phase": W, "hits": true}]]
			var three := [[0.55, {"shown": 2, "shoot": true, "strike": 0.12}]]
			out.erase("one, broken off")
			out.merge({
				"shots": shot + shot + gap,
				"reload": reload + gap,
				"reload at a run": _with([[0.5, {}]] + reload + gap, on),
				"reload broken off": [[0.8, {"reload": true}]] + gap,
				"emptied": burst + gap,
				"emptied, then reload": burst + reload + gap,
				"reload, then emptied": [[0.9, {"reload": true}]] + burst + gap,
				"the walk": [[0.4, {}], [2.0, walk]] + gap,
				"emptied in the walk": [[0.8, walk]] + _with(burst, walk) + [[0.6, walk]] + gap,
				"all hands": draw + three + three + three + gap,
				"all hands in the walk": [[0.8, walk]] + _with(draw, walk) + [[0.55, walk.merged({"shown": 3, "shoot": true, "strike": 0.12}, true)], [0.55, walk.merged({"shown": 3, "shoot": true, "strike": 0.12}, true)]] + gap,
				"reload, then all hands": [[0.7, {"reload": true}]] + draw + three + gap,
				"all hands broken off": [[0.3, {"slot": Kit.ULTIMATE, "phase": W, "hits": true}]] + gap,
				"emptied, then all hands": burst + draw + three + gap,
			})
		"mender": # Pinto goes with the left one
			var spit := _act(hero, Kit.WEAPON)
			var throw := _act(hero, Kit.ALT)
			var trip := ult.filter(func(q: Array) -> bool: return q[1].phase == W) + [[1.6, {"away": true}]]
			out.merge({
				"spits": spit + spit + spit + gap,
				"spits at a run": _with([[0.5, {}]] + spit + spit + gap, on),
				"quill": throw + gap + gap,
				"spit, then quill": spit + throw + gap,
				"quill, then spit": throw + spit + gap + gap,
				"fetch": trip + gap + gap,
				"quill, then fetch": throw + trip + gap,
				"fetch at a run": _with([[0.5, {}]] + trip + gap, on),
			})
		"koshen", "sunday", "merjensy", "morra", "azza":
			out.merge({"two": two + gap + gap, "ultimate": ult + gap + gap, "one, then two": one + two + gap, "two, then one": two + one + gap})
			if hero.abilities[Kit.WEAPON]:
				var blow := _act(hero, Kit.WEAPON)
				var blows := []
				for i in (6 if hero.abilities[Kit.WEAPON].active < 20 else 2):
					blows += blow
				out.merge({"weapon": blows + gap, "weapon at a run": _with([[0.4, {}]] + blows + gap, on), "weapon, then one": blow + one + gap, "one, then weapon": one + blow + gap})
			if hero.abilities[Kit.ALT] and not hero.abilities[Kit.ALT].passive:
				out.merge({"alt": _act(hero, Kit.ALT) + gap})
	return out


func _run() -> void:
	await process_frame
	Kit = load("res://abilities/kit.gd")
	var args := OS.get_cmdline_user_args()
	show_all = "table" in args
	var key := args[0]
	var only: PackedStringArray = []
	var parts := [0, 1] # which of how many: own_flow.sh runs them side by side
	var count := -1
	var played := 0
	for a in args.slice(1):
		if a.begins_with("part="):
			parts = [a.substr(5).get_slice("/", 0).to_int(), a.get_slice("/", 1).to_int()]
		elif a.begins_with("watch="): # seconds from-to: where the joints are in every picture
			watch = Vector2(a.substr(6).get_slice("-", 0).to_float(), a.get_slice("-", 1).to_float())
		elif a != "table" and a != "folded": # that: bali_own_flow.gd
			only = a.split(";")
	var film := Film.new()
	var hero: RefCounted = load("res://heroes/%s.gd" % key).make()
	hero.ready(0)
	var chains := _chains(hero)
	for chain: String in chains:
		count += 1
		if only and not only.has(chain) or count % parts[1] != parts[0]:
			continue
		played += 1
		_judge(chain, _play(chains[chain], hero))
	failed += int(played == 0) # a chain nobody knows is not one that passed
	print("RESULT %s" % ("passed" if failed == 0 else "%d of the chains fail" % failed))
	film.free()
	quit(mini(failed, 1))


## Where an arm of the model ends: the points furthest up it, and the bone they go with.
func _ends(figure: Node3D, rig: RefCounted) -> Array:
	var out := [[], []]
	for i in 2:
		var bone: int = rig.id["upperarm" + "RL"[i]]
		var way: Vector3 = (rig.home[bone] - rig.home[rig.id["forearm" + "RL"[i]]]).normalized()
		var most := -INF
		var all := []
		for mi: MeshInstance3D in figure.skeleton.find_children("*", "MeshInstance3D", true, false):
			if not mi.skin or not mi.mesh:
				continue
			for s in mi.mesh.get_surface_count():
				for v: Vector3 in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
					if signf(v.x) == (1.0 if i == 0 else -1.0):
						var far := (v - (rig.home[bone] as Vector3)).dot(way)
						all.append([far, v])
						most = maxf(most, far)
		for q: Array in all:
			if q[0] > most - 0.02:
				out[i].append((q[1] as Vector3) - (rig.home[bone] as Vector3))
	return out


static func _in_sight(q: Vector3, room := 1.0) -> bool:
	if q.z > -NEAR:
		return false
	var t := tan(deg_to_rad(VIEW / 2.0)) * -q.z * room
	return absf(q.y) < t and absf(q.x) < t * WIDE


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
	var body: Node3D = load("res://heroes/%s_body.gd" % hero.key).new()
	body.player = p
	p.view.add_child(body)
	body.set_rim(Color.WHITE)
	var rig: RefCounted = body.figure.hands.rig
	var sk: Skeleton3D = body.figure.skeleton
	var ids := []
	var jointed: bool = rig.id.has("fingersR1c")
	for s: String in ["R", "L"]:
		var tips := range(1, 5).map(func(f: int) -> int: return rig.id["fingers%s%dc" % [s, f]]) if jointed else [rig.id["tips" + s], rig.id["thumb" + s]]
		ids.append([rig.id["hand" + s], rig.id["forearm" + s], rig.id["upperarm" + s], tips])
	var ends := _ends(body.figure, rig)
	var per: int = 2 + ids[0][3].size()
	var m := {"wrist": 0.0, "wrist free": 0.0, "elbow": 0.0, "elbow free": 0.0, "finger": 0.0, "finger free": 0.0, "speed": 0.0,
			"turn": 0.0, "turn free": 0.0, "bent": 0.0, "wrung": 0.0, "stiff": 0.0, "near": 9.0, "end": 0.0, "gone": 0.0, "travel": 0.0, "when": {}}
	var was := []
	var v := []
	var fore := [Vector3.ZERO, Vector3.ZERO]
	var low := [Vector3.INF, Vector3.INF]
	var high := [-Vector3.INF, -Vector3.INF]
	var there := [true, true]
	var stiff := 0.0
	var strike := 0.0
	var spin := 0.0
	var y := 0.0
	var vy := 0.0
	var n := 0
	var time := 0.0
	for part: Array in [[LEAD, {"move": chain[0][1].get("move", Vector2.ZERO)}]] + chain:
		var how: Dictionary = part[1]
		var frames := roundi(part[0] * HZ)
		for f in frames:
			var want: Vector2 = how.get("move", Vector2.ZERO)
			spin = move_toward(spin, how.get("spin", 0.0), 70.0 * DT) # as a wrist turns a mouse
			p.view.rotation.y += spin * DT
			var flat := Vector3(p.velocity.x, 0, p.velocity.z).move_toward(p.view.basis * Vector3(want.x, 0, -want.y) * 7.0, (70.0 if y <= 0.0 else 20.0) * DT)
			if how.has("fly"):
				flat = flat.move_toward(p.view.basis * Vector3(how.fly.x, 0, how.fly.z), 60.0 * DT)
				vy = how.fly.y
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
			var slot: int = how.get("slot", -1)
			var phase: int = how.get("phase", 0)
			p.kit.now = (slot + 1) | phase << 3 if slot >= 0 else 0
			if hero.key == "lejen":
				p.kit.what = how.get("shown", 0)
				p.track.shown = p.kit.what
			p.reloading = how.has("reload")
			strike = maxf(0.0, strike - DT)
			if how.has("shoot") and f == 0:
				p.shot.emit(p.head.global_position, p.head.global_position - p.head.global_basis.z * 20.0)
			if how.has("strike") and f == 0:
				strike = maxf(strike, how.strike)
			if how.has("hits") and (f < 0.13 * HZ or f > frames - 0.10 * HZ):
				strike = maxf(strike, 0.10) # what it lets go of goes on for a while
			for dt: float in ([DT, 0.0] if n == 40 else [DT]): # two pictures of one moment happen, and must not leave anything broken
				if hero.key == "koshen":
					body.show_act(slot, phase, f * DT, dt, false)
				elif hero.key == "moda":
					body.show_act(slot, phase, f * DT, dt, how.get("shown", 0))
				else:
					body.show_act(slot, phase, f * DT, dt)
			n += 1
			time += DT
			var at := time - LEAD
			var here := [] # wrist, elbow, fingertips, of the right and the left, from the eyes
			var to: Transform3D = body.figure.transform
			var seen := [true, true]
			for i in 2:
				seen[i] = sk.get_bone_pose_scale(ids[i][2]).x > 0.5 and body.figure.visible
				here.append(to * rig.at[ids[i][0]])
				here.append(to * rig.at[ids[i][1]])
				for bone: int in ids[i][3]:
					rig._work_out(bone)
					here.append(to * (rig.at[bone] + rig.bent[bone] * (rig.stem[bone] as Vector3) * 0.8))
			var arm_shown := func(i: int) -> bool: return range(per).any(func(k: int) -> bool: return _in_sight(here[i * per + k], 0.97)) # and not only a fingertip at the edge
			if n < HZ: # settled first
				was = here
				there = seen
				v = here.map(func(_q: Vector3) -> Vector3: return Vector3.ZERO)
				for i in 2:
					fore[i] = (here[i * per] - here[i * per + 1]).normalized()
				continue
			var free := strike <= 0.0
			var most := 0.0
			for i in 2:
				if seen[i] != there[i] and arm_shown.call(i):
					_most(m, "gone", 1.0, at)
				there[i] = seen[i]
				var wrist: Vector3 = here[i * per]
				var fresh: Vector3 = (wrist - (here[i * per + 1] as Vector3)).normalized()
				var turned := rad_to_deg(fresh.angle_to(fore[i])) / DT
				fore[i] = fresh
				for k in per:
					var q := i * per + k
					var now: Vector3 = (here[q] - was[q]) / DT
					var jump := (now - (v[q] as Vector3)).length()
					v[q] = now
					if not seen[i] or not arm_shown.call(i):
						continue
					var kind: String = ["wrist", "elbow", "finger"][mini(k, 2)]
					if n > HZ + 1:
						_most(m, kind + (" free" if free else ""), jump, at)
					if kind == "wrist":
						_most(m, "speed", now.length(), at)
						most = maxf(most, now.length())
				if not seen[i] or not arm_shown.call(i):
					continue
				low[i] = low[i].min(wrist)
				high[i] = high[i].max(wrist)
				_most(m, "turn" + (" free" if free else ""), turned, at)
				var by: Quaternion = (rig.bent[ids[i][0]] * (rig.bent[ids[i][1]] as Quaternion).inverse()).normalized()
				var axis: Vector3 = to.basis.orthonormalized().inverse() * fresh
				var roll := wrapf(2.0 * atan2(Vector3(by.x, by.y, by.z).dot(axis), by.w), -PI, PI)
				_most(m, "wrung", rad_to_deg(absf(roll)), at)
				if _in_sight(wrist): # an elbow may be there without it
					_most(m, "bent", rad_to_deg(axis.angle_to(by * axis)), at)
				var root: int = ids[i][2]
				for e: Vector3 in ends[i]:
					if _in_sight(to * (rig.at[root] + rig.bent[root] * e)):
						_most(m, "end", 1.0, at)
						m.when["end for"] = m.when.get("end for", 0.0) + DT
						break
				for k in per:
					if k == 1:
						continue
					for step in 4:
						var q := wrist.lerp(here[i * per + k], step / 3.0)
						if q.z < -NEAR:
							var off := Vector2(q.x, q.y).length() / -q.z / tan(deg_to_rad(VIEW / 2.0)) / 2.0
							if off < m.near:
								m.near = off
								m.when.near = at
			if watch.y > watch.x and at >= watch.x and at <= watch.y:
				var line := "%.3f" % at
				for i in 2:
					if body.figure.hands.get("haft"):
						line += "  bent %d lies %.2f" % [rad_to_deg(body.figure.hands.haft.bends[i]), body.figure.hands.haft.lies[i]]
					line += "  | %s wrist %s elbow %s shoulder %s" % ["RL"[i], (here[i * per] as Vector3).snapped(Vector3.ONE * 0.001), (here[i * per + 1] as Vector3).snapped(Vector3.ONE * 0.001), (to * rig.at[ids[i][2]]).snapped(Vector3.ONE * 0.001)]
				print(line)
			was = here
			stiff = stiff + DT if (not sinks or arm_shown.call(0) or arm_shown.call(1)) and slot >= 0 and phase != 0 and most < STIFF[1] else 0.0
			_most(m, "stiff", stiff, at)
	for i in 2:
		if low[i] != Vector3.INF:
			m.travel = maxf(m.travel, (high[i] - low[i]).length())
	p.free()
	return m


static func _most(m: Dictionary, what: String, how: float, at: float) -> void:
	if how > m[what]:
		m[what] = how
		m.when[what] = at


## How much more than LIMITS a chain is let: only for heroes who are tried with worse than the others are.
func _leeway(_chain: String) -> float:
	return 1.0


## What one hero alone is asked.
func _also(_m: Dictionary) -> PackedStringArray:
	return []


func _judge(chain: String, m: Dictionary) -> void:
	var bad: PackedStringArray = []
	for kind: String in LIMITS:
		for free in 2:
			var what := kind + (" free" if free else "")
			if m[what] > LIMITS[kind][free] * _leeway(chain):
				bad.append("%s jumps by %.2f m/s at %.2f s%s" % [kind, m[what], m.when[what], "" if free else " in a strike"])
	for free in 2:
		var what := "turn" + (" free" if free else "")
		if m[what] > SWINGS[free] * _leeway(chain):
			bad.append("forearm turns at %d degrees/s at %.2f s%s" % [m[what], m.when[what], "" if free else " in a strike"])
	if m.speed > FASTEST:
		bad.append("wrist at %.1f m/s at %.2f s" % [m.speed, m.when.speed])
	if m.bent > BENT:
		bad.append("wrist bent %d degrees at %.2f s" % [m.bent, m.when.bent])
	if m.wrung > WRUNG:
		bad.append("wrist wrung %d degrees at %.2f s" % [m.wrung, m.when.wrung])
	if m.stiff > STIFF[0]:
		bad.append("stands stiff for %.1f s until %.2f s" % [m.stiff, m.when.stiff])
	if m.end > 0.0:
		bad.append("the arm's open end in sight for %.2f s, from %.2f s" % [m.when["end for"], m.when.end])
	if m.gone > 0.0:
		bad.append("an arm in sight comes or goes at once at %.2f s" % m.when.gone)
	if m.near < FREE:
		bad.append("%.1f %% from the crosshair at %.2f s" % [m.near * 100.0, m.when.near])
	bad.append_array(_also(m))
	failed += int(not bad.is_empty())
	print("  %s  %-34s %s" % ["FAIL" if bad else "ok  ", chain, "; ".join(bad)])
	if show_all:
		print("        jumps m/s: wrist %.2f / %.2f, elbow %.2f / %.2f, finger %.2f / %.2f (strike / else); forearm %d / %d deg/s; bent %d, wrung %d; stiff %.2f s; travel %.2f m; crosshair %.1f %%" % [
			m.wrist, m["wrist free"], m.elbow, m["elbow free"], m.finger, m["finger free"], m.turn, m["turn free"], m.bent, m.wrung, m.stiff, m.travel, m.near * 100.0])
