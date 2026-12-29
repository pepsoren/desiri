extends Node
## One player of tests/net/meet.py: the real game without a picture. Does what it reads in the file --orders and says what
## it sees, each time in a line "SAW {...}".

const Main := preload("res://main/main.tscn")
const Version := preload("res://net/version.gd")
const Link := preload("res://net/link.gd")

var _o := {}
var _main: Node
var _said := ""
var _read := 0
var _left := ""
var _asked := 0.0
var _crowd: Array[Dictionary] = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		_o[kv[0]] = kv[1] if kv.size() > 1 else "1"
	Engine.max_fps = 60
	_main = Main.instantiate()
	_main.options = {"map": "city", "scripted": "1", "name": _o.name, "meet": _o.meet, "stars": _o.get("stars", "")}
	_main.name = "Main"
	_main.stood.connect(func() -> void:
		_main.game.my_name = _o.name
		_main.game.my_hero = _o.get("hero", "")
		_main.game.bot_count = 4
		_main.game.test.skip_vote = true
		saw({"what": "stood"}))
	Session.left.connect(func(why: String) -> void: _left = why)
	get_tree().root.add_child.call_deferred(_main)


func saw(what: Dictionary) -> void:
	print("SAW ", JSON.stringify(what))


func _process(_dt: float) -> void:
	for one in _crowd:
		_step(one)
	if not _main or not _main.stands:
		return
	var f := FileAccess.open(_o.orders, FileAccess.READ)
	if f and f.get_length() > _read:
		f.seek(_read)
		var line := f.get_line()
		if f.get_position() <= f.get_length() and JSON.parse_string(line) is Dictionary:
			_read = f.get_position()
			_do(JSON.parse_string(line))
	var lobby: Node = _main.game.lobby
	var named := {}
	for p: Dictionary in lobby.people.values():
		named[p.name] = [p.crew, p.hero]
	var now := {"what": "now", "state": Meet.State.keys()[Meet.state], "code": Meet.code, "invite": Meet.invite_code(), "way": Meet.way, "games": Meet.games, "playing": Meet.playing, "lobby": lobby.on,
			"quiet": lobby.quiet, "people": named, "leads": lobby.leads(), "there": Session.local != null, "players": Session.players.size(), "phase": _main.game.state.get("phase", -1), "left": _left, "on": Session.server != null or Session.client != null,
			"names": _main.game.roster.values().filter(func(r: Dictionary) -> bool: return not r.bot).map(func(r: Dictionary) -> String: return r.name)}
	if JSON.stringify(now) != _said:
		_said = JSON.stringify(now)
		now.after = snappedf(Time.get_ticks_msec() / 1000.0 - _asked, 0.01) # since the last order
		saw(now)


func _do(order: Dictionary) -> void:
	_asked = Time.get_ticks_msec() / 1000.0
	var lobby: Node = _main.game.lobby
	match order["do"]:
		"look": Meet.looking = order.yes
		"host": saw({"what": "hosted", "err": Meet.host(order.listed, order.get("quiet", false))})
		"listed": Meet.listed = order.yes
		"join":
			_left = ""
			var began := Time.get_ticks_msec()
			var why: String = await Meet.join(order.code)
			saw({"what": "joined", "why": why, "way": Meet.way, "took": Time.get_ticks_msec() - began})
		"stop": Meet.stop_joining()
		"hear":
			if order.words.get("ask") == "now": # an answer to what is being asked
				order.words.ask = str(Meet._trip)
			Meet._hear(JSON.stringify(order.words).to_utf8_buffer())
		"gather": lobby.gather()
		"remove":
			for id: int in lobby.people:
				if lobby.people[id].name == order.name:
					lobby.remove(id)
					return
		"switch": lobby.switch()
		"score": _main.game.rules.scores.assign(order.scores)
		"start": lobby.start()
		"leave": _main.game.flow.leave()
		"measure": _measure(order.seconds)
		"crowd":
			for i in int(order.many):
				_crowd.append({"i": i, "code": order.code, "link": Link.new(), "web": WebSocketPeer.new(), "how": "dials"})
				_crowd[-1].link.start(Meet.stars, Meet.web)
				_crowd[-1].web.connect_to_url(Meet.web)
		"crowd_goes":
			for one in _crowd:
				if one.has("peer"):
					one.peer.close()
				one.link.stop()
			_crowd = []
		"quit": get_tree().quit()


## How it plays: the ping, and silences of the server's.
func _measure(seconds: float) -> void:
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	var rtt: Array[float] = []
	var gaps := []
	var last := -1
	var at := Time.get_ticks_msec()
	var came := 0
	while Time.get_ticks_msec() < until and Session.client:
		await get_tree().process_frame
		var newest: int = Session.client.newest if Session.client else last
		if newest != last:
			last = newest
			came += 1
			if Time.get_ticks_msec() - at > 200:
				gaps.append(Time.get_ticks_msec() - at)
			at = Time.get_ticks_msec()
		rtt.append(NetworkTimeSynchronizer.rtt * 1000.0)
	rtt.sort()
	saw({"what": "measured", "rtt": snappedf(rtt[rtt.size() / 2], 0.1) if rtt else -1.0, "snapshots": roundi(came / seconds), "gaps": gaps, "way": Meet.way, "in": Session.local != null})


## People made of nothing but a connection: introduced, through a link of their own, let in or not.
func _step(one: Dictionary) -> void:
	one.web.poll()
	for n: Array in one.link.take_news():
		if n[0] == "found":
			one.at = n
		elif n[0] == "up":
			one.peer = ENetMultiplayerPeer.new()
			one.peer.create_client("127.0.0.1", one.link.port)
			var api := SceneMultiplayer.new()
			api.auth_callback = func(id: int, data: PackedByteArray) -> void:
				saw({"what": "guest", "answer": data[0], "way": n[2]})
				if data[0] == 0:
					api.complete_auth(id)
			api.peer_authenticating.connect(func(id: int) -> void: api.send_auth(id, "DESIRI".to_utf8_buffer() + Version.key()))
			api.multiplayer_peer = one.peer
			one.api = api
		elif n[0] == "failed":
			saw({"what": "guest", "answer": -1, "way": ""})
	if one.has("api"):
		one.api.poll()
	if one.how == "dials" and one.has("at") and one.web.get_ready_state() == WebSocketPeer.STATE_OPEN:
		one.how = "asks"
		one.web.send("DESIRI@".to_ascii_buffer() + PackedByteArray([1]) + JSON.stringify({"do": "find", "code": one.code, "key": Version.key().hex_encode(), "at": one.at[1], "hard": one.at[2]}).to_utf8_buffer())
	while one.web.get_available_packet_count() > 0:
		var words: Dictionary = JSON.parse_string(one.web.get_packet().get_string_from_utf8())
		if words.is == "meet":
			Meet._introduce(one.link, words)
		else:
			saw({"what": "guest", "answer": words.why, "way": ""})
