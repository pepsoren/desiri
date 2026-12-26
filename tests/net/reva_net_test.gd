extends "res://tests/net/net_test.gd"
## Reva over a bad connection, on the real map: the server or one scripted client, started by reva.py. Two of
## them (one a crew: a mirror) throw, dash, run and go unseen; two others walk, jump and shoot at them. Everyone
## writes down what it knew and when, and each client every word it was sent about where a Reva is.

const Heroes := preload("res://heroes/list.gd")
const Kit := preload("res://abilities/kit.gd")
const Blade := preload("res://abilities/reva_blade.gd")
const Phase := preload("res://abilities/ability.gd").Phase
const ClientSide := preload("res://net/client_side.gd")

const REVAS: Array[String] = ["blade", "rival"]
const START := {blade = Vector3(-63, 0.05, -5), rival = Vector3(-60, 0.05, 6), friend = Vector3(-64, 0.05, -10), walker = Vector3(-59, 0.05, 10)}
const SPOTS: Array[Vector3] = [Vector3(-63, 0, -9), Vector3(-59, 0, 9), Vector3(-64, 0, 6), Vector3(-59, 0, -5), Vector3(-62, 0, 1)]


## Takes down what a snapshot says of each Reva that is not oneself, before it is used.
class Spy extends "res://net/client_side.gd":
	var heard := [] # [server tick, slot, x, y, z as sent, act, shown]

	func receive(b: PackedByteArray) -> void:
		var me: Node = Session.local
		if me and b.size() > 5:
			var o := 5
			for i in b[4]:
				var p: Node = Session.by_slot(b[o])
				if p and p != me and p.hero.key == "reva":
					heard.append([b.decode_u32(0), int(b[o]), b.decode_s16(o + 2), b.decode_s16(o + 4), b.decode_s16(o + 6), int(b[o + 12]), int(b[o + 13])])
				o += 14
		super.receive(b)


# server
var acts: Array = []
var seen := {} # "viewer id:slot" -> {tick: [hidden, x, y, z]}
var places := {} # id -> {own command tick: [x, y, z]}
# clients
var spy: Spy
var mine := {} # own command tick -> [x, y, z]
var blade := {} # own command tick -> [state, x, y, z] while it is out
var dashing := {} # own command ticks in a dash
var drawn := {} # command tick -> {id: place of the other crew as drawn}
var saw := [] # [command tick, id, back]: the blade through somebody on this screen
var fixes_log := []
var unseen_ticks := 0
var _legs := {} # "serial:back:id"


func _ready() -> void:
	var h: RefCounted = Heroes.all()[Heroes.find("reva")]
	if "--fast" in OS.get_cmdline_user_args(): # less waiting, more to compare. The same on every machine
		h.abilities[Kit.ALT].wait = 90
		h.abilities[Kit.ONE].wait = 120
		h.abilities[Kit.ULTIMATE].cost = 240
		h.abilities[Kit.ULTIMATE].active = 300
		h.charge = 240
		h.charge_per_damage = 0.0 # nobody can foresee these: the server's word comes later
	phase = "all"
	super._ready()
	get_tree().create_timer(float(args.warm)).timeout.connect(func() -> void:
		if Session.client:
			Session.client.kit_fixes = 0)


func _build() -> void:
	var map: Node3D = preload("res://map/map.tscn").instantiate()
	map.doors_open = true
	add_child(map)


# ---- server

func _start_server() -> void:
	super._start_server()
	var place: Callable = Session.spawn_point
	Session.spawn_point = func(p: Node) -> Transform3D:
		var out: Transform3D = place.call(p)
		out.origin = START.get(roles[p.id], out.origin)
		return out
	Session.player_added.connect(func(p: Node) -> void:
		(func() -> void: Session.set_hero(p, Heroes.find("reva") if roles[p.id] in REVAS else 0)).call_deferred())
	Session.server.acted.connect(_on_acted)
	NetworkTime.after_tick.connect(_note_server)


func _heal() -> void:
	for p: Node in Session.players.values():
		if Session.server._seats.has(p.id) and p.alive:
			Session.server._seats[p.id].hp = float(p.hero.health)
			p.health = p.hero.health


func _on_judged(_i: Dictionary) -> void:
	_heal()


func _on_acted(i: Dictionary) -> void:
	_heal()
	if measuring:
		var out := i.duplicate()
		if out.has("at"):
			out.at = [out.at.x, out.at.y, out.at.z]
		acts.append(out)


## Every tick, as it was sent: who may not know where a Reva is, and where that one is.
func _note_server(_delta: float, _tick: int) -> void:
	var now: int = Session.server.now()
	for p: Node in Session.players.values():
		if p.hero.key != "reva":
			continue
		var at: Vector3 = p.global_position
		places.get_or_add(p.id, {})[p._tick] = [at.x, at.y, at.z]
		for q: Node in Session.players.values():
			if q != p:
				seen.get_or_add("%d:%d" % [q.id, p.slot], {})[now] = [int(Session.server.hidden(q, p)), at.x, at.y, at.z]


# ---- clients

func _start_client() -> void:
	super._start_client()
	spy = Spy.new(Session)
	Session.client = spy
	Session.player_added.connect(func(p: Node) -> void:
		if p == Session.local:
			p.corrected.connect(func(m: float) -> void:
				if measuring and fixes_log.size() < 40:
					fixes_log.append([p._tick, snappedf(m, 0.001), snapped(p.global_position, Vector3.ONE * 0.01), p.kit.phase[Kit.ALT]])))


func _think(p: Node, c: Command) -> void:
	result.hero = p.hero.key # kept: by the end the server has gone and taken the players with it
	result.crew = p.crew
	_note_own(p)
	if measuring and Session.client:
		ticks["all"] = ticks.get("all", 0) + 1
		result.rtt = NetworkTimeSynchronizer.rtt * 1000.0
		result.players = Session.players.size()
		result.fixes = Session.client.kit_fixes
		view_age[0] += c.tick - p.drawn_tick
		view_age[1] += 1
	if p.hero.key == "reva":
		_reva(p, c)
	else:
		_runner(p, c)


## What this machine holds after its last command, and what it saw then.
func _note_own(p: Node) -> void:
	var t: int = p._tick
	var others := {}
	for q: Node in Session.players.values():
		if q.crew != p.crew and q.alive and q.view.visible:
			others[q.id] = q.view.global_position
	drawn[t + 1] = others
	if not measuring or p.hero.key != "reva" or not p.alive:
		return
	var at: Vector3 = p.global_position
	mine[t] = [at.x, at.y, at.z]
	if p.kit.phase[Kit.ALT] == Phase.ACTIVE:
		dashing[t] = true
	if p.kit.unseen():
		unseen_ticks += 1
	if not Blade.is_out(p.kit):
		return
	var b := Blade.take(p.kit, Blade.AT)
	var state: int = p.kit.memory[Blade.STATE]
	blade[t] = [state, b.x, b.y, b.z]
	var was: Array = blade.get(t - 1, [])
	var from := Vector3(was[1], was[2], was[3]) if was else Blade.take(p.kit, Blade.FROM)
	for id: int in drawn.get(t, {}):
		var q: Node = Session.players.get(id)
		var key := "%d:%d:%d" % [p.kit.memory[Blade.SERIAL], int(state == Blade.BACK), id]
		if q and not _legs.has(key) and Gun.body_hit(from, b, drawn[t][id], q.hero.body_radius - 0.1, q.hero.body_height - 0.2) >= 0.0:
			_legs[key] = true
			saw.append([t, id, state == Blade.BACK])


func _enemy(p: Node) -> Node:
	var best: Node = null
	for q: Node in Session.players.values():
		if q.crew != p.crew and q.alive and q.view.visible and (not best or q.global_position.distance_to(p.global_position) < best.global_position.distance_to(p.global_position)):
			best = q
	return best


func _go(p: Node, c: Command, to: Vector3) -> void:
	var d: Vector3 = to - p.global_position
	if Vector2(d.x, d.z).length() > 0.8:
		var local := Basis(Vector3.UP, -c.yaw) * Vector3(d.x, 0, d.z).normalized()
		c.set_direction(Vector2(local.x, local.z))


## Throws at whoever is there, dashes every way (from the ground and from a jump, and toward the blade on
## its way back), runs on Rush and goes unseen whenever it is full.
func _reva(p: Node, c: Command) -> void:
	var enemy := _enemy(p)
	var turn: int = (c.tick + p.slot * 101) % 600
	if enemy:
		c.aim_at(p.eye(), enemy.view.global_position + Vector3(0, 1.0, 0))
	else:
		c.yaw = sin(c.tick * 0.02 + p.slot) * PI
	_go(p, c, SPOTS[(c.tick / 100 + p.slot * 2) % SPOTS.size()])
	var coming: bool = p.kit.memory[Blade.STATE] == Blade.BACK
	if enemy and c.tick % 75 < 4:
		c.buttons |= Command.FIRE
	if p.kit.can_use(Kit.ALT) and (c.tick % 100 < 3 or coming and c.tick % 7 == 0):
		c.buttons |= Command.ALT
		if not coming:
			c.yaw += [0.0, PI, PI / 2, -PI / 2][(c.tick / 100) % 4]
			c.pitch = 0.4 if c.tick / 100 % 3 == 0 else 0.0
	if c.tick % 170 < 3:
		c.buttons |= Command.JUMP
	if p.kit.can_use(Kit.ONE) and turn % 200 < 3:
		c.buttons |= Command.ABILITY_1
	if p.kit.can_use(Kit.ULTIMATE) and turn > 300 and c.tick % 30 < 3:
		c.buttons |= Command.ULTIMATE
	if p.kit.unseen() and turn < 300:
		c.buttons &= ~Command.FIRE # stays out of sight a while


func _runner(p: Node, c: Command) -> void:
	var enemy := _enemy(p)
	var goal: Vector3 = SPOTS[(c.tick / 130 + p.slot) % SPOTS.size()]
	if enemy:
		c.aim_at(p.eye(), enemy.view.global_position + Vector3(0, 1.0, 0))
		_go(p, c, goal)
		if c.tick % 80 < 20:
			c.buttons |= Command.FIRE
	else:
		_walk(p, c, goal)
	if (c.tick + p.slot * 37) % 110 < 3:
		c.buttons |= Command.JUMP


func _finish() -> void:
	result.fixes_log = fixes_log
	if Session.server:
		result.acts = acts
		result.seen = seen
		result.places = places
		result.role_ids = roles
	else:
		result.heard = spy.heard if spy else []
		result.mine = mine
		result.blade = blade
		result.dashing = dashing.keys()
		result.saw = saw
		result.unseen_ticks = unseen_ticks
	super._finish()
