extends Node
## Whether the music keeps time and its curves (ui/music_deck.gd): the clicks of a made-up track are played through every
## kind of join while the game stutters and loads a map, recorded off the bus, and each is looked for where it belongs
## and as loud as it should be. The held tones of the bridges show whether a curve is smooth.
## --track=<name>: another one, --calm=1: no stutter, --fps=<n>, --out=<folder> keeps the recording and the list of sounds.
##   godot --headless --audio-driver Dummy --path . res://tests/sound/music_deck_test.tscn -- [--calm=1]

const Deck := preload("res://ui/music_deck.gd")
const Order := preload("res://ui/music_order.gd")
const Sound := preload("res://ui/music_sound.gd")
const Tracks := preload("res://ui/music_tracks.gd")
const Buses := preload("res://ui/buses.gd")

# as in tracks/make.py: Hz, and where in the beat
const STEMS := {"low": [500.0, 0.0], "tops": [4000.0, 0.25], "mids": [1250.0, 0.5], "tune": [2200.0, 0.75]}
const BRIDGES := {"drive": [5600.0, 0.125], "lift": [5600.0, 0.375], "fall": [5600.0, 0.625], "up_fight": [2900.0, 0.875], "up_high": [2900.0, 0.875], "bye": [2900.0, 0.375]}
const TONES := {"tie": 7000.0, "swell": 8500.0}
const LATE := 0.01 # seconds
const LOUD := 0.4 # a click
const TONE := 0.2
const CLICK := 1.1466 # a click is shorter than what it is measured with

var failed := 0
var out := ""
var name_ := "ticks"
var calm := false # no stutter
var deck: Deck
var sounds: Array[Sound] = []
var most := 0
var tape := AudioEffectRecord.new()
var sound := PackedFloat32Array()
var rate := 48000.0
var zero := -1.0 # the recording's beginning, by the clock


func check(ok: bool, text: String) -> void:
	failed += int(not ok)
	print(("  ok    " if ok else "  FAIL  ") + text)


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--track="):
			name_ = a.trim_prefix("--track=")
		elif a.begins_with("--fps="):
			Engine.max_fps = int(a.trim_prefix("--fps="))
		elif a == "--calm=1":
			calm = true
	AudioServer.set_bus_mute(0, true) # whatever driver this is run with, nothing is heard
	Buses.add("Test", "Master")
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Test"), tape)
	var folders: Array[String] = ["res://tests/sound/tracks/music" if name_ in ["ticks", "knocks"] else "res://music"]
	var some := Tracks.read(folders).filter(func(a: Tracks.Track) -> bool: return a.name == name_)
	deck = Deck.new()
	deck.order = Order.new(some, [], 3)
	deck.setup("Test", "Test")
	deck.each = _note
	add_child(deck)
	tape.set_recording_active(true)
	_run()


func _process(_dt: float) -> void:
	if not is_instance_valid(deck) or not deck.is_inside_tree():
		return
	most = maxi(most, deck.voices())
	for i in 5000: # the game reads this while the thread writes it: it has crashed on that
		deck.on()


## By the thread, whose plan it is.
func _note() -> void:
	for s in deck.order.plan:
		if not s in sounds:
			sounds.append(s)
	var now := deck._rounds * Sound.RATE
	sounds = sounds.filter(func(s: Sound) -> bool: return s.from < now or s in deck.order.plan) # without those taken back before they were heard


func _wait(seconds: float) -> void:
	var until := Time.get_ticks_msec() + seconds * 1000.0
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		if not calm and randf() < 0.02:
			OS.delay_msec(300)


func _signs(seconds: float) -> void:
	for i in int(seconds / 0.4):
		deck.tell(deck.order.sign)
		await _wait(0.4)


func _run() -> void:
	var order := deck.order
	await _wait(0.5)
	deck.tell(order.menu)
	await _wait(7.0)
	var doors := [0.0]
	deck.tell(func(now: float) -> void:
		order.new_round()
		doors[0] = now + 14.337
		order.open_at(doors[0], now))
	await _wait(4.5)
	deck.tell(func(now: float) -> void: # everybody is ready
		doors[0] = now + 6.713
		order.open_at(doors[0], now))
	await _wait(8.0)
	await _signs(1.0) # a scuffle
	await _wait(4.0)
	await _signs(3.0) # a fight
	var from := Time.get_ticks_msec()
	if not calm:
		var many := []
		for file in ResourceLoader.list_directory("res://map/ring/look"):
			if ResourceLoader.exists("res://map/ring/look/" + file):
				many.append(load("res://map/ring/look/" + file))
		print("  %d files of a map loaded in one go, %d ms" % [many.size(), Time.get_ticks_msec() - from])
	await _signs(3.0)
	deck.tell(order.steal)
	await _wait(1.0)
	deck.tell(order.safe) # called off
	await _wait(1.0)
	deck.tell(order.steal)
	await _wait(6.0)
	deck.tell(order.safe)
	await _wait(11.0)
	deck.tell(func(now: float) -> void: order.finish(true, now))
	await _wait(5.0)
	deck.tell(order.menu)
	await _wait(3.0)
	deck.tell(order.stop)
	await _wait(1.5)
	var left := deck.voices()
	tape.set_recording_active(false)
	remove_child(deck) # its thread is over: from here on everything may be looked at
	var heard := sounds.filter(func(s: Sound) -> bool: return s.from < deck._rounds * Sound.RATE)
	heard.sort_custom(func(a: Sound, b: Sound) -> bool: return a.from < b.from)
	var wav := tape.get_recording()
	if out:
		wav.save_to_wav(out + "/deck.wav")
		var f := FileAccess.open(out + "/deck.json", FileAccess.WRITE)
		f.store_string(JSON.stringify(heard.map(func(s: Sound) -> Dictionary: return {"name": s.name, "at": s.at, "from": s.from, "end": s.end, "curves": s._curves})))
	check(left == 0 and deck.short == 0, "stopped: %d files still decoded; %d times no voice was free" % [left, deck.short])
	print("  at most %d files decoded at once, the sound card's steps %.1f ms, %d sounds: %s" % [most, deck._portion * 1000.0, heard.size(),
			" ".join(heard.map(func(s: Sound) -> String: return s.name))])
	var go := heard.filter(func(s: Sound) -> bool: return s.is_block() and s.info().state == "run")
	check(go.size() > 0 and absf(go[0].at / float(Sound.RATE) - doors[0]) < 0.0001, "the drop is planned for the moment the doors open")
	if name_ in ["ticks", "knocks"]:
		_measure(wav, heard)
	deck.queue_free()
	await get_tree().process_frame
	print("music deck: %s" % ("FAILED" if failed else "all well"))
	get_tree().quit(int(failed > 0))


# ---- the clicks

## How loud a stem may be round `at`: the sound card takes a curve in steps.
func _between(s: Sound, stem: String, at: float) -> Vector2:
	var out_ := Vector2(9.0, 0.0)
	var wide := deck._portion + 0.012
	for i in 9:
		var level := s.level(stem, roundi((at + (i / 4.0 - 1.0) * wide) * Sound.RATE))
		out_ = Vector2(minf(out_.x, level), maxf(out_.y, level))
	return out_


## All clicks there should be, by pitch: [[when, least, most, whose], ...]. Those of two sounds at one moment add up.
func _clicks(heard: Array) -> Dictionary:
	var by := {}
	for s: Sound in heard:
		if s.kind in TONES:
			continue
		for stem in s.stems:
			var how: Array = BRIDGES[s.kind] if s.kind in BRIDGES else STEMS[stem]
			var bars: float = s.track.bridges[s.name].bars if s.kind in BRIDGES else s.info().bars
			for n in roundi(bars * s.track.beats):
				var at: float = s.at / float(Sound.RATE) + (n + how[1]) * s.track.beat() + LATE
				var early := s.from / float(Sound.RATE) - at
				if early > 0.012 + 2.0 * deck._portion or at > deck._rounds - 0.3:
					continue
				var level := _between(s, stem, at)
				if s.from > s.at and early > -0.012: # it is let in a little before its time
					level.x = 0.0
				by.get_or_add(how[0], []).append([at, level.x, level.y, "%s %s %.2f" % [s.name, stem, at]])
	for hz: float in by:
		by[hz].sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var one := []
		for c: Array in by[hz]:
			if one and c[0] - one[-1][0] < 0.0005: # a sample or two apart they may also take from each other
				one[-1][1] = maxf(0.0, maxf(one[-1][1] - c[2], c[1] - one[-1][2]))
				one[-1][2] += c[2]
			else:
				one.append(c)
		by[hz] = one
	return by


func _measure(wav: AudioStreamWAV, heard: Array) -> void:
	var data := wav.data
	rate = float(wav.mix_rate)
	var wide := 2 if wav.stereo else 1
	sound.resize(data.size() / 2 / wide)
	for i in sound.size():
		sound[i] = data.decode_s16(i * 2 * wide) / 32768.0
	var first := _find(0.0, sound.size() / rate, STEMS.low[0])
	check(first.x >= 0.0, "the first of all is heard")
	if first.x < 0.0:
		return
	zero = heard[0].at / float(Sound.RATE) + LATE - first.x # the recording began somewhere in the clock's first second
	var by := _clicks(heard)
	var count := 0
	var missing := []
	var wrong := []
	var least := 0.0
	var latest := 0.0
	var error := 0.0
	var whose := ["", ""]
	var timed := 0
	for hz: float in by:
		for i in by[hz].size():
			var c: Array = by[hz][i]
			if i > 0 and c[0] - by[hz][i - 1][0] < 0.02 or i < by[hz].size() - 1 and by[hz][i + 1][0] - c[0] < 0.02: # another of that pitch is too near
				continue
			count += 1
			var is_at := _find(c[0] - zero - 0.02, c[0] - zero + 0.02, hz)
			var level := is_at.y / LOUD
			if c[1] > 0.1 and is_at.x < 0.0:
				missing.append(c[3])
			if c[1] > 0.1 and c[1] > 0.8 * c[2] and is_at.x >= 0.0: # in a steep fade its outline leans over, and looks early or late
				timed += 1
				var late: float = is_at.x + zero - c[0]
				if late < least:
					least = late
					whose[0] = c[3]
				if late > latest:
					latest = late
					whose[1] = c[3]
			var off := maxf(c[1] - level, level - c[2])
			error = maxf(error, off)
			if off > 0.06 + 0.04 * c[2]:
				wrong.append("%s: %.2f, not %.2f to %.2f" % [c[3], level, c[1], c[2]])
	check(not missing, "%d clicks in %d sounds, %d missing %s" % [count, heard.size(), missing.size(), missing.slice(0, 6)])
	check(latest - least < 0.001 and timed > count * 0.6, "%d of them at a steady loudness, within %.2f ms of where they belong (at most 1): %.2f %s, %.2f %s" % [timed, (latest - least) * 1000.0, least * 1000.0, whose[0], latest * 1000.0, whose[1]])
	check(not wrong, "each as loud as its curve says, within %.3f of 1; wrong: %s" % [error, wrong.slice(0, 6)])
	for kind: String in TONES:
		_follow(kind, heard.filter(func(s: Sound) -> bool: return s.kind == kind))


## A held tone all along: how far it is from its curve, and how much it moves in 2 ms.
func _follow(kind: String, heard: Array) -> void:
	if not heard:
		return
	var error := 0.0
	var step := 0.0
	var at := 0.0
	var looked := 0
	for i in heard.size():
		var s: Sound = heard[i]
		var until: int = mini(mini(s.out + 9600, s.end - 3000), int((deck._rounds - 0.3) * Sound.RATE))
		var before := -1.0
		for t in range(s.from, until, 96): # the last of a file is faded by the exporter
			if heard.any(func(o: Sound) -> bool: return o != s and o.from - 960 < t and mini(o.out + 9600, o.end) > t):
				before = -1.0 # two at once are neither
				continue
			var level := _loud(roundi((t / float(Sound.RATE) - zero) * rate), TONES[kind]) / TONE
			var want := _between(s, s.stems[0], t / float(Sound.RATE))
			error = maxf(error, maxf(want.x - level, level - want.y))
			if before >= 0.0 and absf(level - before) > step:
				step = absf(level - before)
				at = t / float(Sound.RATE)
			before = level
			looked += 1
	check(error < 0.06, "%d of kind %s, looked at %d times: never more than %.3f from the curve" % [heard.size(), kind, looked, error])
	print("  the largest step in 2 ms: %.3f of 1, at %.2f" % [step, at])


## How loud that pitch is at a sample.
func _loud(i: int, hz: float) -> float:
	var half := int(0.004 * rate)
	var c := 0.0
	var s := 0.0
	var all := 0.0
	for k in range(-half, half):
		if i + k >= 0 and i + k < sound.size():
			var w := 0.5 + 0.5 * cos(PI * k / half)
			var angle := TAU * hz * k / rate
			c += sound[i + k] * w * cos(angle)
			s += sound[i + k] * w * sin(angle)
			all += w
	return sqrt(c * c + s * s) * 2.0 / maxf(all, 1.0)


## Between `a` and `b`, in seconds: where a click of that pitch has its middle, -1 for nowhere, and how loud it is.
func _find(a: float, b: float, hz: float) -> Vector2:
	var from := maxi(0, int(a * rate))
	var to := mini(sound.size(), int(b * rate))
	var hop := 4
	if to <= from:
		return Vector2(-1.0, 0.0)
	if to - from > 8000: # the very first: where anything begins, then from close by
		for i in range(from, to):
			if absf(sound[i]) > 0.15:
				return _find(i / rate - 0.02, i / rate + 0.02, hz)
		return Vector2(-1.0, 0.0)
	var levels := PackedFloat32Array()
	for i in range(from, to, hop):
		levels.append(_loud(i, hz))
	var best := 0
	for i in levels.size():
		if levels[i] > levels[best]:
			best = i
	var loud := levels[best] * CLICK
	if loud < 0.01:
		return Vector2(-1.0, loud)
	var x := float(best)
	if best > 0 and best < levels.size() - 1:
		var l := levels[best - 1]
		var r := levels[best + 1]
		x += 0.5 * (l - r) / (l - 2.0 * levels[best] + r)
	return Vector2((from + x * hop) / rate, loud)
