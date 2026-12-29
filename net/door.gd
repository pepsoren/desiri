extends Node
## Finds the shared server and says whether it is there, for the menu; then joins it.
## Every place in places.gd is asked by UDP. If none answers, the same words go through a WebSocket.
## It also has private rooms opened there and finds the one a friend's code names: find_room(), then join().
## What is said: deploy/front/wire.go.

const Places := preload("res://net/places.gd")
const Version := preload("res://net/version.gd")
const Tunnel := preload("res://net/tunnel.gd")
const JoinCode := preload("res://net/join_code.gd")

enum State { LOOKING, OPEN, FULL, OLD, AWAY }

const SIZE := 256 ## Of a question.
const EVERY := 3.0 ## Seconds between questions once there is an answer,
const EAGER := 0.5 ## and before.
const FRESH := 8.0 ## An answer older than that no longer counts.
const PATIENCE := 1.5 ## Before the WebSocket is tried,
const WEB_PATIENCE := 5.0 ## and for it.
const WEB_EVERY := 20.0
const OPENING := 512 ## Bytes that ask for a room,
const ROOM_EVERY := 0.25 ## said again after this long,
const ROOM_PATIENCE := 25.0 ## for this long: a Godot may have to start,
const CODE_PATIENCE := 5.0 ## and what asks about a code for this long.
const LONGEST_NAME := 32 ## Letters of a room's: more is none of ours.
const NOT_THERE := "That match is over"
const ROOM_SAYS := ["", NOT_THERE, "", "Full", "One moment"] ## By how the server says it stands: wire.go's roomYes and so on.

enum { ROOM_YES, ROOM_NO, ROOM_WAIT }

signal changed
signal code_changed

var places: Array = Places.UDP ## "name" or "name:port". Tests put their own here.
var web := Places.WEB
var state := State.LOOKING
var people := 0
var link := "" ## To a newer build, empty if there is none.
var code := "" ## Of the private room this machine is in, for friends (net/join_code.gd). "" outside of one.
var looking := false: ## On while the menu shows.
	set = set_looking

var _ways: Array[Way] = []
var _best: Way
var _since := 0.0
var _next := 0.0
var _web: WebSocketPeer
var _web_way: Way
var _web_until := 0.0
var _web_next := 0.0
var _tunnel: Tunnel
var _knock := {} # {ip, port, bytes, until, next}: the ticket, until the server lets us in
var _going := "" # the code of the room this machine is on its way to
var _about := {} # {nonce, answer}: what was asked about a room last


class Way:
	var host := ""
	var port := 0
	var ip := ""
	var asking := -1 # a name being looked up
	var again := 0.0
	var socket: PacketPeerUDP
	var nonces := {} # nonce -> when it was sent
	var took := INF # seconds there and back
	var at := -INF # of the newest answer
	var ticket := PackedByteArray()
	var up := false
	var full := false
	var people := 0
	var key := PackedByteArray()
	var link := ""


func _ready() -> void:
	multiplayer.connected_to_server.connect(func() -> void: _set_code(_going))
	Session.left.connect(func(_why: String) -> void:
		_going = ""
		_set_code(""))


static func _now() -> float:
	return Time.get_ticks_usec() * 0.000001


func set_looking(yes: bool) -> void:
	if looking == yes:
		return
	looking = yes
	_next = 0.0
	if yes:
		_since = _now()
		for w in _ways:
			w.nonces.clear() # an answer that has lain in the socket since the last time is not one: its ticket is long cold
			w.at = -INF
			w.took = INF
		_set_state(State.LOOKING, 0)
	else:
		_web = null


func _set_state(to: State, on: int) -> void:
	if to != state or on != people:
		state = to
		people = on
		changed.emit()


func _exit_tree() -> void:
	if _tunnel:
		_tunnel.stop()


# ---- asking

func _question(w: Way) -> PackedByteArray:
	var b := "DESIRI?".to_ascii_buffer()
	b.append(1)
	var nonce := Crypto.new().generate_random_bytes(8)
	b.append_array(nonce)
	b.resize(SIZE)
	if w.nonces.size() > 20:
		w.nonces.clear()
	w.nonces[nonce.hex_encode()] = _now()
	return b


## True if that was an answer to one of our questions.
func _hear(w: Way, b: PackedByteArray) -> bool:
	if b.size() < 45 or b.size() > SIZE or b.slice(0, 7).get_string_from_ascii() != "DESIRI!" or b[7] != 1:
		return false
	var nonce := b.slice(8, 16).hex_encode()
	if not w.nonces.has(nonce):
		return false
	var took: float = _now() - w.nonces[nonce]
	w.nonces.erase(nonce)
	w.took = took if w.took == INF else lerpf(w.took, took, 0.3)
	w.at = _now()
	w.ticket = b.slice(16, 32)
	w.up = b[32] & 1 != 0
	w.full = b[32] & 2 != 0
	w.people = b[33]
	w.key = b.slice(35, 43)
	w.link = ""
	var o := 44 + b[43] # past the version, which is for people
	if o < b.size() and o + 1 + b[o] <= b.size():
		w.link = _trusted(b.slice(o + 1, o + 1 + b[o]).get_string_from_ascii())
	return true


## Only a page of ours: an answer over UDP could be anybody's.
static func _trusted(address: String) -> String:
	for ours: String in Places.LINKS:
		var fits := RegEx.create_from_string("^https://([a-z0-9-]+\\.)*%s(/[A-Za-z0-9._~/-]*)?$" % ours.replace(".", "\\."))
		if fits.search(address):
			return address
	return ""


func _process(_dt: float) -> void:
	_go_on_knocking()
	if _tunnel and not Session.client:
		_tunnel.stop()
		_tunnel = null
	if not looking:
		return
	if _ways.is_empty():
		for place: String in places:
			var w := Way.new()
			w.host = place.get_slice(":", 0)
			w.port = int(place.get_slice(":", 1)) if ":" in place else Places.PORT
			w.ip = w.host if w.host.is_valid_ip_address() else ""
			_ways.append(w)
	var now := _now()
	for w in _ways:
		_look_up(w, now)
		while w.socket and w.socket.get_available_packet_count() > 0:
			var b := w.socket.get_packet()
			if not _hear(w, b):
				_hear_about(b)
	if now >= _next:
		_next = now + (EVERY if _best else EAGER)
		for w in _ways:
			if w.socket:
				w.socket.put_packet(_question(w))
	_judge(now)


func _look_up(w: Way, now: float) -> void:
	if w.ip == "" and w.asking < 0 and now >= w.again:
		w.asking = IP.resolve_hostname_queue_item(w.host, IP.TYPE_IPV4)
	if w.asking >= 0:
		var how := IP.get_resolve_item_status(w.asking)
		if how == IP.RESOLVER_STATUS_WAITING:
			return
		if how == IP.RESOLVER_STATUS_DONE:
			w.ip = IP.get_resolve_item_address(w.asking)
		IP.erase_resolve_item(w.asking)
		w.asking = -1
		w.again = now + 30.0
	if w.ip and not w.socket:
		w.socket = PacketPeerUDP.new()
		w.socket.set_dest_address(w.ip, w.port)
		w.socket.put_packet(_question(w)) # do not wait for the next round


func _judge(now: float) -> void:
	var was := _best
	_best = null
	for w in _ways:
		if now - w.at < FRESH and w.up and (not _best or w.took < _best.took):
			_best = w
	if not _best:
		_ask_web(now)
		if _web_way and now - _web_way.at < WEB_EVERY + WEB_PATIENCE and _web_way.up:
			_best = _web_way
	elif _web:
		_web = null
	if _best:
		link = _best.link
		_set_state(State.OLD if _best.key != Version.key() else State.FULL if _best.full else State.OPEN, _best.people)
	elif was or now - _since > PATIENCE + 1.0 and not _web:
		_set_state(State.AWAY, 0)


func _ask_web(now: float) -> void:
	if web == "" or now - _since < PATIENCE:
		return
	if not _web and now >= _web_next:
		_web_next = now + WEB_EVERY
		_web = WebSocketPeer.new()
		_web_way = _web_way if _web_way else Way.new()
		_web_until = now + WEB_PATIENCE
		if _web.connect_to_url(web) != OK:
			_web = null
	if not _web:
		return
	_web.poll()
	match _web.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if _web_way.nonces.is_empty():
				_web.send(_question(_web_way))
			while _web and _web.get_available_packet_count() > 0:
				if _hear(_web_way, _web.get_packet()):
					_web.close()
					_web_way.nonces.clear()
					_web = null
		WebSocketPeer.STATE_CLOSED:
			_web = null
	if now > _web_until:
		_web = null
	if not _web and _web_way:
		_web_way.nonces.clear()


# ---- joining

## Joins by the best way there is. Listen to Session for how it went. `to`: the code of a private room.
func join(to := "") -> Error:
	if not _best:
		return ERR_UNAVAILABLE
	var err := _join(to)
	if err == OK:
		_going = to
	return err


func _join(to: String) -> Error:
	if _best == _web_way:
		if _tunnel:
			_tunnel.stop()
		_tunnel = Tunnel.new()
		if not _tunnel.start(web, to):
			return ERR_CANT_CREATE
		return Session.join("127.0.0.1", _tunnel.port, false)
	var err: Error = Session.join(_best.ip, _best.port, false)
	if err == OK:
		_knock = {ip = _best.ip, port = _best.port, bytes = Tunnel.ticket_words(_best.ticket, to), until = _now() + 5.0, next = 0.0}
		_go_on_knocking()
	return err


## The ticket goes out from the game's own socket, before the first words of the game and until they are answered.
func _go_on_knocking() -> void:
	if _knock.is_empty():
		return
	if not Session.client or not Session.enet or not Session.enet.host or _now() > _knock.until \
			or Session.enet.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		_knock = {}
	elif _now() >= _knock.next:
		_knock.next = _now() + 0.2
		for i in 2:
			Session.enet.host.socket_send(_knock.ip, _knock.port, _knock.bytes)


func by_web() -> bool:
	return _tunnel != null


# ---- private rooms

func _set_code(to: String) -> void:
	if code != to:
		code = to
		code_changed.emit()


## Has a room opened, or with `to` asks whether that code is any good, without going there. Gives [what is wrong, "" if
## nothing is; the code to join() with].
func find_room(to := "") -> Array:
	var asked := JoinCode.read(to)
	if to != "" and (asked.is_empty() or asked.server not in Places.SERVERS or asked.room.length() > LONGEST_NAME):
		return [NOT_THERE, ""]
	if not _best:
		return ["Offline", ""]
	var nonce := Crypto.new().generate_random_bytes(8)
	if asked:
		var how: Array = await _ask_about(nonce, CODE_PATIENCE, func(ticket: PackedByteArray) -> PackedByteArray:
			var b := Tunnel.ticket_words(ticket, to) + nonce
			b.resize(SIZE)
			return b)
		return [how[0], to]
	# The secret comes back locked with this key, so that nobody on the way reads it. Making one takes a moment.
	var making := Thread.new()
	making.start(func() -> CryptoKey: return Crypto.new().generate_rsa(2048))
	while making.is_alive():
		await get_tree().process_frame
	var key: CryptoKey = making.wait_to_finish()
	var words := key.save_to_string(true).to_ascii_buffer()
	var got: Array = await _ask_about(nonce, ROOM_PATIENCE, func(ticket: PackedByteArray) -> PackedByteArray:
		var b := "DESIRI*".to_ascii_buffer()
		b.append(1)
		b += ticket + nonce + words
		b.resize(OPENING)
		return b)
	if got[0] != "":
		return [got[0], ""]
	var named := Crypto.new().decrypt(key, got[1]).get_string_from_ascii().split("-", true, 1)
	var made := JoinCode.make(Places.SERVERS[0], named[0], named[1]) if named.size() == 2 else ""
	return ["" if made else "Offline", made]


## Says `words` (of the newest ticket) until the server knows how it stands. Gives [what is wrong, what else it said].
func _ask_about(nonce: PackedByteArray, patience: float, words: Callable) -> Array:
	_about = {"nonce": nonce, "answer": PackedByteArray()}
	var mine := _about
	var web_way: bool = _best == _web_way
	var line: WebSocketPeer
	if web_way:
		line = WebSocketPeer.new()
		if line.connect_to_url(web) != OK:
			return ["Offline", null]
	var until := _now() + patience
	var next := 0.0
	while _now() < until and _best and _about == mine:
		if web_way:
			line.poll()
			while line.get_available_packet_count() > 0:
				_hear_about(line.get_packet())
			if line.get_ready_state() == WebSocketPeer.STATE_CLOSED:
				break
		var b: PackedByteArray = mine.answer
		if b.size() > 0 and b[16] != ROOM_WAIT:
			if line:
				line.close()
			return [ROOM_SAYS[b[16]], b.slice(17)]
		if _now() >= next and (not web_way or line.get_ready_state() == WebSocketPeer.STATE_OPEN):
			next = _now() + ROOM_EVERY
			var said: PackedByteArray = words.call(_best.ticket)
			if web_way:
				line.send(said)
			elif _best.socket:
				_best.socket.put_packet(said)
		await get_tree().process_frame
	return ["Offline", null]


func _hear_about(b: PackedByteArray) -> void:
	if _about and b.size() >= 17 and b.size() <= OPENING and b.slice(0, 7).get_string_from_ascii() == "DESIRI#" and b[7] == 1 \
			and b.slice(8, 16) == _about.nonce and b[16] < ROOM_SAYS.size():
		_about.answer = b
