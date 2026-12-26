extends Node
## When the announcer says what: the real rules, pushed from moment to moment. No screen, no sound card.
##   godot --headless --audio-driver Dummy --path . res://tests/sound/announcer_test.tscn

const MAIN := preload("res://main/main.tscn")
const Sound := preload("res://ui/sound.gd")
const Announcer := preload("res://ui/announcer.gd")
const Player := preload("res://player/player.gd")

const YARD := Vector3(-62, 0, 0)

var main: Node3D
var me: Player
var talk: Announcer
var rules: RoundRules
var said := []
var ever := {}
var overlaps := 0
var failed := 0
var passed := 0


func _ready() -> void:
	if not ResourceLoader.exists(Announcer.FOLDER % "won"):
		print("no voice recorded yet: nothing to test")
		get_tree().quit()
		return
	Sound.forced = true
	Engine.max_fps = 90
	main = MAIN.instantiate()
	main.options = {"map": "city", "scripted": "1", "name": "You", "test": "1", "host": "1", "port": "8931", "hero": "ines"}
	add_child(main)
	_run()


func check(ok: bool, text: String) -> void:
	passed += int(ok)
	failed += int(not ok)
	print(("  ok    " if ok else "  FAIL  ") + text)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


## Within `seconds` the lines are said, in this order, and nothing out of `never`.
func _expect(lines: Array, seconds: float, what: String, never := []) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000)
	var got := []
	while Time.get_ticks_msec() < end:
		got = said.filter(func(l: String) -> bool: return l in lines)
		if got.size() >= lines.size() and not never:
			break
		await get_tree().process_frame
	while talk._speaking: # the next thing happens in a quiet moment
		await get_tree().process_frame
	check(got == lines and not said.any(func(l: String) -> bool: return l in never), "%s: %s %s" % [what, lines, "" if got == lines and not never else "said %s" % [said]])
	said.clear()
	await _wait(0.4)


## As if nothing had been said for a long time.
func _fresh() -> void:
	talk._said = {"our_stop": talk._now} # the cart stands all the while: once is enough
	talk._waiting.clear()
	talk._voice.stop()
	said.clear()


func _crews(ours_at: Vector3, theirs_at: Vector3) -> void:
	for p: Player in Session.players.values():
		if not p.alive:
			Session.server.respawn(p)
		p.set_meta("stay", ours_at if p.crew == me.crew else theirs_at)


func _hold_still() -> void:
	for p: Player in Session.players.values():
		if p.has_meta("stay"):
			p.position = p.get_meta("stay") + Vector3(p.slot % 5 - 2, 0, p.slot / 5.0) * 0.5
			p.velocity = Vector3.ZERO
			p.health = p.hero.health if p.alive else p.health


func _run() -> void:
	while not Session.local or main.game.state.is_empty() or Session.players.size() < 10:
		await get_tree().process_frame
	me = Session.local
	talk = main.ui.announcer
	rules = main.game.rules
	talk.said.connect(func(line: String) -> void:
		said.append(line)
		ever[line] = true)
	get_tree().physics_frame.connect(_hold_still)
	var them := 1 - me.crew
	for line: String in Announcer.LINES:
		check(ResourceLoader.exists(Announcer.FOLDER % line), "there is a recording of %s" % line)
	await _wait(0.5)
	rules.time_left = 0.6
	await _expect(["doors_open"], 3.0, "the doors")
	_crews(YARD, -YARD)
	rules._take(them)
	rules.events.append({"type": "captured", "crew": them})
	await _expect(["theirs"], 3.0, "they have it")
	_fresh()
	rules._take(me.crew)
	rules.path_crew = me.crew
	rules.events.append({"type": "stolen", "crew": me.crew})
	await _expect(["we_stole"], 3.0, "we stole it")
	_fresh()
	rules._take(them)
	rules.events.append({"type": "stolen", "crew": them})
	await _expect(["they_stole"], 3.0, "they stole it")
	_fresh()
	rules.debug_set_cart(me.crew, 0.7)
	await _expect(["their_tunnels"], 4.0, "far enough for their tunnels")
	rules.debug_set_cart(me.crew, 0.85)
	await _expect(["near_us"], 4.0, "nearly home")
	_fresh()
	rules.debug_set_cart(them, 0.7)
	await _expect(["our_tunnels"], 4.0, "far enough for ours")
	rules.debug_set_cart(them, 0.85)
	await _expect(["near_them"], 4.0, "they are nearly home")
	rules.debug_set_cart(me.crew, 0.3)
	await _wait(0.5)
	_fresh()
	for mark: Array in [[60.6, "minute"], [10.6, "ten"]]:
		rules.time_left = mark[0]
		await _expect([mark[1]], 3.5, "time: %s" % mark[1])
	rules.time_left = 300.0
	_fresh()
	rules.scores[me.crew] = 2
	rules.scores[them] = 0
	rules._end_round(me.crew, 2, "delivered")
	await _expect(["round_us"], 4.0, "home")
	await _next(me.crew)
	rules._end_round(them, 2, "delivered")
	await _expect(["round_them"], 4.0, "they got it home")
	await _next(me.crew)
	rules._end_round(-1, 0, "time")
	await _expect(["nobody"], 5.0, "nobody took it")
	await _next(me.crew)
	rules.scores = [0, 0] as Array[int]
	rules._end_round(me.crew, 1, "time")
	await _expect(["round_us"], 5.0, "time, ours")
	await _next(me.crew)
	rules.scores[them] = 3
	rules._end_round(them, 1, "time")
	await _expect(["round_them"], 5.0, "time, theirs")
	await _next(me.crew)
	rules.scores[me.crew] = 4
	rules._end_round(me.crew, 1, "time")
	rules.time_left = 0.5
	await _expect(["won"], 5.0, "won")
	rules.time_left = 0.2
	await _wait(1.0)
	rules.debug_skip_vote()
	rules.scores[them] = 4
	rules._end_round(them, 1, "time")
	rules.time_left = 0.5
	await _expect(["lost"], 5.0, "lost")
	rules.time_left = 0.2
	await _wait(1.0)
	rules.debug_skip_vote()
	await _wait(0.5)
	_fresh()
	rules._take(me.crew)
	rules.events.append({"type": "captured", "crew": me.crew})
	await _expect(["ours"], 4.0, "ours")
	check(Announcer.LINES.keys().all(func(l: String) -> bool: return ever.has(l)), "every line has its moment %s" % [Announcer.LINES.keys().filter(func(l: String) -> bool: return not ever.has(l))])
	print("%d passed, %d failed" % [passed, failed])
	get_tree().quit(int(failed > 0))


func _next(_crew: int) -> void:
	rules.time_left = 0.05
	await _wait(0.4)
	rules.debug_skip_vote()
	await _wait(0.3)
	_fresh()
