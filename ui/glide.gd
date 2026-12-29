extends RefCounted
## A number on its way somewhere, eased as the drawings are: cubic-bezier(.22,.9,.25,1). Told a new goal while it
## moves, it turns from wherever it is, so nothing ever has to finish first and nothing jumps.

const LONGEST_STEP := 1.0 / 20.0 ## A stalled frame moves it no further than this: it glides, it does not teleport.

var value := 0.0
var goal := 0.0
var seconds := 0.38
var _from := 0.0
var _share := 1.0
var _wait := 0.0


func _init(start := 0.0, takes := 0.38) -> void:
	value = start
	goal = start
	seconds = takes


## Off to `target`, after `delay` seconds.
func to(target: float, delay := 0.0) -> void:
	if is_equal_approx(target, goal):
		return
	_from = value
	goal = target
	_share = 0.0
	_wait = delay


## There at once: for what nobody is looking at.
func jump(target: float) -> void:
	value = target
	goal = target
	_share = 1.0


func moving() -> bool:
	return _share < 1.0


## One frame. True when the value changed.
func step(dt: float) -> bool:
	if _share >= 1.0:
		return false
	dt = minf(dt, LONGEST_STEP)
	if _wait > 0.0:
		_wait -= dt
		return false
	_share = minf(1.0, _share + dt / maxf(seconds, 0.001))
	value = lerpf(_from, goal, ease_as_drawn(_share))
	return true


## The drawing's curve: how far along at `x` of the time, both 0..1. `over` > 1 gives the badge's little bounce.
static func ease_as_drawn(x: float, x1 := 0.22, y1 := 0.9, x2 := 0.25, y2 := 1.0) -> float:
	if x <= 0.0 or x >= 1.0:
		return clampf(x, 0.0, 1.0)
	var low := 0.0
	var high := 1.0
	var t := x
	for i in 20: # where along the curve its own time reads x
		t = (low + high) / 2.0
		if _curve(t, x1, x2) < x:
			low = t
		else:
			high = t
	return _curve(t, y1, y2)


static func _curve(t: float, a: float, b: float) -> float:
	var u := 1.0 - t
	return 3.0 * u * u * t * a + 3.0 * u * t * t * b + t * t * t
