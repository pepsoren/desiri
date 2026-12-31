extends Node
## Plays the plan of ui/music_order.gd, exact to the sample. Godot starts a sound with the sound card's next
## portion, 10 ms or more, whenever that is. So every file begins with a second of silence: it is started somewhere
## in there, as far into it as it is early, and its first note then falls where it belongs. How far that is is read
## from a silent sound that never stops, while the sound card is held still. A file that is entered in its middle is
## started early too, and nothing of it is let through before its time.
## All of it happens in a thread of its own, which goes on while the game stands still to load a map. How often the
## game draws makes no difference to a curve.
##
## Each stem of each sound has a player of its own, a voice: Godot leads the loudness of a whole player from one portion
## to the next in a straight line, but that of a stream inside one jumps.

const Order := preload("res://ui/music_order.gd")
const Sound := Order.Sound

const LOWS := 6 # voices for kick and sub
const HIGHS := 24 # and for all the rest: see tests/sound/music_news_test.gd
const EARLY := 4800 # samples into its silence that a file is started, at least
const GONE := 4800 # after it is out a sound is stopped
const POLL := 5 # ms
const LOOP := 10 # seconds of the silent sound
const SMOOTH := 0.5 # seconds
const FREE := 12000 # samples before a sound begins in which nothing else is read
const SOON := ["run", "fight", "high", "end", "fill"] # states that come unannounced: their files are read first
const LISTENED := 20 # seconds over which the sound card's clock is compared with the computer's


class Voice:
	var player := AudioStreamPlayer.new()
	var streams: AudioStreamPlaybackPolyphonic
	var sound: Sound # null while it is free
	var stem := ""
	var id := 0
	var level := 0.0
	var rev := -1 # of the sound's curves, when it was last looked at
	var still := 0 # until then its loudness stays
	var free_from := -1 # it has to be silent for a portion before it is used again

	func plays() -> bool:
		return sound != null and streams.is_stream_playing(id)

	func set_level(to: float) -> void:
		if to != level:
			level = to
			player.volume_linear = to

	func leave(now: int) -> void:
		streams.stop_stream(id)
		set_level(0.0)
		sound = null
		free_from = now


var order: Order ## Belongs to the thread, once it runs: see tell(). Set it before setup().
var rate := 44100.0
var each := Callable() ## Called by the thread each time round, some 200 times a second: for what must be smooth.
var short := 0 ## How often there was no voice left. Tests.

var _lows: Array[Voice] = []
var _highs: Array[Voice] = []
var _started := {} # the sounds that have been
var _clock := AudioStreamPlayer.new()
var _clock_at: AudioStreamPlayback
var _was := 0.0 # what the silent sound said last
var _rounds := 0.0 # seconds of it that are over
var _thread := Thread.new()
var _lock := Mutex.new()
var _asks: Array[Callable] = []
var _quit := false
var _files := {} # path -> the sound, of the track that is on
var _to_read: Array[String] = []
var _read_for: Order.Tracks.Track
var _portion := 0.0 # the longest step the clock has made at once
# the sound card's time against the computer's, both in seconds; for others to read
var _off := 0.0
var _drift := 0.0
var _points: Array[Vector2] = []
var _beat := 0.0 # when one was, by the computer's clock
var _long := 0.4 # and how long it is
var _on := {} # what is heard: only with the lock, see on()
var _heard: Sound # the same for the thread
var _heard_state := ""


## `low` and `high`: the buses for the drums' lower half and for everything else.
func setup(low: String, high: String) -> void:
	process_mode = PROCESS_MODE_ALWAYS
	rate = AudioServer.get_mix_rate()
	for i in LOWS:
		_lows.append(_voice(low))
	for i in HIGHS:
		_highs.append(_voice(high))
	var silence := AudioStreamWAV.new()
	silence.format = AudioStreamWAV.FORMAT_8_BITS
	silence.mix_rate = int(rate)
	var bytes := PackedByteArray()
	bytes.resize(int(rate) * LOOP)
	silence.data = bytes
	silence.loop_mode = AudioStreamWAV.LOOP_FORWARD
	silence.loop_end = bytes.size()
	_clock.stream = silence
	_clock.bus = high
	add_child(_clock)


func _voice(bus: String) -> Voice:
	var v := Voice.new()
	var many := AudioStreamPolyphonic.new()
	many.polyphony = 2 # the one before may not be gone yet
	v.player.stream = many
	v.player.bus = bus
	v.player.volume_linear = 0.0
	add_child(v.player)
	return v


func _enter_tree() -> void:
	_begin.call_deferred()


func _begin() -> void:
	if not is_inside_tree() or _thread.is_started() or not _lows:
		return
	for v: Voice in _lows + _highs:
		v.player.play()
		v.streams = v.player.get_stream_playback()
	_clock.play()
	_clock_at = _clock.get_stream_playback()
	_thread.start(_run)


func _exit_tree() -> void:
	_quit = true
	if _thread.is_started():
		_thread.wait_to_finish()


## Has `what`, a call that takes the time, done by the thread: tell(func(now): order.menu(now)).
func tell(what: Callable) -> void:
	_lock.lock()
	_asks.append(what)
	_lock.unlock()


## The sound card's second for a moment by the computer's clock. For everybody.
func moment(usec: float) -> float:
	var s := usec / 1000000.0
	return s + _off + _drift * (s - Time.get_ticks_usec() / 1000000.0)


## The next eighth note after now, in seconds from now. 0 while nothing plays. For everybody.
func next_eighth() -> float:
	return eighth() - fposmod(Time.get_ticks_usec() / 1000000.0 - _beat, eighth()) if _beat > 0.0 else 0.0


func eighth() -> float:
	return _long / 2.0


## The block that is heard now, {name, track, at, state}, {} for none. For everybody.
func on() -> Dictionary:
	_lock.lock()
	var block := _on
	_lock.unlock()
	return block


## What the thread says to `what`, waiting for it: its things are not safe to look at from outside. For tests.
func ask(what: Callable) -> Variant:
	if not _thread.is_started():
		return what.call()
	var answer := []
	var done := Semaphore.new()
	tell(func(_now: float) -> void:
		answer.append(what.call())
		done.post())
	done.wait()
	return answer[0]


## How many files are being decoded. For tests.
func voices() -> int:
	return ask(func() -> int: return (_lows + _highs).filter(func(v: Voice) -> bool: return v.plays()).size())


# ---- the thread

func _run() -> void:
	while not _quit:
		_lock.lock()
		var asks := _asks
		_asks = []
		_lock.unlock()
		var now := _read()
		_compare(now)
		for ask in asks:
			ask.call(now)
		order.step(now)
		_play(roundi(now * Sound.RATE))
		_show(order.playing(now))
		_fetch(roundi(now * Sound.RATE))
		if each.is_valid():
			each.call()
		OS.delay_msec(POLL)


func _show(block: Sound) -> void:
	if block:
		_long = block.track.beat()
		_beat = block.at / float(Sound.RATE) - _off
	else:
		_beat = 0.0
	if block == _heard and order.state == _heard_state:
		return
	_heard = block
	_heard_state = order.state
	var said := {"name": block.name, "track": block.track, "at": block.at / float(Sound.RATE), "state": order.state} if block else {}
	_lock.lock()
	_on = said
	_lock.unlock()


## Seconds the sound card has been given so far: what is started now begins there.
func _read() -> float:
	var at := _clock_at.get_playback_position()
	var step := fposmod(at - _was, float(LOOP))
	_portion = maxf(_portion * 0.9995, minf(step, 0.2))
	_rounds += step
	_was = at
	return _rounds


func _compare(now: float) -> void:
	order.margin = _portion + 0.04
	var s := Time.get_ticks_usec() / 1000000.0
	var off := now - s
	if not _points or absf(off - _off) > 0.4: # it has just begun, or the sound card has stood still
		_points = [Vector2(s, off)]
		_off = off
		_drift = 0.0
		return
	_off += (off - _off) * minf(1.0, POLL / 1000.0 / SMOOTH)
	if s - _points[-1].x >= 1.0:
		_points.append(Vector2(s, _off))
		if _points.size() > LISTENED:
			_points.pop_front()
		if _points.size() > 5: # not the first one: it was not smoothed yet
			_drift = clampf((_points[-1].y - _points[1].y) / (_points[-1].x - _points[1].x), -0.05, 0.05)


func _play(now: int) -> void:
	var portion := ceili(_portion * Sound.RATE)
	for v in _lows:
		_tend(v, now, portion)
	for v in _highs:
		_tend(v, now, portion)
	for s in order.plan:
		if s.at - now <= s.track.lead * Sound.RATE and s.from - now < s.track.lead * Sound.RATE - EARLY and not _started.has(s):
			_start(s, now, portion)
	for s: Sound in _started.keys():
		if not s in order.plan:
			_started.erase(s)


## Lets a voice go when it is no longer needed, and else has it as loud as its curve says.
func _tend(v: Voice, now: int, portion: int) -> void:
	var s := v.sound
	if not s:
		return
	if now > s.out + GONE or not s in order.plan or now > s.end and not v.plays(): # out, taken back or over
		v.leave(now)
		return
	if v.rev != s.rev:
		v.rev = s.rev
		v.still = 0
	var t := now + portion # what is set now is reached at the end of the next portion
	if t < v.still:
		return
	if s.from > s.at and t + portion <= s.from: # it is not to be heard yet
		v.set_level(0.0)
		return
	v.still = s.still_until(v.stem, t)
	v.set_level(s.level(v.stem, maxi(t, s.from)))


func _start(s: Sound, now: int, portion: int) -> void:
	_started[s] = true
	var files := {}
	for stem in s.stems:
		var path := s.track.file(s.name, stem)
		var file: AudioStream = _files[path] if path in _files else _read_file(path)
		if file:
			files[_free_one(_lows if stem == "low" else _highs, now)] = [stem, file]
	for v: Voice in files:
		v.sound = s
		v.stem = files[v][0]
		v.rev = -1
		v.still = 0
	AudioServer.lock() # nothing moves on between these lines: all of them begin with the same portion
	var into := s.track.lead + _read() - s.at / float(Sound.RATE)
	for v: Voice in files:
		v.id = v.streams.play_stream(files[v][1], into) if into >= 0.0 else AudioStreamPlaybackPolyphonic.INVALID_ID
	AudioServer.unlock()
	for v: Voice in files:
		_tend(v, now, portion)


## There are enough of them. If not, silence would be worse than the end of the oldest one.
func _free_one(some: Array[Voice], now: int) -> Voice:
	var oldest: Voice = null
	for v in some:
		if not v.sound and v.free_from < now:
			v.free_from = now # so that it is not given away twice
			return v
		if v.sound and (not oldest or v.sound.from < oldest.sound.from):
			oldest = v
	short += 1
	if not oldest:
		oldest = some[0]
	oldest.leave(now)
	return oldest


## Reads the files of the track that is on, one each time round, while there is time: a slow disk would swallow the
## beginning of a block that has to begin at once. What still plays of the track before holds its own.
func _fetch(now: int) -> void:
	if order.state == "": # turned down, or not begun
		return
	if _read_for != order.track:
		_read_for = order.track
		_files = {}
		_to_read = []
		var later: Array[String] = []
		for name: String in _read_for.bridges:
			_to_read.append(_read_for.file(name, _read_for.bridges[name].stem))
		for name: String in _read_for.blocks:
			var info: Dictionary = _read_for.blocks[name]
			for stem: String in info.stems:
				(_to_read if info.state in SOON else later).append(_read_for.file(name, stem))
		_to_read.append_array(later)
	if _to_read and not order.plan.any(func(s: Sound) -> bool: return s.from > now and s.from - now < FREE):
		var path: String = _to_read.pop_front()
		_files[path] = _read_file(path)


static func _read_file(path: String) -> AudioStream:
	if ResourceLoader.exists(path):
		return ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REUSE)
	return AudioStreamOggVorbis.load_from_file(path) if FileAccess.file_exists(path) else null # not imported yet
