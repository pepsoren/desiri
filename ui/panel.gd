extends Control
## A page that comes out of the left edge as half a doorway, its top right corner a great arc, with the scene still
## alive beside it. It slides; what is on it is pressed only while it is meant to be up.

signal backed ## The back arrow.

const Look := preload("res://ui/look.gd")
const Shape := preload("res://ui/shape.gd")
const Glide := preload("res://ui/glide.gd")

const SECONDS := 0.65
const AWAY := 1.04 # of its width: far enough that its shadow is gone too

var up := false ## Meant to be on the screen. `visible` stays on a moment longer, while it slides out.
var wide := 1240.0
var radius := 330.0
var title := ""
var back: Button
var slide := Glide.new(0.0, SECONDS)
var head := 111.0 ## The height of the title's middle.
var _back_x := 96.0


func _init(called := "", how_wide := 1240.0, round_by := 330.0, back_x := 96.0) -> void:
	title = called
	wide = how_wide
	radius = round_by
	_back_x = back_x
	visible = false
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = MOUSE_FILTER_STOP
	back = Button.new()
	for state: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		back.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	back.draw.connect(_draw_back)
	for s: Signal in [back.mouse_entered, back.mouse_exited, back.focus_entered, back.focus_exited]:
		s.connect(back.queue_redraw)
	back.pressed.connect(func() -> void: backed.emit())
	add_child(back)


func _ready() -> void:
	theme = Look.theme()
	set_anchors_preset(PRESET_TOP_LEFT)
	get_viewport().size_changed.connect(_fit_screen)
	_fit_screen()
	_lay()


func _fit_screen() -> void:
	if not is_inside_tree():
		return
	size = Vector2(wide, get_viewport().get_visible_rect().size.y)
	back.position = Vector2(_back_x - 12, head - 45)
	back.size = Vector2(64 + Shape.wall_width(title, 66) + 40, 90)
	queue_redraw()
	_sized()


## Up or away. Either turns back half way if the other is asked for.
func show_up(yes: bool) -> void:
	if yes == up:
		return
	up = yes
	slide.to(1.0 if yes else 0.0)
	if yes:
		visible = true
	_lay()


## Gone at once: a match is on the screen.
func drop() -> void:
	up = false
	slide.jump(0.0)
	_lay()


func _lay() -> void:
	focus_behavior_recursive = FOCUS_BEHAVIOR_INHERITED if up else FOCUS_BEHAVIOR_DISABLED
	mouse_behavior_recursive = MOUSE_BEHAVIOR_INHERITED if up else MOUSE_BEHAVIOR_DISABLED
	position.x = -(1.0 - slide.value) * wide * AWAY
	if not up and slide.value <= 0.0:
		visible = false


func _process(dt: float) -> void:
	if slide.step(dt):
		_lay()
		queue_redraw()
	if visible:
		_tick(dt)


## The page's own, each frame it is on the screen.
func _tick(_dt: float) -> void:
	pass


## The page's own, when the screen's shape is another.
func _sized() -> void:
	pass


## How far down the page's middle part sits on a screen taller than 16:9.
func lower() -> float:
	return roundf((size.y - 1080.0) / 2.0)


func _draw() -> void:
	_behind()
	Shape.block(self, Rect2(-radius, 0, wide + radius, size.y), Look.WALL_TEAL, [0, radius, 0, 0], 0.0, 70.0, Color(0, 0, 0, 0.25))
	_paint()


## And under its ground.
func _behind() -> void:
	pass


## What the page draws on its ground.
func _paint() -> void:
	pass


func _draw_back() -> void:
	var lit := back.is_hovered() or back.has_focus()
	var middle := back.size.y / 2.0
	Shape.chevron(back, Vector2(12 + 17, middle), Look.AMBER.lightened(0.3) if lit else Look.AMBER)
	Shape.wall(back, Vector2(12 + 64, middle), title, 66, Look.WHITE if lit else Look.BONE)
