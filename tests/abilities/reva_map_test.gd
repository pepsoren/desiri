extends Node3D
## Every dash over a whole map: from a spot every 3 m (the ground, and in the city the roofs too), 12 ways
## level along the ground and 4 from a jump, 30 degrees up and down. Each is stepped as the game steps it
## and checked by other means than the dash uses: nothing crossed (walls, gates, tunnel doors, fence),
## and after it they come down somewhere in the world that they could have walked to.
##   tests/abilities/reva.sh map <city|hill> <from x> <to x>

const Game := preload("res://main/game.gd")
const Player := preload("res://player/player.gd")
const Heroes := preload("res://heroes/list.gd")
const Kit := preload("res://abilities/kit.gd")
const Ability := preload("res://abilities/ability.gd")
const Command := preload("res://net/command.gd")
const Gun := preload("res://player/gun.gd")
const Grid := preload("res://tests/abilities/koshen_map_test.gd")
const MAP := preload("res://map/map.tscn")

const APART := 3.0 # metres between the spots dashed from
const SOLID := Gun.WORLD_LAYER | MapData.ALL_BARRIERS

var space: PhysicsDirectSpaceState3D
var grid: Node3D # the city's walkable cells, borrowed from Koshen's check
var tick := 100
var bad := {}
var counts := {"dashes": 0, "spots": 0, "stopped short": 0, "came down high up": 0}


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
	var p := Session.add_bot(func(_p, _c) -> void: pass, 0)
	Session.set_hero(p, Heroes.find("reva"))
	var spots := _spots(where)
	var here := spots.filter(func(s: Vector3) -> bool: return s.x >= from_x and s.x < to_x)
	# the gates and the tunnel doors are shut to crew 0, and stay shut here: nothing may go through them
	map.doors_open = false
	await get_tree().physics_frame
	await get_tree().physics_frame
	for spot: Vector3 in here:
		if not _open_to(p, spot) or _inside_something(spot):
			continue
		counts.spots += 1
		for i in 12:
			_one(p, where, spot, i * TAU / 12.0, 0.0, 0.0)
		for i in 4:
			_one(p, where, spot, i * TAU / 4.0 + 0.4, deg_to_rad(30.0 if i % 2 == 0 else -30.0), 1.2)
	var words := {"through": "through a wall, gate, door or fence", "bounds": "out of the map", "room": "into a tunnel room that is not theirs",
			"spawn": "into the other crew's base", "pocket": "somewhere nobody can walk to", "body": "into something", "lost": "off the map, falling"}
	print("RESULT %s, x %.0f..%.0f of %d spots: %s" % [where, from_x, to_x, spots.size(), counts])
	var wrong := 0
	for kind: String in words:
		if bad.has(kind):
			wrong += 1
			print("  FAIL  %d dashes end %s, as %s" % [bad[kind].size(), words[kind], bad[kind].slice(0, 4)])
		else:
			print("  ok    none ends %s (%d dashes)" % [words[kind], counts.dashes])
	var enough: bool = counts.spots > 15 and counts.dashes > 200
	print(("  ok    " if enough else "  FAIL  ") + "and there was something to dash across")
	print("%d passed, %d failed" % [words.size() - wrong + int(enough), wrong + int(not enough)])
	get_tree().quit(1 if wrong or not enough else 0)


func _spots(where: String) -> Array:
	var out := []
	if where != "city":
		var taken := {}
		for s: Vector3 in MapData.terrain.stands():
			var key := Vector3i((s / Vector3(APART, 3.0, APART)).floor())
			if not taken.has(key):
				taken[key] = true
				out.append(s)
		return out
	grid = Grid.new()
	grid.space = space
	grid._body.radius = 0.38
	grid._body.height = 1.7
	grid._query.shape = grid._body
	grid._query.collision_mask = Grid.MASK
	grid._grid()
	var z := Grid.Z0 + 1.0
	while z < Grid.Z0 + Grid.H * Grid.CELL:
		var x := Grid.X0 + 1.0
		while x < Grid.X0 + Grid.W * Grid.CELL - 1.0:
			var i: int = grid._cell(Vector3(x, 0, z))
			if i >= 0 and not is_nan(grid.floor_y[i]) and grid.main_part[i]:
				out.append(Vector3(x, grid.floor_y[i], z))
			# roofs, balconies and the tops of things
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 9.0, z), Vector3(x, 1.0, z), Gun.WORLD_LAYER))
			if hit and hit.position.y > 1.0 and hit.position.y < 6.0 and hit.normal.y > 0.7 and grid._fits(hit.position):
				out.append(hit.position)
			x += APART
		z += APART
	return out


## Whether it is a place crew 0 may be at all.
func _open_to(_p: Player, at: Vector3) -> bool:
	return MapData.room_of(0, at + Vector3(0, 0.1, 0)) < 0 and MapData.base_of(at) != 1


## With the gates shut some spots are in one.
func _inside_something(at: Vector3, radius := 0.3, height := 1.4) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = radius
	shape.height = height
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = SOLID | (MapData.FENCE if MapData.terrain else 0)
	q.transform.origin = at + Vector3(0, 1.0, 0)
	return not space.intersect_shape(q, 1).is_empty()


func _say(kind: String, what: Array) -> void:
	if not bad.has(kind):
		bad[kind] = []
	bad[kind].append(what)


func _command(yaw: float, pitch: float, buttons := 0) -> Command:
	tick += 1
	var c := Command.new()
	c.tick = tick
	c.yaw = yaw
	c.pitch = pitch
	c.buttons = buttons
	return c


func _one(p: Player, where: String, spot: Vector3, yaw: float, pitch: float, lift: float) -> void:
	if lift > 0.0 and _inside_something(spot + Vector3(0, lift, 0), 0.41, 1.85):
		return # no room up there to have jumped to
	p.place(spot + Vector3(0, 0.03 + lift, 0), yaw)
	p.safe_until = 0
	p.from_room = false
	p.kit.phase[Kit.ALT] = Ability.Phase.READY
	p.kit.left[Kit.ALT] = 0
	p.step(_command(yaw, pitch))
	if lift == 0.0 and not p.grounded:
		p.step(_command(yaw, pitch))
	var start := p.global_position
	var path := [start]
	p.step(_command(yaw, pitch, Command.ALT))
	if p.kit.phase[Kit.ALT] != Ability.Phase.ACTIVE:
		_say("body", ["no dash at all", spot])
		return
	counts.dashes += 1
	var was := start
	var ticks := 0
	while p.kit.phase[Kit.ALT] == Ability.Phase.ACTIVE and ticks < 30:
		_crossed(was, p.global_position, spot, yaw)
		was = p.global_position
		p.step(_command(yaw, pitch))
		path.append(p.global_position)
		ticks += 1
	_crossed(was, p.global_position, spot, yaw)
	var end := p.global_position
	if Vector2(end.x - start.x, end.z - start.z).length() < 6.0:
		counts["stopped short"] += 1
	# and where they come down, hands off
	ticks = 0
	was = end
	while not p.grounded and ticks < 240 and p.global_position.y > MapData.low():
		p.step(_command(yaw, 0.0))
		_crossed(was, p.global_position, spot, yaw)
		was = p.global_position
		path.append(was)
		ticks += 1
	var at := p.global_position
	if at.y <= MapData.low() and _walks_off(p, spot, yaw):
		counts["off the edge, as on foot"] = counts.get("off the edge, as on foot", 0) + 1
		return
	_ended(p, where, at, [spot, snappedf(rad_to_deg(yaw), 1.0), snappedf(rad_to_deg(pitch), 1.0), at])


func _crossed(a: Vector3, b: Vector3, spot: Vector3, yaw: float) -> void:
	if a.distance_to(b) < 0.001:
		return
	for high: float in [0.9, 1.5]:
		var q := PhysicsRayQueryParameters3D.create(a + Vector3(0, high, 0), b + Vector3(0, high, 0), SOLID)
		var hit := space.intersect_ray(q)
		if hit and OS.get_environment("DBG") and not bad.has("through"):
			print("DBG hit ", hit.position, " normal ", hit.normal, " ", hit.collider.name, " ", a, " ", b, " high ", high)
		if hit:
			_say("through", ["wall", spot, snappedf(rad_to_deg(yaw), 1.0), a, b])
			return
	var chest := Vector3(0, 0.9, 0)
	for d: Dictionary in MapData.doors():
		if MapData.passes(d, a + chest, b + chest):
			_say("through", ["gate", spot, snappedf(rad_to_deg(yaw), 1.0)])
	for d: Dictionary in MapData.barriers():
		if d.home_crew == 0 and MapData.passes(d, a + chest, b + chest): # crew 1's rooms
			_say("through", ["tunnel door", spot, snappedf(rad_to_deg(yaw), 1.0)])
	if MapData.terrain: # the unseen edge
		var q := PhysicsRayQueryParameters3D.create(a + chest, b + chest, MapData.FENCE)
		if space.intersect_ray(q):
			_say("through", ["fence", spot, snappedf(rad_to_deg(yaw), 1.0), a, b])


## Whether running and jumping that way from the same spot takes them off the map too.
func _walks_off(p: Player, spot: Vector3, yaw: float) -> bool:
	p.place(spot + Vector3(0, 0.03, 0), yaw)
	for i in 420:
		p.step(_command(yaw, 0.0, Command.FORWARD | (Command.JUMP if i % 45 == 20 else 0)))
		if p.global_position.y <= MapData.low():
			return true
	return false


## Whether from `at`, running and jumping some way, they get back to floor that is walked from the bases.
func _gets_out(p: Player, at: Vector3) -> bool:
	for w in 8:
		var yaw := w * TAU / 8.0
		p.place(at + Vector3(0, 0.03, 0), yaw)
		for i in 240:
			p.step(_command(yaw, 0.0, Command.FORWARD | (Command.JUMP if i % 40 == 5 else 0)))
			if p.global_position.y <= MapData.low():
				break
			if p.grounded and MapData.terrain.trodden(p.global_position):
				return true
	return false


func _ended(p: Player, where: String, at: Vector3, what: Array) -> void:
	if at.y <= MapData.low() or where == "city" and at.y < -1.0:
		_say("lost", what)
		return
	if where == "city" and (absf(at.x) > 82.0 - 0.3 or absf(at.z) > 25.5 - 0.3):
		_say("bounds", what)
	if MapData.room_of(0, at + Vector3(0, 0.1, 0)) >= 0:
		_say("room", what)
	if MapData.base_of(at) == 1:
		_say("spawn", what)
	if MapData.terrain:
		if not MapData.terrain.trodden(at):
			# the lip of a step or a rock beside walkable floor is no pocket
			var beside := false
			for d: Vector3 in [Vector3(0.6, 0, 0), Vector3(-0.6, 0, 0), Vector3(0, 0, 0.6), Vector3(0, 0, -0.6)]:
				beside = beside or MapData.terrain.trodden(at + d)
			if not beside:
				if _gets_out(p, at):
					counts["off the trodden floor, but not shut in"] = counts.get("off the trodden floor, but not shut in", 0) + 1
				else:
					_say("pocket", what)
	elif at.y < 0.8:
		if not grid._near(at).any(func(i: int) -> bool: return grid.main_part[i] == 1) and not _can_step_out(at):
			_say("pocket", what)
	else:
		counts["came down high up"] += 1
	if _inside_something(at):
		_say("body", what)


## Against a wall the half metre grid has no cell: then one beside, within a step, will do.
func _can_step_out(at: Vector3) -> bool:
	for d: Vector3 in [Vector3(0.8, 0, 0), Vector3(-0.8, 0, 0), Vector3(0, 0, 0.8), Vector3(0, 0, -0.8)]:
		if grid._near(at + d).any(func(i: int) -> bool: return grid.main_part[i] == 1):
			return true
	return false
