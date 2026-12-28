extends Button
## A button in the heading letters. "amber": the pill that starts things. "word": a bare word in a list.
## "bone": a flat block with plain capitals.

const Look := preload("res://ui/look.gd")
const PadMenu := preload("res://ui/pad_menu.gd")

var word := "": set = set_word
var tall := 56.0 ## Height of the capitals.
var kind := "word"
var hot := false: ## The word that is the best one to press just now.
	set(yes):
		hot = yes
		queue_redraw()
var held := false: ## The word whose box is open.
	set(yes):
		held = yes
		_move()
		queue_redraw()
var _slid := 0.0 # a word steps out of its line under the mouse
var centre := 0.0 ## Amber: where the word's middle sits across the button, 0..1. 0: the optical middle.


func _init(text_word := "", cap := 56.0, style := "word") -> void:
	word = text_word
	tall = cap
	kind = style
	flat = true
	for state: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for s: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited]:
		s.connect(queue_redraw)
		s.connect(_move)


func _move() -> void:
	if kind != "word" or not is_inside_tree():
		return
	var to := 1.0 if (PadMenu.lit(self) or held) and not disabled else 0.0
	create_tween().tween_method(func(t: float) -> void:
		_slid = t
		queue_redraw(), _slid, to, 0.12).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)


func set_word(to: String) -> void:
	word = to
	queue_redraw()


func _draw() -> void:
	var lit := (PadMenu.lit(self) or has_focus()) and not disabled
	match kind:
		"amber":
			var color := Look.AMBER.lightened(0.25) if lit else Look.AMBER
			if disabled:
				color = Look.FILL
			var shape := Look.pill(Rect2(Vector2.ZERO, size))
			draw_colored_polygon(shape, color)
			Look.outline(self, shape, color, 1.0)
			# the round end carries less weight than the flat one: a little left of the box's middle
			var at := size.x * centre if centre > 0.0 else (size.x - size.y * 0.14) / 2.0
			Look.wall(self, Vector2(at, (size.y - tall) / 2.0), word, tall, Look.BONE if disabled else Look.TEAL, 0)
		"bone":
			draw_rect(Rect2(Vector2.ZERO, size), Look.LIFT if disabled else Look.AMBER if lit else Look.BONE)
			Look.caps(self, Vector2(size.x / 2.0, size.y / 2.0 + tall * 0.36), word, roundi(tall), Look.FAINT if disabled else Look.TEAL, 0)
		_:
			Look.wall(self, Vector2(_slid * tall * 0.28, (size.y - tall) / 2.0), word, tall, Look.AMBER if lit or hot or held else Look.BONE, -1)
