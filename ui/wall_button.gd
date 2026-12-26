extends Button
## A button in the heading letters. "amber": the pill that starts things. "word": a bare word in a list.
## "bone": a flat block with plain capitals.

const Look := preload("res://ui/look.gd")

var word := "": set = set_word
var tall := 56.0 ## Height of the capitals.
var kind := "word"
var hot := false: ## The word that is the best one to press just now.
	set(yes):
		hot = yes
		queue_redraw()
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


func set_word(to: String) -> void:
	word = to
	queue_redraw()


func _draw() -> void:
	var lit := (is_hovered() or has_focus()) and not disabled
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
			draw_rect(Rect2(Vector2.ZERO, size), Look.AMBER if lit else Look.BONE)
			Look.caps(self, Vector2(size.x / 2.0, size.y / 2.0 + tall * 0.36), word, roundi(tall), Look.TEAL, 0)
		_:
			Look.wall(self, Vector2(0, (size.y - tall) / 2.0), word, tall, Look.AMBER if lit or hot else Look.BONE, -1)
