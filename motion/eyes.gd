extends RefCounted
## What a move does to the player's own eyes: the view opens or draws in, and rolls a little round the
## crosshair, which stays where it aims. All of it by as much as the settings allow (Feel.shake).

const Feel := preload("res://ui/feel.gd")

var _wide := 0.0 # degrees of field of view on top
var _roll := 0.0
var _roll_v := 0.0
var _plain := 0.0 # what the settings say
var _set := -1.0
var lean := 0.0 ## Radians it hangs over, for as long as it is set.


## Sets it rolling, radians a second.
func knock(roll: float) -> void:
	_roll_v += roll


## Towards `goal` degrees wider, at `rate` a second.
func step(camera: Camera3D, goal: float, rate: float, dt: float) -> void:
	_wide = lerpf(_wide, goal, 1.0 - exp(-rate * dt))
	if goal == 0.0 and absf(_wide) < 0.02:
		_wide = 0.0
	var left := dt
	while left > 0.0: # in small steps: one long step, on a slow machine, throws it further out every time
		var part := minf(left, 1.0 / 60.0)
		_roll_v += (-_roll * 420.0 - _roll_v * 17.0) * part
		_roll += _roll_v * part
		left -= part
	if _wide == 0.0 and absf(_roll) < 0.0005 and lean == 0.0 and _set < 0.0:
		return
	if camera.fov != _set: # somebody else has set it since: the settings
		_plain = camera.fov
	camera.fov = _plain + _wide * Feel.shake
	camera.rotation.z = (_roll + lean) * Feel.shake
	_set = camera.fov
	if _wide == 0.0 and absf(_roll) < 0.0005 and absf(_roll_v) < 0.01 and lean == 0.0:
		camera.rotation.z = 0.0
		camera.fov = _plain
		_set = -1.0


## Leaves the camera as the settings have it.
func leave(camera: Camera3D) -> void:
	if _set >= 0.0 and camera.fov == _set:
		camera.fov = _plain
		camera.rotation.z = 0.0
	_set = -1.0
