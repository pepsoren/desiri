extends Node
## Turns mouse, keys and pad buttons into commands for the player at this machine. The sticks come by way of
## player/pad.gd.

const Command := preload("res://net/command.gd")
const Binds := preload("res://player/binds.gd")
const Kit := preload("res://abilities/kit.gd")
const Pad := preload("res://player/pad.gd")

var player: Node
var sensitivity := 0.0022 # radians per mouse count
var aim_sensitivity := 1.0 ## Times that, while an aimed ability is held.
var invert := Vector2(1, 1) # -1 on an axis turns it round
var aim_toggle := false ## Aimed abilities: one press to aim, the next to let go.
var enabled := true ## False while a menu is open: the player stands still.
var look_always := false ## Tests: a machine without a screen cannot capture the mouse.

var _jump := false
var _fire := false
var _reload := false
var _taps := 0 # ability keys pressed since the last tick, so a tap shorter than one still counts
var _early := {} # slot -> ticks a press goes on being asked for, though the key is up
var _early_sent := {} # slot -> whether it could start when it was last asked for
var _latched := 0 # ability keys held down by a toggle
var _shot: Array = [] # the picture at the moment of the click, so a click lands where it was aimed
var _keys := {} # action -> command bit, for the hero being played
var _hero := ""


## Which key presses what is the hero's: taken again whenever they change.
func _mind_hero() -> void:
	if player.hero.key != _hero:
		_hero = player.hero.key
		rebind()


func rebind() -> void:
	_keys = Binds.buttons(_hero)
	Binds.apply(_hero)
	_early.clear()
	_latched = 0


## The slot these command bits press, if it is one that is aimed while held and thrown on letting go; -1.
func _aimed(bits: int) -> int:
	for slot: int in player.hero.used:
		var a: RefCounted = player.hero.abilities[slot]
		if bits & Kit.BUTTONS[slot] and a.on_release and a.keyed(player.kit):
			return slot
	return -1


func _aiming() -> bool:
	for slot: int in player.hero.used:
		if player.hero.abilities[slot].on_release and player.kit.held >> slot & 1:
			return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	if not enabled:
		return
	_mind_hero()
	if event is InputEventMouseMotion:
		if look_always or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			# counts of the mouse itself: the same turn whatever the window or the resolution
			turn(event.screen_relative * sensitivity)
		return
	# apart, not one or the other: a key may be bound twice, and a wheel step is over at once
	if event.is_action_pressed("jump"):
		_jump = true
	if event.is_action_pressed("reload"):
		_reload = true
	if event.is_action_pressed("fire"):
		_fire = true
		_shot = [player.look, player.drawn_tick, player.drawn_frac]
	for action: String in _keys:
		if event.is_action_pressed(action):
			_press(_keys[action])


## Turns the view by this much, in radians: the way in for the mouse and for the right stick.
func turn(by: Vector2) -> void:
	by *= invert * (aim_sensitivity if _aiming() else 1.0)
	player.look.x = wrapf(player.look.x - by.x, -PI, PI)
	player.look.y = clampf(player.look.y - by.y, -PI / 2, PI / 2)


func _press(bit: int) -> void:
	var slot := _aimed(bit) if aim_toggle else -1
	if slot >= 0 and _latched & bit:
		_latched &= ~bit # let go: it is thrown
	elif slot >= 0 and player.kit.can_use(slot):
		_latched |= bit
	else:
		_taps |= bit


## What was pressed a moment too early goes on being asked for, until it begins or its time is up (Ability.early).
func _waited_for(pressed: int) -> int:
	var out := 0
	for slot: int in player.hero.used:
		var a: RefCounted = player.hero.abilities[slot]
		if a.early == 0:
			continue
		var ready: bool = player.kit.can_use(slot) and a.can_start(player, null)
		if pressed & Kit.BUTTONS[slot]:
			_early[slot] = a.early
		elif _early.get(slot, 0) <= 0:
			continue
		elif _early_sent.get(slot, false) and not ready: # asked for while it could start: it has begun
			_early[slot] = 0
			continue
		else:
			_early[slot] -= 1
			out |= Kit.BUTTONS[slot]
		_early_sent[slot] = ready
	return out


func fill(_player: Node, c: Command) -> void:
	_mind_hero()
	c.yaw = player.look.x
	c.pitch = player.look.y
	if not enabled or not player.alive:
		_latched = 0
		_early.clear()
	if not enabled:
		_jump = false
		_fire = false
		_reload = false
		_taps = 0
		return
	var way := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	c.set_direction(way if way else Pad.walk)
	if _jump or Input.is_action_pressed("jump"):
		c.buttons |= Command.JUMP
	if _fire or Input.is_action_pressed("fire"):
		c.buttons |= Command.FIRE
	if _reload or Input.is_action_pressed("reload"):
		c.buttons |= Command.RELOAD
	c.buttons |= _taps
	for action: String in _keys:
		var bit: int = _keys[action]
		var slot := _aimed(bit) if aim_toggle else -1
		if slot < 0:
			if Input.is_action_pressed(action):
				c.buttons |= bit
		elif _latched & bit:
			if player.kit.phase[slot] != Kit.Phase.READY or not player.kit.can_use(slot): # gone off or taken away
				_latched &= ~bit
			else:
				c.buttons |= bit
	c.buttons |= _waited_for(_taps | (Command.FIRE if _fire else 0))
	_taps = 0
	if _fire:
		c.yaw = _shot[0].x
		c.pitch = _shot[0].y
		c.view = _shot[1]
		c.frac = _shot[2]
	_jump = false
	_fire = false
	_reload = false
