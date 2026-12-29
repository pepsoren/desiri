extends Node
## Autoload "Session": who is playing and how they are connected.
## serve(), host() or join(), then listen for player_added. The server half is server_side.gd,
## the client half client_side.gd; netfox supplies the shared clock and the tick.

const Player := preload("res://player/player.gd")
const PLAYER := preload("res://player/player.tscn")
const Keyboard := preload("res://player/keyboard.gd")
const Command := preload("res://net/command.gd")
const Wire := preload("res://net/wire.gd")
const ServerSide := preload("res://net/server_side.gd")
const ClientSide := preload("res://net/client_side.gd")
const Things := preload("res://abilities/things.gd")
const Rooms := preload("res://sim/rooms.gd")
const Reveals := preload("res://net/reveals.gd")
const NOWHERE := Vector3(0, -200, 0) # where someone stands whose place was not sent
const Flight := preload("res://abilities/flight.gd")
const Cart := preload("res://sim/cart.gd")
const Gate := preload("res://net/gate.gd")
const Version := preload("res://net/version.gd")

const DEFAULT_PORT := 8810
const MAX_PLAYERS := 10
## ms. ENet drops a line on which one packet went missing five times running, after 5 s: on a poor line that is
## chance, with everything else still coming through. A server that is really gone shows sooner, see SILENCE in main/flow.gd.
const PATIENCE := 15000
const SPARE := 6 # connections beyond that, for those who are told that it is full

signal player_added(player: Player)
signal player_removed(player: Player) ## Still valid, freed at the end of the frame.
signal player_died(victim_id: int, killer_id: int) ## killer_id 0: nobody
signal left(reason: String) ## Empty when leave() was called.
signal cleared ## Everybody and everything of a match is gone: after it, or because this machine left. Then comes left().

signal arrived(id: int) ## Server: their clock is set, they can play.
signal told(kind: String, data: Array) ## Something for this machine to show, see news().

var players := {} # id -> Player
var local: Player ## Whoever sits at this machine, null on a dedicated server.
var keyboard: Keyboard
var server: ServerSide ## Null on clients.
var client: ClientSide ## Null on the server.
var things := Things.new(self) ## Bells and the like, put there by abilities.
var rooms := Rooms.new() ## Whether each crew's tunnel rooms are open.
var reveals := Reveals.new(self) ## Who is seen through walls, and by whom.
var drawn_flights := Flight.new() ## Shots in the air as this screen shows them; the server judges its own.
var cart := Cart.new() ## The solid cart: cart.blocks() says whether it stops something.
var enet: ENetMultiplayerPeer ## The connection itself, on both sides.
var gate: Gate ## Server: looks at every packet first, see gate.gd. Null on clients.
var waiting := false ## A lobby is open, and nobody is put in the game yet. See main/lobby.gd.
var wishes := {} ## Server: id -> the crew they chose in the lobby.
var refusal := "" ## Client: why the server would not have this machine, or is going.
var most := MAX_PLAYERS ## Server: people who are let in. Fewer while a crew gathers, see main/lobby.gd.
var room := MAX_PLAYERS ## How many can be in the game at once. Only the practice yard has more, see alone().
## Server: func(player) -> Transform3D, where to put a player that joins or respawns.
var spawn_point := func(p: Player) -> Transform3D: return Transform3D(Basis.IDENTITY, Vector3(p.slot % 5 * 1.5, 0.05, 0))
## For tests and spectator bots: used instead of the keyboard, see Player.brain.
var local_brain := Callable()

var _seated := 0 # server: 1 if somebody plays at this machine
var _coming := {} # server: id -> true, let in and not through the door yet
var _root := Node3D.new()
var _next_slot := 0
var _next_bot := -1


func _ready() -> void:
	_root.name = "Players"
	add_child(_root)
	NetworkRollback.enabled = false # not used, and not free
	NetworkEvents.enabled = false # it misses a server restarted within a frame; start the clock here
	(multiplayer as SceneMultiplayer).server_relay = false # clients never talk to each other
	(multiplayer as SceneMultiplayer).allow_object_decoding = false
	(multiplayer as SceneMultiplayer).auth_callback = _greeted
	(multiplayer as SceneMultiplayer).auth_timeout = 6.0
	(multiplayer as SceneMultiplayer).peer_authenticating.connect(func(id: int) -> void:
		if client and id == 1:
			(multiplayer as SceneMultiplayer).send_auth(1, "DESIRI".to_utf8_buffer() + Version.key()))
	(multiplayer as SceneMultiplayer).peer_authentication_failed.connect(func(id: int) -> void:
		_coming.erase(id)
		if client and id == 1:
			_close(refusal if refusal else "No answer"))
	NetworkCommandServer._rpc_transport.on_receive.disconnect(NetworkCommandServer._handle_command)
	NetworkCommandServer._rpc_transport.on_receive.connect(_netfox_command)
	NetworkTime._tickrate_handshake.mismatch_action = NetworkTickrateHandshake.DISCONNECT # on the server: out with them
	process_physics_priority = -1000 # before netfox's tick
	NetworkTime.on_tick.connect(_on_tick)
	NetworkTime.after_tick_loop.connect(_after_ticks)
	NetworkTime.after_client_sync.connect(func(id: int) -> void:
		if server and id != 1:
			arrived.emit(id)
			if not waiting:
				add_player(id))
	multiplayer.peer_connected.connect(func(id: int) -> void:
		_coming.erase(id)
		if server and enet: # ENet throws unreliable packets away for a while after a hitch. Never: they are small, and all wanted
			enet.get_peer(id).throttle_configure(5000, 32, 0) # goes for both ends
		if enet and (server or id == 1): # each end for itself
			enet.get_peer(id).set_timeout(32, PATIENCE, 30000))
	multiplayer.peer_disconnected.connect(func(id: int) -> void:
		if server:
			wishes.erase(id)
			remove_player(id))
	multiplayer.connected_to_server.connect(NetworkTime.start)
	multiplayer.connection_failed.connect(func() -> void: _close("No answer"))
	multiplayer.server_disconnected.connect(func() -> void: _close(refusal if refusal else "Lost the server"))


# ---- starting and stopping

## Dedicated server: nobody plays on this machine.
## `bind`: only this address of the machine, "127.0.0.1" when nobody else may join, or only through deploy/front.
## People who come straight to this port may come over a VPN, where long packets never arrive (see parcel.gd).
## ENet joins what it sends again up to 1392 bytes, and packing it keeps that short. The front wants to read
## what passes, and has both ends agree on short packets instead.
func serve(port := DEFAULT_PORT, max_clients := MAX_PLAYERS, bind := "*") -> Error:
	leave()
	var peer := ENetMultiplayerPeer.new()
	peer.set_bind_ip(bind)
	var err := peer.create_server(port, max_clients + SPARE)
	if err != OK:
		return err
	if bind == "*":
		peer.host.compress(ENetConnection.COMPRESS_RANGE_CODER)
	enet = peer
	_seated = int(max_clients < MAX_PLAYERS)
	gate = Gate.new(peer)
	if max_clients < MAX_PLAYERS: # hosted from the menu; main/dedicated.gd has its own line
		gate.put_out.connect(func(id: int, _from: int, why: String) -> void: print("%d put out: %s" % [id % 1000, why if why else "silent"]))
	multiplayer.multiplayer_peer = gate
	server = ServerSide.new(self)
	get_tree().multiplayer_poll = false # done right before each tick instead
	NetworkTime.start()
	return OK


## Server with a player at this machine.
func host(port := DEFAULT_PORT, bind := "*") -> Error:
	var err := serve(port, MAX_PLAYERS - 1, bind)
	if err == OK:
		add_player(1)
	return err


## A server nobody can reach: no socket is opened and nothing listens. For the practice yard, where one
## person stands among dummies, so there is room for more than a match has.
func alone() -> void:
	leave()
	room = 32
	server = ServerSide.new(self)
	NetworkTime.start()
	add_player(1)


## Joining takes a moment: player_added fires for everyone, then `local` is set. left() if it fails.
## `direct`: not through deploy/front, see serve().
func join(address: String, port := DEFAULT_PORT, direct := true) -> Error:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		return err
	if direct:
		peer.host.compress(ENetConnection.COMPRESS_RANGE_CODER)
	refusal = ""
	enet = peer
	multiplayer.multiplayer_peer = peer
	client = ClientSide.new(self)
	return OK


func leave() -> void:
	if server or client:
		_close("")


## The match is over and its world goes, but everybody stays connected: back to the lobby (main/lobby.gd).
func clear() -> void:
	for id: int in players.keys():
		_drop(id)
	waiting = true
	if server:
		server = ServerSide.new(self)
	else:
		client = ClientSide.new(self)
	_forget()
	cleared.emit()


func _forget() -> void:
	wishes.clear()
	things.all.clear()
	drawn_flights.clear()
	rooms.reset()
	reveals.clear()
	cart.clear()


func _close(reason: String) -> void:
	for id: int in players.keys():
		_drop(id)
	server = null
	client = null
	waiting = false
	_forget()
	get_tree().multiplayer_poll = true
	NetworkTime.stop()
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	enet = null
	gate = null
	room = MAX_PLAYERS
	most = MAX_PLAYERS
	_coming.clear()
	cleared.emit()
	left.emit(reason)


# ---- who may come in

## The first words, before anything else is possible between two machines. A client says which game it has;
## the server answers 0 come in, 1 other version, 2 full.
func _greeted(id: int, data: PackedByteArray) -> void:
	var door := multiplayer as SceneMultiplayer
	if server:
		var answer := 0
		if data.size() != 14 or data.slice(0, 6) != "DESIRI".to_utf8_buffer() or data.slice(6) != Version.key():
			answer = 1
		elif people() + _coming.size() >= most: # many may knock at once
			answer = 2
		door.send_auth(id, PackedByteArray([answer]))
		if answer == 0:
			_coming[id] = true
			door.complete_auth(id)
		else: # time to read it
			get_tree().create_timer(1.0).timeout.connect(func() -> void:
				if gate and gate.guests.has(id):
					gate.enet.disconnect_peer(id))
	elif client and id == 1 and data.size() == 1:
		if data[0] == 0:
			door.complete_auth(1)
		else:
			refusal = "Update" if data[0] == 1 else "Full"
			_close.call_deferred(refusal)


## Server: out with them, but they are told why.
func show_out(id: int, why: String) -> void:
	_goodbye.rpc_id(id, why)
	get_tree().create_timer(0.5).timeout.connect(func() -> void:
		if gate:
			gate.throw_out(id, ""))


@rpc("authority", "call_remote", "reliable")
func _goodbye(why: String) -> void:
	refusal = why


## Server: people in the game and on their way in.
func people() -> int:
	return multiplayer.get_peers().size() + _seated


## Server: whether whoever called the running rpc may ask for something now. Every `any_peer` rpc begins with it.
func allow() -> bool:
	return server != null and gate != null and gate.allow(multiplayer.get_remote_sender_id())


## netfox lets anybody set anybody's clock and send any state. Here clients ask the server for the time and
## nothing else, and only the server is believed.
func _netfox_command(sender: int, idx: int, data: PackedByteArray) -> void:
	if server:
		var time := NetworkTimeSynchronizer
		var ping: bool = idx == time._cmd_ping._idx and (data.size() == 8 and data.decode_u32(0) == TYPE_INT)
		if not ping and not (idx == time._cmd_req_time._idx and data.is_empty()):
			gate.strike(sender, 10.0, "netfox")
			return
	elif sender != 1:
		return
	NetworkCommandServer._handle_command(sender, idx, data)


# ---- players (server)

func add_player(id: int) -> Player:
	if players.has(id) or players.size() >= room:
		return null
	var crews := [0, 0]
	for p: Player in players.values():
		crews[p.crew] += 1
	var crew := 0 if crews[0] <= crews[1] else 1
	if wishes.has(id) and crews[wishes[id]] < MAX_PLAYERS / 2:
		crew = wishes[id]
	return _add(id, crew)


## A player run by `brain` on the server. crew -1: the smaller one.
func add_bot(brain: Callable, crew := -1) -> Player:
	_next_bot -= 1
	var p := add_player(_next_bot) if crew < 0 else _add(_next_bot, crew)
	if p:
		p.brain = brain
	return p


func remove_player(id: int) -> void:
	if server and players.has(id):
		_removed.rpc(id)


func _add(id: int, crew: int) -> Player:
	if players.size() >= room:
		return null
	var slot := _next_slot # not reused soon, so late packets never move the wrong player
	_next_slot = (_next_slot + 1) % 256
	while by_slot(_next_slot): # after days of coming and going, round to one that is still here
		_next_slot = (_next_slot + 1) % 256
	if id > 1:
		for p: Player in players.values():
			var hidden := server.veil.hides(crew, p)
			var nowhere: bool = p.crew != crew and p.kit.hidden_beyond() > 0.0
			_added.rpc_id(id, p.id, p.slot, p.crew, NOWHERE if nowhere else server.veil.position_of(p) if hidden else p.global_position,
					server.veil.hero_of(p) if hidden else p.hero.index)
	_added.rpc(id, slot, crew, Vector3.ZERO, 0)
	return players[id]


@rpc("authority", "call_local", "reliable")
func _added(id: int, slot: int, crew: int, at: Vector3, hero: int) -> void:
	if players.has(id):
		return
	var p: Player = PLAYER.instantiate()
	p.name = "P%d" % slot
	p.id = id
	p.slot = slot
	p.crew = crew
	p.is_local = id == multiplayer.get_unique_id()
	if p.is_local:
		local = p
		for other: Player in players.values():
			other.set_friendly(other.crew == crew)
	p.friendly = p.is_local or local != null and local.crew == crew
	p.position = at
	p.things = things
	p.rooms = rooms
	p.cart = cart
	p.set_hero(hero)
	players[id] = p
	_root.add_child(p)
	if p.is_local:
		p.brain = local_brain
		if not local_brain.is_valid():
			keyboard = Keyboard.new()
			keyboard.player = p
			p.add_child(keyboard)
			p.brain = keyboard.fill
	if server: # before anyone hears of them: they may be given a hero at once
		server.seat(p)
	player_added.emit(p)


## Server: gives a player a hero, whole and with everything ready. Who may have which is up to the caller.
func set_hero(p: Player, index: int) -> void:
	if server and p.hero.index != index:
		server._leave(p)
		if server.veil.on: # their own crew sees it at once, the other when the doors open
			p.set_hero(index)
			for q: Player in players.values():
				if q.id > 1 and q.crew == p.crew and q.id in multiplayer.get_peers():
					_hero.rpc_id(q.id, p.id, index)
		else:
			_hero.rpc(p.id, index)
		server.refit(p)


## Server: shuts or lifts what one crew may not know of the other, see net/veil.gd.
func set_veil(shut: bool) -> void:
	if not server or server.veil.on == shut:
		return
	if shut:
		server.veil.shut(players.values())
		return
	server.veil.open()
	for p: Player in players.values():
		_hero.rpc(p.id, p.hero.index)


@rpc("authority", "call_local", "reliable")
func _hero(id: int, index: int) -> void:
	if players.has(id):
		players[id].set_hero(index)
		if client and players[id] == local:
			client.hero_changed()


@rpc("authority", "call_local", "reliable")
func _removed(id: int) -> void:
	_drop(id)


func _drop(id: int) -> void:
	var p: Player = players.get(id)
	if not p:
		return
	players.erase(id)
	if server:
		server.unseat(p)
	if p == local:
		local = null
		keyboard = null
	player_removed.emit(p)
	p.queue_free()


func by_slot(slot: int) -> Player:
	for p: Player in players.values():
		if p.slot == slot:
			return p
	return null


# ---- every tick

func _physics_process(_dt: float) -> void:
	if server:
		server.begin()
		multiplayer.poll()


func _on_tick(_dt: float, tick: int) -> void:
	if server:
		server.tick(tick)
	elif client:
		client.tick(tick)


func _after_ticks() -> void:
	if gate:
		gate.flush()
	elif enet and enet.host:
		enet.host.flush() # do not let packets wait for the next frame
	if server:
		server.end()


func _process(dt: float) -> void:
	if client:
		client.draw(dt)
	elif server and local:
		server.draw(dt)


# ---- messages

@rpc("any_peer", "call_remote", "unreliable")
func commands(bytes: PackedByteArray) -> void:
	var id := multiplayer.get_remote_sender_id()
	if server and players.has(id):
		gate.alive(id)
		server.receive(id, bytes)


@rpc("authority", "call_remote", "unreliable")
func snapshot(bytes: PackedByteArray) -> void:
	if client and not waiting: # one from the match before can come late
		client.receive(bytes)


@rpc("authority", "call_remote", "unreliable")
func shots(bytes: PackedByteArray) -> void:
	if client and not waiting:
		client.receive_shots(bytes)


## Sent only to those who may know it. Nothing here changes the game.
@rpc("authority", "call_remote", "reliable")
func news(kind: String, data: Array) -> void:
	told.emit(kind, data)


@rpc("authority", "call_remote", "unreliable")
func seen(bytes: PackedByteArray) -> void:
	if client and not waiting:
		reveals.read(bytes)


@rpc("authority", "call_remote", "unreliable")
func flying(bytes: PackedByteArray) -> void:
	if not waiting:
		drawn_flights.read(bytes)


@rpc("authority", "call_local", "reliable")
func hit(victim_id: int, damage: int) -> void:
	if local:
		local.hit_landed.emit(victim_id, damage)


@rpc("authority", "call_local", "reliable")
func died(victim_id: int, killer_id: int) -> void:
	if players.has(victim_id):
		players[victim_id].died.emit(killer_id)
	player_died.emit(victim_id, killer_id)


@rpc("authority", "call_local", "reliable")
func respawned(id: int, facing: float) -> void:
	if players.has(id):
		if players[id].is_local and not is_nan(facing): # up again where they lay: they look where they were looking
			players[id].look = Vector2(facing, 0)
		players[id].respawned.emit()
