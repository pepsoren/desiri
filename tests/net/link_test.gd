extends Node
## One end of a line of net/link.gd without the rest of the game, for tests/net/link.py: a bare ENet at each end, and the
## time a packet takes there and back. --role=host|guest --dir=... --stars=a,b --relay=ws://..  Or --role=plain-host|plain-guest
## --at=IP for the same without a link in between.
## The two are introduced through files in --dir, by link.py.

const Link := preload("res://net/link.gd")

var _o := {}
var _link: Link
var _enet := ENetConnection.new()
var _result := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		_o[kv[0]] = kv[1] if kv.size() > 1 else "1"
	Engine.max_fps = 60
	var hosting: bool = "host" in _o.role
	var plain: bool = "plain" in _o.role
	if hosting:
		_enet.create_host_bound("*" if plain else "127.0.0.1", 7777 if plain else 0, 8)
	else:
		_enet.create_host(1)
	if not plain:
		_link = Link.new()
		_link.start(Array(str(_o.stars).split(",", false)), str(_o.get("relay", "")), _enet.get_local_port() if hosting else 0)
	var began := Time.get_ticks_msec()
	var way := ["", 0] if not plain else ["plain", 0]
	while way[0] == "":
		await get_tree().process_frame
		for n: Array in _link.take_news():
			print(n)
			match n[0]:
				"found": _say("found", {"at": n[1], "hard": n[2]})
				"up": way = [n[2], Time.get_ticks_msec() - began]
				"failed": way = ["none", 0]
		var words := _read("meet")
		if words:
			began = Time.get_ticks_msec()
			_link.meet(words.id, words.token, words.sure, words.unsure)
		if hosting and _read("middle"):
			_link.through_the_middle(_result.id)
	_result.way = way[0]
	_result.after = way[1]
	if way[0] != "none":
		if hosting:
			_echo(8.0)
		else:
			_enet.connect_to_host(_o.at if plain else "127.0.0.1", 7777 if plain else _link.port, 2)
			_ask(6.0)
	_say("result", _result)
	if _link:
		_link.stop()
	get_tree().quit()


func _say(what: String, data: Dictionary) -> void:
	var path := "%s/%s.%s" % [_o.dir, _o.role, what]
	var f := FileAccess.open(path + "~", FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	DirAccess.rename_absolute(path + "~", path)


func _read(what: String) -> Dictionary:
	var path := "%s/%s.%s" % [_o.dir, _o.role, what]
	if not FileAccess.file_exists(path):
		return {}
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	DirAccess.remove_absolute(path)
	if d.has("id"):
		_result.id = d.id
	return d


## Sends back what comes, without waiting for a frame: the link's own time is what is asked.
func _echo(seconds: float) -> void:
	var until := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		var e := _enet.service(0)
		if e[0] == ENetConnection.EVENT_RECEIVE:
			(e[1] as ENetPacketPeer).send(0, (e[1] as ENetPacketPeer).get_packet(), ENetPacketPeer.FLAG_UNSEQUENCED)
			_enet.flush()
		else:
			OS.delay_usec(50)


func _ask(seconds: float) -> void:
	var until := Time.get_ticks_msec() + int(seconds * 1000)
	var began := Time.get_ticks_usec()
	var next := 0
	var took: Array[float] = []
	var sent := 0
	var peer: ENetPacketPeer
	while Time.get_ticks_msec() < until:
		var e := _enet.service(0)
		if e[0] == ENetConnection.EVENT_CONNECT:
			peer = e[1]
			_result.connected = (Time.get_ticks_usec() - began) / 1000.0
		elif e[0] == ENetConnection.EVENT_RECEIVE:
			took.append((Time.get_ticks_usec() - peer.get_packet().decode_u64(0)) / 1000.0)
		elif peer and Time.get_ticks_usec() >= next:
			next = Time.get_ticks_usec() + 8000
			var b := PackedByteArray()
			b.resize(60)
			b.encode_u64(0, Time.get_ticks_usec())
			peer.send(0, b, ENetPacketPeer.FLAG_UNSEQUENCED)
			_enet.flush()
			sent += 1
		else:
			OS.delay_usec(50)
	took.sort()
	if took:
		_result.middle = snappedf(took[took.size() / 2], 0.01)
		_result.slow = snappedf(took[took.size() * 95 / 100], 0.01)
		_result.lost = snappedf(100.0 * (sent - took.size()) / sent, 0.1)
