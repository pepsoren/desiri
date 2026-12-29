extends "res://tests/main/bots_test.gd"
## Bots against each other in the street, over and over, with no match around them: how a hero does against ONE they
## surprise, against one who sees them come, and against two. Waits are over and the ultimate is empty at every start.
## Started by bali.sh duels <hero> [seconds] [--foes=ines,koshen,…] [--ways=surprise,seen,two] [--ult=1] [--verbose=1].

const FOES := "ines,merjensy,mender,azza,koshen,reva,sunday,anka"
const LONG := 25 * 60 # ticks: whoever is still there then has got away
const Nets := preload("res://bots/nav.gd")

var ways: PackedStringArray
var foes: PackedStringArray
var tally := {} # "way foe" -> [won, lost, neither, seconds to win...]
var _who: Player
var _them: Array[Player] = []
var _case := 0
var _began := 0
var _hit := -1
var _spots: Array = []
var _set := false
var _where := Vector3.ZERO


func _ready() -> void:
	args.merge({who = "bali", foes = FOES, ways = "surprise,seen,two"})
	await super._ready()
	ways = args.ways.split(",")
	foes = args.foes.split(",")
	game.rules.phase = RoundRules.Phase.PLAY
	game.rules.time_left = 9999.0
	Session.server.harmed.connect(func(by: int, _victim: int, _taken: float) -> void:
		if _who and by == _who.id and _hit < 0:
			_hit = tick
		if args.verbose:
			print("   %05.2f %s takes %d (%d left)" % [(tick - _began) / 60.0, Session.players[_victim].hero.key, _taken, Session.players[_victim].health]))
	Session.server.acted.connect(func(i: Dictionary) -> void:
		if args.verbose and _who and i.get("player", 0) == _who.id:
			print("   %05.2f %s %s%s, %.1f m" % [(tick - _began) / 60.0, args.who, i.ability, " HIT" if i.get("hit", []) else "", _who.global_position.distance_to(_them[0].global_position)]))


func _physics_process(_dt: float) -> void:
	if not _ready_to_run:
		return
	for i in TICKS_PER_FRAME:
		tick += 1
		if not _set:
			_set = true
			_start()
		Session.server.tick(tick)
		game.bots.step(game.rules, tick)
		for p: Player in [_who] + _them: # nowhere else to be than here
			var brain: RefCounted = game.bots.brains.get(p.id)
			if brain:
				brain.goal = _where
				brain.order = ""
		_judge()
	if Time.get_ticks_msec() - started > int(args.budget) * 1000:
		_ready_to_run = false
		_say()
		get_tree().quit()


func _bot(crew: int, key: String) -> Player:
	var p: Player = game.bots.add(crew)
	Session.set_hero(p, Heroes.game_index(Heroes.find(key)))
	return p


## Two places in the street `far` apart with nothing between them.
func _pair(far: float) -> Array:
	var stands: Array = Array(MapData.terrain.stands()) if MapData.terrain else []
	for n in 400:
		var a: Vector3
		if stands:
			a = stands[game.bots.rng.randi() % stands.size()]
		else:
			a = Vector3(game.bots.rng.randf_range(-30, 30), 0.05, game.bots.rng.randf_range(-24, 24))
		if MapData.kept(a):
			continue
		var b := a + Vector3.FORWARD.rotated(Vector3.UP, game.bots.rng.randf() * TAU) * far
		var up := Vector3(0, 0.9, 0)
		var space := get_world_3d().direct_space_state
		if MapData.terrain:
			b.y = MapData.terrain.floor_below(b + Vector3(0, 3, 0), 6.0)
			if b.y == -INF or not MapData.terrain.trodden(b):
				continue
		if MapData.kept(b) or space.intersect_ray(PhysicsRayQueryParameters3D.create(a + up, b + up, 1)):
			continue
		var ball := PhysicsShapeQueryParameters3D.new()
		ball.shape = SphereShape3D.new()
		ball.shape.radius = 0.6
		ball.collision_mask = 1
		var free := true
		for at: Vector3 in [a, b]:
			ball.transform.origin = at + up
			free = free and space.intersect_shape(ball, 1).is_empty() \
					and not space.intersect_ray(PhysicsRayQueryParameters3D.create(at + up, at - up, 1)).is_empty()
		if free:
			return [a, b]
	return [Vector3(0, 0.1, 6), Vector3(0, 0.1, 6 - far)]


func _start() -> void:
	for p: Player in Session.players.values():
		game.bots.remove(p.id)
	Session.things.clear(-1, tick)
	_them.clear()
	var way := ways[_case % ways.size()]
	var foe := foes[(_case / ways.size()) % foes.size()]
	_who = _bot(0, args.who)
	_them.append(_bot(1, foe))
	if way == "two":
		_them.append(_bot(1, "ines" if foe != "ines" else "merjensy"))
	var spots := _pair(9.0 if way == "surprise" else 14.0)
	_where = spots[1]
	var to: Vector3 = spots[1] - spots[0]
	var yaw := atan2(-to.x, -to.z)
	_who.place(spots[0], yaw)
	for i in _them.size():
		# surprised: with their back to him, looking where he is not
		_them[i].place(spots[1] + to.cross(Vector3.UP).normalized() * 1.2 * i, yaw + (0.0 if way == "surprise" else PI))
	for p: Player in [_who] + _them:
		Session.server._seats[p.id].hp = float(p.max_health())
		p.health = p.max_health()
		p.from_room = false # as if they had been out here for long
		p.safe_until = 0
		if args.has("ult"):
			p.kit.charge = p.hero.abilities[5].cost if p.hero.abilities[5] else 0
	_began = tick
	_hit = -1
	if args.verbose:
		print("   -- %s %s" % [way, foe])


func _judge() -> void:
	var gone := _them.all(func(p: Player) -> bool: return not p.alive)
	if _who.alive and not gone and tick - _began < LONG:
		return
	var key := "%s %s" % [ways[_case % ways.size()], foes[(_case / ways.size()) % foes.size()]]
	if not tally.has(key):
		tally[key] = [0, 0, 0, []]
	tally[key][0 if gone and _who.alive else 1 if not _who.alive else 2] += 1
	if gone and _hit >= 0:
		tally[key][3].append((tick - _hit) / 60.0)
	_case += 1
	_set = false


func _say() -> void:
	print("== %s%s on %s, seed %s: %d fights" % [args.who, " with the ultimate" if args.has("ult") else "", args.map, args.seed, _case])
	for way in ways:
		var sum := [0, 0, 0]
		var all_times := []
		var line := ""
		for foe in foes:
			var t: Array = tally.get("%s %s" % [way, foe], [0, 0, 0, []])
			for i in 3:
				sum[i] += t[i]
			all_times.append_array(t[3])
			line += "  %s %d:%d:%d" % [foe, t[0], t[1], t[2]]
		all_times.sort()
		print("   %-9s won %3d%% of %d (lost %d, neither %d), first blow to the end %.1f s |%s" % [way, roundi(100.0 * sum[0] / maxi(1, sum[0] + sum[1])), sum[0] + sum[1] + sum[2], sum[1], sum[2], all_times[all_times.size() / 2] if all_times else 0.0, line])
	print("ROW ", JSON.stringify(tally))
