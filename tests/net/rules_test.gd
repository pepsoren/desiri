extends Node3D
## Health, death, crews, the gun and the movement numbers, on one server with bots and no network.

const Command := preload("res://net/command.gd")
const Wire := preload("res://net/wire.gd")
const Gun := preload("res://player/gun.gd")
const Player := preload("res://player/player.gd")
const T := preload("res://sim/tuning.gd")

var checks := []
var deaths := []
var b: Player


func check(ok: bool, text: String) -> void:
	checks.append([text, ok])


func wait(seconds: float) -> void:
	var until := NetworkTime.tick + roundi(seconds * 60)
	while NetworkTime.tick < until:
		await NetworkTime.after_tick_loop


func near(a: float, b: float, by: float) -> bool:
	return absf(a - b) <= by


func _ready() -> void:
	get_tree().create_timer(62).timeout.connect(get_tree().quit)
	var shape := BoxShape3D.new()
	shape.size = Vector3(200, 1, 200)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	var floor_body := StaticBody3D.new()
	floor_body.add_child(collision)
	floor_body.position.y = -0.5
	add_child(floor_body)

	Session.spawn_point = func(p: Player) -> Transform3D: return Transform3D(Basis(Vector3.UP, 1.0), Vector3(p.slot * 3, 0, 40 if p.crew else 50))
	Session.player_died.connect(func(v: int, k: int) -> void: deaths.append([v, k, NetworkTime.tick]))
	Session.serve(8822)
	await NetworkTime.after_tick_loop

	var still := func(_p: Player, _c: Command) -> void: pass
	var bots: Array[Player] = []
	for i in 5:
		bots.append(Session.add_bot(still))
	check(bots.map(func(p: Player) -> int: return p.crew) == [0, 1, 0, 1, 0], "players go to the smaller crew")
	Session.remove_player(bots[0].id)
	Session.remove_player(bots[2].id)
	check(Session.add_bot(still).crew == 0, "also after people leave")
	while Session.add_bot(still):
		pass
	check(Session.players.size() == Session.MAX_PLAYERS, "never more than 10")
	for id: int in Session.players.keys():
		Session.remove_player(id)
	check(Session.players.is_empty(), "everyone can be removed")

	# the numbers
	var runner := Session.add_bot(func(p: Player, c: Command) -> void: c.buttons = Command.FORWARD)
	await wait(1.0)
	check(near(runner.velocity.length(), T.RUN_SPEED, 0.01), "runs at %.2f m/s" % Vector2(runner.velocity.x, runner.velocity.z).length())
	runner.brain = func(_p: Player, c: Command) -> void: c.buttons = Command.JUMP
	var top := 0.0
	for i in 60:
		await NetworkTime.after_tick_loop
		top = maxf(top, runner.global_position.y)
	check(near(top, T.JUMP_SPEED * T.JUMP_SPEED / (2.0 * T.GRAVITY) + T.JUMP_SPEED / 120.0, 0.03), "jumps %.2f m, over 1.3 m cover" % top)
	Session.remove_player(runner.id)
	check([0.0, 25.0, 37.5, 50.0, 90.0].map(Gun.damage_at) == [20, 20, 15, 10, 10], "20 damage to 25 m, half from 50 m")

	# a duel: `a` shoots at `b`, friend `f` stands in the line of fire
	var a := Session.add_bot(func(p: Player, c: Command) -> void:
		if b and b.alive:
			c.aim_at(p.eye(), b.center())
			c.buttons = Command.FIRE, 0)
	b = Session.add_bot(still, 1)
	var f := Session.add_bot(still, 0)
	f.place((a.global_position + b.global_position) / 2, 0)
	var first_hurt := [-1]
	b.hurt.connect(func(_d: int) -> void:
		if first_hurt[0] < 0:
			first_hurt[0] = NetworkTime.tick)
	var born := NetworkTime.tick
	await wait(0.5)
	check(not a.protected and b.protected, "shooting ends your own protection, not theirs")
	check(b.health == 200, "no damage while protected")
	while deaths.is_empty() and NetworkTime.tick < born + 600:
		await NetworkTime.after_tick_loop
	check(near((first_hurt[0] - born) / 60.0, T.SPAWN_PROTECTION, 0.2), "first hurt %.2f s after spawning" % ((first_hurt[0] - born) / 60.0))
	check(deaths.size() == 1 and deaths[0][0] == b.id and deaths[0][1] == a.id, "death names victim and killer")
	check(near((deaths[0][2] - first_hurt[0]) / 60.0, 1.5, 0.1), "ten hits kill, in %.2f s" % ((deaths[0][2] - first_hurt[0]) / 60.0))
	check(f.health == 200, "shots pass through your own crew")
	check(not b.alive and b.health == 0, "dead with no health")
	a.brain = still
	while not b.alive and NetworkTime.tick < deaths[0][2] + 600:
		await NetworkTime.after_tick_loop
	check(near((NetworkTime.tick - deaths[0][2]) / 60.0, T.RESPAWN_TIME, 0.05), "back after %.2f s" % ((NetworkTime.tick - deaths[0][2]) / 60.0))
	check(b.health == 200 and b.protected and b.life == 1, "with full health and protection")
	await wait(1.6)
	check(not b.protected, "which runs out")

	# regeneration
	Session.server.damage(b, 90)
	await wait(4.9)
	check(b.health == 110, "no healing for 5 s")
	await wait(1.1)
	check(near(b.health, 140, 2), "then 30 a second (%d after 6 s)" % b.health)
	await wait(2.2)
	check(b.health == 200, "up to full")
	Session.server.damage(b, 90)
	b.brain = func(_p: Node, c: Command) -> void: c.buttons = Command.FORWARD if NetworkTime.tick % 120 < 60 else 0
	await wait(5.9)
	check(b.health > 120, "walking about does not keep it away (%d)" % b.health)
	b.brain = func(_p: Node, c: Command) -> void: c.buttons = Command.FIRE
	await wait(0.2)
	var had := b.health
	await wait(4.0)
	check(b.health == had, "shooting does, at nobody too (%d, %d)" % [had, b.health])
	b.brain = still
	await wait(4.5)
	check(b.health == had, "and for 5 s after the last shot")
	await wait(1.5)
	check(b.health > had + 15, "then it comes (%d)" % b.health)
	had = b.health
	Session.server.damage(a, 10, b.id)
	await wait(4.5)
	check(b.health <= had + 1, "hurting somebody by any means keeps it away as well")
	Session.server.heal(b, 200.0)
	Session.server.heal(a, 200.0)

	# packing
	var sent: Array = []
	for i in 8:
		var c := Command.new()
		c.tick = 100000 + i
		c.buttons = 37 * (i + 1) & 127
		c.yaw = i - 3.5
		c.pitch = i * 0.3 - 1.2
		c.view = c.tick - 7.3
		c.frac = i / 8.0
		Wire.round_command(c)
		sent.append(c)
	var got := Wire.read_commands(Wire.write_commands(sent))
	var same := got.size() == 8
	for i in got.size():
		var fire: bool = sent[i].held(Command.FIRE)
		for k: String in ["tick", "buttons", "yaw", "pitch"] + (["view", "frac"] if fire else []):
			same = same and sent[i].get(k) == got[i].get(k)
	check(same, "commands arrive exactly as they were run")

	Session.serve(8822) # straight over the running one
	var runs := NetworkTime.tick
	await get_tree().create_timer(0.3).timeout
	check(NetworkTime.tick > runs + 10 and Session.players.is_empty() and Session.add_bot(still) != null, "a server can be started again at once")

	# keyboard
	Session.host(8822)
	await wait(0.5)
	var me: Player = Session.local
	for pressed: bool in [true, false]: # a click shorter than a tick
		var click := InputEventAction.new()
		click.action = "fire"
		click.pressed = pressed
		Input.parse_input_event(click)
	Input.action_press("move_forward")
	var from: Vector3 = me.global_position
	await wait(1.0)
	check(me.ammo == T.GUN_MAG - 1, "one quick click, one shot")
	check(near(from.distance_to(me.global_position), 6.7, 0.4), "the forward key walks %.1f m in 1 s" % from.distance_to(me.global_position))
	Session.keyboard.enabled = false
	await wait(0.3)
	check(me.velocity.length() < 0.01, "and nothing moves with a menu open")
	Input.action_release("move_forward")
	print("RESULT ", JSON.stringify({checks = checks}))
	Session.leave()
	get_tree().quit()
