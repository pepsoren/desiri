extends Node
## One friend of tests/net/rooms.py: the real game without a picture, does what it is told over UDP (--orders=PORT) and
## says what it sees, each time in a line "SAW {...}". --crowd=N --code=CODE instead: N connections that are let into a
## room and then say nothing.

const Main := preload("res://main/main.tscn")
const Version := preload("res://net/version.gd")
const Tunnel := preload("res://net/tunnel.gd")

var _orders := PacketPeerUDP.new()
var _options := {}
var _main: Node
var _said := ""
var _crowd: Array[SceneMultiplayer] = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		_options[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_orders.bind(int(_options.orders), "127.0.0.1")
	Engine.max_fps = 60
	_main = Main.instantiate()
	_main.options = {"map": "city", "scripted": "1", "name": _options.get("name", "X")}
	_main.name = "Main" # where the server looks for it
	_main.stood.connect(func() -> void:
		_main.ui.door.places = [] if _options.has("web") else [_options.house]
		_main.ui.door.web = _options.get("web", "")
		_main.game.my_name = _options.get("name", "X")
		saw({"what": "stood"}))
	get_tree().root.add_child.call_deferred(_main)


func saw(what: Dictionary) -> void:
	print("SAW ", JSON.stringify(what))


func _process(_dt: float) -> void:
	for one in _crowd:
		one.poll()
	while _orders.get_available_packet_count() > 0:
		_do(JSON.parse_string(_orders.get_packet().get_string_from_utf8()))
	if not _main or not _main.stands:
		return
	var lobby: Node = _main.game.lobby
	var named := {}
	for p: Dictionary in lobby.people.values():
		named[p.name] = p.crew
	var state: Dictionary = _main.game.state
	var now := {"what": "now", "door": _main.ui.door.state, "lobby": lobby.on, "people": named, "leads": lobby.leads(), "leader": lobby.people.get(lobby.leader, {}).get("name", ""),
			"map": lobby.map, "bots": lobby.bots, "there": Session.local != null, "crew": Session.local.crew if Session.local else -1, "players": Session.players.size(),
			"phase": state.get("phase", -1), "code": _main.ui.door.code != "", "says": _main.ui._menu.message.text,
			"joinable": _main.get_node("WithGrapple")._has_room(), "doing": _main.get_node("WithGrapple").doing().get_slice(",", 0),
			"page": "lobby" if _main.ui._lobby.up else "menu" if _main.ui._menu.visible else "game", "play": lobby.on and not _main.ui._lobby.play_button.disabled}
	if JSON.stringify(now) != _said:
		_said = JSON.stringify(now)
		now.at = Time.get_unix_time_from_system()
		saw(now)


func _do(order: Dictionary) -> void:
	var ui: Node = _main.ui
	var lobby: Node = _main.game.lobby
	match order["do"]:
		"open": ui.open_room()
		"join": ui.join_room(order.code)
		"online": ui.play_online()
		"leave": _main.game.flow.leave()
		"code": saw({"what": "code", "code": ui.door.code})
		"start": ui._lobby.play_button.pressed.emit()
		"again": _main.game.flow.say_again()
		"switch": lobby.switch()
		"pick": ui._lobby.picked.emit(order.key, order.value)
		"move", "remove":
			for id: int in lobby.people:
				if lobby.people[id].name == order.who:
					lobby.call(order["do"], id)
		"cheat": # what only the leader may do, asked for all the same
			for id: int in lobby.people:
				lobby._move.rpc_id(1, id)
				lobby._remove.rpc_id(1, id)
			lobby._choose.rpc_id(1, "hill", "hard")
			lobby._start.rpc_id(1)
		"crowd": _come(int(order.many), order.code)
		"crowd_goes":
			for one in _crowd:
				one.multiplayer_peer.close()
			_crowd.clear()
		"quit": get_tree().quit()


## People made of nothing but a connection.
func _come(many: int, code: String) -> void:
	var at: String = _options.house
	for i in many:
		var peer := ENetMultiplayerPeer.new()
		peer.create_client(at.get_slice(":", 0), int(at.get_slice(":", 1)))
		for k in 2:
			peer.host.socket_send(at.get_slice(":", 0), int(at.get_slice(":", 1)), Tunnel.ticket_words(_main.ui.door._best.ticket, code))
		var one := SceneMultiplayer.new()
		one.auth_callback = func(id: int, data: PackedByteArray) -> void:
			saw({"what": "guest", "answer": data[0]})
			if data[0] == 0:
				one.complete_auth(id)
		one.peer_authenticating.connect(func(id: int) -> void: one.send_auth(id, "DESIRI".to_utf8_buffer() + Version.key()))
		one.multiplayer_peer = peer
		_crowd.append(one)
