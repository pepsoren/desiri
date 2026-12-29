extends Node
## Where a match waits for its people: friends come in and take a side, one of them leads, and start() turns the same
## connections into a match. HOST opens one on this machine, whose player leads it. In a private room on the shared
## server (main/dedicated.gd) nobody plays on the server: whoever came first leads, the next one once they have gone,
## and after a match everybody is back here. A child of Game at the same path on every machine.
## A crew is a lobby that has not been opened as a game yet (`quiet`): friends who are together while they look at the menu.

const Bots := preload("res://bots/bots.gd")
const HeroesLink := preload("res://main/heroes_link.gd")
const Names := preload("res://net/names.gd")

const SIDE := 5 ## People a crew holds.

signal changed ## Somebody came, went or moved, or the match is another one.
signal over ## The match has begun.

var game: Node
var on := false ## This machine is in a lobby.
var room := false ## Server: a private room, nobody plays on this machine.
var people := {} ## id -> {name, crew, hero}, as they came. name "": still coming in. hero: key of the one they last played, or "".
var quiet := false: ## A crew, all on one side. The machine that hosts it says so, before anybody else is in.
	set = _set_quiet
var leader := 0 ## Who chooses, moves people and starts. 0: nobody is here.
var map := "" ## One of MapData.MAPS. "": the leader's own wish is still on its way.
var bots := "" ## One of bots/level.gd's NAMES.

var _ready_ids := {} # server: whose clock is set, so they can be put in at once
var _came: Array[int] = [] # server: everybody connected, in the order they came, also during a match


func _ready() -> void:
	Session.left.connect(func(_why: String) -> void:
		room = false
		leader = 0
		_came = []
		_clear())
	Session.arrived.connect(func(id: int) -> void:
		if on:
			_ready_ids[id] = true)
	multiplayer.peer_connected.connect(_come)
	multiplayer.peer_disconnected.connect(_go)


func _clear() -> void:
	on = false
	quiet = false
	people = {}
	_ready_ids = {}
	Session.waiting = false
	changed.emit()


func mine() -> Dictionary:
	return people.get(multiplayer.get_unique_id(), {}) if on else {}


## Whether it is this machine's player who leads.
func leads() -> bool:
	return on and leader == multiplayer.get_unique_id()


## The people of one crew: [[id, name]].
func side(crew: int) -> Array:
	var out := []
	for id: int in people:
		if people[id].crew == crew:
			out.append([id, people[id].name])
	return out


# ---- the server

## `bind`: see Session.serve(). Port 0: any that is free.
func open(port: int, bind := "*") -> Error:
	var err := _serve(port, Session.MAX_PLAYERS - 1, bind)
	if err == OK:
		people = {1: {"name": game._clean(game.my_name), "crew": 0, "hero": _hero(game.my_hero)}}
		leader = 1
		choose(game.map_wanted if game.map_wanted else MapData.key, game.bot_level)
	return err


func _set_quiet(yes: bool) -> void:
	if quiet == yes:
		return
	quiet = yes
	if Session.server:
		Session.most = SIDE if yes else Session.MAX_PLAYERS
	if Session.server and on:
		if yes:
			for one: Dictionary in people.values():
				one.crew = 0
		_send()


## The one who leads a crew makes it a game: everybody sees the lobby.
func gather() -> void:
	if leads() and Session.server:
		quiet = false


## What the game is called at the meeting point, for everybody in it: they may invite as well.
func tell_code() -> void:
	for id in _came:
		if id in multiplayer.get_peers():
			_code.rpc_id(id, Meet.code, Meet.secret)


## A hero's key, "" if it is none.
static func _hero(key: String) -> String:
	return key if key.length() <= 32 and HeroesLink.find(key) >= 0 else ""


## An empty private room, for main/dedicated.gd.
func open_room(port: int, bind: String) -> Error:
	var err := _serve(port, Session.MAX_PLAYERS, bind)
	room = err == OK
	map = ""
	bots = Bots.Level.USUAL
	return err


func _serve(port: int, places: int, bind := "*") -> Error:
	Session.leave()
	game.reset()
	var err: Error = Session.serve(port, places, bind)
	if err == OK:
		Session.waiting = true
		on = true
	return err


## The match in a room is over: everybody still there is in the lobby again, on the side they played on.
func reopen() -> void:
	var known: Dictionary = game.roster
	var playing := Session.players.keys()
	game.reset() # first, so that nobody is told of every one who goes
	Session.clear()
	on = true
	for id in _came:
		_sit(id, known.get(id, {}).get("name", ""), known.get(id, {}).get("crew", 0))
		if id in playing:
			_ready_ids[id] = true
	_find_leader()
	_send()


## Everyone goes in on the side they stand on. Who is still coming in follows by themselves.
func _begin() -> void:
	var seats := people.duplicate(true)
	var there := _ready_ids.duplicate()
	on = false
	Session.waiting = false
	game.map_wanted = map
	if room:
		game.bot_level = bots
	game.prepare()
	game.names = {}
	for id: int in seats:
		game.names[id] = seats[id].name
		Session.wishes[id] = seats[id].crew
		if id > 1:
			game._on_peer(id, false)
	for id: int in seats:
		if id == 1 or there.has(id):
			Session.add_player(id)
	_over.rpc()
	_clear()
	over.emit()


func _process(_dt: float) -> void:
	if on and Session.gate: # they send nothing while they wait
		for id: int in _ready_ids:
			Session.gate.alive(id)


func _come(id: int) -> void:
	if not Session.server:
		return
	_came.append(id)
	if Meet.code:
		_code.rpc_id(id, Meet.code, Meet.secret)
	if on:
		_sit(id, "", people[leader].crew if people.has(leader) else 0) # friends play together
		_find_leader()
		_send()


func _sit(id: int, their_name: String, crew: int) -> void:
	people[id] = {"name": their_name, "crew": crew if side(crew).size() < SIDE else 1 - crew, "hero": ""}


func _go(id: int) -> void:
	_came.erase(id)
	if on and Session.server and people.erase(id):
		_ready_ids.erase(id)
		_find_leader()
		_send()


## The one there was, or else who has been here longest: somebody who is really in, if anybody is.
func _find_leader() -> void:
	if people.has(leader):
		return
	leader = 0
	for id in _came:
		if people.has(id) and (leader == 0 or people[leader].name == "" and people[id].name != ""):
			leader = id


func _send() -> void:
	changed.emit()
	var ids := PackedInt32Array(people.keys())
	var names := PackedStringArray()
	var crews := PackedByteArray()
	var heroes := PackedStringArray()
	for id: int in people:
		names.append(people[id].name)
		crews.append(people[id].crew)
		heroes.append(people[id].hero)
	for id: int in people:
		if id in multiplayer.get_peers():
			_list.rpc_id(id, ids, names, crews, heroes, leader, map, bots, quiet)


# ---- what the leader may do, on whichever machine they are. Anybody else is not heard.

func choose(on_map: String, bot_level: String) -> void:
	if leads():
		if Session.server:
			_chosen(on_map, bot_level)
		else:
			_choose.rpc_id(1, on_map, bot_level)


## Puts someone on the other side, if there is room.
func move(id: int) -> void:
	if leads():
		if Session.server:
			_moved(id)
		else:
			_move.rpc_id(1, id)


func remove(id: int) -> void:
	if leads():
		if Session.server:
			_removed(id)
		else:
			_remove.rpc_id(1, id)


func start() -> void:
	if leads():
		if Session.server:
			_begin()
		else:
			_start.rpc_id(1)


func _chosen(on_map: String, bot_level: String) -> void:
	if on_map in MapData.MAPS and bot_level in Bots.Level.NAMES:
		map = on_map
		bots = bot_level
		_send()


func _moved(id: int) -> void:
	if people.has(id) and not quiet and side(1 - people[id].crew).size() < SIDE:
		people[id].crew = 1 - people[id].crew
		_send()


func _removed(id: int) -> void:
	if id > 1 and id != leader and people.has(id):
		Meet.turn_away(id)
		Session.show_out(id, "Removed")
		_go(id)


# ---- and everybody

## Over to the other side: the host's own way there too.
func switch() -> void:
	if on and Session.server:
		_moved(1)
	elif on:
		_switch.rpc_id(1)


# ---- messages

@rpc("any_peer", "call_remote", "reliable")
func _hello(their_name: String, their_hero: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if Session.allow() and on and people.has(id):
		people[id].name = game._clean(their_name)
		people[id].hero = _hero(their_hero)
		_send()


@rpc("any_peer", "call_remote", "reliable")
func _switch() -> void:
	var id := multiplayer.get_remote_sender_id()
	if Session.allow() and on:
		_moved(id)


func _from_the_leader() -> bool:
	return on and multiplayer.get_remote_sender_id() == leader


@rpc("any_peer", "call_remote", "reliable")
func _choose(on_map: String, bot_level: String) -> void:
	if Session.allow() and _from_the_leader():
		_chosen(on_map, bot_level)


@rpc("any_peer", "call_remote", "reliable")
func _move(id: int) -> void:
	if Session.allow() and _from_the_leader():
		_moved(id)


@rpc("any_peer", "call_remote", "reliable")
func _remove(id: int) -> void:
	if Session.allow() and _from_the_leader():
		_removed(id)


@rpc("any_peer", "call_remote", "reliable")
func _start() -> void:
	if Session.allow() and _from_the_leader():
		_begin()


@rpc("authority", "call_remote", "reliable")
func _list(ids: PackedInt32Array, names: PackedStringArray, crews: PackedByteArray, heroes: PackedStringArray, led_by: int, on_map: String, bot_level: String, still_quiet: bool) -> void:
	var many := ids.size()
	if not Session.client or many > Session.MAX_PLAYERS or names.size() != many or crews.size() != many or heroes.size() != many or on_map and on_map not in MapData.MAPS:
		return # it may be a stranger's computer
	var first := not on
	if first and Session.players: # a match was going on: this is the way back
		Session.clear()
	on = true
	Session.waiting = true
	people = {}
	for i in many:
		people[ids[i]] = {"name": Names.clean(names[i]), "crew": clampi(crews[i], 0, 1), "hero": _hero(heroes[i])}
	quiet = still_quiet
	leader = led_by
	map = on_map
	bots = bot_level
	if first:
		_hello.rpc_id(1, game.my_name, game.my_hero)
	if map == "":
		choose(game.map_wanted if game.map_wanted else MapData.key, game.bot_level)
	else: # made now, so that the match begins without a wait
		game.ready_map(map)
	changed.emit()


@rpc("authority", "call_remote", "reliable")
func _code(its_code: String, its_secret: String) -> void:
	Meet.told(its_code, its_secret)


@rpc("authority", "call_remote", "reliable")
func _over() -> void:
	if on:
		_clear()
		over.emit()
