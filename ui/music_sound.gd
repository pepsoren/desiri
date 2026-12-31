extends RefCounted
## One file of the music that plays or will play: from which moment, how far into it, and how loud each of its stems is
## when. A stem's curve is a list of ramps; a new one begins at whatever the level is by then and forgets the later ones.
## ui/music_order.gd makes them, ui/music_deck.gd plays them. All moments are in samples of the files (RATE).

const Tracks := preload("res://ui/music_tracks.gd")

const RATE := 48000
const NEVER := 1 << 60
const TAIL := 5 # bars after its end in which it still rings

var track: Tracks.Track
var name := ""
var kind := "" ## "block", "fill", or that of a bridge.
var at := 0 ## Where the file begins.
var from := 0 ## And where it is first heard: it may be entered in its middle.
var end := 0
var out := NEVER ## From here on nothing of it is heard.
var stems: Array[String] = []
var rests := false ## It has the tune, but not this time.
var last := false ## Another track follows.
var rev := 0 ## Goes up with every change of a curve.
var was := {} ## What to go back to if it is taken back.
var _curves := {} # stem -> [[when, how long, level from, to, until when], ...]


func _init(of: Tracks.Track, file: String, what: String, begins: int, bars: float, heard: int, some: Array, levels := {}) -> void:
	track = of
	name = file
	kind = what
	at = begins
	from = maxi(heard, begins)
	end = begins + int(bars * of.long)
	stems.assign(some)
	for stem in stems:
		var level: float = levels.get(stem, 1.0)
		_curves[stem] = [[-1, 1, level, level, 0]]


## How loud a stem is at `t`, 1 for as it is in the file.
func level(stem: String, t: int) -> float:
	var curve: Array = _curves[stem]
	for i in range(curve.size() - 1, -1, -1):
		if curve[i][0] <= t:
			return _on_ramp(curve[i], t)
	return curve[0][2]


static func _on_ramp(r: Array, t: int) -> float:
	var x := minf(float(mini(t, r[4]) - r[0]) / maxi(r[1], 1), 1.0)
	return r[2] + (r[3] - r[2]) * (0.5 - 0.5 * cos(PI * x))


## From what they are at `t` to `to`, in `long` samples.
func ramp(some: Array, t: int, long: int, to: float) -> void:
	t = maxi(t, 0)
	rev += 1
	for stem: String in some:
		if not _curves.has(stem):
			continue
		var now := level(stem, t)
		var kept := []
		for r: Array in _curves[stem]:
			if r[0] < t:
				kept.append([r[0], r[1], r[2], r[3], mini(r[4], t)])
		if not kept:
			kept = [[-1, 1, now, now, 0]]
		kept.append([t, long, now, to, t + long])
		_curves[stem] = kept


## The next moment after `t` until which a stem stays as loud as it is, or `t` itself while it moves.
func still_until(stem: String, t: int) -> int:
	var next := NEVER
	var curve: Array = _curves[stem]
	for i in range(curve.size() - 1, -1, -1):
		if curve[i][0] <= t:
			return next if t >= mini(curve[i][4], curve[i][0] + curve[i][1]) else t
		next = curve[i][0]
	return next


## When it is over, tail and all.
func over() -> int:
	return mini(end + TAIL * track.long, out + RATE if out < NEVER else NEVER)


func curve(stem: String) -> Array:
	return _curves[stem]


func is_block() -> bool:
	return kind == "block"


func info() -> Dictionary:
	return track.blocks[name]
