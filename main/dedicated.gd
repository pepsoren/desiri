extends Node
## The shared server: match after match, bots in the empty places. With nobody on it sleeps, and whoever
## comes next starts a fresh match. The front (deploy/front) stands before it, is told once a second who is
## on, and cuts off whom the gate put out.
## Or a private room, which the front starts for a group of friends and stops when they have gone: their lobby
## (main/lobby.gd), a match when their leader says so, and the lobby again.

const Version := preload("res://net/version.gd")
const Gate := preload("res://net/gate.gd")

const EMPTY := 5.0 ## Seconds without anybody before it sleeps.
const AWAY := 300.0 ## Seconds somebody may do nothing at all.
const AGE := 12 * 3600.0 ## Asleep and this old: end, the front starts a new one.

var game: Node
var port := 8820
var room := false ## A private room.
var idle := 1800.0 ## Seconds a room's lobby may stand with nothing happening in it.
var asleep := false

var _front := PacketPeerUDP.new()
var _cut: Array = []
var _next := 0.0
var _empty := 0.0
var _still := {} # id -> [what they looked like, since]
var _stirred := 0.0 # when something last happened in the lobby
var _log := Complaints.new()


## Engine errors made by a packet count against whoever sent it.
class Complaints extends Logger:
	var _lock := Mutex.new()
	var _seen := 0

	func _log_error(_function: String, file: String, _line: int, _code: String, _rationale: String, _notify: bool, _type: int, _traces: Array[ScriptBacktrace]) -> void:
		if "multiplayer" in file or "marshalls" in file or "variant" in file:
			_lock.lock()
			_seen += 1
			_lock.unlock()

	func take() -> int:
		_lock.lock()
		var n := _seen
		_seen = 0
		_lock.unlock()
		return n


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	OS.add_logger(_log)
	NetfoxLogger.log_level = NetfoxLogger.LOG_ERROR # and not a line for every coming and going
	NetfoxLogger.module_log_level = {}
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	multiplayer.peer_connected.connect(func(id: int) -> void:
		wake()
		print("%d joined, %d on" % [id % 1000, Session.people()]))
	multiplayer.peer_disconnected.connect(func(id: int) -> void:
		_still.erase(id)
		print("%d left, %d on" % [id % 1000, Session.people()]))
	game.happened.connect(func(e: Dictionary) -> void:
		if e.type in ["match_start", "round_end", "match_end"]:
			print("%s %s" % [e.type, game.rules.scores]))
	game.lobby.changed.connect(func() -> void: _stirred = _now())


## `tell`: the front's port on this machine.
func start(on: int, tell: int) -> Error:
	port = on
	_front.set_dest_address("127.0.0.1", tell)
	return sleep()


static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


## A fresh match or an empty lobby, and time stands still in it.
func sleep() -> Error:
	var err: Error = game.lobby.open_room(port, "127.0.0.1") if room else game.start(port, false, "127.0.0.1")
	if err != OK:
		return err
	Session.gate.complaints = _log.take
	Session.gate.put_out.connect(func(id: int, from: int, why: String) -> void:
		print("%d put out: %s" % [id % 1000, why if why else "silent"])
		if why:
			_cut.append({"port": from, "why": why}))
	asleep = true
	get_tree().paused = true
	PhysicsServer3D.set_active(false)
	Engine.max_fps = 20
	print("asleep")
	return OK


func wake() -> void:
	_empty = 0.0
	if not asleep:
		return
	asleep = false
	Engine.max_fps = 120
	PhysicsServer3D.set_active(true)
	get_tree().paused = false
	print("awake")


func _process(dt: float) -> void:
	if asleep:
		multiplayer.poll()
	_next -= dt
	if _next > 0.0:
		return
	_next = 1.0
	var on: int = Session.people()
	_front.put_packet(JSON.stringify({"port": port, "people": on, "places": Session.MAX_PLAYERS, "full": on >= Session.MAX_PLAYERS,
			"version": Version.number(), "key": Version.key().hex_encode(), "cut": _cut}).to_utf8_buffer())
	_cut = []
	if asleep:
		if _now() > AGE and not room:
			get_tree().quit()
		return
	_empty = _empty + 1.0 if on == 0 else 0.0
	if _empty >= EMPTY:
		sleep()
	elif not game.lobby.on:
		_mind_the_still()
	elif _now() - _stirred > idle:
		for id: int in game.lobby.people:
			Session.show_out(id, "Away")
		_stirred = _now()


func _mind_the_still() -> void:
	var now := _now()
	for id: int in Session.players:
		if id <= 1:
			continue
		var p: Node = Session.players[id]
		var looks := [p.yaw, p.pitch, p.life]
		if not _still.has(id) or _still[id][0] != looks:
			_still[id] = [looks, now]
		elif now - _still[id][1] > AWAY:
			_still[id][1] = INF
			Session.show_out(id, "Away")
