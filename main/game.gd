extends Node
## Joins the session to the round rules. The server half runs the round, the bots and respawns, and
## sends each client what its own crew may know. The client half keeps the last of that in `state`.
## This node sits at the same path on every machine so the messages find it.

const Bots := preload("res://bots/bots.gd")
const Player := preload("res://player/player.gd")
const Picks := preload("res://main/picks.gd")
const Shop := preload("res://main/shop.gd")
const HeroesLink := preload("res://main/heroes_link.gd")
const Flow := preload("res://main/flow.gd")
const Lobby := preload("res://main/lobby.gd")
const Locker := preload("res://main/locker.gd")
const Pings := preload("res://main/pings.gd")
const Talk := preload("res://main/talk.gd")
const Cart := preload("res://sim/cart.gd")
const Parcel := preload("res://net/parcel.gd")
const Names := preload("res://net/names.gd")
const CITY := preload("res://map/map.tscn")
const TerrainMap := preload("res://map/terrain_map.gd")
const YardMap := preload("res://map/yard/yard_map.gd")

const LOAD_PATIENCE := 45 * 60 # ticks the first clock waits, at most, for those still loading
const HERE_PATIENCE := 20 * 60 # and the choosing of heroes, for those still on their way in
const STATE_EVERY := 3 # ticks: 20 a second
const DT := 1.0 / 60.0
const BOT_NAMES := ["Rusk", "Vale", "Moss", "Kettle", "Brin", "Ash", "Pike", "Dover", "Tarn", "Quill", "Sable", "Wren"]

signal state_changed
signal map_changed ## Another map is up: `map` is new, and MapData speaks of it.
signal happened(event: Dictionary) ## captured, stolen, tunnels, round_end, match_end, match_start
signal roster_changed

var map: Node3D
var map_wanted := "" ## The map this machine plays on when it runs the game: one of MapData.MAPS. "": the one that is up.
var map_turns := false ## Another one after every match.
var picks := Picks.new() ## Who plays which hero.
var flow := Flow.new() ## The loop round the rounds.
var lobby := Lobby.new() ## Where a hosted match waits for its people.
var shop := Shop.new() ## Scrap, items and cards.
var pings := Pings.new() ## What one of a crew points out to the others.
var talk := Talk.new() ## What the heroes say to each other.
var locker := Locker.new() ## What this machine's player has earned: levels, crates, skins.
var earned := {} ## By the match just ended: {points, levels}. Empty before it has.
var state := {} ## RoundRules.public_state() of this machine's crew, plus "tick".
var roster := {} ## id -> {name, crew, bot, kills, deaths}
var my_name := "Player"
var at_house := false ## The game joined last was on the shared server.
var my_hero := "" ## The one last played here: friends in a lobby see it. "": none yet.
var take_hero := "" ## Asked for as soon as this machine's player is in.

# server
var rules: RoundRules
var names := {} ## id -> what they were called in the lobby.
var bots: Bots
var champ_select := false ## Matches begin with the choosing of heroes, before anybody stands in the map. The game itself sets it (main/main.gd).
var bot_heroes := true ## Bots wear what they pick. Off, tests give them heroes by hand.
var bot_count := Tuning.TEAM_SIZE * 2 ## As many as there is room for.
var bot_level := "normal": ## One of bots/level.gd's NAMES. Counts at once, on the machine that hosts.
	set(name):
		bot_level = name if name in Bots.Level.NAMES else Bots.Level.USUAL
		if bots:
			bots.set_level(bot_level)
var seed_value := -1
var practice: Node ## main/practice.gd while this machine practises alone, else null.
var test := {} ## Only with --test: skip_vote, cart [crew, fraction], tp Vector3, end (seconds).
var now := 0
var loading_here := false ## The loading screen is up on this machine (ui/loading.gd).
var _loading := {} # peer id -> true: has not said it is ready yet
var _held := 0 # ticks the first clock has waited, this match
var _far := {} # server: peer id -> how far their loading is, 0..100, during GATHER

var keep_record := false ## Tests: remember everything the server sends.
var record: Array = []

var _maps := {} # key -> the maps made so far; only the one that is up is in the tree
var _pending := {} # peer id -> true: joining, a place is held for them
var _tunnels := [false, false]
var _key: Array = []
var _parts := PackedByteArray() # of a message still arriving
var _bot_votes := {} # bot id -> tick
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	picks.name = "Picks"
	picks.game = self
	add_child(picks)
	flow.name = "Flow"
	flow.game = self
	add_child(flow)
	shop.name = "Shop"
	shop.game = self
	add_child(shop)
	lobby.name = "Lobby"
	lobby.game = self
	add_child(lobby)
	pings.name = "Pings"
	pings.game = self
	add_child(pings)
	talk.name = "Talk"
	talk.game = self
	add_child(talk)
	happened.connect(_earn)
	Meet.game = self
	picks.decided.connect(func(id: int, _hero: int) -> void: _wear(id))
	picks.changed.connect(_dress_all)
	Session.spawn_point = _spawn
	NetworkTime.on_tick.connect(func(_dt: float, at: int) -> void: tick(at))
	Session.player_added.connect(_on_added)
	Session.player_removed.connect(_on_removed)
	Session.player_died.connect(_on_died)
	Session.cleared.connect(reset)
	multiplayer.peer_connected.connect(_on_peer)
	multiplayer.peer_disconnected.connect(func(id: int) -> void:
		_pending.erase(id)
		_loading.erase(id))


# ---- starting

## Dedicated server, or with `with_player` a game this machine also plays in.
## `bind`: see Session.serve().
func start(port: int, with_player: bool, bind := "*") -> Error:
	Session.leave()
	prepare()
	var err: Error = Session.host(port, bind) if with_player else Session.serve(port, Session.MAX_PLAYERS, bind)
	if err != OK:
		reset()
	return err


## Puts a map up in place of the one that is. Everything that stands on it goes.
func use_map(key: String) -> void:
	if key == MapData.key or key not in MapData.MAPS and key != MapData.YARD:
		return
	var old := map
	_maps[MapData.key] = old
	MapData.use(key)
	map = ready_map(key)
	Session.things.clear(-1, now)
	Session.cart.clear()
	var at := old.get_parent()
	at.remove_child(old)
	map.name = "Map"
	map.doors_open = old.doors_open
	at.add_child(map)
	at.move_child(map, 0)
	if bots:
		bots.new_ground(map.get_world_3d().direct_space_state)
	map_changed.emit()


## Makes a map without putting it up, so that this takes no time later.
func ready_map(key: String) -> Node3D:
	if not _maps.has(key):
		if key == "city":
			_maps[key] = CITY.instantiate()
		else:
			_maps[key] = YardMap.new() if key == MapData.YARD else TerrainMap.new()
			_maps[key].terrain = MapData.ground(key)
	return _maps[key]


func _next_map() -> String:
	return MapData.MAPS[(MapData.MAPS.find(MapData.key) + 1) % MapData.MAPS.size()] if map_turns else MapData.key


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for m: Variant in _maps.values(): # one of them may be gone already
			if is_instance_valid(m) and not m.is_inside_tree():
				m.free()


## The server's state, without a network. start() uses it, and so do tests that tick by hand.
func prepare() -> void:
	reset()
	if seed_value >= 0:
		_rng.seed = seed_value
	use_map(map_wanted)
	if map_turns:
		for key in MapData.MAPS:
			ready_map(key)
	rules = RoundRules.new(seed_value)
	if champ_select:
		rules.pick_first()
	picks.start(seed_value)
	Session.rooms.reset(false)
	Session.cart.clear()
	bots = Bots.new(Session, map.get_world_3d().direct_space_state, seed_value)
	bots.set_level(bot_level)


func join(address: String, port: int) -> Error:
	Session.leave()
	reset()
	return Session.join(address, port)


## The way in that `door` (net/door.gd) found to the shared server, or to the private room there that `code` names.
func join_house(door: Node, code := "") -> Error:
	Session.leave()
	reset()
	at_house = true
	return door.join(code)


## The way in that Meet found to a game on somebody's computer: net/link.gd listens on that port here.
func join_link(port: int) -> Error:
	Session.leave()
	reset()
	return Session.join("127.0.0.1", port, false)


func reset() -> void:
	at_house = false
	earned = {}
	picks.reset()
	flow.reset()
	pings.reset()
	talk.reset()
	rules = null
	bots = null
	names = {}
	state = {}
	roster = {}
	_pending = {}
	_loading = {}
	_far = {}
	_held = 0
	_tunnels = [false, false]
	_key = []
	_parts.clear()
	_bot_votes = {}
	if map:
		map.doors_open = true


## A match played to its end is worth something, on the machine of whoever played it.
func _earn(e: Dictionary) -> void:
	if e.type == "match_start":
		earned = {}
	if e.type != "match_end" or not Session.local or practice or not locker.on:
		return
	for row: Dictionary in e.get("table", []):
		if row.id == Session.local.id:
			var amount := Locker.worth(row, e.winner == row.crew)
			earned = {"points": amount, "levels": locker.earn(amount)}
			locker.save()


func vote(route: int) -> void:
	if rules:
		if Session.local:
			rules.cast_vote(Session.local.id, Session.local.crew, route)
			_publish(true)
	elif Session.client and Session.local:
		_vote.rpc_id(1, route)


# ---- heroes

## Puts the hero the pick gave `id` on their player. During the vote only their own crew is told, see
## net/veil.gd.
func _wear(id: int, again := false) -> void:
	if not rules or not Session.server or not picks.rules:
		return
	var p: Player = Session.players.get(id)
	var pick: Dictionary = picks.rules.picks.get(id, {})
	if rules.phase == RoundRules.Phase.PICK: # once it is over they all put it on
		return
	if not p or pick.is_empty() or pick.hero < 0 or p.id < 0 and not bot_heroes:
		return
	if not Session.server._seats.has(id): # still being added: once it has a seat
		if not again:
			_wear.call_deferred(id, true)
		return
	Session.set_hero(p, HeroesLink.game_index(pick.hero))


func _dress_all() -> void:
	for p: Player in Session.players.values():
		_dress(p)


## Every machine: puts on `p` what the pick says they wear. Not while nobody is seen: a body takes time to build.
func _dress(p: Player) -> void:
	if practice or state.get("phase", -1) == RoundRules.Phase.PICK:
		return
	if picks.view.has(p.id): # during a vote nothing is said of the other crew
		p.wear(HeroesLink.hero(picks.hero_of(p.id)).get("key", ""), picks.skin_of(p.id, "outfit"), picks.skin_of(p.id, "weapon"))


## --hero=key: take it as soon as this machine's player is in.
func _ask_for_mine() -> void:
	var index := HeroesLink.find(take_hero)
	if index >= 0:
		picks.ask(index, true)


# ---- loading

## Whether `id`'s machine is still behind its loading screen.
func still_loading(id: int) -> bool:
	if Session.local and id == Session.local.id:
		return loading_here
	return _loading.has(id) and id in multiplayer.get_peers()


## The loading screen of this machine is done: the server is told.
func loaded() -> void:
	loading_here = false
	if Session.server:
		if Session.local:
			_is_in(Session.local.id)
	elif Session.client and Session.local:
		_ready_to_play.rpc_id(1)


## This machine shows the choosing of heroes: the server is told, and waits for it no longer.
func seated() -> void:
	loading_here = false
	if Session.client and not Session.server and Session.local:
		_here.rpc_id(1)


## How far this machine's loading is, for everybody's screen: 0..1.
func loading_far(share: float) -> void:
	var far := clampi(roundi(share * 100.0), 0, 100)
	if Session.server:
		if Session.local:
			_far[Session.local.id] = far
	elif Session.client and Session.local:
		_far_now.rpc_id(1, far)


## The clock of a match's first closed doors waits for the slow ones, so nobody misses their pick. Not for ever:
## a machine that never says so costs the others LOAD_PATIENCE, once. So does the choosing of heroes for those who
## are not in yet; where that comes first, the doors have nobody left to wait for.
func _hold_the_clock() -> bool:
	if rules.phase != (RoundRules.Phase.PICK if rules.picking else RoundRules.Phase.VOTE) or rules.round_number != 1 \
			or _held >= (HERE_PATIENCE if rules.picking else LOAD_PATIENCE) or test.has("skip_vote"):
		return false
	if not (Session.local and loading_here) and not _people().any(still_loading):
		return false
	_held += 1
	return true


func _is_in(id: int) -> void:
	if picks.rules:
		picks.rules.ready(id, now)


@rpc("any_peer", "call_remote", "reliable")
func _here() -> void:
	if Session.allow() and rules and rules.phase == RoundRules.Phase.PICK:
		_loading.erase(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _far_now(percent: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if Session.allow() and Session.players.has(id):
		_far[id] = clampi(percent, 0, 100)


@rpc("any_peer", "call_remote", "reliable")
func _ready_to_play() -> void:
	var id := multiplayer.get_remote_sender_id()
	if Session.allow() and _loading.erase(id):
		_is_in(id)


# ---- people and bots

func _on_peer(id: int, fill := true) -> void:
	if Session.server and rules:
		_pending[id] = true
		_loading[id] = true
		_use_map.rpc_id(id, MapData.key)
		if fill:
			_fill() # make room before the newcomer has caught up with the clock


func _on_added(p: Player) -> void:
	_dress(p)
	if Session.server:
		var bot := p.id < 0
		_pending.erase(p.id)
		roster[p.id] = {"name": _bot_name() if bot else (names.get(p.id, "") if names.get(p.id, "") else "Player") if p.id > 1 else _clean(my_name),
				"crew": p.crew, "bot": bot, "kills": 0, "deaths": 0}
		_send_roster()
		picks.add(p.id, p.crew, bot)
		if p.is_local and take_hero:
			_ask_for_mine()
	elif p.is_local:
		_hello.rpc_id(1, my_name)
		if take_hero:
			_ask_for_mine()


func _on_removed(p: Player) -> void:
	if Session.server:
		roster.erase(p.id)
		picks.remove(p.id)
		if bots:
			bots.brains.erase(p.id)
		if rules:
			_send_roster()


func _bot_name() -> String:
	for n: String in BOT_NAMES:
		if not roster.values().any(func(r: Dictionary) -> bool: return r.name == n):
			return n
	return "Bot"


static func _clean(text: String) -> String:
	var out := Names.clean(text)
	return out if out else "Player"


## Bots fill both crews to five and give up their place to people.
func _fill() -> void:
	var humans := 0
	for id: int in Session.players:
		humans += int(id > 0)
	var wanted := clampi(bot_count, 0, Session.MAX_PLAYERS - humans - _pending.size())
	while bots.brains.size() > wanted:
		bots.remove(_spare_bot())
	while bots.brains.size() < wanted and Session.players.size() + _pending.size() < Session.MAX_PLAYERS:
		var crews := _count(false)
		for id: int in _pending: # the side they chose in the lobby is kept free
			if Session.wishes.has(id):
				crews[Session.wishes[id]] += 1
		if not bots.add(0 if crews[0] <= crews[1] else 1):
			break


func _count(people_only: bool) -> Array[int]:
	var out: Array[int] = [0, 0]
	for p: Player in Session.players.values():
		if not people_only or p.id > 0:
			out[p.crew] += 1
	return out


## The bot to take out, a dead one first. Newcomers go to the smaller crew, so it comes from the crew that has
## people already (the host's own first): friends play together, against bots, until that crew is full.
func _spare_bot() -> int:
	var all := _count(false)
	var people := _count(true)
	var crew := 0 if people[0] >= people[1] else 1
	if test.has("apart"): # the other way round
		crew = 0 if all[0] > all[1] or all[0] == all[1] and people[0] <= people[1] else 1
	if all[crew] == people[crew]:
		crew = 1 - crew
	if Session.players.has(1):
		var host_crew: int = Session.players[1].crew
		crew = host_crew if all[host_crew] > people[host_crew] else 1 - host_crew
	var best := 0
	for id: int in bots.brains:
		var p: Player = Session.players.get(id)
		if p and p.crew == crew and (best == 0 or not p.alive):
			best = id
	return best if best else bots.brains.keys()[-1]


# ---- the server's tick

func tick(tick_number: int) -> void:
	now = tick_number
	if Session.server:
		pings.step()
		talk.step()
	if not Session.server or not rules or practice: # the tutorial's shop has rules, and no match
		return
	_fill()
	if test:
		_apply_test()
	var entries := []
	var here: bool = Session.cart.is_here()
	rules.cart_body = Session.cart.at(now).origin if here else Vector3.INF
	for p: Player in Session.players.values():
		entries.append({"id": p.id, "crew": p.crew, "pos": p.global_position, "alive": p.alive, "bot": p.id < 0,
				"aboard": here and aboard(p, now), "under": hidden(p, now)})
	rules.gathered = not loading_here and not _people().any(still_loading)
	rules.step(0.0 if _hold_the_clock() else DT, entries)
	Session.cart.follow(rules, now)
	Session.server.charging = rules.phase == RoundRules.Phase.PLAY
	_cart_meets_bells()
	_cart_meets_things()
	for e: Dictionary in rules.take_events():
		if e.type == "match_start" and lobby.room: # not one after the other here: the friends choose again
			lobby.reopen()
			return
		_on_rule_event(e)
		flow.on_event(e)
	flow.tick()
	for crew in 2:
		var open := rules.tunnels_open(crew)
		Session.rooms.want(crew, open, now)
		if open and not _tunnels[crew]:
			_tell({"type": "tunnels", "crew": crew})
		_tunnels[crew] = open
	var doors := not RoundRules.is_shut(rules.phase)
	if map.doors_open != doors:
		map.doors_open = doors
	for id: int in _bot_votes.keys():
		if now >= _bot_votes[id]:
			_bot_votes.erase(id)
			var p: Player = Session.players.get(id)
			if p and _count(true)[p.crew] == 0:
				rules.cast_vote(id, p.crew, _rng.randi_range(0, MapData.route_count() - 1), true)
	bots.step(rules, now)
	picks.step()
	shop.step()
	_publish(false)


func _on_rule_event(e: Dictionary) -> void:
	match e.type:
		"gather_start": # every machine makes the map ready now, and says so
			_far = {}
			for id: int in _people():
				_loading[id] = true
		"vote_start", "pick_start": # everyone home, whole again, ultimates empty
			Session.things.clear(-1, now)
			Session.server.flying.clear()
			Session.server.flights.clear()
			for p: Player in Session.players.values():
				p.kit.reset()
				Session.server.respawn(p)
			_bot_votes.clear()
			if e.type == "pick_start":
				return
			for id: int in bots.brains:
				_bot_votes[id] = now + _rng.randi_range(60, 420)
		"match_start":
			_held = 0
			if map_turns:
				map_wanted = _next_map()
				use_map(map_wanted)
				for id: int in multiplayer.get_peers():
					_use_map.rpc_id(id, MapData.key)
			for r: Dictionary in roster.values():
				r.kills = 0
				r.deaths = 0
			_send_roster()
			_tell(e)
		"match_end":
			e.next_map = _next_map()
			e.table = flow.rows()
			_tell(e)
		"captured", "stolen", "overtime", "round_end":
			_tell(e)


## The cart always wins: a bell that touches it cracks, whether it came down on the cart or stood in its way.
## Judged by the rules' cart: the solid one is there Cart.NOTICE ticks later, when the bell has just cracked.
## `by`: whose cart, the practice yard's own where there is no match.
func _cart_meets_bells(by: RoundRules = rules) -> void:
	var walls := Session.things.walls(now)
	if walls.is_empty():
		return
	var back := (by.public_state(0).cart_xform as Transform3D).affine_inverse()
	for t in walls:
		var at: Vector3 = back * t.pos
		var off := Vector2(maxf(absf(at.x) - Tuning.CART_SIZE.x / 2, 0.0), maxf(absf(at.z) - Tuning.CART_SIZE.z / 2, 0.0))
		if off.length() < t.ability.thing_radius and absf(at.y) < t.ability.thing_height:
			Session.things.crack(t, now)


## What may not ride the cart or stand under it is moved, or whatever its ability says.
func _cart_meets_things() -> void:
	if Session.things.all.is_empty() or not Session.cart.is_here():
		return
	var cart: Transform3D = Session.cart.at(now)
	var back := cart.affine_inverse()
	var space: PhysicsDirectSpaceState3D = map.get_world_3d().direct_space_state
	for t in Session.things.all.duplicate():
		t.ability.meets_cart(Session.things, t, back, now)
		if now < t.gone and t.ability.on_cart(t, cart, space):
			Session.things.move(t, t.pos, now)


## Under a bell, below ground or unseen they count for nobody, at the point or the cart.
static func hidden(p: Player, at: int) -> bool:
	return Session.things.over(p.global_position, at) != null or p.kit.under > 0 or p.kit.unseen()


static func aboard(p: Player, at: int) -> bool:
	return p.grounded and Cart.carries(p.global_position, Session.cart.at(at))


## Where a player appears: the free-est of the five spots the rules offer, never in the cart.
func _spawn(p: Player) -> Transform3D:
	var tunnels := rules != null and rules.tunnels_open(p.crew) and Session.rooms.open(p.crew, now)
	var spots := rules.respawn_points(p.crew) if tunnels else MapData.base_spawns(p.crew)
	var best := spots[0]
	var room := -9.0
	for spot in spots:
		var nearest := -2.0 if Session.cart.covers(spot, 1.0, Tuning.PLAYER_HEIGHT, now) else 100.0
		for q: Player in Session.players.values():
			if q != p and q.alive and nearest > 0.0:
				nearest = minf(nearest, q.global_position.distance_to(spot))
		if nearest > room + 0.01:
			room = nearest
			best = spot
	var toward := Vector3.INF
	if tunnels:
		# the way round to the best door
		var tunnel := rules.respawn_room(p.crew)
		toward = MapData.room_doors(rules.tunnel_half(), tunnel)[rules.best_door(p.crew, tunnel)].face
	else: # the nearer way out of base
		for door in MapData.doors():
			var at: Vector3 = door.pose.origin
			if door.crew == p.crew and (toward == Vector3.INF or _flat_distance(best, at) < _flat_distance(best, toward)):
				toward = at
	var d := toward - best
	return Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.z)), best + Vector3(0, 0.05, 0))


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _on_died(victim: int, killer: int) -> void:
	if not Session.server:
		return
	if roster.has(victim):
		roster[victim].deaths += 1
	if roster.has(killer):
		roster[killer].kills += 1
	_send_roster()


func _apply_test() -> void:
	if test.get("skip_vote") and RoundRules.is_shut(rules.phase) and rules.round_number == 1 and rules.time_left < (Tuning.PICK_TIME if rules.picking else Tuning.VOTE_TIME) - 1.0:
		rules.debug_skip_vote()
	if test.has("cart") and rules.phase == RoundRules.Phase.PLAY:
		rules.debug_set_cart(test.cart[0], test.cart[1])
		test.erase("cart")
	if test.has("end") and rules.phase == RoundRules.Phase.PLAY and Tuning.PLAY_TIME - rules.time_left > test.end:
		rules._end_round(0, Tuning.SCORE_TO_WIN, "delivered")
	if test.has("tp") and rules.phase == RoundRules.Phase.PLAY:
		for p: Player in Session.players.values():
			if p.id > 0:
				p.place(test.tp, p.yaw)
				test.erase("tp")
				break


# ---- telling the clients

func _people() -> Array:
	return Session.players.keys().filter(func(id: int) -> bool: return id > 1 and id in multiplayer.get_peers())


func _state_for(crew: int) -> Dictionary:
	var out := rules.public_state(crew)
	out.tick = now
	if rules.phase == RoundRules.Phase.GATHER: # id -> how far they are, for the screen everybody looks at
		var far := {}
		for id: int in Session.players:
			far[id] = 100 if id < 0 or not still_loading(id) else mini(99, _far.get(id, 0))
		out.far = far
	if rules.choosing() and picks.rules: # of the other crew only how many have locked
		out.foes_locked = picks.rules.picks.values().filter(func(pick: Dictionary) -> bool: return pick.locked and pick.crew != crew).size()
	flow.decorate(out)
	return out


## The host every tick; clients 20 times a second, and surely when something changes.
func _publish(force: bool) -> void:
	var key := [rules.phase, rules.holder, rules.round_number, rules.scores[0], rules.scores[1], rules.path_crew, rules.overtime]
	var changed := force or key != _key
	_key = key
	if Session.local:
		_apply(_state_for(Session.local.crew))
	for id: int in _people():
		if changed:
			_say(id, "state", Parcel.short_state(_state_for(Session.players[id].crew)))
		elif now % STATE_EVERY == 0:
			_state.rpc_id(id, Parcel.short_state(_state_for(Session.players[id].crew)))


func _tell(e: Dictionary) -> void:
	happened.emit(e)
	var sent := e.duplicate()
	if e.has("table"):
		sent.table = Parcel.short_rows(e.table)
	for id: int in _people():
		_say(id, "event", sent)


func _send_roster() -> void:
	roster_changed.emit()
	for id: int in _people():
		_say(id, "roster", [roster.keys(), Parcel.short_rows(roster.values())])


## Surely, in the order it was said, and in pieces that get through anywhere.
func _say(id: int, kind: String, what: Variant) -> void:
	var parts := Parcel.pieces(what)
	for i in parts.size():
		_said.rpc_id(id, kind if i == parts.size() - 1 else "", parts[i])


func _apply(s: Dictionary) -> void:
	if state and s.tick < state.tick and state.tick - s.tick < 600:
		return
	var choosing: bool = state.get("phase", -1) == RoundRules.Phase.PICK
	state = s
	if choosing:
		_dress_all()
	if not rules and map and map.doors_open != s.doors_open:
		map.doors_open = s.doors_open
	state_changed.emit()


# ---- messages

@rpc("any_peer", "call_remote", "reliable")
func _hello(their_name: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not Session.allow() or not rules or not roster.has(id):
		return
	var called := _clean(their_name)
	if called == roster[id].name:
		_say(id, "state", Parcel.short_state(_state_for(Session.players[id].crew)))
		return
	roster[id].name = called
	_send_roster()
	_say(id, "state", Parcel.short_state(_state_for(Session.players[id].crew)))


@rpc("any_peer", "call_remote", "reliable")
func _vote(route: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if Session.allow() and rules and Session.players.has(id):
		rules.cast_vote(id, Session.players[id].crew, route)
		_publish(true)


@rpc("authority", "call_remote", "unreliable_ordered")
func _state(short: Array) -> void:
	if not lobby.on: # one from the match before can come late
		_state_came(Parcel.full_state(short))


## `kind` comes with the last piece of a message.
@rpc("authority", "call_remote", "reliable")
func _said(kind: String, part: PackedByteArray) -> void:
	_parts.append_array(part)
	if _parts.size() > Parcel.MOST:
		_parts.clear()
	if kind == "":
		return
	var what: Variant = bytes_to_var(_parts)
	_parts.clear()
	match kind:
		"state":
			_state_came(Parcel.full_state(what))
		"event":
			if what.has("table"):
				what.table = Parcel.full_rows(what.table)
			_event_came(what)
		"roster":
			var rows := Parcel.full_rows(what[1])
			var r := {}
			for i in rows.size():
				rows[i].name = _clean(str(rows[i].name)) # the server may be a stranger's computer
				r[what[0][i]] = rows[i]
			_roster_came(r)


func _state_came(s: Dictionary) -> void:
	if keep_record:
		record.append(["state", s])
	_apply(s)


func _event_came(e: Dictionary) -> void:
	if keep_record:
		record.append(["event", e])
	happened.emit(e)
	if e.type == "match_end" and e.get("next_map", "") in MapData.MAPS: # made while the winners stand there
		get_tree().create_timer(3.0).timeout.connect(func() -> void: ready_map(e.next_map))


func _roster_came(r: Dictionary) -> void:
	if keep_record:
		record.append(["roster", r])
	roster = r
	roster_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _use_map(key: String) -> void:
	use_map(key)
