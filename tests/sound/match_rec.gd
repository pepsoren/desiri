extends Node
## A real match of ten bots, you among them, as you would hear it: records the master bus, before and after its
## limiter, and writes every sound that played. Headless and with the dummy sound card, so nothing is heard here.
##   godot --headless --audio-driver Dummy --path . res://tests/sound/match_rec.tscn -- --out=<folder> [--seconds=70] [--hero=ines]
## What the heroes say is printed as it is said.
## With a window instead of --headless and --film=1 it also keeps what was on screen: tests/sound/film.sh makes the video.

const MAIN := preload("res://main/main.tscn")
const Brain := preload("res://bots/brain.gd")
const Nav := preload("res://bots/nav.gd")
const Sound := preload("res://ui/sound.gd")
const List := preload("res://ui/sound_list.gd")
const Heroes := preload("res://heroes/list.gd")

const FPS := 15.0

var main: Node3D
var out := "user://"
var seconds := 70.0
var film := ""
var shot := 0 # pictures taken
var hero := ""
var captions := ""
var before := AudioEffectRecord.new()
var after := AudioEffectRecord.new()
var brain: RefCounted
var lines := []
var from := 0
var most := 0
var recording := false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		if kv.size() == 2:
			set(kv[0], float(kv[1]) if kv[0] == "seconds" else kv[1])
	Sound.forced = true
	Engine.max_fps = 90
	main = MAIN.instantiate()
	main.options = {"map": "city", "scripted": "1", "name": "You", "test": "1", "skip-vote": "1", "hero": hero}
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
	brain.goal = Vector3(0, 0.4, 0)
	brain.think(p, c)


func _process(_dt: float) -> void:
	if recording and film and Time.get_ticks_msec() - from >= shot * 1000.0 / FPS:
		var n := shot
		shot = int((Time.get_ticks_msec() - from) * FPS / 1000.0) + 1
		var image := get_viewport().get_texture().get_image()
		WorkerThreadPool.add_task(func() -> void:
			image.resize(854, 480, Image.INTERPOLATE_BILINEAR)
			image.save_jpg("%s/f%05d.jpg" % [out, n], 0.85))
	if recording:
		var busy := 0
		for v: Node in main.ui.sound._pools.world:
			busy += int(v.playing)
		most = maxi(most, busy)


func _run() -> void:
	await get_tree().create_timer(1.0).timeout
	main.ui.settings.captions = captions != ""
	main.ui.play(8970 + OS.get_process_id() % 10)
	await get_tree().create_timer(2.0).timeout
	while main.game.state.get("phase", -1) != 1:
		await get_tree().process_frame
	AudioServer.add_bus_effect(0, before, 0)
	AudioServer.add_bus_effect(0, after)
	before.set_recording_active(true)
	after.set_recording_active(true)
	from = Time.get_ticks_msec()
	recording = true
	main.ui.sound.played.connect(func(sound: String, who: int, _at: Vector3, db: float, metres: float) -> void:
		lines.append("%.2f %s who=%d db=%.0f m=%.1f" % [(Time.get_ticks_msec() - from) / 1000.0, sound, who, db, metres]))
	main.ui.voices.said.connect(func(p: Node, line: String, text: String) -> void:
		var words := "%.2f SAYS %s %s%s: %s" % [(Time.get_ticks_msec() - from) / 1000.0, p.hero.key, line, " (you)" if p.is_local else "", text]
		print(words)
		lines.append(words))
	var full := false
	var calls := [[0.45, "stolen_them"], [0.62, "captured_us"], [0.8, "round_won"]] if film == "" else [] # said over the fight, to hear whether they stand out; not on film, where one sees that nothing happened
	while Time.get_ticks_msec() - from < seconds * 1000:
		await get_tree().process_frame
		if calls and Time.get_ticks_msec() - from > seconds * 1000 * calls[0][0]:
			main.ui.sound.play(calls.pop_front()[1])
		if not full and Time.get_ticks_msec() - from > seconds * 350: # in time for everyone's ultimate
			full = true
			for p: Node in Session.players.values():
				p.kit.charge = p.hero.charge
	before.set_recording_active(false)
	after.set_recording_active(false)
	before.get_recording().save_to_wav(out + "/match_before.wav")
	after.get_recording().save_to_wav(out + "/match.wav")
	# the dummy sound card runs a little slow: the list goes by the recording's clock
	var slow: float = after.get_recording().get_length() / seconds
	for i in lines.size():
		var cut: int = lines[i].find(" ")
		lines[i] = "%.2f%s" % [float(lines[i].left(cut)) * slow, lines[i].substr(cut)]
	var f := FileAccess.open(out + "/match.txt", FileAccess.WRITE)
	f.store_string("\n".join(lines))
	f.close()
	print("clock %.5f" % slow)
	print("you were %s; %d sounds, at most %d of %d voices at once" % [Session.local.hero.key, lines.size(), most, Sound.WORLD_VOICES])
	Session.leave()
	await get_tree().create_timer(0.3).timeout
	get_tree().quit()
