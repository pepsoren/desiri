extends SceneTree
## Works out where Bali's own shoulders and elbows are while he moves (heroes/bali_own_elbows.gd), so that no wrist and no
## forearm has to do more than one does, the shaft lies in the palm the way the fingers close, and neither the open end of
## an arm nor an elbow is before his eyes. Once more after the places in heroes/bali_own.gd have changed:
##   tests/motion/bali_own_elbows.sh

const Wrist := preload("res://tests/motion/bali_wrist.gd")
const STEP := 1.0 / 30.0
const WAYS := 420
const UPPERS := [Vector3(0, -1, 0), Vector3(0, -0.8, 0.6), Vector3(0.1, 0, 1), Vector3(0.6, -0.7, 0.4), Vector3(0.8, 0, 0.6), Vector3(0.6, -0.8, 0), Vector3(0.2, 0.4, 0.9)]
const BEST := 70 # how many of all ways are looked at from one moment to the next
const TALL := 0.839 # what the eyes see at one metre, up and down
const BROAD := TALL * 16.0 / 9.0
const LONGS := {"thrust": 0.84, "leap": 0.40, "leap_hit": 0.48, "leap_land": 0.44, "plant": 0.25, "throw": 0.45, "thrown": 0.44, # these two are one
	 "right": 0.50, "left": 0.50, "kick": 0.54, "jumpkick": 0.33, "jumpkick_ends": 0.44, "grip": 0.46, "cord": 0.66}
const AFTER := {"leap_hit": "leap", "leap_land": "leap", "jumpkick_ends": "jumpkick"}
const FROM := {"right": "bare", "left": "bare", "kick": "bare", "jumpkick": "bare", "grip": "bare", "cord": "bare"}
const TO := {"right": "bare", "left": "bare", "kick": "bare", "jumpkick_ends": "bare"}

var own: Node3D
var arms: RefCounted
var Own: GDScript
## how the right arm comes to the shaft as he stands, chosen by eye: up out of the lower right corner. The moves start from it
const STANDS_SO := [Vector3(0.296, -0.063, 0.125), Vector3(0.160, -0.202, -0.083)]

## and how he has it when he reaches out with it: the elbow under the shaft and just out of the picture, the shoulder right behind it
const REACHES := [Vector3(0.165, -0.110, -0.050), Vector3(0.107, -0.225, -0.310)]
const STRAIGHT := ["thrust", "leap", "leap_hit", "leap_land"] # the right arm only goes to and fro between the two

var behind := Vector3.INF # from the right hand to its elbow, as he stands
var ends := {} # stand or move -> how each arm is there at last


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	Own = load("res://heroes/bali_own.gd")
	var hero: RefCounted = load("res://heroes/bali.gd").make()
	hero.ready(0)
	var world := Node3D.new()
	root.add_child(world)
	var b: RefCounted = load("res://tests/motion/bali_own_puppet.gd").new(world, hero)
	own = b.body
	arms = own.arms
	b.step()
	arms.moved = Transform3D()
	arms.going = 0.0
	arms._fresh = false
	var args := OS.get_cmdline_user_args() # which arm, where to write, and which moves if not all
	var i := args[0].to_int()
	var only := args.slice(2)
	var Was: GDScript = load("res://heroes/bali_own_elbows.gd")
	var stands := {}
	var moves := {}
	for s: String in ["rest", "run", "bare", "bare_run"]:
		var p: PackedVector3Array = own._stands[s]
		if only and not s in only and Was.STANDS.has(s):
			_lay(p)
			ends[s] = _try(i, p[Own.SR + i], p[Own.ER + i])
			if s == "rest" and i == 0:
				behind = ends[s].elbow - ends[s].hand
			continue
		var row := _way([p], i, null, null)
		if s == "rest" and i == 0:
			_lay(p)
			row = [_try(i, STANDS_SO[0], STANDS_SO[1])]
			behind = row[0].elbow - row[0].hand
		ends[s] = row[0]
		stands[s] = {Own.ER + i: _list(row[0].pole), Own.SR + i: _list(row[0].root)}
		print("%-14s %s  %s" % [s, "RL"[i], _tell(row)])
	for m: String in LONGS:
		if m == "thrown":
			continue
		var poses := []
		var times := []
		var long: float = LONGS[m] + (LONGS.thrown if m == "throw" else 0.0)
		var n := ceili(long / STEP)
		for k in n + 1:
			var t := minf(k * STEP, long)
			var p: PackedVector3Array = (own._stands["bare" if TO.has(m) or FROM.has(m) and (m != "cord" or t < 0.35) and m != "grip" else "rest"] as PackedVector3Array).duplicate()
			if m == "throw" and t > Own.THROWS:
				p = (own._stands.bare as PackedVector3Array).duplicate()
				own._in_move(p, "thrown", t - Own.THROWS)
			else:
				own._in_move(p, m, t)
			times.append(t)
			poses.append(p)
		if only and not m in only and Was.AT.has(m):
			var last: PackedVector3Array = poses[-1]
			_lay(last)
			ends[m] = _try(i, last[Own.SR + i], last[Own.ER + i])
			continue
		var from: Dictionary = ends[AFTER[m]] if AFTER.has(m) else ends[FROM.get(m, "rest")]
		var to: Variant = null if m in ["leap", "plant", "jumpkick"] else ends["bare" if m == "throw" else TO.get(m, "rest")]
		var row := _way(poses, i, from, to) if i == 1 or not m in STRAIGHT else _straight(poses)
		ends[m] = row[-1]
		moves[m] = {}
		moves[m][Own.ER + i] = range(row.size()).map(func(k: int) -> Array: return [snappedf(times[k], 0.001)] + _list(row[k].pole))
		moves[m][Own.SR + i] = range(row.size()).map(func(k: int) -> Array: return [snappedf(times[k], 0.001)] + _list(row[k].root))
		if m == "throw": # all of it in the one, nothing in the other: heroes/bali_own.gd joins them
			moves.thrown = {}
			for part: int in moves.throw:
				var all: Array = moves.throw[part]
				moves.thrown[part] = all.filter(func(a: Array) -> bool: return a[0] > Own.THROWS - 0.004).map(func(a: Array) -> Array: return [snappedf(a[0] - Own.THROWS, 0.001)] + a.slice(1))
				moves.throw[part] = all.filter(func(a: Array) -> bool: return a[0] < Own.THROWS + 0.004)
		print("%-14s %s  %s" % [m, "RL"[i], _tell(row)])
	var f := FileAccess.open(args[1], FileAccess.WRITE)
	f.store_string(JSON.stringify([stands, moves]))
	f.close()
	print("RESULT arm %d" % i)
	quit()


static func _list(v: Vector3) -> Array:
	return [snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001)]


func _tell(row: Array) -> String:
	var line := ""
	for c: Dictionary in row:
		line += "%d/%d/%d/%.2f%s " % [c.wrist.x, c.wrist.y, c.wrist.z, c.lies, "" if c.cost < 6.0 else "(%.0f)" % c.cost]
	if row.size() == 1:
		line += "elbow %s shoulder %s" % [row[0].elbow, row[0].root]
	return line


## How arm `i` goes through these poses: the easiest way for the wrist, without jumps.
func _way(poses: Array, i: int, from: Variant, to: Variant) -> Array:
	var rows := []
	for n in poses.size():
		var all := []
		_lay(poses[n])
		if n == 0 and from != null:
			all = [_try(i, from.root, from.pole)]
		elif n == poses.size() - 1 and to != null:
			all = [_try(i, to.root, to.pole)]
		else:
			var rig: RefCounted = arms.rig
			var arm: Array = arms._arms[i]
			var fore: float = (rig.home[arm[1]] as Vector3).distance_to(rig.home[arm[2]])
			var upper: float = (rig.home[arm[0]] as Vector3).distance_to(rig.home[arm[1]])
			var held: float = arms.hold[i]
			var middle: Vector3 = (arms.off_at[i] as Vector3).lerp(arms.spear * Vector3(0, arms.on[i], 0), held)
			for k in WAYS: # all ways a forearm can come, and from its elbow a few for the upper arm
				var h := 1.0 - 2.0 * (k + 0.5) / WAYS
				var d := Vector3(cos(k * 2.39996) * sqrt(1.0 - h * h), sin(k * 2.39996) * sqrt(1.0 - h * h), h)
				if d.z < -0.35 or d.y > 0.75:
					continue
				var elbow := middle + d * (fore + 0.07)
				for u: Vector3 in UPPERS:
					var from_ := elbow + Vector3(u.x * (1.0 if i == 0 else -1.0), u.y, u.z).normalized() * upper
					all.append(_try(i, from_, elbow))
			all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.cost < b.cost)
			all = all.slice(0, BEST)
		rows.append(all)
	for n in range(1, rows.size()):
		for c: Dictionary in rows[n]:
			var best := INF
			for q: Dictionary in rows[n - 1]:
				var goes: float = q.get("sum", q.cost) + c.cost + (c.elbow as Vector3).distance_squared_to(q.elbow) * 2200.0 + (c.hand as Vector3).distance_squared_to(q.hand) * 900.0 + (c.root as Vector3).distance_squared_to(q.root) * 60.0
				if goes < best:
					best = goes
					c.back = q
			c.sum = best
	var last: Dictionary = rows[-1][0]
	for c: Dictionary in rows[-1]:
		if c.get("sum", c.cost) < last.get("sum", last.cost):
			last = c
	var out := [last]
	while out[0].has("back"):
		out.push_front(out[0].back)
	# and round: an elbow has its weight, sets off slowly and arrives slowly. As round as the wrist allows
	var tight := []
	tight.resize(out.size())
	tight.fill(0.35)
	var best := out.duplicate()
	for again in 5:
		var elbows := _rounded(out.map(func(c: Dictionary) -> Vector3: return c.elbow), tight, to != null)
		var roots := _rounded(out.map(func(c: Dictionary) -> Vector3: return c.root), tight, to != null)
		var good := true
		for n in range(1, out.size() - (1 if to != null else 0)):
			_lay(poses[n])
			best[n] = _try(i, roots[n], elbows[n])
			if best[n].cost > maxf(out[n].cost + 4.0, 11.0):
				tight[n] *= 3.0
				good = false
		if good:
			break
	return best


## Out and back on one line: forearm and upper arm swing from how he stands to how he reaches out, by how far out the hand is.
func _straight(poses: Array) -> Array:
	_lay(own._stands.rest)
	var near := _try(0, STANDS_SO[0], STANDS_SO[1])
	var far_pose: PackedVector3Array = (own._stands.rest as PackedVector3Array).duplicate()
	own._in_move(far_pose, "thrust", 0.14)
	_lay(far_pose)
	var far := _try(0, REACHES[0], REACHES[1])
	var rows := []
	for p: PackedVector3Array in poses:
		_lay(p)
		var k := clampf(inverse_lerp(_out(own._stands.rest), _out(far_pose), _out(p)), -0.3, 1.0)
		var turned := Quaternion(own._way(own._stands.rest[Own.AIM]), own._way(p[Own.AIM])) # the forearm turns with the shaft
		var fore: Vector3 = (turned * (near.elbow - near.hand as Vector3)).lerp(REACHES[1] - far.hand, maxf(k, 0.0))
		var upper: Vector3 = (near.root - near.elbow as Vector3).lerp(REACHES[0] - REACHES[1], k)
		var c := {"hand": arms.spot + (near.hand as Vector3) - (own._stands.rest as PackedVector3Array)[Own.SPOT]}
		for again in 5: # where the hand is depends on how the arm comes to it
			var elbow: Vector3 = c.hand + fore.normalized() * (near.elbow - near.hand as Vector3).length()
			c = _try(0, elbow + upper.normalized() * (arms.rig.home[arms._arms[0][0]] as Vector3).distance_to(arms.rig.home[arms._arms[0][1]]), elbow)
		rows.append(c)
	return rows


func _out(p: PackedVector3Array) -> float:
	return -p[Own.SPOT].z


## The same way with as little pushing and braking as can be; `tight`: how near it keeps to each point.
static func _rounded(at: Array, tight: Array, ends_: bool) -> Array:
	var x := at.duplicate()
	var most := x.size() - 1
	for again in 150:
		for n in range(1, most + (0 if ends_ else 1)):
			var near: Vector3 = (x[n - 1] + x[mini(n + 1, most)]) * 4.0 - x[maxi(n - 2, 0)] - x[mini(n + 2, most)]
			x[n] = (at[n] * float(tight[n]) + near) / (float(tight[n]) + 6.0)
	return x


func _lay(p: PackedVector3Array) -> void:
	own._pose = p
	own.move = ""
	own._thigh = null
	own._daze = 0.0
	arms.spot = p[Own.SPOT]
	arms.way = own._way(p[Own.AIM])
	arms.on = [p[Own.ON].x, p[Own.ON].x + p[Own.ON].y]
	arms.hold = [p[Own.HOLD].x, p[Own.HOLD].y]
	arms.turned_round = p[Own.HOLD].z > 0.5
	arms.off_at = [p[Own.FR], p[Own.FL]]
	arms.knuckles = [p[Own.KR], p[Own.KL]]
	arms.thumbs = [p[Own.TR], p[Own.TL]]
	arms.pose = Transform3D(arms.Haft.swept(arms.way), arms.spot - arms.way * p[Own.ON].x)
	arms.spear = arms.pose
	arms.bowed = Vector3.ZERO
	arms.keeps = false


func _try(i: int, root_: Vector3, pole: Vector3) -> Dictionary:
	arms.roots[i] = root_
	arms.elbow_at[i] = pole
	arms._place(i, Transform3D(), Transform3D(), arms.way, Vector3.ZERO)
	var rig: RefCounted = arms.rig
	var arm: Array = arms._arms[i]
	var shoulder: Vector3 = arms.base * (rig.at[arm[0]] as Vector3)
	var elbow: Vector3 = arms.base * (rig.at[arm[1]] as Vector3)
	var hand: Vector3 = arms.base * (rig.at[arm[2]] as Vector3)
	var w: Vector3 = Wrist.of(rig, arms.haft._stands[i], arm)
	var held: float = arms.hold[i]
	var lies: float = arms.haft.lies[i] if held > 0.5 else 0.24
	var cost := pow(w.x / 38.0, 2.0) + pow(maxf(0.0, absf(w.x) - 48.0) / 6.0, 2.0)
	if held < 0.5: # a free hand has nothing to bend for
		cost += pow(w.x / 16.0, 2.0) + pow(w.y / 16.0, 2.0)
	cost += pow(w.y / 24.0, 2.0) + pow(maxf(0.0, maxf(w.y - 22.0, -29.0 - w.y)) / 3.0, 2.0)
	cost += pow(w.z / 70.0, 2.0) + pow(maxf(0.0, absf(w.z) - 85.0) / 10.0, 2.0)
	cost += pow((lies - 0.24) / 0.22, 2.0)
	cost += shoulder.distance_squared_to(root_) * 150.0 # it had to come after the hand
	# the right hand has it from outside, the palm in and the knuckles down; the left one lies under it
	if held > 0.5 and not arms.turned_round:
		var palm: Vector3 = (Basis(rig.bent[arm[2]] as Quaternion) * (arms.haft._stands[i] as Basis)).y
		cost += pow(maxf(0.0, palm.y + 0.10 if i == 0 else 0.35 - palm.y) / 0.35, 2.0) * 2.0
		if i == 0:
			cost += pow(maxf(0.0, palm.x + 0.55) / 0.35, 2.0) * 2.0
			cost += elbow.distance_squared_to(hand + (behind if behind.is_finite() else Vector3(-0.01, -0.02, 0.25))) / 0.0144 * lerpf(5.0, 0.6, smoothstep(0.42, 0.52, -arms.spot.z)) # and the elbow behind the hand, but where he reaches out
	# nothing of it where it does not belong
	var end := shoulder + (shoulder - elbow).normalized() * 0.30
	cost += 40.0 * _seen(end, 1.4) + 14.0 * _seen(shoulder, 1.2)
	var top := _tall(hand)
	for k: float in [0.0, 0.2, 0.4, 0.6, 0.8]:
		var u := elbow.lerp(shoulder, k)
		cost += 2.2 * _seen(u, 1.0) * (1.0 if k > 0.0 else 0.3) * clampf(0.35 / u.length(), 0.6, 2.0) # as little of the upper arm as may be
		var q := hand.lerp(elbow, 1.0 - k)
		if _seen(q, 1.0) > 0.0: # and a forearm that comes up to its hand from below
			cost += 3.0 * maxf(0.0, _tall(q) - top + 0.35 * (1.0 - k))
		if _seen(hand, 1.0) == 0.0: # with the hand out of sight there is nothing to look at
			cost += 2.5 * (_seen(u, 1.1) + _seen(q, 1.1))
		for v: Vector3 in [u, q, shoulder.lerp(end, k)]:
			cost += 5.0 * pow(maxf(0.0, 0.30 - v.length()) / 0.10, 2.0) * _seen(v, 1.35) + 60.0 * maxf(0.0, 0.14 - v.length())
	for k in 24: # where it leaves the picture: below, not at the side
		var q := hand.lerp(elbow, k / 12.0) if k < 12 else elbow.lerp(shoulder, (k - 12) / 12.0)
		if _seen(q, 1.0) == 0.0:
			cost += 11.0 * clampf(_tall(q) + 1.0, 0.0, 1.0)
			if held > 0.5 and hand.z < -0.2: # and it does not cross over to the other hand
				var out := (q.x / maxf(-q.z, 0.03) - hand.x / -hand.z) * (1.0 if i == 0 else -1.0)
				cost += 12.0 * clampf(0.15 - out, 0.0, 1.0)
			break
	var side := 1.0 if i == 0 else -1.0
	cost += pow(maxf(0.0, hand.x * side - elbow.x * side + 0.02) / 0.08, 2.0) * 0.8 # beside him, not before his chest
	cost += pow(maxf(0.0, 0.10 - elbow.x * side) / 0.06, 2.0) * 0.6
	return {"cost": cost, "root": root_, "pole": elbow, "elbow": elbow, "hand": hand, "wrist": w, "lies": lies}


## 1 in the middle of what he sees, 0 outside of it.
static func _seen(q: Vector3, room: float) -> float:
	if q.z > -0.03:
		return 0.0
	var x := absf(q.x) / (-q.z * BROAD * room)
	var y := absf(q.y) / (-q.z * TALL * room)
	return 1.0 if maxf(x, y) < 1.0 else 0.0


## How high it is on the screen: 0 in the middle, -1 at the lower edge.
static func _tall(q: Vector3) -> float:
	return clampf(q.y / (maxf(-q.z, 0.03) * TALL), -1.6, 1.6)
