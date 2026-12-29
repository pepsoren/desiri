extends Button
## The small half pill that does something: JOIN, COPY, INVITE. Flat on the left, round on the right, as wide as
## its word.

const Look := preload("res://ui/look.gd")
const Shape := preload("res://ui/shape.gd")
const PadMenu := preload("res://ui/pad_menu.gd")

var word := "": set = say
var tone := Look.BONE
var halo_color := Look.BONE


func _init(says := "", color := Look.BONE, tall := 56.0) -> void:
	for state: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	tone = color
	size.y = tall
	set_meta("pad_plain", true)
	for s: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited]:
		s.connect(queue_redraw)
	say(says)


static func wide_for(says: String) -> float:
	return ceilf(Shape.text_width(says, 21, 800, 1.7)) + 54.0


func say(to: String) -> void:
	word = to
	size.x = wide_for(word)
	custom_minimum_size = size
	queue_redraw()


func _draw() -> void:
	var lit := PadMenu.marked(self) and not disabled
	var r := size.y / 2.0
	var color := tone.lerp(Look.WHITE, 0.45) if lit else tone
	var ink := Look.TEAL
	if disabled: # faded as one piece into the wall behind, so the word stays readable
		color = Look.WALL_TEAL.lerp(color, 0.35)
		ink = Look.WALL_TEAL.lerp(ink, 0.35)
	Shape.half_pill(self, Rect2(Vector2.ZERO, size), color)
	Shape.text(self, Vector2(size.x / 2.0 - 1, r + 7.5), word, 21, ink, 800, 0, 1.7)
	if lit and (PadMenu.keys or PadMenu.picked == self):
		Shape.halo(self, Rect2(Vector2.ZERO, size), [0, r, r, 0], halo_color)
