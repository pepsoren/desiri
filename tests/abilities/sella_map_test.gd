extends "res://tests/abilities/reva_map_test.gd"
## Every bounce over a whole map: a mushroom wherever one can be grown on a spot every few metres (the ground,
## and in the city the roofs), walked on to from 8 ways, with and without a jump. Each is stepped as the game
## steps it and checked as Reva's dashes are: nothing crossed (ceilings, walls, shut gates and tunnel doors,
## the edge), and they come down somewhere in the world that they could have walked to. Where walking the same
## way from the same spot ends in the same bad place, it is the map's and counted apart.
##   tests/abilities/sella.sh map <city|hill> <from x> <to x>

const Mushroom := preload("res://abilities/sella_mushroom.gd")
const Ground := preload("res://abilities/ground.gd")

const RUN_IN := 1.5 # metres before the mushroom they set off from

var _gardener: Player
var _off_from: Array = [] # [player, where they set off from, which way] of the bounce being judged


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var where := args[0] if args.size() > 0 else "city"
	var from_x := float(args[1]) if args.size() > 1 else -200.0
	var to_x := float(args[2]) if args.size() > 2 else 200.0
	var map: Node3D = MAP.instantiate()
	add_child(map)
	var game := Game.new()
	game.name = "Game"
	game.map = map
	game.bot_count = 0
	game.bot_heroes = false
	game.map_wanted = where
	add_child(game)
	for i in 3:
		await get_tree().physics_frame
	game.use_map(where)
	map = game.map
	for i in 3:
		await get_tree().physics_frame
	Session.things.all.clear()
	game.prepare()
	Session.server = Session.ServerSide.new(Session)
	space = get_world_3d().direct_space_state
	# anybody is thrown by it; Reva's body is the one, as her dashes are checked with it on the same spots
	var p := Session.add_bot(func(_p, _c) -> void: pass, 0)
	Session.set_hero(p, Heroes.find("reva"))
	_gardener = Session.add_bot(func(_p, _c) -> void: pass, 0)
	Session.set_hero(_gardener, Heroes.find("sella"))
	_gardener.place(Vector3(-78, 0.02, 0), 0)
	var spots := _spots(where)
	var here := spots.filter(func(s: Vector3) -> bool: return s.x >= from_x and s.x < to_x)
	map.doors_open = false
	await get_tree().physics_frame
	await get_tree().physics_frame
	counts = {"bounces": 0, "mushrooms": 0, "came down high up": 0}
	for spot: Vector3 in here:
		var at := _grows_at(spot)
		if at == Vector3.INF:
			continue
		counts.mushrooms += 1
		Session.things.all.clear()
		var t = Session.things.add(_gardener, Kit.ONE, at, 0, 0, 1000000000, 120)
		for i in 8:
			_bounce(p, where, t.pos, i * TAU / 8.0, i % 2 == 1)
	var words := {"through": "through a ceiling, wall, gate, door or fence", "bounds": "out of the map", "room": "into a tunnel room that is not theirs",
			"spawn": "into the other crew's base", "pocket": "somewhere nobody can walk to", "body": "into something", "lost": "off the map, falling"}
	print("RESULT %s, x %.0f..%.0f of %d spots: %s" % [where, from_x, to_x, spots.size(), counts])
	var wrong := 0
	for kind: String in words:
		if bad.has(kind):
			wrong += 1
			print("  FAIL  %d bounces end %s, as %s" % [bad[kind].size(), words[kind], bad[kind].slice(0, 4)])
		else:
			print("  ok    none ends %s (%d bounces)" % [words[kind], counts.bounces])
	var enough: bool = counts.mushrooms > 10 and counts.bounces > 60
	print(("  ok    " if enough else "  FAIL  ") + "and there were mushrooms enough to try")
	print("%d passed, %d failed" % [words.size() - wrong + int(enough), wrong + int(not enough)])
	get_tree().quit(1 if wrong or not enough else 0)


## Where a mushroom thrown at `spot` would grow, INF if nobody could put one there.
func _grows_at(spot: Vector3) -> Vector3:
	for i in 4:
		var eye: Vector3 = spot + Vector3(4.0, 1.6, 0).rotated(Vector3.UP, i * TAU / 4.0 + 0.3)
		var found := Ground.find(space, eye, (spot - eye).normalized(), Mushroom.REACH, Mushroom.HALF, Mushroom.TALL)
		if found != Vector3.INF and found.distance_to(spot) < 1.2:
			return found
	return Vector3.INF


func _bounce(p: Player, where: String, at: Vector3, yaw: float, jumps: bool) -> void:
	var way := Vector3(-sin(yaw), 0, -cos(yaw))
	var start := at - way * RUN_IN
	var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(start + Vector3(0, 1.0, 0), start + Vector3(0, -1.0, 0), SOLID))
	if not floor_hit:
		return
	start = floor_hit.position
	if _inside_something(start, 0.41, 1.85) or space.intersect_ray(PhysicsRayQueryParameters3D.create(start + Vector3(0, 0.9, 0), at + Vector3(0, 0.9, 0), SOLID)):
		return # they could not have set off from there
	p.place(start + Vector3(0, 0.03, 0), yaw)
	p.safe_until = 0
	p.from_room = false
	p.kit.reset()
	p.step(_command(yaw, 0.0))
	var thrown := false
	var was := p.global_position
	for i in 45:
		p.step(_command(yaw, 0.0, Command.FORWARD | (Command.JUMP if jumps and i == 3 else 0)))
		_crossed(was, p.global_position, at, yaw)
		was = p.global_position
		if p.velocity.y > 10.0:
			thrown = true
			break
	if not thrown:
		return
	counts.bounces += 1
	_off_from = [p, start, yaw]
	var ticks := 0
	while (ticks < 4 or not p.grounded) and ticks < 360 and p.global_position.y > MapData.low():
		p.step(_command(yaw, 0.0, Command.FORWARD))
		_crossed(was, p.global_position, at, yaw)
		was = p.global_position
		ticks += 1
	var end := p.global_position
	var what := [at, snappedf(rad_to_deg(yaw), 1.0), end]
	if end.y <= MapData.low() and _walks_off(p, at, yaw):
		counts["off the edge, as on foot"] = counts.get("off the edge, as on foot", 0) + 1
		return
	_ended(p, where, end, what)


func _say(kind: String, what: Array) -> void:
	if kind in ["pocket", "room"] and _off_from and _on_foot(kind, what[-1]):
		var called: String = "walked into as well: " + kind
		counts[called] = counts.get(called, 0) + 1
		return
	super._say(kind, what)


## Whether walking or jumping that way, mushroom or none, also ends where the bounce did.
func _on_foot(kind: String, end: Vector3) -> bool:
	var p: Player = _off_from[0]
	for turn: float in [0.0, -0.5, 0.5]:
		var yaw: float = _off_from[2] + turn
		for jumps in [false, true]:
			p.place((_off_from[1] as Vector3) + Vector3(0, 0.03, 0), yaw)
			for i in 240:
				p.step(_command(yaw, 0.0, Command.FORWARD | (Command.JUMP if jumps and i % 40 == 5 else 0)))
			var at := p.global_position
			if kind == "room" and MapData.room_of(0, at + Vector3(0, 0.1, 0)) == MapData.room_of(0, end + Vector3(0, 0.1, 0)):
				return true
			if kind == "pocket" and not MapData.terrain.trodden(at) and Vector2(at.x - end.x, at.z - end.z).length() < 6.0 and absf(at.y - end.y) < 2.0:
				return true
	return false
