extends Node
## Where a hosted match waits for its people. The host opens it, friends come in and take a side, and
## start() turns the same connections into a match. A child of Game at the same path on every machine.

const SIDE := 5 ## People a crew holds.

signal changed ## Somebody came, went or moved, or the match is another one.
signal over ## The match has begun.

var game: Node
var on := false ## This machine is in a lobby.
var people := {} ## id -> {name, crew}, the host first, then as they came. name "": still coming in.
var map := "" ## One of MapData.MAPS.
var bots := "" ## One of bots/level.gd's NAMES.

var _ready_ids := {} # server: whose clock is set, so they can be put in at once


func _ready() -> void:
	Session.left.connect(func(_why: String) -> void: _clear())
	Session.arrived.connect(func(id: int) -> void:
		if on:
			_ready_ids[id] = true)
	multiplayer.peer_connected.connect(_come)
	multiplayer.peer_disconnected.connect(_go)


func _clear() -> void:
	on = false
	people = {}
	_ready_ids = {}
	Session.waiting = false
	changed.emit()


func mine() -> Dictionary:
	return people.get(multiplayer.get_unique_id(), {}) if on else {}


## The people of one crew: [[id, name]].
func side(crew: int) -> Array:
	var out := []
	for id: int in people:
		if people[id].crew == crew:
			out.append([id, people[id].name])
	return out


# ---- the host

func open(port: int) -> Error:
	Session.leave()
	game.reset()
	var err: Error = Session.serve(port, Session.MAX_PLAYERS - 1)
	if err != OK:
		return err
	Session.waiting = true
	on = true
	people = {1: {"name": game._clean(game.my_name), "crew": 0}}
	choose(game.map_wanted if game.map_wanted else MapData.key, game.bot_level)
	return OK


func choose(on_map: String, bot_level: String) -> void:
	if on and Session.server:
		map = on_map
		bots = bot_level
		_send()


## Puts someone on the other side, if there is room.
func move(id: int) -> void:
	if Session.server and people.has(id) and side(1 - people[id].crew).size() < SIDE:
		people[id].crew = 1 - people[id].crew
		_send()


func remove(id: int) -> void:
	if Session.server and id > 1 and people.has(id):
		Session.show_out(id, "Removed")
		_go(id)


## Everyone goes in on the side they stand on. Who is still coming in follows by themselves.
func start() -> void:
	if not on or not Session.server:
		return
	var seats := people.duplicate(true)
	var there := _ready_ids.duplicate()
	on = false
	Session.waiting = false
	game.map_wanted = map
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
	if on and Session.server:
		var crew: int = people[1].crew # friends play together
		people[id] = {"name": "", "crew": crew if side(crew).size() < SIDE else 1 - crew}
		_send()


func _go(id: int) -> void:
	if on and Session.server and people.erase(id):
		_ready_ids.erase(id)
		_send()


func _send() -> void:
	changed.emit()
	for id: int in people:
		if id in multiplayer.get_peers():
			_list.rpc_id(id, people, map, bots)


# ---- a guest

## Over to the other side: the host's own way there too.
func switch() -> void:
	if on and Session.server:
		move(1)
	elif on:
		_switch.rpc_id(1)


# ---- messages

@rpc("any_peer", "call_remote", "reliable")
func _hello(their_name: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if Session.allow() and on and people.has(id):
		people[id].name = game._clean(their_name)
		_send()


@rpc("any_peer", "call_remote", "reliable")
func _switch() -> void:
	var id := multiplayer.get_remote_sender_id()
	if Session.allow() and on:
		move(id)


@rpc("authority", "call_remote", "reliable")
func _list(all: Dictionary, on_map: String, bot_level: String) -> void:
	if not Session.client:
		return
	var first := not on
	on = true
	people = all
	map = on_map
	bots = bot_level
	if first:
		_hello.rpc_id(1, game.my_name)
	if map in MapData.MAPS: # made now, so that the match begins without a wait
		game.ready_map(map)
	changed.emit()


@rpc("authority", "call_remote", "reliable")
func _over() -> void:
	if on:
		_clear()
		over.emit()
