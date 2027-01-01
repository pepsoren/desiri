extends Node
## The loop round the rounds: starts them sooner once everyone has chosen, leaves base practice behind
## when the doors open, keeps everyone's numbers, hears who says Again, and says goodbye. A child
## of Game at the same path on every machine.

const Player := preload("res://player/player.gd")
const Heroes := preload("res://main/heroes_link.gd")
const Shop := preload("res://main/shop.gd")

## The best numbers of a match, in the order shown.
const NUMBERS := ["hauled", "healed", "damage", "steals"]
## What the table at the end has of everyone, in its order; seconds for "cart", the time at the cart or on the point.
const COLUMNS := ["kills", "deaths", "assists", "damage", "taken", "healed", "shielded", "cart"]

var game: Node
var numbers := {} ## Server: id -> {hauled (metres), healed, damage, steals, assists, taken, shielded, cart (seconds)}
var table: Array = [] ## Every machine: of the match just ended, [{id, name, crew, hero, items, and COLUMNS}], see _rows().
var best: Array = [] ## Server: [{key, id, name, crew, hero, value}] of the match just ended.
var again := {} ## Server: id -> true, said Again.
var _leaving := false

var _server: RefCounted # the one whose signals are heard


func _ready() -> void:
	game.happened.connect(func(e: Dictionary) -> void:
		if e.type == "match_end":
			table = e.get("table", [])
		elif e.type == "match_start":
			table = [])


# ---- server

## A client that hears nothing from the server for this long gives up, rather than standing in a frozen
## world.
const SILENCE := 8.0

var _heard := -1
var _quiet_for := 0.0


func _process(dt: float) -> void:
	if not Session.client or Session.server or not Session.local:
		_heard = -1
		_quiet_for = 0.0
		return
	var newest: int = Session.client.newest
	_quiet_for = 0.0 if newest != _heard else _quiet_for + minf(dt, 0.25) # a stall of our own is not its silence
	_heard = newest
	if _quiet_for > SILENCE:
		_quiet_for = 0.0
		Session._close("Lost the server")


## Once a tick, after the rules have stepped and before anything is told.
func tick() -> void:
	var rules: RoundRules = game.rules
	var server: RefCounted = Session.server
	if server != _server:
		_listen(server)
	Session.set_veil(RoundRules.is_shut(rules.phase))
	if rules.phase != RoundRules.Phase.PICK: # nobody sees anybody yet
		_dress_the_undecided(rules.choosing())
	match rules.phase:
		RoundRules.Phase.PICK:
			if everyone_locked():
				rules.hurry(Tuning.PICK_READY_TIME)
		RoundRules.Phase.VOTE:
			if everyone_chose():
				rules.hurry(Tuning.FIRST_READY_TIME if rules.round_number == 1 else Tuning.READY_TIME)
		RoundRules.Phase.PLAY:
			_count_hauling(rules)
			_count_presence(rules)
		RoundRules.Phase.MATCH_END:
			var people := _people()
			if people and people.all(func(id: int) -> bool: return again.has(id)):
				rules.hurry(Tuning.AGAIN_TIME)


## Nobody stands about as the bare stand-in. Behind the doors whoever has not locked yet wears the
## hero they are looking at, or one still free; later, someone just arrived wears the one dealt them.
func _dress_the_undecided(shut: bool) -> void:
	var picks: RefCounted = game.picks.rules
	for id: int in Session.players:
		if id < 0 and not game.bot_heroes:
			continue
		var p: Player = Session.players[id]
		var pick: Dictionary = picks.picks.get(id, {})
		if pick.is_empty() or pick.locked or not (shut or p.hero.index == 0) or not Session.server._seats.has(id):
			continue
		var index: int = pick.hero
		if index < 0 and shut:
			index = _free_hero(p)
		if index >= 0:
			Session.set_hero(p, Heroes.game_index(index))


func _free_hero(p: Player) -> int:
	var taken := {}
	for q: Player in Session.players.values():
		if q != p and q.crew == p.crew:
			taken[q.hero.key] = true
	for i in Heroes.list().size():
		if not taken.has(Heroes.list()[i].key):
			return i
	return 0


## Every person in the game has a hero and a way home: nothing left to wait for. False without people.
func everyone_chose() -> bool:
	var picks: RefCounted = game.picks.rules
	var people := _people()
	for id: int in people:
		var p: Player = Session.players[id]
		if not picks.picks.get(id, {}).get("locked", false) or not game.rules.has_voted(id, p.crew):
			return false
	return not people.is_empty()


func everyone_locked() -> bool:
	var people := _people()
	return not people.is_empty() and people.all(func(id: int) -> bool: return game.picks.rules.picks.get(id, {}).get("locked", false))


func _people() -> Array:
	return Session.players.keys().filter(func(id: int) -> bool: return id > 0)


func on_event(e: Dictionary) -> void:
	match e.type:
		"play_start":
			_fresh_start()
		"match_start":
			numbers.clear()
			best = []
			again.clear()
		"stolen":
			var at: Vector3 = game.rules.cart_pos
			for p: Player in Session.players.values():
				if p.crew == e.crew and p.alive and _flat(p.global_position, at) <= Tuning.CART_REACH:
					_add(p.id, "steals", 1.0)
		"match_end":
			again.clear()
			best = _best()


## What was tried out behind the doors does not come along: everyone starts whole, with nothing placed.
func _fresh_start() -> void:
	Session.things.clear(-1, game.now)
	Session.server.drop_shots()
	for p: Player in Session.players.values():
		p.kit.reset()
		p.ammo = p.hero.gun.mag if p.hero.gun else 0
		p.reload_end = -1
		Session.server.refit(p)


func _listen(server: RefCounted) -> void:
	_server = server
	numbers.clear()
	server.harmed.connect(func(by: int, victim: int, amount: float) -> void:
		if by != victim and Session.players.has(by):
			_add(by, "damage", amount)
		if Session.players.has(victim):
			_add(victim, "taken", amount))
	server.kept.connect(func(by: int, amount: float) -> void: _add(by, "shielded", amount))
	server.deeds.earned.connect(func(id: int, kind: String, amount: float) -> void:
		if kind == "assist":
			_add(id, "assists", amount))
	server.healed.connect(func(info: Dictionary) -> void:
		if info.healer != info.target:
			_add(info.healer, "healed", info.amount))


func _count_hauling(rules: RoundRules) -> void:
	if not rules.cart_moving:
		return
	var metres := MapData.route_length(rules.routes[rules.path_crew]) / Tuning.HAUL_TIME / 60.0
	for p: Player in Session.players.values():
		if p.crew == rules.holder and p.alive and _flat(p.global_position, rules.cart_pos) <= Tuning.CART_REACH:
			_add(p.id, "hauled", metres)


func _count_presence(rules: RoundRules) -> void:
	for p: Player in Session.players.values():
		if p.alive and Shop.at_work(rules, p.global_position):
			_add(p.id, "cart", 1.0 / 60.0)


## Everyone's row for the end of the match. Names and heroes are kept: who leaves then stays in it.
func rows() -> Array:
	var out := []
	for id: int in Session.players:
		var p: Player = Session.players[id]
		var known: Dictionary = game.roster.get(id, {})
		var mine: Dictionary = numbers.get(id, {})
		var purse: RefCounted = game.shop.rules.purses.get(id) if game.shop.rules else null
		var row := {"id": id, "name": known.get("name", ""), "crew": p.crew, "hero": p.hero.key, "items": purse.items.duplicate() if purse else PackedByteArray()}
		for key: String in COLUMNS:
			row[key] = known.get(key, 0) if key in ["kills", "deaths"] else roundi(mine.get(key, 0.0))
		out.append(row)
	return out


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _add(id: int, key: String, amount: float) -> void:
	var mine: Dictionary = numbers.get_or_add(id, {})
	mine[key] = mine.get(key, 0.0) + amount


func _best() -> Array:
	var out := []
	for key: String in NUMBERS:
		var top := 0
		var value := 0.0
		for id: int in numbers:
			if Session.players.has(id) and numbers[id].get(key, 0.0) > value:
				value = numbers[id][key]
				top = id
		if top != 0 and roundi(value) > 0:
			var p: Player = Session.players[top]
			out.append({"key": key, "id": top, "name": game.roster.get(top, {}).get("name", ""), "crew": p.crew,
					"hero": p.hero.key, "value": roundi(value)})
	return out


## Adds to a state on its way out.
func decorate(state: Dictionary) -> void:
	if state.phase == RoundRules.Phase.MATCH_END:
		state.best = best
		state.again = again.keys()
		state.people = _people().size()


func reset() -> void:
	numbers.clear()
	table = []
	best = []
	again.clear()


# ---- this machine

func say_again() -> void:
	if game.rules:
		if Session.local:
			again[Session.local.id] = true
	elif Session.client and Session.local:
		_again.rpc_id(1)


## Leaves the game, telling the others first if they are playing on this machine. A host is gone a
## moment later, not at once: await it before quitting.
func leave() -> void:
	if _leaving:
		return
	if Session.server and not multiplayer.get_peers().is_empty():
		_leaving = true
		_bye.rpc()
		# They go of their own accord once they have it. Closing first can lose it: a goodbye that is
		# read in the same breath as the disconnect is thrown away.
		var until := Time.get_ticks_msec() + 500
		while not multiplayer.get_peers().is_empty() and Time.get_ticks_msec() < until:
			await get_tree().process_frame
		_leaving = false
	Session.leave()


# ---- messages

@rpc("any_peer", "call_remote", "reliable")
func _again() -> void:
	if not Session.allow():
		return
	var id := multiplayer.get_remote_sender_id()
	if Session.server and Session.players.has(id):
		again[id] = true


@rpc("authority", "call_remote", "reliable")
func _bye() -> void:
	Session.refusal = "Host left" # the disconnect can be right behind this
	(func() -> void:
		if Session.client:
			Session._close("Host left")).call_deferred()
