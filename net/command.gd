extends RefCounted
## What one player did in one tick. This is all a client ever tells the server about itself.

const LEFT := 1
const RIGHT := 2
const FORWARD := 4
const BACK := 8
const JUMP := 16
const FIRE := 32
const RELOAD := 64
const MORE := 128 # on the wire only: a second byte of buttons follows
const ABILITY_1 := 256
const ABILITY_2 := 512
const ULTIMATE := 1024
const ALT := 2048
const MOVE := 4096
const LOOKING := 8192 # not a key: `view` and `frac` are filled in although the trigger is not held
const ABILITIES := ABILITY_1 | ABILITY_2 | ULTIMATE | ALT | MOVE

var tick := 0 # the sender's NetworkTime.tick, never reused
var buttons := 0
var yaw := 0.0
var pitch := 0.0
# The picture the shooter was looking at. Only sent while firing or LOOKING.
var view := 0.0 # server tick (with fraction) at which the other players were drawn
var frac := 1.0 # how far the shooter's own eye was between its last two ticks, 0 to 1


func held(button: int) -> bool:
	return buttons & button != 0


## Sideways and forward/back as -1, 0 or 1.
func direction() -> Vector2:
	return Vector2(int(held(RIGHT)) - int(held(LEFT)), int(held(BACK)) - int(held(FORWARD)))


func set_direction(d: Vector2) -> void:
	buttons &= ~(LEFT | RIGHT | FORWARD | BACK)
	buttons |= (RIGHT if d.x > 0.3 else 0) | (LEFT if d.x < -0.3 else 0)
	buttons |= (BACK if d.y > 0.3 else 0) | (FORWARD if d.y < -0.3 else 0)


func look_direction() -> Vector3:
	return Basis.from_euler(Vector3(pitch, yaw, 0)) * Vector3.FORWARD


func aim_at(from: Vector3, to: Vector3) -> void:
	var d := (to - from).normalized()
	pitch = asin(clampf(d.y, -1, 1))
	yaw = atan2(-d.x, -d.z)
