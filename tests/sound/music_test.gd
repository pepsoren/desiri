extends Node
## What the music plays for: the real game on this machine, the real rules pushed from moment to moment, and two made-up
## tracks beside the real ones. No screen, no sound card.
## In two parts, to be run at once: --part=1 is a match with its fights, --part=2 the ends of rounds, leaving and coming late.
##   godot --headless --audio-driver Dummy --path . res://tests/sound/music_test.tscn -- --part=1

const MAIN := preload("res://main/main.tscn")
const Sound := preload("res://ui/sound.gd")
const Tracks := preload("res://ui/music_tracks.gd")
const Player := preload("res://player/player.gd")

const YARD := Vector3(-62, 0, 0)

var main: Node3D
var music: Node
var me: Player
var rules: RoundRules
var enemies_at := Callable()
var part := 1
var failed := 0
var passed := 0


func check(ok: bool, text: String) -> void:
	passed += int(ok)
	failed += int(not ok)
	print(("  ok    " if ok else "  FAIL  ") + text)


func _ready() -> void:
	part = 2 if OS.get_cmdline_user_args().has("--part=2") else 1
	Sound.forced = true
	Tracks.extra = ["res://tests/sound/tracks/music"]
	Engine.max_fps = 60
	get_tree().create_timer(100.0).timeout.connect(func() -> void:
		print("  FAIL  it took too long")
		get_tree().quit(1))
	main = MAIN.instantiate()
	main.options = {"map": "city", "scripted": "1", "name": "You", "hero": "ines"}
	add_child(main)
	_run()


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(what: Callable, at_most: float) -> bool:
	var end := Time.get_ticks_msec() + at_most * 1000.0
	while Time.get_ticks_msec() < end:
		if what.call():
			return true
		await get_tree().process_frame
	return what.call()


func _told(state: String, at_most: float, text: String) -> void:
	var from := Time.get_ticks_msec()
	var ok := await _until(func() -> bool: return music.told == state, at_most)
	check(ok, "%s: %s, after %.1f s" % [text, music.told, (Time.get_ticks_msec() - from) / 1000.0])


## The track that is on.
func _track() -> RefCounted:
	return music.deck.ask(func() -> RefCounted: return music.deck.order.track)


## What is heard now is a block of this state.
func _hears(state: String, at_most: float, text: String) -> void:
	var ok := await _until(func() -> bool:
		var on: Dictionary = music.deck.on()
		return on and on.track.blocks[on.name].state in state.split(" "), at_most)
	check(ok, "%s: hears %s of %s" % [text, music.deck.on().get("name", "nothing"), music.deck.on().track.name if music.deck.on() else "-"])


## When the order last heard of a fight.
func _last_sign() -> int:
	return music.deck.ask(func() -> int: return music.deck.order._last)


## Something of a fight happens, or something that is none: whether the order is told.
func _notices(what: Callable, is_one: bool, text: String) -> void:
	var before := _last_sign()
	await what.call()
	await _wait(0.25)
	check((_last_sign() != before) == is_one, "%s: %s" % [text, "a sign of a fight (%s)" % music.fight.why if _last_sign() != before else "nothing"])


func _hold_still() -> void:
	if not is_instance_valid(me):
		return
	for p: Player in Session.players.values():
		if p == me:
			p.position = YARD
		elif p.crew == me.crew:
			p.position = -YARD + Vector3(p.slot, 0, 6)
		elif enemies_at.is_valid():
			p.position = enemies_at.call() + Vector3(p.slot % 5, 0, 0) * 0.4
		else:
			p.position = -YARD
		p.velocity = Vector3.ZERO
		if p.alive:
			p.health = p.hero.health


## Relative to where you look.
func _ahead(metres: float, up := 0.0) -> Vector3:
	var way := -me.camera.global_basis.z
	return YARD + Vector3(way.x, 0, way.z).normalized() * metres + Vector3(0, up, 0)


## The doors open: when, by the sound card, and whether the drop was there.
func _doors(what: String) -> void:
	var before := {}
	while main.game.state.get("phase", -1) != RoundRules.Phase.PLAY:
		before = main.game.state
		await get_tree().process_frame
	var at: float = music.deck.moment(Time.get_ticks_usec())
	await _wait(0.3)
	var on: Dictionary = music.deck.on()
	check(on and on.track.blocks[on.name].state == "run" and absf(on.at - at) < 0.13, "%s: the drop %.3f s from the doors (%s)" % [what, on.at - at if on else 99.0, on.get("name", "nothing")])


func _run() -> void:
	music = main.ui.music
	check(music.enabled and music.deck.ask(func() -> int: return music.deck.order.tracks.all.size()) == Tracks.read(Tracks.FOLDERS).size() + 2, "all tracks")
	await _told("menu", 1.0, "in the menu")
	await _hears("menu calm", 3.0, "in the menu")
	var first: String = music.deck.on().track.name
	main.ui.settings.music_volume = 0.0
	main.ui.apply.apply("music_volume")
	await _wait(1.0)
	check(music.told == "" and music.deck.voices() == 0 and not music.tells(), "turned down to nothing: no file is decoded")
	main.ui.settings.music_volume = 0.7
	main.ui.apply.apply("music_volume")
	await _hears("menu calm", 3.0, "turned up again")
	first = _track().name

	main.ui.play(8890 + OS.get_process_id() % 40)
	await _until(func() -> bool: return Session.local != null and main.game.rules != null and not main.game.state.is_empty(), 20.0)
	me = Session.local
	rules = main.game.rules
	for p: Player in Session.players.values():
		p.brain = func(_p: Node, _c: RefCounted) -> void: pass
	get_tree().physics_frame.connect(_hold_still)
	await _told("pick", 5.0, "the pick")
	await _wait(3.0)
	rules.hurry(12.0) # everybody is ready
	await _wait(1.5)
	await _hears("pick build", 4.0, "the pick")
	check(music.deck.on().track.name == first, "with the menu's track")
	OS.delay_msec(300)
	await _wait(3.0)
	for file in ResourceLoader.list_directory("res://map/valla/look"): # a map comes in while the build is on
		if ResourceLoader.exists("res://map/valla/look/" + file):
			load("res://map/valla/look/" + file)
	OS.delay_msec(300)
	await _doors("a vote cut short, two stutters and a map")
	if part == 1:
		await _a_match()
	else:
		await _rounds(first)
	main.queue_free()
	await _wait(0.3)
	check(not is_instance_valid(music), "and closed, its thread too")
	print("music, part %d: %d passed, %d failed" % [part, passed, failed])
	get_tree().quit(int(failed > 0))


func _a_match() -> void:
	print("  -- fights")
	check(music.told == "play", "a match is on: %s" % music.told)
	await _wait(1.0)
	await _notices(func() -> void:
		enemies_at = func() -> Vector3: return _ahead(8.0, -5.0)
		await _wait(1.5), false, "enemies 8 m away with something in between")
	await _notices(func() -> void:
		enemies_at = func() -> Vector3: return _ahead(-5.0)
		await _wait(1.5), false, "enemies 5 m behind your back")
	await _notices(func() -> void:
		enemies_at = func() -> Vector3: return _ahead(9.0)
		await _wait(1.0), true, "they stand before you")
	check(music.deck.ask(func() -> bool: return music.deck.order._drive != null or music.deck.order._way), "which the drums answer")
	await _hears("fight", 14.0, "and as it goes on, a fight")
	enemies_at = Callable()
	await _wait(1.0)
	var enemy: Player = Session.players.values().filter(func(p: Player) -> bool: return p.crew != me.crew)[0]
	var mate: Player = Session.players.values().filter(func(p: Player) -> bool: return p.crew == me.crew and p != me)[0]
	await _notices(func() -> void: await _wait(0.5), false, "gone from sight")
	await _notices(func() -> void: me.hurt.emit(12), true, "you are hit")
	await _notices(func() -> void: me.hit_landed.emit(0, 12), true, "you hit somebody")
	await _notices(func() -> void:
		for i in 8:
			main.ui.sound.played.emit("shot", enemy.slot, Vector3.ZERO, -12.0, 60.0)
			main.ui.sound.played.emit("step_boots_stone", enemy.slot, Vector3.ZERO, -12.0, 5.0)
			await _wait(0.1), false, "shots far off and steps close by")
	await _notices(func() -> void:
		for i in 8:
			main.ui.sound.played.emit("shot", mate.slot, Vector3.ZERO, -12.0, 9.0)
			await _wait(0.1), true, "guns close by")
	rules._take(1 - me.crew)
	await _wait(0.2)
	rules._take(me.crew)
	rules.events.append({"type": "stolen", "crew": me.crew})
	await _until(func() -> bool: return music._high, 1.0)
	await _hears("high run", 6.0, "a steal")
	music._stolen_for = 0.01
	music._high_for = 0.01
	check(await _until(func() -> bool: return not music._high and not music.deck.ask(func() -> bool: return music.deck.order._stolen), 1.0), "and the order hears that it is over")
	rules.debug_set_cart(me.crew, 0.9)
	rules.cart_moving = true
	check(music._is_high(rules.public_state(me.crew)), "a cart that moves near home is high")
	rules.debug_set_cart(me.crew, 0.5)
	check(not music._is_high(rules.public_state(me.crew)), "half way it is not")
	music._high_for = 0.0

	print("  -- steps")
	await _wait(1.0)
	var shelf: AudioEffectHighShelfFilter = AudioServer.get_bus_effect(AudioServer.get_bus_index("MusicHigh"), 0)
	main.ui.sound.played.emit("step_boots_stone", mate.slot, Vector3.ZERO, -12.0, 5.0)
	main.ui.sound.played.emit("step_boots_stone", enemy.slot, Vector3.ZERO, music.STEP_DB - 2.0, 20.0)
	await _wait(0.1)
	check(shelf.gain == 1.0, "a mate's step and one that nobody can hear move nothing")
	main.ui.sound.played.emit("step_boots_stone", enemy.slot, Vector3.ZERO, -15.0, 5.0)
	await _until(func() -> bool: return music._dipped >= 1.0, 0.12)
	var down := 40.0 * log(shelf.gain) / log(10.0)
	check(absf(down - music.DIP) < 0.1, "an enemy's: %.1f dB" % down)
	await _wait(1.0)
	check(absf(shelf.gain - 1.0) < 0.001 and AudioServer.get_bus_effect_count(AudioServer.get_bus_index("MusicLow")) == 0, "and back; kick and sub never move")

	print("  -- voices")
	await _until(func() -> bool: return main.ui.sound.talk() == 0.0 and music._duck == 0.0 and Time.get_ticks_msec() > music._call_until, 8.0)
	main.ui.sound.make_room_for(1.0)
	var was: float = music._amp.volume_db
	await _wait(0.4)
	check(music._amp.volume_db < was - 3.0, "the announcer speaks: %.1f dB" % (music._amp.volume_db - was))


func _rounds(first: String) -> void:
	print("  -- the end of a round, and the next")
	rules.events.append({"type": "stolen", "crew": me.crew})
	await _until(func() -> bool: return music._high, 1.0)
	rules._end_round(me.crew, 2, "delivered")
	await _told("end", 1.0, "won")
	if _track().of("end"):
		await _hears("end", 2.5, "won")
	else: # hardly a block in this one
		check(await _until(func() -> bool: return music.deck.on().is_empty(), 2.5), "won: a track without an end just stops")
	check(not music._high and not music.deck.ask(func() -> bool: return music.deck.order._stolen), "with it ends a steal")
	check(music.tells(), "so the short tune of a won round is not played as well")
	await _wait(2.0)
	rules.time_left = 0.05
	await _told("pick", 2.0, "the next vote")
	rules.time_left = 7.0
	await _doors("the second round")
	var second: String = music.deck.on().track.name
	check(second != first, "with another track: %s, then %s" % [first, second])
	get_tree().paused = true
	OS.delay_msec(300)
	await get_tree().create_timer(1.0, true).timeout
	check(music.deck.voices() > 0 and music.told != "", "paused: it plays on")
	get_tree().paused = false
	rules.scores[me.crew] = Tuning.SCORE_TO_WIN - 1
	rules._end_round(me.crew, 1, "time")
	rules.time_left = 0.5
	await _told("menu", 3.0, "the match is over")
	await _hears("menu calm", 12.0, "the table")
	check(_track().name == second, "with the last round's track")
	rules.time_left = 0.2
	await _told("pick", 3.0, "another match")
	await _wait(0.5)
	var third: String = _track().name
	check(not third in [first, second], "with a third one: %s" % third)
	check(main.ui.settings.tracks_heard == ",".join([first, second, third]), "which is kept for the next time: %s" % main.ui.settings.tracks_heard)

	print("  -- leaving, coming late, practising")
	rules.debug_skip_vote()
	await _told("play", 2.0, "doors that open at once")
	await _hears("run fight high calm", 1.0, "doors that open at once")
	rules.events.append({"type": "stolen", "crew": 0})
	await _until(func() -> bool: return music._high, 1.0)
	Session.leave()
	await _told("menu", 1.0, "left")
	await _wait(0.1)
	check(not music._high and not music.deck.ask(func() -> bool: return music.deck.order._stolen), "and the steal left behind")
	main.ui.play(8930 + OS.get_process_id() % 40)
	main.game.test.skip_vote = true
	music.set_process(false)
	await _until(func() -> bool: return Session.local != null and main.game.state.get("phase", -1) == RoundRules.Phase.PLAY, 20.0)
	me = Session.local
	main.game.rules.time_left = 200.0
	await _wait(0.5)
	music.set_process(true)
	await _until(func() -> bool: return music.told != "menu", 1.0)
	check(music.told == "play", "a match that is long on: %s" % music.told)
	check(await _until(func() -> bool: return music.deck.on().get("state", "") == "calm", 12.0), "no drop: %s of %s" % [music.deck.on().get("state", "nothing"), music.deck.on().get("name", "-")])
	Session.leave()
	main.game.test.erase("skip_vote")
	await _told("menu", 1.0, "left")
	await main.ui.yard("ines")
	await _told("yard", 10.0, "the yard")
	var before := _last_sign()
	Session.local.hit_landed.emit(0, 20)
	await _wait(0.3)
	check(music.told == "yard" and _last_sign() == before and music.deck.ask(func() -> bool: return music.deck.order.loose), "sacks are no fight")
	Session.leave()
	await _told("menu", 2.0, "left")
