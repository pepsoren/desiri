extends Node
## One client of tests/net/hostile.py. --role=honest plays and watches whether anything disturbs it;
## --role=hostile joins again and again and does everything a client must not do. With --code=CODE all of it is in
## that private room, where --role=leader came first and watches its lobby.

const MAIN := preload("res://main/main.tscn")
const Player := preload("res://player/player.gd")
const Command := preload("res://net/command.gd")

var args := {role = "honest", at = "127.0.0.1:8900", life = "60", web = ""}
var main: Node3D
var ui: CanvasLayer
var result := {gaps = [], left = [], clock = 0.0}
var _last := -1
var _last_at := 0.0
var _rng := RandomNumberGenerator.new()
var _why := ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	Engine.max_fps = 60
	main = MAIN.instantiate()
	main.name = "Main"
	main.options = {"map": "city", "scripted": "1", "name": args.role}
	get_tree().root.add_child.call_deferred(main)
	await main.ready
	ui = main.ui
	ui.door.places = [args.at]
	ui.door.web = args.web
	Session.left.connect(func(why: String) -> void:
		_why = why
		if why:
			result.left.append(why))
	if args.role == "leader":
		main.game.lobby.changed.connect(_watch_lobby)
		await _join()
		get_tree().create_timer(float(args.life)).timeout.connect(_finish)
	elif args.role == "honest":
		Session.local_brain = _wander
		await _join()
		get_tree().create_timer(float(args.life)).timeout.connect(_finish)
	else:
		for attack: String in str(args.get("attacks", "all")).split(","):
			await _attack(attack)
		_finish()


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _join() -> bool:
	for tries in 100: # the other attacker shares the address, which may be blocked just now
		if ui.door.state != ui.door.State.LOOKING and ui.door._best and not Session.client:
			if args.has("code"):
				await ui.join_room(args.code)
			else:
				ui.play_online()
		await wait(0.25)
		if Session.local or main.game.lobby.on:
			return true
	return false


## What anybody saw of the lobby while it was led from here.
func _watch_lobby() -> void:
	var lobby: Node = main.game.lobby
	if not lobby.on:
		return
	var me: int = lobby.mine().get("crew", -1)
	for what: Array in [["map", lobby.map], ["bots", lobby.bots], ["crew", me]]:
		if what[1] not in result.get_or_add(what[0], []) and str(what[1]) != "":
			result[what[0]].append(what[1])
	result.most = maxi(result.get("most", 0), lobby.people.size())
	for p: Dictionary in lobby.people.values():
		result.names = maxi(result.get("names", 0), (p.name as String).length())


func _wander(p: Player, c: Command) -> void:
	c.buttons = Command.FORWARD
	c.yaw = p.yaw + 0.02


func _process(_dt: float) -> void:
	if args.role != "honest" or not Session.client or not Session.local:
		return
	var newest: int = Session.client.newest
	var now := Time.get_ticks_msec() / 1000.0
	if newest == _last:
		return
	if _last >= 0:
		if now - _last_at > 0.15:
			result.gaps.append(snappedf(now - _last_at, 0.01))
		result.clock = maxf(result.clock, absf((newest - _last) / 60.0 - (now - _last_at)))
	_last = newest
	_last_at = now
	result.snapshots = result.get("snapshots", 0) + 1


func _finish() -> void:
	result.here = Session.local != null
	result.lobby = main.game.lobby.on
	result.leads = main.game.lobby.leads()
	result.roster = main.game.roster.values().filter(func(r: Dictionary) -> bool: return not r.bot).map(func(r: Dictionary) -> String: return r.name)
	result.players = Session.players.size()
	result.state = ui.door.state
	print("RESULT ", JSON.stringify(result))
	Session.leave()
	get_tree().quit()


# ---- the other one

func _raw(b: PackedByteArray, mode := MultiplayerPeer.TRANSFER_MODE_RELIABLE) -> void:
	if not Session.enet or Session.enet.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	Session.enet.set_target_peer(1)
	Session.enet.transfer_mode = mode
	Session.enet.put_packet(b)


func _junk(size: int) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(size)
	for i in size:
		b[i] = _rng.randi() & 255
	return b


## For so many seconds, a few times a frame.
func _for(seconds: float, each: Callable, times := 20) -> void:
	var end := Time.get_ticks_msec() + seconds * 1000.0
	while Time.get_ticks_msec() < end and Session.client:
		for i in times:
			each.call(i)
		await get_tree().process_frame


func _attack(name: String) -> void:
	_why = ""
	var inside := await _join()
	var net := NetworkCommandServer
	var time := NetworkTimeSynchronizer
	var game: Node = main.game
	var lobby: Node = game.lobby
	var before: int = NetworkTime.tick
	if inside:
		match name:
			"clock":
				for t: Variant in [1.0e9, -1.0e9, NAN, INF, "now", [1, 2]]:
					net.send_command(time._cmd_set_time._idx, var_to_bytes(t), 1)
				await wait(1.0)
			"netfox":
				await _for(1.0, func(i: int) -> void:
					net.send_command(i % 14, _junk(_rng.randi_range(0, 80)), 1, i % 3)
					NetworkTime._tickrate_handshake._submit_tickrate.rpc_id(1, i))
			"tickrate":
				NetworkTime._tickrate_handshake._submit_tickrate.rpc_id(1, 1000000)
				await wait(1.0)
			"server_calls": # everything only the server may say
				var victim := 1
				for id: int in Session.players:
					if id > 1 and id != Session.local.id:
						victim = id
				await _for(1.0, func(_i: int) -> void:
					Session._removed.rpc_id(1, victim)
					Session._added.rpc_id(1, 77, 7, 0, Vector3.ZERO, 0)
					Session._hero.rpc_id(1, victim, 3)
					Session.died.rpc_id(1, victim, Session.local.id if Session.local else 0)
					Session.hit.rpc_id(1, victim, 9999)
					Session.respawned.rpc_id(1, victim, 0.0)
					Session.snapshot.rpc_id(1, _junk(40))
					Session.news.rpc_id(1, "x", [])
					Session._goodbye.rpc_id(1, "x")
					game._said.rpc_id(1, "state", var_to_bytes([3]))
					game._said.rpc_id(1, "event", var_to_bytes({type = "match_end", winner = 1}))
					game._said.rpc_id(1, "roster", var_to_bytes([[], []]))
					game.picks._show.rpc_id(1, {})
					game.pings._show.rpc_id(1, victim, 1, Vector3.ZERO)
					game.shop._show.rpc_id(1, {})
					game.shop._plan.rpc_id(1, 0, _junk(6), _junk(8)), 1)
			"lead": # what only the leader may do
				var all: Array = lobby.people.keys()
				await _for(1.0, func(i: int) -> void:
					if i == 0 and Engine.get_process_frames() % 10 == 0:
						lobby._choose.rpc_id(1, "hill", "hard")
						lobby._start.rpc_id(1)
						for id: int in all:
							lobby._move.rpc_id(1, id)
							lobby._remove.rpc_id(1, id), 1)
			"lobby_types":
				await _for(1.0, func(i: int) -> void:
					var odd: Variant = [NAN, INF, -1, 1 << 62, "x", {}, [], Vector3(NAN, 0, 0), null, NodePath("/root"), PackedByteArray()][i % 11]
					for call: String in ["_hello", "_move", "_remove", "_choose", "_start", "_switch"]:
						lobby.rpc_id(1, call, odd)
					lobby.rpc_id(1, "_hello", odd, odd)
					lobby.rpc_id(1, "_choose", odd, odd)
					lobby._list.rpc_id(1, PackedInt32Array([5]), PackedStringArray(["x"]), PackedByteArray([0]), PackedStringArray([""]), 5, "hill", "hard", false)
					lobby._over.rpc_id(1))
			"asks_lobby":
				await _for(2.0, func(i: int) -> void:
					lobby._hello.rpc_id(1, "\u202En%d" % i + "x".repeat(300), "../%d" % i + "y".repeat(300))
					lobby._switch.rpc_id(1))
			"types":
				await _for(1.0, func(i: int) -> void:
					var odd: Variant = [NAN, INF, -1, 1 << 62, "x", {}, [], Vector3(NAN, 0, 0), null, NodePath("/root"), PackedByteArray()][i % 11]
					Session.rpc_id(1, "commands", odd)
					game.rpc_id(1, "_vote", odd)
					game.rpc_id(1, "_hello", odd)
					game.picks.rpc_id(1, "_ask", odd, odd)
					game.picks.rpc_id(1, "_dress", odd, odd)
					game.rpc_id(1, "_far_now", odd)
					game.rpc_id(1, "_here", odd)
					game.rpc_id(1, "_vote", odd, odd, odd)
					game.shop.rpc_id(1, "_buy", odd)
					game.shop.rpc_id(1, "_sell", odd)
					game.shop.rpc_id(1, "_sets", odd)
					game.pings.rpc_id(1, "_ask", odd)
					game.pings.rpc_id(1, "_ask", odd, odd, odd))
			"pings": # well formed, but nonsense, and far too often
				await _for(2.0, func(i: int) -> void:
					var bad: float = [NAN, INF, -INF, 1.0e30, -1.0e30, 7.0][i % 6]
					game.pings._ask.rpc_id(1, bad, 0.0, 0.0)
					game.pings._ask.rpc_id(1, 0.0, bad, 0.0)
					game.pings._ask.rpc_id(1, 0.0, -0.3, bad)
					game.pings._ask.rpc_id(1, 0.0, -0.3, float(NetworkTime.tick)), 1)
			"shop": # well formed, but nonsense, and far too often
				await _for(2.0, func(i: int) -> void:
					game.shop._buy.rpc_id(1, [0, -1, 99, 1 << 62][i % 4])
					game.shop._sell.rpc_id(1, [0, -1, 99, 1 << 62, 5][i % 5])
					game.shop._undo.rpc_id(1)
					game.shop._sets.rpc_id(1, [{"ines": _junk(8)}, {"ines": 5}, {5: _junk(8)}, {"nobody": _junk(300)}, {}][i % 5]), 1)
			"objects":
				await _for(1.0, func(_i: int) -> void: # by hand, as the engine will not send one
					var b := PackedByteArray([0, 0, 0, 1])
					b.append_array(var_to_bytes_with_objects(RefCounted.new()))
					_raw(b))
			"names":
				for text: String in ["\u202Egnp.exe", "\u0000\u0007\u001b[31m", "A\u0300\u0301\u0302\u0303\u0304\u0305\u0306", "\n\n\n", "\u200b\u200b", "x".repeat(500), "[b]Bo[/b]"]:
					game._hello.rpc_id(1, text)
					await wait(0.3)
					result.get_or_add("names", []).append(game.roster.get(multiplayer.get_unique_id(), {}).get("name", "?"))
			"huge":
				game._hello.rpc_id(1, "x".repeat(3000000))
				Session.commands.rpc_id(1, _junk(100000))
				await wait(1.5)
			"asks":
				await _for(2.0, func(i: int) -> void:
					game._vote.rpc_id(1, i % 3)
					game.picks._ask.rpc_id(1, i % 5, false)
					game.picks._dress.rpc_id(1, ["winter", "../../x", "y".repeat(5000), ""][i % 4], "winter")
					game._here.rpc_id(1)
					game._far_now.rpc_id(1, i - 50)
					game._hello.rpc_id(1, "n%d" % i))
			"commands":
				await _for(2.0, func(i: int) -> void:
					var b := _junk(_rng.randi_range(0, 90))
					if b.size() > 5 and i % 2:
						b.encode_u32(0, NetworkTime.tick + _rng.randi_range(-50, 50))
						b[4] = 8
					Session.commands.rpc_id(1, b), 1)
			"flood":
				await _for(3.0, func(_i: int) -> void: Session.commands.rpc_id(1, _junk(85)), 200)
			"small": # as many of the smallest messages as fit in each packet
				await _for(3.0, func(_i: int) -> void: _raw(_junk(2), MultiplayerPeer.TRANSFER_MODE_UNRELIABLE), 300)
			"raw":
				await _for(1.5, func(_i: int) -> void: _raw(_junk(_rng.randi_range(1, 700)), _rng.randi() % 3), 2)
			"lengths": # arrays that claim to be enormous
				await _for(1.0, func(i: int) -> void:
					var b := PackedByteArray([0, i % 4, i % 8, 1])
					b.append_array(var_to_bytes(PackedByteArray([1])).slice(0, 4))
					b.append_array(PackedByteArray([255, 255, 255, 127, 0, 0]))
					_raw(b), 1)
			"nested":
				var deep: Array = []
				for i in 60:
					deep = [deep]
				await _for(1.0, func(_i: int) -> void: game.rpc_id(1, "_vote", deep), 2)
			"paths":
				await _for(1.0, func(i: int) -> void:
					var b := PackedByteArray([1])
					b.append_array("0123456789abcdef0123456789abcdef".to_ascii_buffer())
					b.append(0)
					b.append_array(PackedByteArray([_rng.randi() & 255, _rng.randi() & 255, i, 0]))
					b.append_array("/root/Main/Game".to_ascii_buffer())
					b.append(0)
					_raw(b))
			"spawn":
				await _for(1.0, func(i: int) -> void:
					var b := _junk(40)
					b[0] = 3 + i % 5
					_raw(b), 3)
			"mute": # plays and then says nothing more, but stays connected
				Session.client.muted = true
				await wait(23.0)
			"polite": # nothing wrong with this one: proves the others are put out for what they do
				await wait(3.0)
	var still: bool = (Session.local != null or lobby.on) and Session.enet and Session.enet.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED
	print("ATTACK ", JSON.stringify({name = name, inside = inside, still = still, why = _why, ticks = NetworkTime.tick - before}))
	Session.leave()
	await wait(1.0)
