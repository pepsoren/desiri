extends MultiplayerPeerExtension
## Stands between ENet and the rest on a server, and treats every packet as a cheater's. Whatever is not
## something this game's clients send is dropped here, before the engine looks at it. Those who keep at it,
## or send too much, are put out.
## Each `@rpc("any_peer")` in the game must also ask Session.allow() first, see tests/net/hostile.py.

const BIGGEST := 600 ## Bytes. The longest a client sends is under 150.
const PACKETS := 150.0 ## A second; an honest client sends about 70.
const BURST := 400.0 ## After a hitch they arrive all at once.
const ASKS := 8.0 ## Votes, picks and the like, a second,
const ASKS_BURST := 40.0 ## and at once.
const STRIKES := 40.0 ## Out at this many; one is forgiven a second.
const PATHS := 64 ## Nodes a client may name. An honest one names a handful.
const LATE := 10.0 ## Seconds from connecting to playing.
const TOGETHER := 1000 ## Bytes for one person that may wait to go out together: packets over about 1300 do not get through everywhere.
const EXTRA := 12 # what ENet adds to each
const SILENT := 20.0 ## Seconds without a command.

signal put_out(id: int, port: int, why: String) ## `port` is theirs, as this machine sees it.

# the engine's own numbers, scene_multiplayer.h
const REMOTE_CALL := 0
const SIMPLIFY_PATH := 1
const CONFIRM_PATH := 2
const SYSTEM := 7
const KIND := 7


class Guest:
	var packets := BURST
	var asks := ASKS_BURST
	var strikes := 0.0
	var paths := 0
	var system := 0 # packets from before they were let in
	var since := 0.0
	var heard := 0.0
	var playing := false
	var leaving := -1.0


var enet: ENetMultiplayerPeer
var guests := {} # peer id -> Guest
var reading := 0 ## Whose packet the engine is busy with.
var dropped := 0
var complaints := Callable() ## Gives the number of errors the engine made since it was last asked.

var _in: Array = [] # [peer, mode, channel, bytes]
var _target := 0
var _mode := TRANSFER_MODE_RELIABLE
var _channel := 0
var _at := 0.0
var _waiting := {} # peer id -> bytes handed to ENet since it last sent; 0: to everyone


func _init(real: ENetMultiplayerPeer) -> void:
	enet = real
	enet.peer_connected.connect(_come)
	enet.peer_disconnected.connect(_gone)


func _come(id: int) -> void:
	var g := Guest.new()
	g.since = _now()
	g.heard = g.since
	guests[id] = g
	peer_connected.emit(id)


## However they went, the game hears of it once.
func _gone(id: int) -> void:
	if guests.erase(id):
		peer_disconnected.emit(id)


static func _now() -> float:
	return Time.get_ticks_usec() * 0.000001


# ---- judging

## Counts something wrong against a peer.
func strike(id: int, how_bad: float, why: String) -> void:
	var g: Guest = guests.get(id)
	if not g or g.leaving >= 0.0:
		return
	g.strikes += how_bad
	if g.strikes >= STRIKES:
		throw_out(id, why)


func throw_out(id: int, why: String) -> void:
	var g: Guest = guests.get(id)
	if not g or g.leaving >= 0.0:
		return
	g.leaving = 0.0
	var link := enet.get_peer(id)
	put_out.emit(id, link.get_remote_port() if link else 0, why)
	enet.disconnect_peer(id)


## Whether this peer may ask for something now. For everything a client can call that makes the server work or talk.
func allow(id: int) -> bool:
	var g: Guest = guests.get(id)
	if not g or g.leaving >= 0.0:
		return false
	if g.asks < 1.0:
		strike(id, 1.0, "asks")
		return false
	g.asks -= 1.0
	return true


## What waits goes out now.
func flush() -> void:
	_waiting.clear()
	if enet.host:
		enet.host.flush()


## They are playing, and this moment gave a sign of life.
func alive(id: int) -> void:
	var g: Guest = guests.get(id)
	if g:
		g.playing = true
		g.heard = _at


func _fits(g: Guest, b: PackedByteArray) -> bool:
	if b.size() < 2 or b.size() > BIGGEST:
		return false
	match b[0] & KIND:
		REMOTE_CALL:
			return true
		SIMPLIFY_PATH:
			g.paths += 1
			return g.paths <= PATHS
		CONFIRM_PATH:
			return b.size() == 6
		SYSTEM:
			g.system += 1
			return b[1] == 0 and g.system <= 4 and b.size() <= 64 # only the greeting
	return false


func _poll() -> void:
	reading = 0
	for id: int in guests.keys(): # whom we put out will not answer a goodbye: ENet would wait up to 30 s for it
		if guests[id].leaving >= 0.0:
			if enet.get_peer(id):
				enet.disconnect_peer(id, true)
			_gone(id)
	_waiting.clear()
	enet.poll()
	var before := _at
	_at = _now()
	var dt := clampf(_at - before, 0.0, 1.0)
	for id: int in guests.keys():
		var g: Guest = guests[id]
		g.packets = minf(BURST, g.packets + PACKETS * dt)
		g.asks = minf(ASKS_BURST, g.asks + ASKS * dt)
		g.strikes = maxf(0.0, g.strikes - dt)
		if not g.playing and _at - g.since > LATE:
			throw_out(id, "")
		elif g.playing and _at - g.heard > SILENT:
			throw_out(id, "")
	while enet.get_available_packet_count() > 0:
		var id := enet.get_packet_peer()
		var mode := enet.get_packet_mode()
		var channel := enet.get_packet_channel()
		var bytes := enet.get_packet()
		var g: Guest = guests.get(id)
		if not g or g.leaving >= 0.0:
			continue
		if g.packets < 1.0:
			dropped += 1
			strike(id, 0.5, "flood")
			continue
		g.packets -= 1.0
		if not _fits(g, bytes):
			dropped += 1
			strike(id, 4.0, "nonsense")
			continue
		_in.append([id, mode, channel, bytes])


# ---- the rest hands things through

func _get_available_packet_count() -> int:
	if complaints.is_valid():
		var n: int = complaints.call()
		if n > 0 and reading:
			strike(reading, 8.0 * n, "bad packets")
	if _in.is_empty():
		reading = 0
	return _in.size()


func _get_packet_peer() -> int:
	return _in[0][0] if _in else 0


func _get_packet_mode() -> TransferMode:
	return _in[0][1] if _in else TRANSFER_MODE_RELIABLE


func _get_packet_channel() -> int:
	return _in[0][2] if _in else 0


func _get_packet_script() -> PackedByteArray:
	if _in.is_empty():
		return PackedByteArray()
	var next: Array = _in.pop_front()
	reading = next[0]
	return next[3]


func _put_packet_script(bytes: PackedByteArray) -> Error:
	if _target > 0 and guests.has(_target) and guests[_target].leaving >= 0.0:
		return OK # nothing more for them
	var to := maxi(_target, 0)
	var most := 0
	for id: int in _waiting:
		if id == to or to == 0:
			most = maxi(most, _waiting[id])
	if most and most + _waiting.get(0, 0) * int(to != 0) + bytes.size() + EXTRA > TOGETHER:
		flush()
	_waiting[to] = _waiting.get(to, 0) + bytes.size() + EXTRA
	enet.set_target_peer(_target)
	enet.transfer_mode = _mode
	enet.transfer_channel = _channel
	return enet.put_packet(bytes)


func _set_target_peer(id: int) -> void:
	_target = id


func _set_transfer_mode(mode: TransferMode) -> void:
	_mode = mode


func _get_transfer_mode() -> TransferMode:
	return _mode


func _set_transfer_channel(channel: int) -> void:
	_channel = channel


func _get_transfer_channel() -> int:
	return _channel


func _get_max_packet_size() -> int:
	return 1 << 24


func _is_server() -> bool:
	return true


func _is_server_relay_supported() -> bool:
	return true


func _get_unique_id() -> int:
	return 1


func _get_connection_status() -> ConnectionStatus:
	return enet.get_connection_status()


func _set_refuse_new_connections(yes: bool) -> void:
	enet.refuse_new_connections = yes


func _is_refusing_new_connections() -> bool:
	return enet.refuse_new_connections


func _disconnect_peer(id: int, force: bool) -> void:
	enet.disconnect_peer(id, force)


func _close() -> void:
	_in.clear()
	enet.close()
