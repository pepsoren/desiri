extends "res://tests/net/net_test.gd"
## Merjensy over a bad connection: the server or one scripted client, started by merjensy.py.
## Every process writes down what it knew and when; merjensy.py compares them.

const Heroes := preload("res://heroes/list.gd")
const Kit := preload("res://abilities/kit.gd")
const Things := preload("res://abilities/things.gd")
const Ability := preload("res://abilities/ability.gd")
const Lamp := preload("res://abilities/merjensy_lamp.gd")
const Phase := Ability.Phase
const Moment := Ability.Moment

const MERJENSYS: Array[String] = ["lamper", "rival", "faker", "many"]
const START := {
	lamper = Vector3(0, 0.05, 19), rival = Vector3(4, 0.05, 4), friend = Vector3(-3, 0.05, 12), breaker = Vector3(3, 0.05, 6),
	faker = Vector3(0, 0.05, 19),
}
const SPOTS := [ # where each crew puts its lamps, among the people
	[Vector3(-3, 0, 12), Vector3(1.5, 0, 11), Vector3(-1, 0, 15), Vector3(3, 0, 14)],
	[Vector3(3, 0, 7), Vector3(-2, 0, 8), Vector3(1, 0, 5), Vector3(-4, 0, 6)],
]

var command: Command

# both
var lamps := {} # "owner:id@lands" -> {at, lands, gone, hp: [each health it had]}
var racks := {} # own command tick -> lamps on the rack (server: per player id)
var drawn := {} # player slot -> [[tick, lamps on the back], ...]
var hp := {} # own health, each value it had (server: per player id)
var throws := {} # tick -> where it goes (server: "id:tick")
var beams := {} # tick -> met something (server: "id:tick")
var outlines := [] # client: [tick, slot, on]
var seen := [] # client: [tick, on]
var outlined_ever := {} # client: slot -> true, anything it was ever told about
var _was := {}

# server
var shows := {} # "crew:slot" -> [[tick, on], ...]
var acts: Array = []
var sizes := {snapshot = 0, sum = 0, n = 0, reveals = 0, things = 0}
var most_out := {} # owner slot -> most lamps standing at once
var healed := 0.0
var leaks := 0
var _from := -1
var _killed := false
var me_at := [-1, -1] # client: own slot and crew, noted while connected


func _ready() -> void:
	if args_of("fast"): # less waiting, more to compare. The same on every machine
		var h: RefCounted = Heroes.all()[Heroes.find("merjensy")]
		h.abilities[Kit.ONE].wait = 180
		h.abilities[Kit.TWO].wait = 30
		h.abilities[Kit.ULTIMATE].cost = 420
		h.charge = 420
		h.charge_per_damage = 0.0 # what damage earns, the owner cannot foresee
	super._ready()
	NetworkTime.after_tick.connect(_after_tick)
	if Session.client:
		Session.player_added.connect(func(p: Node) -> void:
			if p.is_local:
				lamps.clear()
				p.did.connect(_on_did))
	get_tree().create_timer(float(args.warm)).timeout.connect(func() -> void:
		if Session.client:
			Session.client.kit_fixes = 0)


static func args_of(key: String) -> bool:
	return "--" + key in OS.get_cmdline_user_args()


# ---- server

func _start_server() -> void:
	super._start_server()
	var place: Callable = Session.spawn_point
	Session.spawn_point = func(p: Node) -> Transform3D:
		var out: Transform3D = place.call(p)
		if roles[p.id] == "many":
			out.origin = Vector3((p.slot % 5) * 4 - 8, 0.05, 16 if p.crew == 0 else 6)
		else:
			out.origin = START.get(roles[p.id], out.origin)
		return out
	Session.player_added.connect(func(p: Node) -> void:
		(func() -> void: Session.set_hero(p, Heroes.find("merjensy") if roles[p.id] in MERJENSYS else 0)).call_deferred())
	Session.server.acted.connect(_on_acted)
	Session.server.healed.connect(func(i: Dictionary) -> void:
		if measuring:
			healed += i.amount)
	if args.has("bots"): # more Merjensys, all of them on the server
		for i in int(args.bots):
			roles[-2 - i] = "many"
			var p: Node = Session.add_bot(func(b: Node, c: Command) -> void:
				_merjensy(b, c), i % 2)
			Session.set_hero(p, Heroes.find("merjensy"))
			p.place(Vector3(i * 3 - 8, 0.05, 17 if i % 2 == 0 else 7), 0)


func _on_judged(i: Dictionary) -> void:
	if measuring:
		rewound[0] += NetworkTime.tick - i.used
		rewound[1] += 1


func _on_acted(i: Dictionary) -> void:
	if not measuring:
		return
	var p: Node = Session.players[i.player]
	match i.ability:
		"lamp": throws["%d:%d" % [i.player, i.tick]] = [i.at.x, i.at.y, i.at.z]
		"beam": beams["%d:%d" % [i.player, i.tick]] = i.what in ["body", "thing", "bell"]
	var note := {ability = i.ability, player = i.player, tick = i.tick, at = NetworkTime.tick, alive = p.alive, role = roles.get(i.player, "many")}
	if i.has("defused"):
		note.defused = i.defused
		note.hit = i.get("hit", []).size()
	acts.append(note)


func _watch_server() -> void:
	super._watch_server()
	if measuring and _from < 0:
		_from = NetworkTime.tick
	if args.has("sturdy"):
		return
	for p: Node in Session.players.values():
		if not p.alive:
			continue
		if p.health < 90: # nobody is killed off by the others: only once, on purpose
			Session.server._seats[p.id].hp = float(p.hero.health)
			p.health = p.hero.health
		elif NetworkTime.tick % 90 == 0 and p.health > 120: # somebody always has something to heal
			Session.server.damage(p, 45)
	if measuring and not _killed and NetworkTime.tick > _from + 900:
		for p: Node in Session.players.values():
			if p.id > 0 and roles.get(p.id) == "lamper" and p.alive:
				_killed = true
				Session.server.damage(p, 999)


static func _changed(list: Array, tick: int, value: Variant) -> void:
	if list.is_empty() or list[-1][1] != value:
		list.append([tick, value])


func _note_lamps() -> void:
	var now := NetworkTime.tick
	for t: Things.Thing in Session.things.all:
		if not t.ability is Lamp:
			continue
		var key := "%d:%d@%d" % [t.owner, t.id, t.lands]
		if not lamps.has(key):
			lamps[key] = {at = [t.pos.x, t.pos.y, t.pos.z], lands = t.lands, gone = t.gone, hp = [t.health], first = now}
		else:
			lamps[key].gone = t.gone
			lamps[key].at = [t.pos.x, t.pos.y, t.pos.z]
			if lamps[key].hp[-1] != t.health:
				lamps[key].hp.append(t.health)


func _after_tick(_delta: float, _at: int) -> void:
	var now := NetworkTime.tick
	_note_lamps()
	if Session.server:
		var all: Array = Session.players.values()
		var block := Wire.write_players(now, all).size() + Session.things.write(now).size() + Session.rooms.write(now).size()
		for p: Node in all:
			var own := Wire.write_own(Session.server._seats[p.id].last, p.save()).size()
			if measuring:
				sizes.snapshot = maxi(sizes.snapshot, block + own)
				sizes.sum += block + own
				sizes.n += 1
				sizes.things = maxi(sizes.things, Session.things.write(now)[0])
				var packet: PackedByteArray = Session.reveals.packet(p.crew, p.slot, now)
				sizes.reveals = maxi(sizes.reveals, packet.size())
				var o := 1
				for i in packet[0]:
					if packet[o] == Session.reveals.OUTLINE:
						var who: Node = Session.by_slot(packet[o + 1])
						leaks += int(who != null and who.crew == p.crew)
					o += 4
			if p.id > 0 and p.hero.key == "merjensy":
				racks.get_or_add(str(p.id), {})[p._tick] = Lamp.count(p.kit, Lamp.RACK)
			_changed(drawn.get_or_add(str(p.slot), []), now, p.kit.shown() & 15)
			var seq: Array = hp.get_or_add(str(p.id), [])
			if seq.is_empty() or seq[-1] != p.health:
				seq.append(p.health)
			for crew in 2:
				if crew != p.crew:
					_changed(shows.get_or_add("%d:%d" % [crew, p.slot], []), now, Session.reveals.shows(crew, p.slot))
		var out := {}
		for t: Things.Thing in Session.things.all:
			if t.ability is Lamp and now < t.gone and t.health > 0:
				out[t.owner] = out.get(t.owner, 0) + 1
		for owner: int in out:
			most_out[str(owner)] = maxi(most_out.get(str(owner), 0), out[owner])
		return
	var me: Node = Session.local
	if not me or not measuring:
		return
	me_at = [me.slot, me.crew]
	if me.hero.key == "merjensy":
		racks[me._tick] = Lamp.count(me.kit, Lamp.RACK)
	if hp.is_empty() or hp[hp.size() - 1] != me.health:
		hp[hp.size()] = me.health
	for q: Node in Session.players.values():
		if not q.is_local and q.hero.key == "merjensy" and q.track.sample(floorf(me.drawn_tick)):
			_changed(drawn.get_or_add(str(q.slot), []), floori(me.drawn_tick), q.track.shown & 15)
		var on: bool = Session.reveals.outlined(q.slot)
		if on != _was.get(q.slot, false):
			_was[q.slot] = on
			outlines.append([now, q.slot, on])
	for key: Array in Session.reveals._here:
		if key[0] == Session.reveals.OUTLINE:
			outlined_ever[str(key[1])] = true
	var watched: bool = Session.reveals.seen_me()
	if watched != _was.get("me", false):
		_was["me"] = watched
		seen.append([now, watched])


# ---- clients

func _on_did(slot: int, moment: int, met: bool) -> void:
	if not measuring or moment != Moment.START:
		return
	if slot == Kit.TWO:
		var at: Vector3 = Session.local.kit.spot
		throws[command.tick] = [at.x, at.y, at.z]
	elif slot == Kit.WEAPON and Session.local.hero.key == "merjensy":
		beams[command.tick] = met


func _think(p: Node, c: Command) -> void:
	command = c
	if measuring and Session.client:
		result.rtt = NetworkTimeSynchronizer.rtt * 1000.0
		result.players = Session.players.size()
		result.fixes = Session.client.kit_fixes
		view_age[0] += c.tick - p.drawn_tick
		view_age[1] += 1
		ticks[phase] = ticks.get(phase, 0) + 1
	match role:
		"lamper", "rival": _merjensy(p, c)
		"friend": _friend(p, c)
		"breaker": _breaker(p, c)
		"faker": _faker(p, c)


func _enemy(p: Node) -> Node:
	var best: Node = null
	for q: Node in Session.players.values():
		if q.crew != p.crew and q.alive and (not best or q.global_position.distance_to(p.global_position) < best.global_position.distance_to(p.global_position)):
			best = q
	return best


func _go(c: Command, from: Vector3, to: Vector3) -> void:
	var d := Vector2(to.x - from.x, to.z - from.z)
	if d.length() > 0.5:
		c.set_direction(d.normalized().rotated(c.yaw))


## Throws three lamps and moves the oldest, feeds one, bursts one, beams, lights everything, and walks
## over its lamps now and then. One round of it every 8 s.
func _merjensy(p: Node, c: Command) -> void:
	var at: int = (c.tick + p.slot * 37) % 480
	var spots: Array = SPOTS[p.crew]
	var enemy := _enemy(p)
	var mine: Array = []
	for t: Things.Thing in Session.things.all:
		if t.owner == p.slot and t.ability is Lamp and t.stands(c.tick) and t.health > 0:
			mine.append(t)
	var eye: Vector3 = p.eye(p.drawn_frac)
	if at < 200 and at % 50 < 8:
		c.aim_at(p.eye(), spots[(at / 50 + c.tick / 480) % 4] + Vector3(p.slot % 3 - 1, 0, 0))
		if at % 50 >= 4:
			c.buttons |= Command.ABILITY_2
	elif at >= 200 and at < 270 and not mine.is_empty():
		c.aim_at(eye, mine[c.tick / 480 % mine.size()].pos + Vector3(0, 0.35, 0))
		c.buttons |= Command.FIRE
	elif at >= 270 and at < 300 and not mine.is_empty():
		c.aim_at(p.eye(), mine[c.tick / 480 % mine.size()].pos + Vector3(0, 0.35, 0))
		if at >= 280:
			c.buttons |= Command.ABILITY_1
	elif at >= 340 and at < 348 and p.kit.can_use(Kit.ULTIMATE):
		c.buttons |= Command.ULTIMATE
	elif enemy:
		c.aim_at(eye, enemy.view.global_position + Vector3(0, 1, 0) if Session.client else enemy.center())
		c.buttons |= Command.FIRE
	if at >= 380 and at < 470 and not mine.is_empty(): # over to one, and on to it
		_go(c, p.global_position, mine[0].pos)
	else: # about the place, not too far from the lamps
		var home: Vector3 = Vector3(sin(c.tick * 0.02 + p.slot) * 5, 0, (16 if p.crew == 0 else 5) + cos(c.tick * 0.031) * 2)
		_go(c, p.global_position, home)


## Walks among its crew's lamps and shoots at what it sees of theirs.
func _friend(p: Node, c: Command) -> void:
	var spots: Array = SPOTS[p.crew]
	_go(c, p.global_position, spots[c.tick / 150 % 4])
	var enemy := _enemy(p)
	if enemy and c.tick / 70 % 3 == 0:
		c.aim_at(p.eye(p.drawn_frac), enemy.view.global_position + Vector3(0, 1, 0))
		c.buttons |= Command.FIRE


## Shoots the other crew's lamps, and its people.
func _breaker(p: Node, c: Command) -> void:
	_go(c, p.global_position, SPOTS[p.crew][c.tick / 200 % 4])
	var lamp: Things.Thing = null
	for t: Things.Thing in Session.things.all:
		if t.crew != p.crew and t.ability is Lamp and t.stands(c.tick) and t.health > 0:
			lamp = t
	var enemy := _enemy(p)
	if lamp and c.tick / 90 % 3 == 0:
		c.aim_at(p.eye(p.drawn_frac), lamp.pos + Vector3(0, 0.35, 0))
		c.buttons |= Command.FIRE
	elif enemy and c.tick / 90 % 3 == 1:
		c.aim_at(p.eye(p.drawn_frac), enemy.view.global_position + Vector3(0, 1, 0))
		c.buttons |= Command.FIRE


## Says nothing ever has to wait, its rack is full and its ultimate ready.
func _faker(p: Node, c: Command) -> void:
	if p.hero.key != "merjensy":
		return
	p.kit.phase.fill(Phase.READY)
	p.kit.charge = p.hero.charge
	for i in Lamp.COUNT:
		p.kit.memory[i] = 0
	var spots: Array = SPOTS[0]
	c.aim_at(p.eye(), spots[c.tick / 7 % 4])
	c.buttons = [Command.ABILITY_2, 0, Command.ABILITY_1, 0, Command.ULTIMATE, Command.FIRE][c.tick % 6]
	if c.tick % 6 == 2: # at a lamp, for Overload
		for t: Things.Thing in Session.things.all:
			if t.owner == p.slot and t.ability is Lamp and t.stands(c.tick):
				c.aim_at(p.eye(), t.pos + Vector3(0, 0.35, 0))


func _finish() -> void:
	result.lamps = lamps
	result.racks = racks
	result.drawn = drawn
	result.hp = hp
	result.throws = throws
	result.beams = beams
	result.outlines = outlines
	result.seen = seen
	result.outlined_ever = outlined_ever
	result.shows = shows
	result.acts = acts
	result.sizes = sizes
	result.most_out = most_out
	result.healed = healed
	result.leaks = leaks
	result.slot = me_at[0]
	result.crew = me_at[1]
	super._finish()
