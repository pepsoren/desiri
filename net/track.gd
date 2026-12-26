extends RefCounted
## Where one player was over the last second, by server tick.
## The client draws other players from it and the server rewinds shots with it. Both use sample(),
## so the server checks a shot against exactly the picture the shooter had.

const Kit := preload("res://abilities/kit.gd")
const SIZE := 64

var newest := -1
# Filled by sample()
var pos := Vector3.ZERO
var yaw := 0.0
var pitch := 0.0
var alive := false
var life := 0
var act := 0 # what others could see them doing, see Kit.act()
var shown := 0 # and what else they carry, see Kit.shown()

var _tick := PackedInt32Array()
var _pos := PackedVector3Array()
var _yaw := PackedFloat32Array()
var _pitch := PackedFloat32Array()
var _alive := PackedByteArray()
var _life := PackedByteArray()
var _act := PackedByteArray()
var _shown := PackedByteArray()


func _init() -> void:
	_tick.resize(SIZE)
	_tick.fill(-1)
	_pos.resize(SIZE)
	_yaw.resize(SIZE)
	_pitch.resize(SIZE)
	_alive.resize(SIZE)
	_life.resize(SIZE)
	_act.resize(SIZE)
	_shown.resize(SIZE)


## `life` changes on every respawn, so nobody is drawn or hit sliding across the map.
func put(tick: int, p: Vector3, y: float, x: float, is_alive: bool, at_life: int, doing := 0, carrying := 0) -> void:
	if tick <= newest - SIZE:
		return
	var i := tick % SIZE
	_tick[i] = tick
	_pos[i] = p
	_yaw[i] = y
	_pitch[i] = x
	_alive[i] = int(is_alive)
	_life[i] = at_life
	_act[i] = doing
	_shown[i] = carrying
	newest = maxi(newest, tick)


## Fills pos, yaw, pitch and alive for time `t`. Missing ticks are bridged. False if nothing is known.
func sample(t: float) -> bool:
	if newest < 0:
		return false
	t = minf(t, newest)
	var a := _find(floori(t), -1)
	var b := _find(floori(t) + 1, 1) if t > floorf(t) or a < 0 else a
	if a < 0:
		a = b
	if b < 0:
		b = a
	if a < 0:
		return false
	var i := a % SIZE
	var j := b % SIZE
	var f := 0.0
	# nobody slides from one hole to the other: below ground they stay put until they are out
	# nor out of nowhere, for whoever this machine was not told about
	if a != b and _life[i] == _life[j] and not Kit.absent(_act[i]):
		f = (t - a) / (b - a)
	pos = _pos[i].lerp(_pos[j], f)
	yaw = lerp_angle(_yaw[i], _yaw[j], f)
	pitch = lerpf(_pitch[i], _pitch[j], f)
	alive = _alive[i] != 0
	life = _life[i]
	act = _act[i]
	shown = _shown[i]
	return true


func _find(from: int, step: int) -> int:
	var t := from
	while t >= 0 and t <= newest and t > newest - SIZE:
		if _tick[t % SIZE] == t:
			return t
		t += step
	return -1
