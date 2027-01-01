extends Control
## What the match brought, at the foot of the last page: the level's bar fills, and for every new level a crate drops
## in beside it, to be opened there and then. Nothing of it is there for somebody who earns nothing.

signal open_pressed

const Look := preload("res://ui/look.gd")
const Shape := preload("res://ui/shape.gd")
const Glide := preload("res://ui/glide.gd")
const PadMenu := preload("res://ui/pad_menu.gd")
const Locker := preload("res://main/locker.gd")
const Icon := preload("res://ui/crate/icon.gd")

const BEGINS := 1.0 ## Seconds after the end, once who won has been read.
const FILLS := 1.1 ## Seconds for one level's worth of bar, whatever it costs,
const MOST := 2.6 ## and for all of it.
const FALLS := 0.3 ## Seconds a crate is in the air.
const BAR := Rect2(124, 42, 360, 16)
const PLACE := Vector2(506, 22) ## The crate, how many, and its word.
const HIGH := 56.0

var game: Node
var sound: Node
var button := Button.new()
var level := 1 ## What the bar shows now,
var share := 0.0 ## and how full it is, 0..1.
var landed := 0 ## New crates that have come down.

var _of := {} # the earnings it tells of
var _steps: Array = [] # [level, from, to] in shares of its bar
var _t := 0.0
var _pop := 9.0 # seconds since the last level was reached


func _init() -> void:
	size = Vector2(700, 100)
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()
	for state: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.position = PLACE
	button.focus_mode = FOCUS_NONE
	button.pressed.connect(func() -> void: open_pressed.emit())
	button.draw.connect(_draw_crate)
	add_child(button)


## A level's bar, from where the match found it to where it left it.
func _tell() -> void:
	_steps.clear()
	_t = 0.0
	_pop = 9.0
	landed = 0
	var at: int = game.locker.level
	var to: int = game.locker.points
	var left: int = _of.points
	while true: # backwards
		var cost := float(Locker.cost(at))
		var from := maxi(0, to - left)
		_steps.push_front([at, from / cost, to / cost])
		left -= to - from
		if left <= 0 or at <= 1:
			break
		at -= 1
		to = Locker.cost(at)
	level = _steps[0][0]
	share = _steps[0][1]


## How far it is in all, counted in bars.
func _way() -> float:
	return _steps.reduce(func(sum: float, s: Array) -> float: return sum + s[2] - s[1], 0.0)


func mind(dt: float) -> void:
	visible = game.locker.on and not game.earned.is_empty()
	if not visible:
		_of = {}
		return
	if not is_same(_of, game.earned):
		_of = game.earned
		_tell()
	_t += dt
	_pop += dt
	var all := _way()
	var gone := 1.0 - pow(1.0 - clampf((_t - BEGINS) / clampf(all * FILLS, 0.35, MOST), 0.0, 1.0), 2.0)
	var left := all * gone
	for s: Array in _steps:
		var part: float = s[2] - s[1]
		if s[0] > level: # the one before is full
			level = s[0]
			landed += 1
			_pop = 0.0
			get_tree().create_timer(FALLS * 0.8).timeout.connect(_land)
		share = s[1] + minf(left, part)
		if left < part - 0.0001:
			break
		left -= part
	var there := waiting() > 0
	button.visible = there
	var count := waiting()
	button.size = Vector2(72.0 + (Shape.text_width(str(count), 26, 800) + 12.0 if count > 1 else 0.0) + Shape.text_width("Open", 24, 800) + 24.0, HIGH)
	button.disabled = not game.locker.can_open()
	queue_redraw()
	button.queue_redraw()


func _land() -> void:
	if is_visible_in_tree():
		sound.play("crate_slam", -11.0)


## Crates on the page: those of levels the bar has not reached yet are not.
func waiting() -> int:
	return maxi(0, game.locker.crates - (int(_of.get("levels", 0)) - landed))


func _draw() -> void:
	var lit := exp(-_pop * 5.0)
	Shape.text(self, Vector2(0, 60), "Level %d" % level, 26, Look.BONE.lerp(Look.WHITE, lit), 800)
	Shape.block(self, BAR, Look.LIFT, [8, 8, 8, 8])
	var wide := BAR.size.x * (1.0 if _pop < 0.1 else share)
	if wide > 2.0:
		Shape.block(self, Rect2(BAR.position, Vector2(maxf(wide, 8.0), BAR.size.y)), Look.BONE.lerp(Look.WHITE, lit), [8, 8, 8, 8])


func _draw_crate() -> void:
	var lit := PadMenu.lit(button) and not button.disabled
	var fall := clampf(_pop / FALLS, 0.0, 1.0)
	var down := 0.0
	if fall < 1.0:
		down = -90.0 * (1.0 - fall * fall)
	elif _pop < FALLS + 0.22: # and it hops once
		down = -9.0 * sin((_pop - FALLS) / 0.22 * PI)
	var count := waiting()
	var ground := 1.0 if count > 1 or _pop > FALLS else 0.0
	Shape.block(button, Rect2(Vector2.ZERO, button.size), Color(Look.FILL if lit else Look.LIFT, ground), [28, 28, 28, 28])
	Icon.draw(button, Rect2(20, 9 + down, 40, 37), clampf(_pop / 0.08, 0.0, 1.0))
	if ground <= 0.0:
		return
	var x := 72.0
	if count > 1:
		x += Shape.text(button, Vector2(x, 38), str(count), 26, Look.DIM, 800) + 12.0
	Shape.text(button, Vector2(x, 37), "Open", 24, Look.FAINT if button.disabled else Look.WHITE if lit else Look.BONE, 800)
