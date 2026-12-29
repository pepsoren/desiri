extends "res://tests/motion/own_flow.gd"
## own_flow.gd for Bali: played by the times of his rules (bali_own_puppet.gd), every move, every chain of two and of
## three, cut off, staggered, held, dead and there again. Besides what is asked of all heroes: each hand within 5 mm of the
## shaft unless it is off it, the fingers round it and not in it, the thumb to the blade (in the throw to the butt), a
## wrist and a forearm that do what one's own can (bali_wrist.gd), and none of the spear over the crosshair.
##   tests/motion/own_flow.sh bali [chain;chain] [table]
## With `folded` a hand is folded back on its arm by 150 degrees: then every chain has to fail.

const Wrist := preload("res://tests/motion/bali_wrist.gd")
const SPEAR := ["thrust", "leap", "hit", "vault", "throw"]
const BARE := ["right", "left", "kick", "jumpkick", "cord", "grip"]
const FROM_SHAFT := 0.005 # metres
const RADIUS := 0.0185 # of the shaft in his hands
const TIPS := [0.018, 0.047] # metres from the middle of the shaft to a fingertip's bone, that lies on it
const THUMB := 0.55 # how far it looks along the shaft
const ASIDE := [-38.0, 30.0]
const COVERS := 0.05 # seconds the shaft may take past it when he lifts it over his shoulder
const BLADE := [0.05, 0.012] # of the height of the screen the point keeps from the crosshair: else, and where it strikes
const CINEMA := 21.0 / 9.0

var folded := false
var Puppet: GDScript # not before the game is there
var Spear: Dictionary


## A step: [what, seconds until the next (INF: until it is over)].
func _chains(_hero: RefCounted) -> Dictionary:
	folded = "folded" in OS.get_cmdline_user_args()
	Puppet = load("res://tests/motion/bali_own_puppet.gd")
	Spear = (load("res://abilities/bali_state.gd") as GDScript).get_script_constant_map().Spear
	var out := {
		"rest": [["wait", 13.5]],
		"rest, bare": [["empty", 6.0]],
		"thrusts": [["thrust", INF], ["thrust", INF], ["thrust", INF], ["thrust", INF], ["wait", 0.8]],
		"thrusts at a run": [["run", 0.6], ["thrust", INF], ["thrust", INF], ["wait", 0.5], ["stand", 0.8]],
		"running, turning, stopping": [["run", 0.6], ["spin", 0.5], ["stand", 0.9]],
		"running bare": [["empty", 0.2], ["run", 0.6], ["spin", 0.5], ["stand", 0.9]],
		"landing": [["jump", 1.4]],
		"thrust in a jump": [["jump", 0.3], ["thrust", INF], ["wait", 0.9]],
		"fists": [["empty", 0.4], ["right", INF], ["left", INF], ["kick", INF], ["right", INF], ["left", INF], ["kick", INF], ["wait", 0.8]],
		"fists at a run": [["empty", 0.2], ["run", 0.5], ["right", INF], ["left", INF], ["kick", INF], ["stand", 0.8]],
		"hurt": [["hurt", 0.25], ["hurt", 0.7], ["thrust", 0.1], ["hurt", 0.9]],
		"dead and there again": [["thrust", 0.15], ["die", 0.6], ["alive", 1.0]],
		"dead in the throw": [["throw", 0.25], ["die", 0.6], ["alive", 1.0]],
	}
	for one: String in SPEAR + BARE:
		var before := [["empty", 0.4]] if one in BARE else []
		var after := [["wait", 1.0]]
		out[one] = before + [[one, INF]] + after
		for at: float in [0.06, 0.16, 0.30]: # something throws him out of it: staggered, or held
			var how: String = "daze" if at != 0.16 else "held"
			out["%s, %s at %.2f" % [one, how, at]] = before + [[one, at], [how, 0.7], ["free", 0.8]]
	# the blow is out: what comes next cuts off how he goes back
	for one: String in ["thrust", "right", "left", "kick"]:
		for next: String in SPEAR if one == "thrust" else ["jumpkick", "cord", "grip"]:
			out["%s, cut off by %s" % [one, next]] = ([] if one == "thrust" else [["empty", 0.4]]) + [[one, 0.20], [next, INF], ["wait", 0.8]]
	for hi: float in [0.85, 1.0, 1.15, 1.3]: # by hand wherever it sticks: how high before him, how steep down, how far to his left
		for down: int in [0, 30]:
			for left: int in [-25, -8, 6, 18, 40]:
				out["grip at %.2f, %d down, %d aside" % [hi, down, left]] = [["empty", 0.4], ["grip at %.2f %d %d" % [hi, down, left], INF], ["wait", 0.7]]
				out["grip at %.2f, %d down, %d aside, from above" % [hi, down, left]] = [["looks down", 0.0], ["empty", 0.5], ["grip at %.2f %d %d" % [hi, down, left], INF], ["wait", 0.7]]
	for how: String in ["jerk, high", "jerk, low"]: # out of where two hands cannot take it
		out[how] = [["empty", 0.4], [how, INF], ["wait", 1.0]]
		for one: String in ["right", "left", "kick"]:
			out["%s, cut off by %s" % [one, how]] = [["empty", 0.4], [one, 0.20], [how, INF], ["wait", 0.8]]
		for next: String in ["thrust", "leap", "hit", "vault"]:
			out["%s, cut off by %s" % [how, next]] = [["empty", 0.4], [how, INF], [next, INF], ["wait", 0.6]]
	for one: String in SPEAR + BARE:
		for two: String in _next(one):
			var all := [["empty", 0.4]] if one in BARE else []
			for three: String in _next(two): # one after the other in one go
				all += [[one, INF]] + _down(one, two) + [[two, INF]] + _down(two, three) + [[three, INF], ["wait", 0.35], ["empty" if one in BARE else "full", 0.45]]
			out["%s, %s, and each after them" % [one, two]] = all
	return out


static func _down(one: String, two: String) -> Array: # nobody takes hold of a spear while he falls past it, or before it sticks
	return [["wait", 0.25]] if one in ["jumpkick", "throw"] and two == "grip" else []


static func _next(one: String) -> Array:
	if one in ["cord", "grip"]: # the throw is used up
		return ["thrust", "leap", "hit", "vault"]
	return BARE if one == "throw" or one in ["right", "left", "kick", "jumpkick"] else SPEAR


func _starts(b: RefCounted, what: String) -> void:
	if what.begins_with("grip at "):
		_stands_so(b, what.trim_prefix("grip at ").split_floats(" "))
	match what:
		"wait": pass
		"thrust": b.thrust(1)
		"leap": b.leap(false, 0.2, 20)
		"hit": b.leap(true, 0.0, 14)
		"vault": b.vault()
		"throw": b.throws(12)
		"right", "left", "kick": b.thrust(1, [what])
		"jumpkick": b.jumpkick()
		"cord", "grip": b.back(what, 1)
		"jerk, high": b.back("grip", 1, 1.75)
		"jerk, low": b.back("grip", 1, 0.2)
		"looks down": b.pitch = -0.5
		"run": b.walk = Vector2(0, 1)
		"spin":
			b.walk = Vector2(1, 0)
			b.spin = 4.0
		"stand":
			b.walk = Vector2.ZERO
			b.spin = 0.0
		"jump": b.jump()
		"empty":
			b.hidden = true # he is put there, not brought there
			b.seen.empty = true
			b.seen.spear = Spear.PERSON
		"full":
			b.hidden = true
			b.seen.empty = false
			b.seen.spear = Spear.HAND
		"hurt": b.p.hurt.emit(60)
		"daze", "held":
			if not b.seen.spear in [Spear.CORD, Spear.GRIP]: # that comes home whatever is done to him
				b.cut()
			b.act = 128 if what == "daze" else 7
		"free": b.act = 0
		"die": b.die()
		"alive":
			b.p.alive = true
			b.p.track.alive = true


## He pulls out one that stands like this, see _chains().
func _stands_so(b: RefCounted, so: PackedFloat64Array) -> void:
	b.back("grip", 1)
	var steps: Array = b._steps
	var says: Callable = steps[-16]
	steps[-16] = func() -> void:
		says.call()
		var down := deg_to_rad(so[1])
		b.seen.spear_way = (b.ahead() * cos(down) - Vector3(0, sin(down), 0)).rotated(Vector3.UP, deg_to_rad(so[2]))
		b.seen.spear_at = b.p.position + Vector3(0, so[0], 0) + b.ahead() * 0.4 + b.seen.spear_way * 1.4


func _play(chain: Array, hero: RefCounted) -> Dictionary:
	seed(4)
	var world := Node3D.new()
	root.add_child(world)
	var b: RefCounted = Puppet.new(world, hero)
	var body: Node3D = b.body
	var arms: RefCounted = body.arms
	var rig: RefCounted = arms.rig
	var ids := []
	for s: String in ["R", "L"]:
		ids.append([rig.id["hand" + s], rig.id["forearm" + s], rig.id["upperarm" + s], range(1, 5).map(func(f: int) -> int: return rig.id["fingers%s%dc" % [s, f]])])
	var ends := _ends(body.figure, rig).map(func(all: Array) -> Array: return range(0, all.size(), maxi(1, all.size() / 12)).map(func(k: int) -> Vector3: return all[k]))
	var m := {"wrist": 0.0, "wrist free": 0.0, "elbow": 0.0, "elbow free": 0.0, "finger": 0.0, "finger free": 0.0, "speed": 0.0,
			"turn": 0.0, "turn free": 0.0, "bent": 0.0, "wrung": 0.0, "stiff": 0.0, "near": 9.0, "end": 0.0, "gone": 0.0, "travel": 0.0, "when": {},
			"off": 0.0, "in": 0.0, "loose": 0.0, "thumb": 0.0, "fore": 0.0, "aside": 0.0, "twist": 0.0, "blade": 0.0, "blade free": 0.0, "covers": 0.0, "spear": 0.0}
	var o := {"was": [], "v": [], "fore": [Vector3.ZERO, Vector3.ZERO], "strike": 0.0, "n": 0, "time": 0.0, "fresh": 0, "point": Vector3.ZERO, "held": [0.0, 0.0], "there": false, "spear": false, "doing": ""}
	var low := [Vector3.INF, Vector3.INF]
	var high := [-Vector3.INF, -Vector3.INF]
	b.drawn.connect(func(dt: float) -> void:
		o.time += dt
		var at: float = o.time - 1.0
		if not body.visible:
			o.fresh = 0
			o.spear = false
			return
		o.fresh += 1
		var seen: RefCounted = b.seen
		o.strike = maxf(0.0, o.strike - dt)
		if o.fresh < 24 or seen.leap == "fly": # his hands come up; or he flies, and holds it out
			o.strike = maxf(o.strike, 0.02)
		if seen.struck or seen.thrown or seen.landed or seen.leaped or seen.torn or seen.gripped or seen.home or seen.cut or body.arms._shoved != Vector3.ZERO:
			o.strike = 0.20
		if seen.phase == W and seen.since < 0.13 or seen.phase == W and seen.what in ["thrust", "throw"] or seen.leap == "fly" and seen.since < 0.16 or seen.vault == "plant" or seen.spear in [Spear.CORD, Spear.GRIP]:
			o.strike = maxf(o.strike, 0.16)
		var to: Transform3D = body.figure.transform
		var here := []
		for i in 2:
			here.append(to * rig.at[ids[i][0]])
			here.append(to * rig.at[ids[i][1]])
			for bone: int in ids[i][3]:
				rig._work_out(bone)
				here.append(to * (rig.at[bone] + rig.bent[bone] * (rig.stem[bone] as Vector3) * 0.8))
		var free: bool = o.strike <= 0.0
		var shaft: Transform3D = body.spear.transform
		var y := shaft.basis.y.normalized()
		for i in 2:
			var arm_shown := range(6).any(func(k: int) -> bool: return _in_sight(here[i * 6 + k], 0.97))
			var wrist: Vector3 = here[i * 6]
			var along: Vector3 = (wrist - (here[i * 6 + 1] as Vector3)).normalized()
			if o.fresh > 2 and arm_shown:
				_most(m, "turn" + (" free" if free else ""), rad_to_deg(along.angle_to(o.fore[i])) / dt, at)
			o.fore[i] = along
			for k in 6:
				var q: int = i * 6 + k
				if o.fresh > 1:
					var now: Vector3 = (here[q] - o.was[q]) / dt
					var kind: String = ["wrist", "elbow", "finger"][mini(k, 2)]
					if o.fresh > 2 and arm_shown:
						_most(m, kind + (" free" if free else ""), (now - (o.v[q] as Vector3)).length(), at)
						if k == 0:
							_most(m, "speed", now.length(), at)
					o.v[q] = now
			if o.fresh == 1:
				o.v = here.map(func(_q: Vector3) -> Vector3: return Vector3.ZERO)
				if o.time > 0.1 and range(6).any(func(k: int) -> bool: return _in_sight(here[i * 6 + k], 0.9)) and k_tall(wrist) > -0.9:
					_most(m, "gone", 1.0, at)
			# how the hand is on its arm
			var arm: Array = arms._arms[i]
			var stands: Basis = arms.haft._stands[i]
			var was: Quaternion = rig.bent[arm[2]]
			if folded:
				rig.bent[arm[2]] = Quaternion((Basis(was) * stands).z.normalized(), deg_to_rad(150.0)) * was
			var w: Vector3 = Wrist.of(rig, stands, arm)
			var hand := Basis(rig.bent[arm[2]] as Quaternion)
			rig.bent[arm[2]] = was
			if _in_sight(wrist, 1.1):
				_most(m, "fore", absf(w.x), at)
				_most(m, "aside", maxf(ASIDE[0] - w.y, w.y - ASIDE[1]), at)
				if OS.has_environment("WHO") and (w.y < ASIDE[0] or w.y > ASIDE[1]): print("WHO %s %s %.3f  fore %.0f aside %.0f" % ["RL"[i], body.move, body.at, w.x, w.y])
				_most(m, "twist", absf(w.z), at)
				_most(m, "bent", rad_to_deg(along.angle_to(to.basis * (hand * stands.x))), at)
			for e: Vector3 in ends[i]:
				var q: Vector3 = to * (rig.at[arm[0]] + rig.bent[arm[0]] * e)
				if q.z < -NEAR and absf(q.y) < TALL_80 * -q.z and absf(q.x) < TALL_80 * CINEMA * -q.z:
					_most(m, "end", 1.0, at)
					m.when["end for"] = m.when.get("end for", 0.0) + dt
					break
			if arm_shown:
				low[i] = low[i].min(wrist)
				high[i] = high[i].max(wrist)
				for k in [0, 2, 3, 4, 5]:
					for part in 4:
						var q := wrist.lerp(here[i * 6 + k], part / 3.0)
						if q.z < -NEAR:
							var off := _from_middle(q)
							if off < m.near:
								m.near = off
								m.when.near = at
			# and on the shaft
			o.held[i] = o.held[i] + dt if arms.hold[i] >= 0.999 and body.spear.visible else 0.0
			if o.held[i] > 0.0:
				var s: float = arms.on[i]
				var seat: Vector3 = arms.SEATS[i].x * stands.x + arms.SEATS[i].y * stands.y
				var middle: Vector3 = to * ((rig.at[arm[2]] as Vector3) + hand * seat)
				_most(m, "off", _off_shaft(middle, shaft, arms.bowed), at)
				var thumb := -(to.basis * (hand * stands.z)).normalized().dot(y) * (-1.0 if i == 0 and arms.turned_round else 1.0)
				_most(m, "thumb", 1.0 - thumb, at)
				if s < 0.0 or s > 1.9:
					_most(m, "off", 1.0, at)
			if o.held[i] > 0.16 and (i == 0 or body._pose[body.FI].z < 0.02): # they close round it, and lie on it
				for k in range(2, 6):
					var far := _off_shaft(here[i * 6 + k], shaft, arms.bowed)
					_most(m, "in", maxf(0.0, TIPS[0] - far), at)
					_most(m, "loose", maxf(0.0, far - TIPS[1]), at)
		# the spear: its blade, and that it is not there or gone at once but where it is thrown or comes home
		var tip: Vector3 = shaft * Vector3(0, body.LONG, 0) + shaft.basis * arms.bowed * body.LONG * body.LONG
		if body.spear.visible:
			var crosses := false
			for k in 12:
				var q := shaft.origin.lerp(tip, (k + 1) / 12.0)
				if q.z < -NEAR:
					var off := _from_middle(q)
					var how := "blade free" if free else "blade"
					if body.move == "grip" and body.at < 0.25: # it stands where he threw it
						pass
					elif body.move in ["throw", "plant"] and body.at < 0.13 or o.time - o.get("cuts", -9.0) < 0.35: # up it goes, past the crosshair: but it does not stay there
						crosses = crosses or off < BLADE[1]
					else:
						_most(m, how, 9.0 - off, at)
			o.covers = o.get("covers", 0.0) + dt if crosses else 0.0
			_most(m, "covers", o.covers, at)
			if seen.cut:
				o.cuts = o.time
		if body.spear.visible != o.spear and o.fresh > 1 and not (seen.thrown or seen.home or seen.spear != Spear.HAND or o.doing in ["full", "empty"]):
			_most(m, "spear", 1.0, at)
		o.spear = body.spear.visible
		if watch.y > watch.x and o.time - 1.0 >= watch.x and o.time - 1.0 <= watch.y:
			var line := "LINE %.3f %s %.3f" % [o.time - 1.0, body.move, body.at]
			for i in 2:
				var hand := Basis(rig.bent[arms._arms[i][2]] as Quaternion) * (arms.haft._stands[i] as Basis)
				line += "  %s wrist %.3v v %.2f elbow %.3v middle %.3v along %.2v thumb %.2v wrist %.0v hold %.2f" % ["RL"[i], o.was[i * 6], (o.v[i * 6] as Vector3).length(), o.was[i * 6 + 1], arms.middles[i], hand.x, -hand.z, Wrist.of(rig, arms.haft._stands[i], arms._arms[i]), arms.hold[i]]
			var end: Vector3 = arms.spear * Vector3(0, body.LONG, 0)
			print(line + "  tip %.1f %.1f" % [end.x / -end.z / TALL_80 * 50.0, end.y / -end.z / TALL_80 * 50.0])
		o.was = here)
	for i in 60:
		b.step()
	for kind: String in m: # settled first
		if m[kind] is float:
			m[kind] = 9.0 if kind == "near" else 0.0
	m.when = {}
	for part: Array in chain:
		o.doing = part[0]
		if part[0] in ["daze", "held", "die"]:
			o.cuts = o.time
		if not (part[0] in ["daze", "held"] and b.seen.spear in [Spear.CORD, Spear.GRIP]): # that comes home whatever is done to him
			b.stop()
		if part[0] == "wait" and not b.seen.empty or part[0] in ["wait", "full", "empty"]:
			b._over()
		_starts(b, part[0])
		var frames := 600 if part[1] == INF else roundi(part[1] * 60.0)
		for f in frames:
			if f == 2:
				b.hidden = false
			if part[1] == INF and b.idle():
				break
			b.step()
	for i in 2:
		if low[i] != Vector3.INF:
			m.travel = maxf(m.travel, (high[i] - low[i]).length())
	world.free()
	return m


const TALL_80 := 0.8391


static func k_tall(q: Vector3) -> float:
	return q.y / (maxf(-q.z, 0.03) * TALL_80)


static func _from_middle(q: Vector3) -> float:
	return Vector2(q.x, q.y).length() / -q.z / TALL_80 / 2.0


## Metres from the middle of the shaft as it is drawn.
static func _off_shaft(q: Vector3, shaft: Transform3D, bowed: Vector3) -> float:
	var its := shaft.affine_inverse() * q
	return (Vector2(its.x, its.z) - Vector2(bowed.x, bowed.z) * its.y * its.y).length()


var _chained := false


## Whatever throws him out of a move, or cuts into it before it is over, may be felt.
func _leeway(chain: String) -> float:
	_chained = ["cut off", " at 0.", "each after", "dead"].any(func(w: String) -> bool: return w in chain)
	return 1.5 if _chained else 1.0


func _also(m: Dictionary) -> PackedStringArray:
	var bad: PackedStringArray = []
	var says := func(what: String, most: float, line: String, by := 1.0) -> void:
		if m[what] > most:
			bad.append((line + " at %.2f s") % [m[what] * by, m.when[what]])
	says.call("off", FROM_SHAFT, "a hand %.0f mm off the shaft", 1000.0)
	says.call("in", 0.0, "a finger %.0f mm in the shaft", 1000.0)
	says.call("loose", 0.0, "a finger %.0f mm too far from the shaft", 1000.0)
	says.call("fore", Wrist.BEND, "wrist %.0f degrees forward or back")
	says.call("aside", 5.0 if _chained else 0.0, "wrist %.0f degrees further to the side than it goes")
	says.call("twist", Wrist.TWIST + (7.0 if _chained else 0.0), "forearm twisted %.0f degrees")
	if m.thumb > 1.0 - THUMB:
		bad.append("the thumb looks %.2f along the shaft at %.2f s" % [1.0 - m.thumb, m.when.thumb])
	for free in 2:
		var what := "blade" + (" free" if free else "")
		if m[what] > 9.0 - BLADE[1 - free]:
			bad.append("the spear %.1f %% from the crosshair at %.2f s%s" % [(9.0 - m[what]) * 100.0, m.when[what], "" if free else " in a strike"])
	says.call("covers", COVERS, "the spear is before the crosshair for %.3f s as it goes up")
	if m.spear > 0.0:
		bad.append("the spear comes or goes at once at %.2f s" % m.when.spear)
	if show_all:
		print("        hands off the shaft %.1f mm, fingers in it %.0f mm, loose %.0f mm, thumb %.2f; wrist %.0f, to the side over %.0f, twist %.0f; blade %.1f / %.1f %%" % [
			m.off * 1000.0, m["in"] * 1000.0, m.loose * 1000.0, 1.0 - m.thumb, m.fore, m.aside, m.twist, (9.0 - m.blade) * 100.0, (9.0 - m["blade free"]) * 100.0])
	return bad
