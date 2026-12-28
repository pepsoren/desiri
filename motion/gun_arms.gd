extends "res://motion/arms.gd"
## Arms on springs that hold a weapon: it is placed first, on a spring of its own, and the hands that are `tied` go
## with it to a hair. A hand that leaves it goes on from the place and the speed it had there.

var gun := Springs.Spring.new(7.5, 0.80) ## where the weapon is, from the eyes, before all liveliness
var gun_turn := Swivel.new()
var holds := [Transform3D(), Transform3D()] ## how each hand sits on it, in the weapon's own axes
var gun_at := Transform3D() ## where it is seen, from the eyes

var _gun_led := Vector3.ZERO
var _tie := [1.0, 1.0]
var _has := [true, true]
var _back := [1.0, 1.0] # how long a hand is on its way back to it


## How hand `i` holds the weapon: its wrist, knuckles and thumb's side, in the weapon's axes (right, up, back).
func hold_at(i: int, wrist: Vector3, knuckles: Vector3, thumb: Vector3) -> void:
	holds[i] = Transform3D(Basis(rig.turned(i, knuckles, -thumb)), wrist)


## A place in the weapon's axes, from the eyes as goals are given.
func on_gun(spot: Vector3) -> Vector3:
	return gun.x + gun_turn.x * spot


## Both hands are on it: a new life.
func take_hold() -> void:
	_tie = [1.0, 1.0]
	_has = [true, true]
	_back = [1.0, 1.0]


## Whether hand `i` is on the weapon: it lets go at once, and takes hold only where it has arrived. On its way it is
## open, as in `lifted`, and comes from `below` (in the weapon's axes). `held`: its pose, see acting.gd; `wrist`: where it holds.
func let_go(i: int, on: bool, held: Array, wrist: Vector3, lifted: Array, below: Vector3, dt: float) -> void:
	var off: float = ((place[i].x as Vector3) - on_gun(wrist)).length()
	_has[i] = on and (_has[i] or off < 0.022) # once it has it, no kick tears it off
	_tie[i] = move_toward(_tie[i], float(_has[i]), dt * (7.0 if _has[i] else 7.5))
	_back[i] = move_toward(_back[i], float(on), dt * 6.0)
	var way := smoothstep(0.0, 1.0, _back[i])
	var open := smoothstep(0.015, 0.06, off) * way
	var bent := []
	for n in FINGERS:
		bent.append(lerpf(held[2][n], lifted[n], open))
	held[2] = bent
	held[0] += gun_turn.x * below * smoothstep(0.03, 0.12, off) * way
	tied[i] = smoothstep(0.0, 1.0, _tie[i])


## `c` says where it should be, as for any other weapon: GP and GR.
func _bare(fall: Transform3D) -> void:
	var gun_goal := c[Mover.GP]
	var gun_facing := Rig.euler(c[Mover.GR])
	if _fresh:
		gun.x = gun_goal
		gun.v = Vector3.ZERO
		gun_turn.x = gun_facing
		gun_turn.v = Vector3.ZERO
		_gun_led = gun_goal
	_gun_led = _gun_led.lerp(gun_goal, 1.0 - exp(-_dt / LEAD))
	gun.step(_gun_led, _dt)
	gun_turn.step(gun_facing, 6.5, 0.72, _dt)
	gun_at = fall * moved * Transform3D(Basis(gun_turn.x), gun.x)
	for i in 2:
		tied_at[i] = gun_at * (holds[i] as Transform3D)
	super(fall)


func _hold(back: Transform3D) -> void:
	var bone: int = rig.id["weapon"]
	rig.put(bone, back * gun_at.origin)
	rig.bent[bone] = (back.basis.get_rotation_quaternion() * gun_at.basis.get_rotation_quaternion()).normalized()
