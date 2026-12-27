extends "res://tests/net/net_test.gd"
## Morra over a bad connection, on the real map: the server or one scripted client, started by morra.py.
## Both crews have a Morra. Every process writes down what it knew and when; morra.py compares them.

const Heroes := preload("res://heroes/list.gd")
const Kit := preload("res://abilities/kit.gd")
const Kite := preload("res://abilities/morra_kite.gd")
const Ability := preload("res://abilities/ability.gd")
const Phase := Ability.Phase

const HOME := {
	morra = Vector3(-61.5, 0.05, 6), friend = Vector3(-64, 0.05, 9),
	rival = Vector3(-61.5, 0.05, -12), shooter = Vector3(-64.5, 0.05, -15),
}

var command: Command
var _start := -1
var _morra: int

# client
var rides := 0
var ridden := 0 # ticks in the air on the line
var highest := 0.0
var stakes := 0
var cloths := 0
var fixes_log := []
var kite_seen := [] # [view tick, clock tick, x, y, z, mode, slot]
var health_seen := [] # [clock tick, health]
var hits := 0
var bolts_heard := {} # "owner:born" of other people's shots
var drawn_pull := []
var _phase := 0
var _health := -1

# server
var kite_truth := {} # slot -> {tick: [x, y, z, mode]}
var health_truth := {} # id -> {tick: health}
var landed := {} # id -> bolts of theirs that hit somebody or something
var fired := {} # id -> bolts
var bolts := [] # "slot:tick" of every bolt
var uses := {} # ability -> times


func _ready() -> void:
	_morra = Heroes.find("morra")
	if "--fast" in OS.get_cmdline_user_args(): # less waiting, more to compare. The same on every machine
		var h: RefCounted = Heroes.all()[_morra]
		h.abilities[Kit.ONE].wait = 120
		h.abilities[Kit.TWO].wait = 150
		h.abilities[Kit.ULTIMATE].cost = 600
		h.charge = 600
		h.charge_per_damage = 0.0 # nobody can foresee these: the server's word comes later
	super._ready()
	if Session.client:
		Session.player_added.connect(func(p: Node) -> void:
			if p.is_local:
				p.corrected.connect(func(m: float) -> void:
					if measuring:
						fixes_log.append([p._tick, snappedf(m, 0.001), p.kit.phase[Kit.TWO], str(p.global_position.snapped(Vector3.ONE * 0.01))]))
				p.hit_landed.connect(func(_v: int, _d: int) -> void: hits += int(measuring)))
	get_tree().create_timer(float(args.warm)).timeout.connect(func() -> void:
		if Session.client:
			Session.client.kit_fixes = 0)


func _build() -> void:
	add_child(preload("res://map/map.tscn").instantiate())
	get_child(-1).doors_open = true


# ---- server

func _start_server() -> void:
	super._start_server()
	Session.spawn_point = func(p: Node) -> Transform3D:
		var order: PackedStringArray = args.order.split(",")
		if not roles.has(p.id):
			roles[p.id] = order[roles.size() % order.size()]
			printerr("JOINED ", roles[p.id], " ", p.id)
		return Transform3D(Basis.IDENTITY, HOME.get(roles[p.id], HOME.friend))
	Session.player_added.connect(func(p: Node) -> void:
		(func() -> void: Session.set_hero(p, _morra if roles[p.id] in ["morra", "rival"] else 0)).call_deferred())
	Session.server.acted.connect(_on_acted)


func _on_acted(i: Dictionary) -> void:
	if not measuring:
		return
	uses[i.ability] = uses.get(i.ability, 0) + 1
	if i.ability == "bolt":
		fired[i.player] = fired.get(i.player, 0) + 1
		bolts.append("%d:%d" % [Session.players[i.player].slot, i.tick])
	elif i.ability == "bolt_end" and (i.victim or i.stopped in ["thing", "bell"]):
		landed[i.player] = landed.get(i.player, 0) + 1


func _on_judged(i: Dictionary) -> void:
	if measuring:
		rewound[0] += NetworkTime.tick - i.used
		rewound[1] += 1


func _watch_server() -> void:
	super._watch_server()
	var now := NetworkTime.tick
	for p: Node in Session.players.values():
		health_truth.get_or_add(p.id, {})[now] = p.health # as just sent, before the test touches it
		if p.health < 70 and p.alive: # nobody dies unless the test is about that
			Session.server._seats[p.id].hp = float(p.hero.health)
			p.health = p.hero.health
		elif measuring and now % 180 == p.slot * 37 % 180:
			Session.server.damage(p, 50)
		if p.hero.index == _morra:
			var t = Kite.kite(Session.things, p.slot, now)
			if t and t.track: # keyed by the tick it is sent as
				kite_truth.get_or_add(p.slot, {})[t.track.newest] = [t.pos.x, t.pos.y, t.pos.z, Kite.mode(t)]
			if args.has("charged") and measuring and now % 900 == 0:
				p.kit.charge = p.hero.charge


# ---- clients

func _think(p: Node, c: Command) -> void:
	command = c
	if _start < 0:
		_start = c.tick
	if measuring:
		ticks[phase] = ticks.get(phase, 0) + 1
		result.rtt = NetworkTimeSynchronizer.rtt * 1000.0
		result.players = Session.players.size()
		view_age[0] += c.tick - p.drawn_tick
		view_age[1] += 1
		_watch(p)
	match role:
		"morra", "rival":
			_play_morra(p, c)
		"friend":
			_wander(p, c, 3.0)
		"shooter":
			_play_shooter(p, c)


func _watch(p: Node) -> void:
	for s: RefCounted in Session.drawn_flights.all:
		if s.owner != p.slot:
			bolts_heard["%d:%d" % [s.owner, s.born]] = true
	if p.health != _health:
		_health = p.health
		health_seen.append([NetworkTime.tick, p.health])
	var at: float = Session.client.view_tick
	if Engine.get_physics_frames() % 6 == 0:
		for q: Node in Session.players.values():
			var t = Kite.kite(Session.things, q.slot, int(at))
			if q.hero.index == _morra and t and t.track and at >= t.born + 2 and t.track.sample(at):
				kite_seen.append([at, NetworkTime.tick, t.track.pos.x, t.track.pos.y, t.track.pos.z, t.track.act & 7, q.slot])


func _nearest(p: Node) -> Node:
	var best: Node = null
	for q: Node in Session.players.values():
		if q.crew != p.crew and q.alive and (not best or q.center().distance_to(p.center()) < best.center().distance_to(p.center())):
			best = q
	return best


## Walks about near home, the way somebody dodging does, sometimes out under the arcade roof.
func _wander(p: Node, c: Command, reach: float) -> void:
	var home: Vector3 = HOME[role]
	var k: int = c.tick / 70 + p.slot * 3
	var to := home + Vector3((hash(k) % 100 / 50.0 - 1.0) * reach, 0, (hash(k * 7 + 1) % 100 / 50.0 - 1.0) * reach)
	if role in ["morra", "rival"] and k % 9 == 4:
		to = Vector3(-54, 0, 0) # under the arcade
	var d: Vector3 = to - p.global_position
	if Vector2(d.x, d.z).length() > 0.6:
		c.set_direction(Vector2(d.x, d.z).normalized().rotated(c.yaw))


func _play_morra(p: Node, c: Command) -> void:
	var t = Kite.kite(Session.things, p.slot, c.tick)
	var target := _nearest(p)
	if target:
		c.aim_at(p.eye(p.drawn_frac), _drawn(target))
		if t and c.tick / 200 % 4 == 3: # sometimes at the other kite
			var theirs = Kite.kite(Session.things, target.slot, c.tick)
			if theirs and theirs.track and theirs.track.sample(p.drawn_tick):
				c.aim_at(p.eye(p.drawn_frac), theirs.track.pos)
	_wander(p, c, 3.0)
	if c.tick / 30 % 3 != 0:
		c.buttons |= Command.FIRE
	var riding: bool = p.kit.phase[Kit.TWO] == Phase.ACTIVE
	if riding:
		ridden += int(measuring)
		highest = maxf(highest, p.global_position.y)
	var beat: int = (c.tick - _start + p.slot * 97) % 420
	if beat < 40 and beat % 10 == 0 and p.kit.can_use(Kit.TWO) and t and Kite.mode(t) == Kite.FULL and not Kite.is_staked(t):
		c.buttons |= Command.ABILITY_2
		rides += int(measuring)
	var ride_no: int = (c.tick - _start + p.slot * 97) / 420
	if riding and beat in [120, 121] and ride_no % 3 == 1: # off early by jumping
		c.buttons |= Command.JUMP
	if riding and beat in [100, 101] and ride_no % 3 == 2: # or with the key
		c.buttons |= Command.ABILITY_2
	if beat in [260, 261] and p.kit.can_use(Kit.ONE):
		c.buttons |= Command.ABILITY_1
		stakes += int(measuring and beat == 260)
	if beat in [380, 381] and p.kit.phase[Kit.ONE] == Phase.ACTIVE:
		c.buttons |= Command.ABILITY_1 # reel in early
	if p.kit.can_use(Kit.ULTIMATE) and t and Kite.mode(t) == Kite.FULL and beat % 60 == 30:
		c.buttons |= Command.ULTIMATE
		cloths += int(measuring)


func _play_shooter(p: Node, c: Command) -> void:
	_wander(p, c, 1.5)
	var target := _nearest(p)
	if not target:
		return
	c.aim_at(p.eye(p.drawn_frac), _drawn(target))
	if c.tick / 150 % 3 == 0: # the kite
		for q: Node in Session.players.values():
			var t = Kite.kite(Session.things, q.slot, c.tick)
			if q.crew != p.crew and q.hero.index == _morra and t and t.track and t.track.sample(p.drawn_tick):
				c.aim_at(p.eye(p.drawn_frac), t.track.pos)
	if c.tick / 60 % 3 != 2:
		c.buttons |= Command.FIRE


func _finish() -> void:
	if Session.server:
		var slots := {}
		for p: Node in Session.players.values():
			slots[p.id] = p.slot
		result.merge({slots = slots, kite_truth = kite_truth, health_truth = health_truth, landed = landed, fired = fired, uses = uses, roles = roles, bolts = bolts})
	else:
		result.merge({rides = rides, ridden = ridden, highest = highest, stakes = stakes, cloths = cloths, fixes = Session.client.kit_fixes if Session.client else 0,
				fixes_log = fixes_log.slice(0, 40), kite_seen = kite_seen, health_seen = health_seen, hits = hits, bolts_heard = bolts_heard.keys()})
	super._finish()
