extends "res://tests/main/bots_test.gd"
## Where the legs go when ten bots play a real match: everybody's figure is posed on every tick, without a picture, and
## looked at while they walk with the ground under them.
##   tests/motion/legs.sh [--map=hill] [--budget=40] [--seed=1]
## AIR: posed as in a jump, legs tucked, though they walk.  HIGH: a foot further up under the hip than that hero ever has
## it running on the flat, by MORE of the leg's length, beyond how much higher the ground under that foot is.
## OVER: a foot that is down, further than OFF above or below the floor under it.

const Figure := preload("res://desiri_look/figure.gd")
const MORE := 0.08
const OFF := 0.16
const Phase := preload("res://abilities/ability.gd").Phase

var figures := {} # id -> [Figure, hero, life]
var walked := 0
var air := 0
var high := 0
var over := 0
var planted := 0
var places := {air = {}, high = {}, over = {}}
var worst := [0.0, ""]
var worst_high := [9.0, ""]
var flat := {} # hero -> how near to the hip a foot has come on the flat, shares of the leg's length
var looks := [] # [hero, that share, place, metres the foot is above the feet of the body]
var _firm := {} # id -> ticks with the ground under them


func _physics_process(dt: float) -> void:
	super(dt)
	if _ready_to_run or not started:
		return
	set_physics_process(false)
	var least := {}
	for hero: String in flat:
		flat[hero].sort()
		least[hero] = flat[hero][flat[hero].size() / 200]
	var climb := {}
	for l: Array in looks:
		if l[1] < least.get(l[0], 0.5) - MORE:
			high += 1
			_note("high", l[2])
			climb[l[0]] = climb.get(l[0], 0) + 1
			if l[1] < worst_high[0]:
				worst_high = [l[1], "%s at %s, foot %.2f m over the body's feet, usual %.2f" % [l[0], l[2].snappedf(0.1), l[3], least.get(l[0], 0.5)]]
	print("  usual, and from how many looks: ", least.keys().map(func(k: String) -> String: return "%s %.2f/%d" % [k, least[k], flat[k].size()]))
	print("  high by hero: %s   the worst: %.2f %s" % [climb, worst_high[0], worst_high[1]])
	for kind: String in places:
		var list: Array = places[kind].keys()
		list.sort_custom(func(a: String, b: String) -> bool: return places[kind][a] > places[kind][b])
		print("  %s, where most: %s" % [kind, "  ".join(list.slice(0, 14).map(func(k: String) -> String: return "%s x%d" % [k, places[kind][k]]))])
	print("  %.0f s of walking: AIR %.2f%%  HIGH %.2f%%  OVER %.2f%% of %d looks at a foot that is down; most %.2f m, %s" % [walked / 60.0, 100.0 * air / maxi(1, walked),
			100.0 * high / maxi(1, walked), 100.0 * over / maxi(1, planted), planted, worst[0], worst[1]])


func _note(kind: String, at: Vector3) -> void:
	var k := "(%d %.1f %d)" % [roundi(at.x / 2.0) * 2, snappedf(at.y, 0.5), roundi(at.z / 2.0) * 2]
	places[kind][k] = places[kind].get(k, 0) + 1


func _watch() -> void:
	super()
	for id: int in figures.keys():
		if not Session.players.has(id):
			figures[id][0].queue_free()
			figures.erase(id)
	for p: Player in Session.players.values():
		if not p.hero or not Figure.BODY.has(p.hero.key):
			continue
		if not figures.has(p.id) or figures[p.id][1] != p.hero.key:
			if figures.has(p.id):
				figures[p.id][0].queue_free()
			var f: Figure = Figure.make(p.hero.key)
			f.player = p
			f.top_level = true
			add_child(f)
			figures[p.id] = [f, p.hero.key]
		_look_at(p, figures[p.id][0])


func _look_at(p: Player, f: Figure) -> void:
	if not p.alive:
		_firm[p.id] = 0
		return
	f.global_transform = Transform3D(Basis(Vector3.UP, p.yaw), p.global_position)
	f.mover.fresh()
	if not f.mover.step(p.pitch, 1.0 / 60.0):
		return
	_firm[p.id] = _firm.get(p.id, 0) + 1 if p.grounded and p.kit.act() & 0x3f == 0 else -60 if p.kit.act() & 0x3f else 0
	if _firm[p.id] < 12 or p.kit.under > 0 or f.mover._cart_was != null or p.pulled():
		return
	walked += 1
	if not f.mover.grounded:
		air += 1
		_note("air", p.global_position)
	var rig: RefCounted = f.mover.rig
	var near := 9.0
	var lift := 0.0
	var level := absf(p.velocity.y) < 0.05
	for foot: RefCounted in f.mover.gait.feet:
		var hip: Vector3 = rig.at[foot.joint[0]]
		var ankle: Vector3 = rig.at[foot.bone]
		var under := f.global_transform * ankle
		var ask := PhysicsRayQueryParameters3D.create(under + Vector3(0, 0.3, 0), under - Vector3(0, 1.4, 0), 1)
		var floor_ := get_world_3d().direct_space_state.intersect_ray(ask)
		var rise: float = clampf(floor_.position.y - p.global_position.y, 0.0, 0.4) if floor_ else 0.0
		level = level and floor_ and absf(floor_.position.y - p.global_position.y) < 0.03
		if (hip.y - ankle.y + rise) / foot.long < near:
			near = (hip.y - ankle.y + rise) / foot.long
			lift = ankle.y - foot.ankle.y
		if foot.down and f.mover.grounded:
			planted += 1
			var spot: Vector3 = foot.spot
			var q := PhysicsRayQueryParameters3D.create(spot + Vector3(0, 0.6, 0), spot - Vector3(0, 0.8, 0), 1)
			var hit := get_world_3d().direct_space_state.intersect_ray(q)
			var by: float = spot.y - hit.position.y if hit else 0.8
			if absf(by) > OFF:
				over += 1
				_note("over", spot)
			if absf(by) > worst[0] and hit:
				worst = [absf(by), "%s at %s" % [p.hero.key, spot.snappedf(0.1)]]
	looks.append([p.hero.key, near, p.global_position, lift])
	if level and p.kit.act() & 7 == 0:
		if not flat.has(p.hero.key):
			flat[p.hero.key] = []
		flat[p.hero.key].append(near)
