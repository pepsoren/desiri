extends Node
## The pad at this machine. Which of pad and mouse is in the hand, the sticks (walking, and turning the view,
## slower on an enemy), the triggers as buttons, the shake, and being pulled out. Its buttons themselves are in
## the engine's input map like keys (player/binds.gd); moving about the menus is ui/pad_menu.gd.

const Binds := preload("res://player/binds.gd")
const Kit := preload("res://abilities/kit.gd")
const Gun := preload("res://player/gun.gd")
const Cart := preload("res://sim/cart.gd")

signal switched ## The other of pad and mouse is in the hand now.
signal lost ## The pad in the hand was pulled out.

const SWITCH := 0.5 # how far a stick or trigger goes before it says the pad is in the hand: more than any drift
const MOUSE_SWITCH := 8.0 # counts of the mouse that say it is back
const BRUSH := 700 # ms after the pad was used in which the mouse is not believed: a DualSense's touchpad moves it too, under the same thumbs
const PULL := 0.35 # a trigger is pressed here
const LET := 0.2 # and let go here
const REST := 200 # ms the pad in the hand lies still before another is listened to
# the right stick
const TURN := Vector2(3.6, 2.3) # radians a second at full tilt, sideways and up
const CURVE := 1.8 # small tilts are fine aim
const OUTER := 0.04 # a stick that does not quite reach its end is there
const FULL := 0.98
const EXTRA := 0.35 # more, sideways, while held at the end
const EXTRA_AFTER := 0.12 # seconds
const EXTRA_OVER := 0.25 # and these until all of it is there
# the left stick
const WALK_DEAD := 0.2
# aim help
const SLOW := 0.55 # the share of the turn left on an enemy
const ON := 0.45 # metres from their middle that count as on them
const NEAR := 1.3 # and where the help is gone
const REACH := 40.0

static var walk := Vector2.ZERO ## Where the stick wants to go, -1, 0 or 1 each way: that is all a command holds.

var settings: RefCounted
var game: Node
var device := -1 ## The one pad that is listened to, -1 none yet.

var _axes := {} # axis -> value
var _down := {} # button -> true, the triggers as theirs
var _used := 0 # ms of the last real input
var _mouse := 0.0
var _full := 0.0 # seconds the right stick has been at its end


func _init() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	process_priority = -10 # the view is turned before anyone draws it


func _ready() -> void:
	Input.joy_connection_changed.connect(_on_connection)


func stick(x: JoyAxis, y: JoyAxis) -> Vector2:
	return Vector2(_axes.get(x, 0.0), _axes.get(y, 0.0))


# ---- who is in the hand

func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		_button(event)
	elif event is InputEventJoypadMotion:
		_motion(event)
	elif event is InputEventKey:
		if event.pressed and not event.echo:
			_hold(false)
	elif event is InputEventMouseButton:
		if event.pressed and _in_use():
			_swallow(event)
		elif event.pressed:
			_hold(false)
	elif event is InputEventMouseMotion and Binds.on_pad:
		if _in_use():
			_mouse = 0.0
			get_viewport().set_input_as_handled()
			return
		# never by one event alone: a pointer that is freed or warped arrives in a single jump
		_mouse += minf(event.screen_relative.length(), MOUSE_SWITCH * 0.75)
		if _mouse > MOUSE_SWITCH:
			_hold(false)


## Whether this pad is the one to listen to: two pads, or one that shows itself twice, must not do
## everything double. Another takes over once this one lies still.
func _heed(from: int, meant: bool) -> bool:
	if from != device:
		if device >= 0 and (not meant or not _at_rest() or Time.get_ticks_msec() - _used < REST):
			return false
		if not meant and device < 0:
			return true
		device = from
		_axes.clear()
		_down.clear()
	if meant:
		_used = Time.get_ticks_msec()
	return true


func _at_rest() -> bool:
	return _down.is_empty() and _axes.values().all(func(v: float) -> bool: return absf(v) < SWITCH)


## Whether hands are on the pad right now.
func _in_use() -> bool:
	return Binds.on_pad and device >= 0 and (not _at_rest() or Time.get_ticks_msec() - _used < BRUSH)


## A click that came from the pad's own touchpad: it is no shot.
func _swallow(event: InputEventMouseButton) -> void:
	get_viewport().set_input_as_handled()
	for action in Binds.actions():
		if event.is_action(action) and Binds.pad_codes(action).all(func(code: String) -> bool:
				var parts := code.split(":")
				return not _down.has(int(parts[1]) + (0 if parts[0] == "J" else Binds.TRIGGER))):
			Input.action_release(action)


func _button(e: InputEventJoypadButton) -> void:
	if not _heed(e.device, e.pressed):
		get_viewport().set_input_as_handled()
		return
	if e.pressed:
		_down[e.button_index] = true
		_hold(true)
	else:
		_down.erase(e.button_index)
	walk = _walking()


func _motion(e: InputEventJoypadMotion) -> void:
	var meant := absf(e.axis_value) >= SWITCH
	if not _heed(e.device, meant):
		get_viewport().set_input_as_handled()
		return
	_axes[e.axis] = e.axis_value
	if meant:
		_hold(true)
	if e.axis in Binds.TRIGGERS:
		_trigger(e)
	walk = _walking()


## A trigger pressed or let go is a button to the rest of the game, with a little room between the two.
func _trigger(e: InputEventJoypadMotion) -> void:
	var button := Binds.TRIGGER + e.axis
	var down := _down.has(button)
	if not (not down and e.axis_value >= PULL or down and e.axis_value <= LET):
		return
	if down:
		_down.erase(button)
	else:
		_down[button] = true
	var made := InputEventJoypadButton.new()
	made.device = e.device
	made.button_index = button as JoyButton
	made.pressed = not down
	made.pressure = e.axis_value
	Input.parse_input_event(made)


func _hold(pad: bool) -> void:
	_mouse = 0.0
	var was := [Binds.on_pad, Binds.playstation, Binds.create]
	Binds.on_pad = pad
	if device >= 0:
		_name()
	if was != [Binds.on_pad, Binds.playstation, Binds.create]:
		switched.emit()


## Whose names the buttons have: as the player set it, or by the pad itself.
func _name() -> void:
	var called := Input.get_joy_name(device) if device >= 0 else ""
	var info := Input.get_joy_info(device) if device >= 0 else {}
	Binds.playstation = is_playstation(called, info) if settings.pad_signs == "auto" else settings.pad_signs == "playstation"
	Binds.create = not is_older(called, info)


## The player set it anew.
func name_again() -> void:
	if settings == null: # still starting: the first button names them
		return
	_name()
	switched.emit()


## Anything else gets Xbox's names, the Steam Deck among them.
static func is_playstation(called: String, info: Dictionary) -> bool:
	var words := called.to_lower()
	if ["playstation", "dualshock", "dualsense", "ps3", "ps4", "ps5", "sony"].any(func(w: String) -> bool: return w in words):
		return true
	return str(info.get("vendor_id", "")) == "1356" # Sony's number


## A PlayStation 4's pad or older: the button left of its touchpad says Share, the DualSense's is called Create.
static func is_older(called: String, info: Dictionary) -> bool:
	var words := called.to_lower()
	return ["dualshock", "ps3", "ps4"].any(func(w: String) -> bool: return w in words) or str(info.get("product_id", "")) in ["1476", "2508"]


func _on_connection(which: int, connected: bool) -> void:
	if connected or which != device:
		return
	var held := Binds.on_pad
	release()
	device = -1
	if held:
		lost.emit()
		_hold(false)


## Lets go of everything, for a pad that is gone or a window that is looked away from: no release will come.
func release() -> void:
	_axes.clear()
	_down.clear()
	walk = Vector2.ZERO
	for action in Binds.actions():
		if Input.is_action_pressed(action):
			Input.action_release(action)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and device >= 0:
		release()


# ---- the sticks

## How hard `action` is pushed, by what the pad has it on.
func _pushed(action: String, hero: String) -> float:
	var out := 0.0
	for code: String in Binds.pad_codes(action, hero):
		var parts := code.split(":")
		var number := int(parts[1])
		if parts[0] == "J":
			out = maxf(out, float(_down.has(number)))
		elif number in Binds.STICK:
			out = maxf(out, _axes.get(number, 0.0) * int(parts[2]))
		else:
			out = maxf(out, float(_down.has(Binds.TRIGGER + number)))
	return out


## Round dead zone, then the nearest of eight ways.
func _walking() -> Vector2:
	var hero: String = Session.local.hero.key if Session.local else ""
	var way := Vector2(_pushed("move_right", hero) - _pushed("move_left", hero), _pushed("move_back", hero) - _pushed("move_forward", hero))
	if way.length() < maxf(WALK_DEAD, settings.pad_deadzone):
		return Vector2.ZERO
	var angle := snappedf(way.angle(), PI / 4)
	return Vector2(roundf(cos(angle)), roundf(sin(angle)))


## How far the right stick at `tilt` turns in `dt` seconds, in radians, as the mouse would count them.
func turning(tilt: Vector2, dt: float) -> Vector2:
	var dead: float = settings.pad_deadzone
	var long := tilt.length()
	if long <= dead:
		_full = 0.0
		return Vector2.ZERO
	var share := clampf((long - dead) / (1.0 - OUTER - dead), 0.0, 1.0)
	_full = _full + dt if share >= FULL else 0.0
	# by the middle of this frame, so that it comes to the same at any frame rate
	var extra := 1.0 + EXTRA * clampf((_full - dt / 2.0 - EXTRA_AFTER) / EXTRA_OVER, 0.0, 1.0)
	return tilt / long * pow(share, CURVE) * TURN * Vector2(settings.pad_look_x * extra, settings.pad_look_y) * dt


func _process(dt: float) -> void:
	_mouse = maxf(0.0, _mouse - 30.0 * dt)
	walk = _walking()
	var keyboard: Node = Session.keyboard
	if not keyboard or not keyboard.enabled or not Binds.on_pad:
		_full = 0.0
		return
	var by := turning(stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y), minf(dt, 0.1))
	if by:
		keyboard.turn(by * slowing(keyboard.player))


# ---- aim help

## 1 away from everybody, down to SLOW on an enemy that this screen shows. It only slows the stick: the view
## is never pulled, and nobody who cannot be seen is felt.
func slowing(me: Node) -> float:
	if not settings.pad_aim_help or not me.alive:
		return 1.0
	var from: Vector3 = me.eye(me.drawn_frac)
	var ahead := Basis.from_euler(Vector3(me.look.y, me.look.x, 0)) * Vector3.FORWARD
	var out := 1.0
	for p: Node in Session.players.values():
		if p == me or p.crew == me.crew or not _to_be_seen(p):
			continue
		var feet: Vector3 = p.view.global_position
		var low := feet + Vector3(0, 0.3, 0)
		var high := feet + Vector3(0, p.hero.body_height - 0.2, 0)
		var pair := Geometry3D.get_closest_points_between_segments(from, from + ahead * REACH, low, high)
		var away := pair[0].distance_to(pair[1])
		if away < NEAR and _clear(me, from, [pair[1], high]):
			out = minf(out, lerpf(SLOW, 1.0, smoothstep(ON, NEAR, away)))
	return out


## The same people ui/heads.gd puts a name over: not the dead, those down a hole, the unseen or those under
## somebody's bell.
func _to_be_seen(p: Node) -> bool:
	return p.alive and p.view.visible and p.kit.under == 0 and not Kit.absent(p.track.act) and not p.kit.veiled(p.track.shown) \
			and not p.kit.unseen() and Session.things.over(p.global_position, game.now) == null


func _clear(me: Node, from: Vector3, spots: Array) -> bool:
	var space: PhysicsDirectSpaceState3D = me.get_world_3d().direct_space_state
	return spots.any(func(to: Vector3) -> bool:
		return space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, Gun.WORLD_LAYER | MapData.ALL_BARRIERS | Cart.LAYER)).is_empty())


# ---- shake

func shake(weak: float, strong: float, seconds: float) -> void:
	if settings.pad_vibration and Binds.on_pad and device >= 0:
		Input.start_joy_vibration(device, weak, strong, seconds)
