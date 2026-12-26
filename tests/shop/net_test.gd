extends Node
## One process of the shop's network test, started by net.py: the server, or one of three people.
## Ana buys while she runs in a circle, Bo cheats, Cy comes in the middle of a round.

const MAIN := preload("res://main/main.tscn")
const Player := preload("res://player/player.gd")
const Command := preload("res://net/command.gd")
const Kit := preload("res://abilities/kit.gd")

const SET := [4, 0, 4, 0, 4, 0, 0, 0] # legal for every hero, and nobody's ready-made one

var args := {role = "server", port = "8740", life = "40"}
var main: Node3D
var out := {}
var age := 0.0
var play_age := 0.0
var step := 0
var _far := Vector3.INF


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	get_tree().create_timer(float(args.life)).timeout.connect(_finish)
	main = MAIN.instantiate()
	main.name = "Main"
	main.options = {"map": "city", "server": "1", "port": args.port, "test": "1", "bots": "2"} if args.role == "server" else {"scripted": "1", "name": args.role}
	get_tree().root.add_child.call_deferred(main)
	await main.ready
	if args.role == "server":
		main.game.seed_value = 5
		return
	Engine.max_fps = 90
	Session.local_brain = _think
	main.game.keep_record = true
	out = {fixes = [], moved = []}
	if args.role != "Bo":
		for hero: String in main.game.shop.Cards.ALL:
			main.game.shop.sets[hero] = PackedByteArray(SET)
	await get_tree().create_timer(float(args.get("wait", "1"))).timeout
	main.ui.join("127.0.0.1", int(args.port))


func _think(p: Player, c: Command) -> void:
	c.yaw = wrapf(c.tick * 0.05, -PI, PI)
	c.pitch = 0.0
	if args.role == "Bo":
		c.yaw = 0.0 if c.tick % 240 < 120 else PI
	c.buttons = Command.FORWARD
	if args.role == "Ana" and c.tick % 90 < 3:
		c.buttons |= Command.ABILITY_1


func _process(dt: float) -> void:
	age += dt
	if not main or not main.game or main.game.state.is_empty() and args.role != "server":
		return
	if args.role == "server":
		_serve(dt)
	else:
		_ask(dt)


func _physics_process(_dt: float) -> void:
	if args.role == "server" or not Session.local or not Session.client:
		return
	if not out.has("id"):
		out.id = Session.local.id
		out.crew = Session.local.crew
		Session.local.corrected.connect(func(far: float) -> void: out.moved.append([main.game.now if main.game.rules else Session.client.newest, far]))
	if Session.client.kit_fixes > out.get("kit_fixes", 0):
		out.fixes.append(Session.client.newest)
		out.kit_fixes = Session.client.kit_fixes


# ---- the server: moves the match along and notes what everyone really owns

func _named(name: String) -> Player:
	for id: int in main.game.roster:
		if main.game.roster[id].name == name:
			return Session.players.get(id)
	return null


func _note(what: String) -> void:
	var all := {}
	var shop: Node = main.game.shop
	for p: Player in Session.players.values():
		all[main.game.roster[p.id].name if p.id > 0 else str(p.id)] = {id = p.id, crew = p.crew, hero = p.hero.key, items = Array(shop.rules.purses[p.id].items), scrap = shop.rules.purses[p.id].scrap,
				cards = Array(shop._worn[p.id].cards), on = [Array(p.kit.mods.items), Array(p.kit.mods.cards)]}
	out[what] = all


func _serve(dt: float) -> void:
	var rules: RoundRules = main.game.rules
	if not rules:
		return
	var ana := _named("Ana")
	var bo := _named("Bo")
	if rules.phase == RoundRules.Phase.VOTE:
		if not ana or not bo:
			rules.time_left = 30.0
			age = 0.0
		elif age > 6.0:
			_note("vote")
			rules.time_left = 0.0
		return
	play_age += dt
	for p: Player in Session.players.values():
		if p.id > 0:
			Session.server._seats[p.id].hp = p.hero.health # nobody dies; protection would be news to their machines
	if rules.time_left < 60.0:
		rules.time_left = 60.0
	if step == 0 and play_age > 1.0:
		step = 1
		main.game.shop.rules.purses[ana.id].scrap = 9999.0
		main.game.shop.rules.purses[bo.id].scrap = 9999.0
		bo.place(Vector3(MapData.base_spawns(bo.crew)[0].x * 0.72, 0.05, 0), 0.0)
	if step == 1 and play_age > 9.0:
		step = 2
		_note("bought")
	if step == 2 and play_age > 11.0:
		step = 3
		_far = bo.global_position
	if step >= 3 and bo and play_age < 14.0: # Bo's own machine says he has light feet now
		var v := Vector2(bo.velocity.x, bo.velocity.z).length()
		out.bo_speed = maxf(out.get("bo_speed", 0.0), v)
	if play_age > 15.0 and _named("Ana") and _named("Bo") and _named("Cy"): # the last while all three are here
		_note("end")


# ---- a person

func _ask(dt: float) -> void:
	var game: Node = main.game
	var shop: Node = game.shop
	var me: Player = Session.local
	if not me:
		return
	var play: bool = game.state.phase == RoundRules.Phase.PLAY
	play_age += dt if play else 0.0
	if not play:
		age = maxf(age, 0.0)
	match args.role:
		"Ana":
			var plan := [[1.5, 3, 0], [2.5, 3, 0], [3.5, 3, 0], [4.5, 1, 0], [5.0, 2, 1], [5.5, 0, 0], [6.0, -1, 0]]
			if play and step < plan.size() and play_age > plan[step][0]:
				if plan[step][1] < 0:
					shop.undo()
				else:
					shop.buy(plan[step][1], plan[step][2])
				step += 1
		"Bo":
			if not play and step == 0 and age > 3.0:
				step = 1
				shop._buy.rpc_id(1, 0, 0) # the only one he can pay
				for bad: Array in [[0, 0], [0, 1], [3, 2], [9, 0], [-1, 0], [0, -1], [1, 7]]:
					shop._buy.rpc_id(1, bad[0], bad[1])
				for bad: Variant in [{"sunday": PackedByteArray([4, 4, 4, 1, 0, 0, 0, 0])}, {"sunday": PackedByteArray([5, 0, 0, 0, 0, 0, 0, 0])},
						{"ines": PackedByteArray([1, 1, 1, 1, 1, 1, 0, 0])}, {"ines": PackedByteArray([1])}, {"nobody": PackedByteArray(SET)},
						{3: 4}, {"morra": [4, 0, 4, 0, 4, 0, 0, 0]}, {"koshen": "all"}]:
					shop._sets.rpc_id(1, bad)
			elif play and step == 1 and play_age > 4.0: # far from home, with all the scrap there is
				step = 2
				out.open_far = shop.open()
				for category in 4:
					shop._buy.rpc_id(1, category, 0)
				shop._undo.rpc_id(1)
			elif step == 2 and play_age > 9.5: # long after coming in
				step = 3
				var sets := {}
				for hero: String in shop.Cards.ALL:
					sets[hero] = PackedByteArray(SET) # legal, but the round is on
				shop._sets.rpc_id(1, sets)
			elif step == 3 and play_age > 11.0:
				step = 4
			if step == 4 and play_age < 13.0:
				me.kit.mods.own(PackedByteArray([0, 0, 0, 3]), me.kit.mods.cards)


func _finish() -> void:
	if args.role != "server" and Session.local:
		var me: Player = Session.local
		out.items = Array(me.kit.mods.items)
		out.cards = Array(me.kit.mods.cards)
		out.hero = me.hero.key
		var others := {}
		for p: Player in Session.players.values():
			others[p.id] = [Array(p.kit.mods.items), Array(p.kit.mods.cards)]
		out.others = others
		var views := []
		for m: Array in main.game.record:
			if m[0] == "shop":
				var v := {}
				for id: int in m[1]:
					v[id] = [m[1][id][0], Array(m[1][id][1]), Array(m[1][id][2])]
				views.append(["shop", v])
			elif m[0] == "state":
				if views.is_empty() or views[-1][0] != "phase" or views[-1][1] != m[1].phase:
					views.append(["phase", m[1].phase])
		out.views = views
	print("RESULT " + JSON.stringify(out))
	get_tree().quit()
