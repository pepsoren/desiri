extends Button
## Where the heroes are chosen: the cards you play for the one you look at. Click to change them.

const Look := preload("res://ui/look.gd")
const Cards := preload("res://abilities/cards.gd")
const PadMenu := preload("res://ui/pad_menu.gd")

var game: Node
var hero := "": ## Whose cards. "": nobody's, and it is not there.
	set(key):
		hero = key
		visible = not Cards.list(key).is_empty()


func _init() -> void:
	flat = true
	size = Vector2(230, 44)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for s: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited]:
		s.connect(queue_redraw)


func _process(_dt: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	var all := Cards.list(hero)
	if all.is_empty():
		return
	var lit := PadMenu.marked(self)
	draw_rect(Rect2(Vector2.ZERO, size), Look.FILL if lit else Look.LIFT)
	Look.wall(self, Vector2(18, size.y / 2.0 - 8), "cards", 16, Look.BONE)
	var points: PackedByteArray = game.shop.mine(hero)
	var x := size.x - 20.0
	for i in range(all.size() - 1, -1, -1):
		if i < points.size() and points[i] > 0:
			Look.icon(self, all[i].icon, Vector2(x, size.y / 2.0), 20)
			x -= 25.0
