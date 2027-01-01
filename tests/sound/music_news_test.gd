extends SceneTree
## News at any moment (ui/music_order.gd), also in the middle of a bridge: made-up evenings of several matches, with
## doors that move, fights, scuffles, steals, rounds that end anywhere, leaving, coming late and the slider at nothing.
## The drop has to be on the doors, it is never silent, never are two blocks heard in full, there are enough voices, and
## nothing is changed that is nearer than the sound card allows. No sound and no game.
##   godot --headless --path . -s res://tests/sound/music_news_test.gd -- [--from=0] [--lists=60]

const Deck := preload("res://ui/music_deck.gd")
const Order := preload("res://ui/music_order.gd")
const Sound := preload("res://ui/music_sound.gd")
const Tracks := preload("res://ui/music_tracks.gd")

const RATE := Sound.RATE
const STEP := 2400 # samples
const MOST := 12 # sounds at once
const PLAYED := ["run", "fight", "high", "calm"]

var rng := RandomNumberGenerator.new()
var order: Order
var now := 0
var said := [] # what was told, for the report
var all: Array[Sound] = []
var watched := {} # sound -> its rev when last looked at
var soon := {} # sound -> its levels up to where nothing may change
var doors := [] # [when they open, when that was last said, when it no longer counts]
var quiet := [] # [from, to] in which silence is right
var bad: Array[String] = []
var most := 0
var lows := 0
var highs := 0
var counts := {}


func _initialize() -> void:
	var from := 0
	var lists := 60
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--from="):
			from = int(a.trim_prefix("--from="))
		elif a.begins_with("--lists="):
			lists = int(a.trim_prefix("--lists="))
	var real := Tracks.read(Tracks.FOLDERS)
	var clicks: Array[Tracks.Track] = Tracks.read(["res://tests/sound/tracks/music"])
	var failed := 0
	var show := OS.get_cmdline_user_args().has("--show")
	for i in range(from, from + lists):
		_evening(i, [real[i % 3 % real.size()]] as Array[Tracks.Track] if i % 5 < 2 else real if i % 5 < 4 else real + clicks)
		if bad:
			failed += 1
			print("  FAIL  list %d: %s\n        %s" % [i, "; ".join(bad.slice(0, 4)), " ".join(said)])
		if show:
			for l: Array in order.diary:
				print("        %8.3f  %s" % l)
	print("  %s    %d lists: %s" % ["ok" if not failed else "--", lists, counts])
	print("  --    at most %d sounds at once, %d voices for the lows and %d for the rest" % [most, lows, highs])
	if most > MOST or lows > Deck.LOWS or highs > Deck.HIGHS:
		failed += 1
		print("  FAIL  too many")
	print("music news: %d passed, %d failed" % [lists - failed, failed])
	quit(int(failed > 0))


func _tell(what: String, call_it: Callable) -> void:
	if what != "sign" or not said or not said[-1].ends_with("sign,"): # only the first of several
		said.append("%.2f %s," % [now / float(RATE), what])
	counts[what.get_slice(" ", 0)] = counts.get(what.get_slice(" ", 0), 0) + 1
	call_it.call(now / float(RATE))
	order.step(now / float(RATE)) # so does the deck
	_look("after " + what)


## Lets it go on for so many seconds.
func _go(seconds: float) -> void:
	var end := now + int(seconds * RATE)
	while now < end:
		now += STEP
		order.step(now / float(RATE))
		_look("by itself")


## What has been changed, and whether it was still time for it.
func _look(when: String) -> void:
	var margin := roundi(order.margin * RATE)
	for s in order.plan:
		if watched.get(s, -1) == s.rev:
			continue
		if not watched.has(s):
			all.append(s)
			if s.from < now + margin:
				bad.append("%s at %.2f, only %.0f ms away, %s" % [s.name, s.from / float(RATE), (s.from - now) / 48.0, when])
		else:
			for stem in s.stems:
				for t in range(now, now + margin, 480):
					if t >= s.from and absf(s.level(stem, t) - Sound._on_ramp(_ramp_at(soon[s][stem], t), t)) > 0.001:
						bad.append("%s of %s changed at once at %.2f, %s" % [stem, s.name, now / float(RATE), when])
						break
		watched[s] = s.rev
		soon[s] = {}
		for stem in s.stems:
			soon[s][stem] = s.curve(stem)
	for s: Sound in watched.keys():
		if not s in order.plan:
			if s.from >= now: # taken back
				all.erase(s)
				if s.from < now + margin:
					bad.append("%s taken back too late at %.2f, %s" % [s.name, now / float(RATE), when])
			watched.erase(s)
			soon.erase(s)


static func _ramp_at(curve: Array, t: int) -> Array:
	for i in range(curve.size() - 1, -1, -1):
		if curve[i][0] <= t:
			return curve[i]
	return curve[0]


func _evening(seed_value: int, tracks: Array[Tracks.Track]) -> void:
	rng.seed = seed_value
	order = Order.new(tracks, [], seed_value)
	order.margin = rng.randf_range(0.05, 0.13)
	now = 0
	said = []
	all = []
	watched = {}
	soon = {}
	doors = []
	quiet = []
	bad = []
	_tell("menu", order.menu)
	_go(rng.randf_range(0.0, 30.0))
	for m in 2:
		_a_match(m)
	_go(3.0)
	_judge()


func _a_match(m: int) -> void:
	order.new_round()
	if rng.randf() < 0.2:
		_tell("late", order.walk)
		_fights(rng.randf_range(5, 40))
	else:
		for round_ in rng.randi_range(1, 2):
			if round_:
				order.new_round()
			if not _vote(round_):
				break
			_fights(rng.randf_range(3, 60))
			if rng.randf() < 0.8:
				if not order.track.of("end"): # it just stops
					quiet.append([now, -1])
				_tell("end", func(t: float) -> void: order.finish(rng.randf() < 0.5, t))
				if rng.randf() < 0.3: # what is always said after a steal
					_tell("safe", order.safe)
				_go(rng.randf_range(2.0, 8.0))
	if rng.randf() < 0.15:
		_tell("slider", order.stop)
		quiet.append([now, 0])
		_go(rng.randf_range(0.1, 6.0))
		_tell("menu", order.menu) if rng.randf() < 0.5 else _tell("late", order.walk)
		quiet[-1][1] = now + RATE
		_fights(rng.randf_range(0, 20))
	_tell("menu", order.menu)
	if rng.randf() < 0.2:
		_go(rng.randf_range(0.0, 6.0))
		_tell("yard", order.walk)
		_go(rng.randf_range(0.0, 20.0))
		_tell("menu", order.menu)
	_go(rng.randf_range(0.0, 25.0))


## False if the match was left before the doors opened.
func _vote(round_: int) -> bool:
	var door := now / float(RATE) + rng.randf_range(12.0, 50.0) * (1.0 if round_ == 0 else 0.5)
	_open(door)
	for i in rng.randi_range(0, 3):
		var left := door - now / float(RATE)
		_go(rng.randf_range(0.0, left * 0.9))
		left = door - now / float(RATE)
		match rng.randi_range(0, 3):
			0: door += rng.randf_range(-0.15, 0.15) if left > 0.5 else 0.0 # the clocks
			1: door += rng.randf_range(0.0, 3.0) # somebody is loading
			2: door = now / float(RATE) + minf(left, rng.randf_range(1.0, 10.0)) # everybody is ready
			3:
				if rng.randf() < 0.3:
					doors[-1][2] = now
					return false
		_open(door)
	_go(door - now / float(RATE))
	_tell("opened", order.opened)
	return true


func _open(door: float) -> void:
	_tell("doors %.2f" % door, func(t: float) -> void: order.open_at(door, t))
	if doors and doors[-1][2] == 0 and doors[-1][0] > now:
		doors.pop_back()
	doors.append([roundi(door * RATE), now, 0])


func _fights(seconds: float) -> void:
	var end := now + int(seconds * RATE)
	var stolen := false
	while now < end:
		_go([0.2, 0.4, 1.2, 3.0, 9.0, 16.0][rng.randi_range(0, 5)] * rng.randf_range(0.6, 1.4))
		var what := rng.randi_range(0, 4)
		if what < 3: # a fight or a scuffle
			for i in rng.randi_range(5, 25) if what else rng.randi_range(1, 4):
				_tell("sign", order.sign)
				_go(0.3)
		elif stolen:
			stolen = false
			_tell("safe", order.safe)
		else:
			stolen = true
			_tell("steal", order.steal)


# ---- all of it at the end

func _judge() -> void:
	all.sort_custom(func(a: Sound, b: Sound) -> bool: return a.from < b.from)
	var blocks := all.filter(func(s: Sound) -> bool: return s.is_block())
	for d: Array in doors:
		if d[2] or d[0] > now:
			continue
		var there := blocks.filter(func(s: Sound) -> bool: return absi(s.at - d[0]) <= Order.SAME and (s.info().state == "run" or not s.track.of("run")))
		if not there and d[0] - d[1] > int(1.2 * RATE): # not when it was said in the last moment
			var next := blocks.filter(func(s: Sound) -> bool: return s.info().state == "run" and s.at > d[0] - RATE)
			bad.append("no drop at %.2f but at %.3f" % [d[0] / float(RATE), next[0].at / float(RATE) if next else -1.0])
	for i in range(1, blocks.size()):
		var a: Sound = blocks[i - 1]
		var b: Sound = blocks[i]
		if a.track == b.track:
			for stem in a.stems:
				var t := b.at + 2 * a.track.long
				if t < mini(a.end, now) and a.level(stem, t) > 0.02:
					bad.append("%s of %s goes on under %s at %.2f" % [stem, a.name, b.name, t / float(RATE)])
		if b.at < a.at + 4800:
			bad.append("%s and %s begin together at %.2f" % [a.name, b.name, b.at / float(RATE)])
	var hole := 0
	for t in range(RATE, now, 4800):
		var on := 0
		var low := 0
		var high := 0
		var loud := 0.0
		var full := 0
		var tracks := {}
		for s in all:
			if s.from > t:
				break
			var fades := s.at + int(s.info().bars * s.track.long) if s.is_block() else s.end
			if mini(s.over(), s.out + RATE / 2) < t:
				continue
			on += 1
			low += int("low" in s.stems)
			high += s.stems.size() - int("low" in s.stems)
			if t < mini(s.out, fades) and s.stems:
				var here: float = s.stems.map(func(k: String) -> float: return s.level(k, t)).max()
				loud = maxf(loud, here)
				if here > 0.05:
					tracks[s.track] = true
				if s.is_block() and "low" in s.stems and s.level("low", t) > 0.9 and "mids" in s.stems and s.level("mids", t) > 0.9:
					full += 1
		most = maxi(most, on)
		lows = maxi(lows, low)
		highs = maxi(highs, high)
		if on > MOST:
			bad.append("%d sounds at %.2f" % [on, t / float(RATE)])
		if full > 1:
			bad.append("two blocks in full at %.2f" % (t / float(RATE)))
		if tracks.size() > 1:
			bad.append("two tracks at %.2f" % (t / float(RATE)))
		hole = hole + 1 if loud < 0.2 else 0
		if hole == 4 and not _may_be_quiet(t): # a beat may go by where the doors are put off in the last moment
			bad.append("silence at %.2f" % (t / float(RATE)))


func _may_be_quiet(t: int) -> bool:
	for q: Array in quiet:
		if t >= q[0] and (t <= q[1] or q[1] < 0 and not all.any(func(s: Sound) -> bool: return s.is_block() and s.at > q[0] + 2 * s.track.long and s.at <= t)):
			return true
	if doors.any(func(d: Array) -> bool: return t < d[0] and t > d[0] - Order.NUDGE): # corrected by so little that nothing else is done
		return true
	var before: Sound = null
	for s in all:
		if s.is_block():
			if s.at > t:
				return before == null or before.info().state == "end" or before.track != s.track # its last note dies away
			before = s
	return before != null and before.info().state == "end"
