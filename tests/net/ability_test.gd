extends "res://tests/net/net_test.gd"
## Abilities over a bad connection: the server or one scripted client, started by abilities.py.
## Every process writes down what it knew and when; abilities.py compares them.

const Heroes := preload("res://heroes/list.gd")
const Kit := preload("res://abilities/kit.gd")
const Things := preload("res://abilities/things.gd")
const Aim := preload("res://abilities/aim.gd")
const Ability := preload("res://abilities/ability.gd")
const Phase := Ability.Phase
const Moment := Ability.Moment

const SUNDAYS: Array[String] = ["sunday", "rival", "brawl", "skipper", "reacher", "undead", "shaker", "ringer", "toller"]
const START := {
	sunday = Vector3(0, 0.05, 18), runner = Vector3(0, 0.05, 10), rival = Vector3(4, 0.05, 9), runner2 = Vector3(-4, 0.05, 17),
	skipper = Vector3(-20, 0.05, 20), reacher = Vector3(20, 0.05, 20), undead = Vector3(-20, 0.05, -20), shaker = Vector3(20, 0.05, 6),
	ringer = Vector3(0, 0.05, 18),
}

var command: Command # this tick's, for the shot that comes of it
var bells := {} # "id@lands" -> {at, lands, gone, first: tick first heard of, late: ticks a change came after it counted}
var rings := {} # player slot -> [[tick, up], ...]
var staggers := [] # own command ticks at which a stagger began or ended
var stops := {} # tick -> what the shot met
var swings := {} # tick -> met anything
var under := 0 # ticks spent under a bell
var fixes_log := [] # [tick, ticks since joining, metres, ...] of every correction
var _staggered := false
var _joined_at := -1
var _press := 0
var _seen_life := -1
var _inside := true
var _was_out := false

# server
var acts: Array = [] # everything abilities did
var stagger_log := {} # id -> like staggers
var fast_enough := {} # id -> fastest while staggered
var dead_uses := 0
var _was := {}
var _hit := {}
var _left_at := -1


func _ready() -> void:
	if args_of("fast"): # less waiting, more to compare. The same on every machine
		var h: RefCounted = Heroes.all()[1]
		h.abilities[Kit.ONE].wait = 120
		h.abilities[Kit.TWO].wait = 120
		h.abilities[Kit.TWO].active = 150
		h.abilities[Kit.ULTIMATE].cost = 400
		h.charge = 400
		if not args_of("news"):
			h.charge_per_damage = 0.0 # nobody can foresee these: the server's word comes later
			h.charge_per_stopped = 0.0
	if args_of("nonotice"):
		Session.things.notice = 0
		Heroes.all()[1].abilities[Kit.ULTIMATE].travel = 0
	super._ready()
	if Session.client:
		Session.player_added.connect(func(p: Node) -> void:
			if p.is_local:
				_joined_at = -1
				bells.clear()
				p.did.connect(_on_did)
				p.corrected.connect(func(m: float) -> void:
					fixes_log.append([p._tick, p._tick - _joined_at, snappedf(m, 0.001), snapped(p.global_position, Vector3.ONE * 0.01), p.velocity.length()])))
	get_tree().create_timer(float(args.warm)).timeout.connect(func() -> void:
		if Session.client:
			Session.client.kit_fixes = 0)


func _build() -> void:
	if args.has("rooms"): # the real map
		add_child(preload("res://map/map.tscn").instantiate())
		get_child(-1).doors_open = true
	else:
		super._build()


static func args_of(key: String) -> bool:
	return "--" + key in OS.get_cmdline_user_args()


# ---- server

func _start_server() -> void:
	super._start_server()
	var place: Callable = Session.spawn_point
	Session.spawn_point = func(p: Node) -> Transform3D:
		var out: Transform3D = place.call(p)
		if args.has("rooms"):
			return Transform3D(Basis.IDENTITY, MapData.tunnel_spots(1 - p.crew, 0)[p.slot % 5] + Vector3(0, 0.05, 0))
		if roles[p.id] == "brawl":
			out.origin = Vector3((p.slot % 5) * 3 - 6, 0.05, 18 if p.crew == 0 else 9)
		else:
			out.origin = START.get(roles[p.id], out.origin)
		return out
	Session.player_added.connect(func(p: Node) -> void:
		(func() -> void: Session.set_hero(p, 1 if roles[p.id] in SUNDAYS else 0)).call_deferred())
	Session.server.acted.connect(_on_acted)
	if args.has("rooms"): # a Sunday beside one of the rooms who tolls and tolls
		roles[-2] = "toller"
		var p: Node = Session.add_bot(func(b: Node, c: Command) -> void:
			b.kit.charge = b.hero.charge
			c.buttons = Command.ULTIMATE if c.tick % 10 < 5 else 0, 0)
		p.place(MapData.room_doors(0, 0)[1].out, 0)
	if args.has("ringer"): # a Sunday on the server who never stops
		roles[-2] = "ringer"
		var p: Node = Session.add_bot(func(b: Node, c: Command) -> void:
			c.aim_at(b.eye(), Vector3(0, 0, 10))
			if _left_at >= 0 and b.kit.can_use(Kit.TWO) and c.tick % 10 < 5: # they come back to find it standing
				c.buttons |= Command.ABILITY_2
			elif b.kit.can_use(Kit.ONE) and (not measuring if _left_at < 0 else NetworkTime.tick > _left_at + 300):
				c.buttons |= Command.ABILITY_1, 0)
		p.place(START.ringer, 0)
		Session.player_removed.connect(func(_p: Node) -> void: _left_at = NetworkTime.tick)


func _on_judged(i: Dictionary) -> void:
	for p: Node in Session.players.values(): # nobody dies unless the test is about that
		if not args.has("mortal"):
			Session.server._seats[p.id].hp = float(p.hero.health)
			p.health = p.hero.health
	if measuring:
		stops[str(i.shooter) + ":" + str(i.tick)] = i.stopped if i.stopped else str(i.victim)
		shot_ticks.get_or_add(i.shooter, []).append(NetworkTime.tick)
		rewound[0] += NetworkTime.tick - i.used
		rewound[1] += 1


func _on_acted(i: Dictionary) -> void:
	if not args.has("mortal"):
		for p: Node in Session.players.values():
			Session.server._seats[p.id].hp = float(p.hero.health)
			p.health = p.hero.health
	var p: Node = Session.players[i.player]
	if not p.alive:
		dead_uses += 1
	if not measuring:
		return
	if i.ability == "swing":
		swings[str(i.player) + ":" + str(i.tick)] = not i.hit.is_empty() or i.bells > 0
	var note := {ability = i.ability, player = i.player, role = roles[i.player], tick = NetworkTime.tick, silenced = p.kit.status[Kit.SILENCE] > 0}
	if i.has("at"):
		note.off = Vector2(i.at.x - p.global_position.x, i.at.z - p.global_position.z).length()
	acts.append(note)


func _watch_server() -> void:
	super._watch_server()
	if args.has("rooms"):
		for crew in 2:
			Session.rooms.want(crew, (NetworkTime.tick + crew * 70) / 95 % 2 == 0, NetworkTime.tick)
		for p: Node in Session.players.values():
			if p.id > 0 and p.alive and NetworkTime.tick % 420 == p.slot * 60:
				Session.server.damage(p, 9999) # to come out of the room for the first time again
	_note_bells()
	for p: Node in Session.players.values():
		var up: bool = p.kit.shield() > 0.0
		if up != _was.get(p.slot, false):
			_was[p.slot] = up
			rings.get_or_add(p.slot, []).append([NetworkTime.tick, up])
		if p.kit.status[Kit.SLOW] > 0:
			if p.kit.status[Kit.SLOW] < 70:
				fast_enough[p.id] = maxf(fast_enough.get(p.id, 0.0), Vector2(p.velocity.x, p.velocity.z).length())
		var hit: bool = p.kit.status[Kit.SLOW] > 0
		if hit != _hit.get(p.id, false):
			_hit[p.id] = hit
			stagger_log.get_or_add(p.id, []).append([p._tick, hit])
	if args.has("charged") and measuring:
		args.erase("charged")
		Session.by_slot(0).kit.charge = 9000
	if args.has("kill") and measuring:
		for p: Node in Session.players.values():
			if roles[p.id] == "undead" and p.alive and NetworkTime.tick % 200 == 0:
				Session.server.damage(p, 9999)


# ---- everyone

func _note_bells() -> void:
	for t: Things.Thing in Session.things.all:
		if not t.ability.thing_solid:
			continue
		var key := "%d@%d" % [t.id, t.lands]
		var now := NetworkTime.tick
		if not bells.has(key):
			bells[key] = {at = [t.pos.x, t.pos.y, t.pos.z], lands = t.lands, gone = t.gone, first = now, late = 0}
		elif bells[key].gone != t.gone:
			bells[key].gone = t.gone
			bells[key].late = maxi(bells[key].late, now - maxi(t.gone, t.lands)) # called off in the air: only the landing matters


# ---- clients

func _on_did(slot: int, moment: int, met: bool) -> void:
	if measuring and slot == Kit.WEAPON and moment == Moment.LAND:
		swings[command.tick] = met


func _on_own_shot(from: Vector3, _to: Vector3) -> void:
	if not measuring or not Session.client:
		return
	var p: Node = Session.local
	var direction := Gun.spread(command.look_direction(), p.slot, command.tick)
	var end := Gun.wall_point(get_world_3d().direct_space_state, from, direction)
	var met := Aim.stop(Session, p, from, end, command.tick, command.view, Session.Cart.picture(command))
	var what: String = met[1]
	var nearest: float = met[0]
	for q: Node in Session.players.values():
		if q.crew != p.crew and q.view.visible:
			var d := Gun.body_hit(from, end, q.global_position, q.hero.body_radius, q.hero.body_height)
			if d >= 0 and d < nearest:
				nearest = d
				what = str(q.id)
	stops[command.tick] = what if what else "0"


func _think(p: Node, c: Command) -> void:
	command = c
	if measuring and Session.client:
		result.rtt = NetworkTimeSynchronizer.rtt * 1000.0
		result.players = Session.players.size()
		result.fixes = Session.client.kit_fixes
		view_age[0] += c.tick - p.drawn_tick
		view_age[1] += 1
		ticks[phase] = ticks.get(phase, 0) + 1
	if _joined_at < 0:
		_joined_at = c.tick
	if Session.client:
		_note_bells()
		var hit: bool = p.kit.status[Kit.SLOW] > 0
		if hit != _staggered: # from the start, as the server does: one can be under way when the measuring begins
			_staggered = hit
			staggers.append([p._tick, hit])
	if Session.client and measuring:
		for q: Node in Session.players.values():
			if q.is_local or q.hero.shield <= 0.0 or not q.track.sample(floorf(p.drawn_tick)):
				continue
			var up: bool = q.track.act & Kit.ACT_SHIELD != 0
			if up != _was.get(q.slot, false):
				_was[q.slot] = up
				rings.get_or_add(q.slot, []).append([floori(p.drawn_tick), up])
		under += int(Session.things.over(p.global_position, c.tick) != null)
	match role:
		"sunday", "rival", "brawl": _sunday(p, c)
		"runner", "runner2": _runner(p, c)
		"walker": _walker(p, c)
		"visitor": _visitor(p, c)
		_: _cheat(p, c)


func _enemy(p: Node) -> Node:
	if args.has("kill"): # among the cheaters: the one who will not be staggered
		return Session.by_slot(3)
	var best: Node = null
	for q: Node in Session.players.values():
		if q.crew != p.crew and q.alive and (not best or q.global_position.distance_to(p.global_position) < best.global_position.distance_to(p.global_position)):
			best = q
	return best


## Uses everything as soon as it can, and swings in between.
func _sunday(p: Node, c: Command) -> void:
	var enemy := _enemy(p)
	if not enemy:
		return
	_dodge(p, c, 9.0)
	var walk := c.direction()
	var to: Vector3 = enemy.global_position - p.global_position
	if to.length() > 3.0:
		walk = (walk * 0.4 + Vector2(to.x, to.z).normalized()).normalized()
	c.aim_at(p.eye(p.drawn_frac), enemy.global_position + Vector3(0, 1, 0))
	var kit: Kit = p.kit
	if _press > 0:
		c.aim_at(p.eye(), enemy.global_position)
		_press -= 1
		if _press > 0:
			c.buttons |= Command.ABILITY_2
	elif kit.can_use(Kit.ULTIMATE) and c.tick % 200 < 100:
		c.buttons |= Command.ULTIMATE
	elif kit.can_use(Kit.TWO) and c.tick % 30 == 0:
		_press = 6
	elif kit.can_use(Kit.ONE) and c.tick % 90 < 30:
		c.buttons |= Command.ABILITY_1
	else:
		c.buttons |= Command.FIRE
	c.set_direction(walk.rotated(c.yaw))
	if args.has("news"):
		c.buttons |= Command.JUMP


## Runs and jumps about without a care for markers, and shoots at the nearest Sunday or at the bell.
func _runner(p: Node, c: Command) -> void:
	_dodge(p, c, 9.0)
	var walk := c.direction()
	var enemy: Node = null
	for q: Node in Session.players.values():
		if q.crew != p.crew and q.hero.index == 1:
			enemy = q
	if enemy:
		var to: Vector3 = enemy.global_position - p.global_position
		if to.length() > 9.0:
			walk = (walk + Vector2(to.x, to.z).normalized()).normalized()
		elif to.length() < 6.5: # out of the ring, to shoot at it
			walk = (walk - Vector2(to.x, to.z).normalized() * 1.5).normalized()
		c.aim_at(p.eye(p.drawn_frac), enemy.global_position + Vector3(0, 1, 0))
		c.buttons |= Command.FIRE
	for t in Session.things.walls(c.tick):
		if t.crew != p.crew and t.pos.distance_to(p.global_position) > 1.2 and c.tick / 60 % 2:
			c.aim_at(p.eye(p.drawn_frac), t.pos + Vector3(0, 1.4, 0))
	var stands: bool = c.tick / 100 % 2 == p.slot / 2 % 2 # now and then one stops to aim, and can be caught
	c.set_direction(Vector2.ZERO if stands else walk.rotated(c.yaw))
	if not stands and hash(c.tick / 30 + p.slot) % 3 == 0:
		c.buttons |= Command.JUMP
	c.buttons &= ~Command.RELOAD


## Came in late: walks straight at where the bell stands, and round it.
func _walker(p: Node, c: Command) -> void:
	c.aim_at(p.eye(), Vector3(sin(c.tick * 0.01), 1.2, 10))
	c.buttons |= Command.FORWARD | Command.FIRE
	if p.global_position.z < 6:
		c.buttons = Command.BACK
	if c.tick / 100 % 3 == 0:
		c.buttons = Command.FORWARD | Command.LEFT


## In and out of a room of their own by one door, whether it is open or not.
func _visitor(p: Node, c: Command) -> void:
	var door: Dictionary = MapData.room_doors(1 - p.crew, 0)[p.slot % 3]
	var points := Array(door.trail)
	points.append(door.out)
	if p.life != _seen_life: # from the middle again
		_seen_life = p.life
		way = 0
	var leg := way % (points.size() * 2 - 2)
	if _walk(p, c, points[leg if leg < points.size() else points.size() * 2 - 2 - leg]):
		way += 1
	if not measuring or not p.alive:
		return
	var out: Vector3 = door.out - p.global_position
	var inside := MapData.in_own_room(p.crew, p.global_position)
	var open: bool = Session.rooms.open(p.crew, c.tick)
	if inside and not _inside and _was_out:
		result.entered = result.get("entered", 0) + 1
		result.wrong = result.get("wrong", 0) + int(not open and not Session.rooms.open(p.crew, c.tick - 12))
	result.held = result.get("held", 0) + int(not inside and not open and out.length() < 2.2 and Vector2(p.velocity.x, p.velocity.z).length() < 0.5)
	result.walked_out = result.get("walked_out", 0) + int(p.safe_until > c.tick)
	_was_out = not inside
	_inside = inside


func _cheat(p: Node, c: Command) -> void:
	match role:
		"skipper": # pretends nothing ever has to wait, and sends commands from the future as well
			p.kit.phase.fill(Phase.READY)
			p.kit.charge = p.hero.charge
			c.aim_at(p.eye(), p.global_position + Vector3(0, 0, -6))
			c.buttons = [Command.ABILITY_1, Command.ABILITY_2, 0, Command.ULTIMATE, Command.FIRE][c.tick % 5]
			var extra: Array = []
			for i in 6:
				var e := Command.new()
				e.tick = c.tick + i + 1
				e.yaw = c.yaw
				e.pitch = c.pitch
				e.buttons = [Command.ABILITY_1, Command.ABILITY_2, 0, Command.ULTIMATE, Command.FIRE][(c.tick + i) % 5]
				extra.append(e)
			Session.commands.rpc_id(1, Wire.write_commands(extra))
		"reacher": # aims at a spot 25 m off, and says it stands somewhere else
			if c.tick % 90 == 0:
				p.global_position += Vector3(0, 0, -12)
			c.yaw = 0.0
			c.pitch = -0.02
			if c.tick % 60 < 5:
				c.buttons |= Command.ABILITY_2
		"undead": # will not hear of its death
			p.alive = true
			c.buttons = [Command.ABILITY_1, Command.ABILITY_2, 0, Command.FIRE, Command.ULTIMATE][c.tick / 2 % 5] | Command.FORWARD
		"shaker": # will not be staggered
			p.kit.status.fill(0)
			_walk(p, c, Vector3(25 if c.tick / 120 % 2 else 12, 0, 6))
			c.buttons |= Command.ABILITY_1 if c.tick % 3 else Command.ABILITY_2


func _finish() -> void:
	result.bells = bells
	result.rings = rings
	result.staggers = staggers
	result.stops = stops
	result.swings = swings
	result.under = under
	result.joined = _joined_at
	result.fixes_log = fixes_log.slice(0, 60)
	result.slot = Session.local.slot if Session.local else -1
	result.acts = acts
	result.dead_uses = dead_uses
	result.fast_enough = fast_enough
	result.role_ids = roles
	result.stagger_truth = stagger_log
	super._finish()
