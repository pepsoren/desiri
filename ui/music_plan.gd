extends RefCounted
## What of the music is on and decided, and which piece is taken next. The rules by which it goes on are in
## ui/music_order.gd.
##  - Never one of the last few blocks again, never the tune twice running, not the same follower as the last time, and
##    the longer unheard the likelier. In quiet states the tune rests when it was heard a short while ago, and after two
##    full blocks comes a bare one.
## A track may lack anything: what a state has no block for is played with the nearest one it has, and a bridge it has
## no file for is silent.

const Tracks := preload("res://ui/music_tracks.gd")
const Sound := preload("res://ui/music_sound.gd")

const RATE := Sound.RATE
const NEVER := Sound.NEVER
const STEMS := ["low", "tops", "mids", "tune"]
const DRUMS := ["low", "tops"]
const QUIET := ["menu", "calm"]
const INSTEAD := {"menu": ["calm", "pick", "run"], "pick": ["calm", "menu", "run"], "run": ["fight", "high", "calm"], "fight": ["run", "high", "calm"],
		"high": ["fight", "run", "calm"], "calm": ["menu", "pick", "run", "fight"]}
const TUNE_RESTS := 75 * RATE
const FULL_BLOCKS := 2 # before a bare one
const FORGOTTEN := 12.0 # blocks after which one is as good as new
const ROOM := 14400 # before the first sound of all: its files have to be read

var margin := 0.06 ## Seconds from a decision to the first moment it can be heard. The deck knows.
var state := "" ## menu, pick, build, run, fight, high, calm, end, or "" for silence.
var plan: Array[Sound] = [] ## The sounds that are on or decided, by where they begin.
var past: Array[String] = [] ## Of this track.
var changes: Array = [] ## [sample, block] for each new section, the last few.
var diary: Array = [] ## [seconds, words], the last few hundred.
var tracks: Tracks
var track: Tracks.Track ## The one that is played now, or comes next.

var _rng := RandomNumberGenerator.new()
var _tune_at := -NEVER
var _since_bare := 0
var _runs := 0 # blocks of running, one after the other
var _turns := {} # kind of bridge -> which of its versions was last
var _track_from := 0 # when this track was first heard


# ---- which one

## What a state begins with where nothing leads into it.
func _opening(to: String) -> String:
	var first := _first_of(to)
	return first if first and (to in ["pick", "run"] or not first in past.slice(-2)) else _choose(to, true)


func _first_of(to: String) -> String:
	for name: String in _of(to):
		if track.blocks[name].first and track.blocks[name].state == to:
			return name
	return ""


## The blocks for a state, or for the nearest one there are any for.
func _of(from: String) -> Array:
	for s: String in [from] + INSTEAD.get(from, []):
		if track.of(s):
			return track.of(s)
	for s: String in INSTEAD: # there is one of these at least: see Tracks.made
		if track.of(s):
			return track.of(s)
	return []


## Where the rules leave nothing they give way: first that of the follower, then that of the last few, then the tune's.
func _choose(from: String, opens := false, bare := false) -> String:
	var all := _of(from)
	if opens: # some are no way to begin
		all = _or(all.filter(func(k: String) -> bool: return track.blocks[k].opens), all)
	var last: String = past[-1] if past else ""
	var free := _or(all.filter(func(k: String) -> bool: return not k in past.slice(-3 if all.size() >= 6 else -2 if all.size() > 2 else -1)),
			_or(all.filter(func(k: String) -> bool: return k != last), all))
	if last and track.blocks[last].tune:
		free = _or(free.filter(func(k: String) -> bool: return not track.blocks[k].tune),
				_or(all.filter(func(k: String) -> bool: return k != last and not track.blocks[k].tune), free))
	if bare or from in QUIET and _since_bare >= FULL_BLOCKS and last and track.blocks[last].state == from:
		free = _or(free.filter(func(k: String) -> bool: return track.blocks[k].bare), free)
	var before := past.rfind(last, -2) if past.size() > 1 else -1
	if before >= 0:
		free = _or(free.filter(func(k: String) -> bool: return k != past[before + 1]), free)
	var weights: Array = free.map(func(k: String) -> float:
		var i := past.rfind(k)
		return pow(minf(past.size() - i if i >= 0 else FORGOTTEN, FORGOTTEN), 2.0))
	var pick := _rng.randf() * float(weights.reduce(func(a: float, b: float) -> float: return a + b))
	for i in free.size():
		pick -= weights[i]
		if pick <= 0.0:
			return free[i]
	return free[-1]


static func _or(some: Array, others: Array) -> Array:
	return some if some else others


## The longest fill for that much room, or "".
func _fill(room: int) -> String:
	var out := ""
	for name: String in track.of("fill"):
		if int(track.blocks[name].bars * track.long) <= room and (not out or track.blocks[name].bars > track.blocks[out].bars):
			out = name
	return out


func _versions(kind: String) -> Array:
	return track.ways(kind)


## The versions of a kind of bridge take turns.
func _version(kind: String) -> String:
	var some := _versions(kind)
	_turns[kind] = _turns.get(kind, -1) + 1
	return some[_turns[kind] % some.size()] if some else ""


# ---- the plan

func _samples(seconds: float) -> int:
	return roundi(seconds * RATE)


func _margin() -> int:
	return roundi(margin * RATE)


## The first moment something can be heard that nobody has known of.
func _soon(now: int) -> int:
	return now + (maxi(_margin(), ROOM) if state == "" else _margin())


func _beat() -> int:
	return track.long / track.beats


## The next beat that can still be reached, on the grid of the block that is on.
func _next_beat(now: int) -> int:
	var on := _on(now)
	return on.at + maxi(0, ceili((now + _margin() - on.at) * on.track.beats / float(on.track.long) - 1e-9)) * on.track.long / on.track.beats


func _next_bar(now: int) -> int:
	var on := _on(now)
	return on.at + maxi(0, ceili((now + _margin() - on.at) / float(on.track.long) - 1e-9)) * on.track.long


## The block that is on at `t`, or will be; the first one, if none is yet.
func _on(t: int) -> Sound:
	var out: Sound = null
	for i in range(plan.size() - 1, -1, -1):
		if plan[i].is_block():
			out = plan[i]
			if out.at <= t:
				break
	return out


func _newest() -> Sound:
	return _on(NEVER)


func _put(s: Sound) -> Sound:
	var i := plan.size()
	while i > 0 and plan[i - 1].at > s.at:
		i -= 1
	plan.insert(i, s)
	if s.stems:
		_say(s.from, s.name if s.is_block() else "+ " + s.name)
	return s


## A block of this track at `at`. `leads`: a new section begins with it.
func _add(name: String, at: int, levels := {}, leads := false) -> Sound:
	var info: Dictionary = track.blocks[name]
	var tune: bool = not (info.state in QUIET and info.tune and at - _tune_at < TUNE_RESTS)
	var s := Sound.new(track, name, "block", at, info.bars, at, info.stems.filter(func(k: String) -> bool: return k != "tune" or tune), levels)
	s.rests = info.tune and not tune
	s.was = {"tune_at": _tune_at, "since_bare": _since_bare, "runs": _runs}
	if info.tune and tune:
		_tune_at = at
	_since_bare = 0 if info.bare else _since_bare + 1
	past.append(name)
	if past.size() > 40:
		past.pop_front()
	if leads:
		changes.append([at, name])
		if changes.size() > 100:
			changes.pop_front()
	return _put(s)


## A bridge whose line falls on `line`, heard from `from` on. One the track has no file for has no stems: it is
## nowhere in the plan, and what is done to it does nothing.
func _bridge(kind: String, line: int, from: int, level: float, name := "", of: Tracks.Track = null) -> Sound:
	of = of if of else track
	if not name and kind != "tie":
		name = _version(kind)
	if not name:
		return Sound.new(of, "", kind, line, 8.0, from, [])
	var info: Dictionary = of.bridges[name]
	return _put(Sound.new(of, name, kind, line - info.line * of.long, info.bars, from, [info.stem], {info.stem: level}))


## Takes back what nobody has heard.
func _take_back(s: Sound) -> void:
	if not s in plan:
		return
	plan.erase(s)
	diary = diary.filter(func(l: Array) -> bool: return not (l[0] == s.from / float(RATE) and l[1].trim_prefix("+ ") == s.name))
	if not s.is_block():
		return
	if changes and changes[-1][0] == s.at and changes[-1][1] == s.name:
		changes.pop_back()
	if s.was.has("track"): # another track came with it
		track = s.was.track
		past = s.was.past
		_track_from = s.was.track_from
		_turns = s.was.turns
		diary = diary.filter(func(l: Array) -> bool: return l != [s.at / float(RATE), "TRACK " + s.track.name])
	elif s.track == track:
		var i := past.rfind(s.name)
		if i >= 0:
			past.remove_at(i)
	_tune_at = s.was.tune_at
	_since_bare = s.was.since_bare
	_runs = s.was.runs


func _cut_after(t: int) -> void:
	for i in range(plan.size() - 1, -1, -1):
		if i < plan.size() and plan[i].is_block() and plan[i].at >= t:
			_take_back(plan[i])


func _say(at: int, words: String) -> void:
	diary.append([at / float(RATE), words])
	if diary.size() > 400:
		diary = diary.slice(-300)
