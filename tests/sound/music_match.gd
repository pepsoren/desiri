extends Node
## A round against bots as one player hears it, with the music: from the menu over the pick, the doors, fights, a steal
## and the end into the next round. Records the master bus and single buses, and lists what the music played for and
## when. The clock is set shorter and a steal is made if none comes; all else happens by itself. Nothing is heard here.
##   godot --headless --audio-driver Dummy --path . res://tests/sound/music_match.tscn -- --out=<folder> [--hero=ines] [--round=125]
##       [--rest=30] (so long after the doors you walk home and back, for a quiet stretch)

const MAIN := preload("res://main/main.tscn")
const Brain := preload("res://bots/brain.gd")
const Nav := preload("res://bots/nav.gd")
const Sound := preload("res://ui/sound.gd")
const Heroes := preload("res://heroes/list.gd")
const BUSES := ["Master", "Music", "Effects", "Interface", "Voices"]

var main: Node3D
var out := ""
var hero := ""
var length := 125.0
var rest := -1.0
var home := Vector3.INF
var brain: RefCounted
var tapes := {}
var lines := []
var from := 0.0
var failed := 0
var told := ""
var heard := ""
var fights := false
var high := false
var phase := -2
var doors_at := -1.0


func check(ok: bool, text: String) -> void:
	failed += int(not ok)
	print(("  ok    " if ok else "  FAIL  ") + text)


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--hero="):
			hero = a.trim_prefix("--hero=")
		elif a.begins_with("--round="):
			length = float(a.trim_prefix("--round="))
		elif a.begins_with("--rest="):
			rest = float(a.trim_prefix("--rest="))
	Sound.forced = true
	Engine.max_fps = 60
	main = MAIN.instantiate()
	main.options = {"map": "ring", "scripted": "1", "name": "You", "hero": hero}
	add_child(main)
	Session.local_brain = _think
	_run()


func _think(p: Node, c: RefCounted) -> void:
	if not brain:
		brain = Brain.new()
		brain.nav = Nav.new(p.get_world_3d().direct_space_state)
		brain.others = func() -> Array: return Session.players.values()
	if main.game.state.is_empty():
		return
	brain.goal = main.ui.hud.cart_at + Vector3(0, 0.4, 0)
	if doors_at < 0.0:
		home = p.global_position
	elif rest >= 0.0 and absf(_now() - doors_at - rest - 15.0) < 15.0:
		brain.goal = home
	brain.think(p, c)


## Seconds into the recording, by the sound card.
func _now() -> float:
	return main.ui.music.deck._rounds - from


func _say(what: String) -> void:
	lines.append([_now(), what])
	print("%7.2f  %s" % lines[-1])


func _process(_dt: float) -> void:
	if not tapes:
		return
	var music: Node = main.ui.music
	var on: Dictionary = music.deck.on()
	var state: String = on.get("state", "")
	if music.told != told:
		told = music.told
		_say("music is told: " + told)
	if state != heard:
		heard = state
		_say("music for " + (heard if heard else "nothing"))
	if music.fight.on() != fights:
		fights = not fights
		_say("a fight (%s)" % music.fight.why if fights else "no more signs of a fight")
	if music._high != high:
		high = not high
		_say("the cart: " + ("high" if high else "safe"))
	var now: int = main.game.state.get("phase", -1)
	if now != phase:
		phase = now
		_say("GAME " + {-1: "menu", 0: "vote", 1: "doors open", 2: "round over", 3: "match over"}[now])


func _until(what: Callable, at_most: float) -> bool:
	var end := Time.get_ticks_msec() + at_most * 1000.0
	while Time.get_ticks_msec() < end:
		if what.call():
			return true
		await get_tree().process_frame
	return false


func _run() -> void:
	await get_tree().create_timer(0.5).timeout
	var music: Node = main.ui.music
	check(music.enabled, "there is music")
	for bus: String in BUSES:
		tapes[bus] = AudioEffectRecord.new()
		AudioServer.add_bus_effect(AudioServer.get_bus_index(bus), tapes[bus])
	from = music.deck.ask(func() -> float: # the clock is the thread's
		AudioServer.lock()
		for bus: String in BUSES:
			tapes[bus].set_recording_active(true)
		var at: float = music.deck._read()
		AudioServer.unlock()
		return at)
	var game: Node = main.game
	main.ui.sound.played.connect(func(sound: String, who: int, _at: Vector3, db: float, metres: float) -> void:
		if music.is_step(sound) and who >= 0:
			var p: Node = Session.by_slot(who)
			if p and Session.local and p.crew != Session.local.crew:
				lines.append([_now(), "step %s %.1f dB %.1f m" % [sound, db, metres]]))
	main.ui.announcer.said.connect(func(line: String) -> void: _say("announcer: " + line))
	game.happened.connect(func(e: Dictionary) -> void: _say("EVENT " + e.type))
	await get_tree().create_timer(14.0).timeout
	main.ui.play(8940 + OS.get_process_id() % 40)
	await _until(func() -> bool: return Session.local != null and not game.state.is_empty() and game.rules != null, 20.0)
	await get_tree().create_timer(2.0).timeout
	main.ui.lock_hero(maxi(0, Heroes.find(hero)) if hero else 1)
	main.ui.choose(0)
	_say("you are ready")
	check(await _until(func() -> bool: return game.state.get("phase", -1) == 1, 50.0), "the doors open")
	doors_at = _now()
	game.rules.time_left = length
	var stole := await _until(func() -> bool: return music._stolen_for > 0.0, length * 0.55)
	if not stole and game.rules.holder >= 0:
		game.rules._take(1 - game.rules.holder)
		game.rules.events.append({"type": "stolen", "crew": game.rules.holder})
		_say("(this steal was made by the test)")
	check(await _until(func() -> bool: return game.state.get("phase", -1) == 2, length + 60.0), "the round ends")
	await _until(func() -> bool: return game.state.get("phase", -1) == 0, 10.0)
	await get_tree().create_timer(1.0).timeout
	main.ui.lock_hero(Session.local.hero_index if "hero_index" in Session.local else 1)
	main.ui.choose(1)
	await _until(func() -> bool: return game.state.get("phase", -1) == 1, 25.0)
	var second := _now()
	await get_tree().create_timer(12.0).timeout
	Session.leave()
	await get_tree().create_timer(6.0).timeout
	_done(second)


func _done(second: float) -> void:
	var deck: Node = main.ui.music.deck
	var diary: Array = deck.ask(func() -> Array: return deck.order.diary.duplicate(true))
	for bus: String in BUSES:
		tapes[bus].set_recording_active(false)
	var drops: Array = diary.filter(func(l: Array) -> bool: return l[1].begins_with("run_open") or l[1].begins_with("run_wide")).map(func(l: Array) -> float: return l[0] - from)
	print("  doors at %.2f and %.2f, drops at %s" % [doors_at, second, drops])
	check(drops.any(func(d: float) -> bool: return absf(d - doors_at) < 0.12) and drops.any(func(d: float) -> bool: return absf(d - second) < 0.12), "a drop on the doors, both times") # the sound card's steps are 0.09 s here
	for l: Array in diary:
		lines.append([l[0] - from, "    plays " + l[1]])
	lines.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	if out:
		var f := FileAccess.open(out + "/match.txt", FileAccess.WRITE)
		for l: Array in lines:
			f.store_line("%7.2f  %s" % l)
		f.close()
		for bus: String in BUSES:
			tapes[bus].get_recording().save_to_wav("%s/%s.wav" % [out, bus.to_lower()])
	print("music match: %s" % ("FAILED" if failed else "all well"))
	get_tree().quit(int(failed > 0))
