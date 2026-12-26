extends Button
## On the pick page: the five cards you play for the hero you look at. Click to change them.

const Look := preload("res://ui/look.gd")
const Cards := preload("res://abilities/cards.gd")
const Heroes := preload("res://main/heroes_link.gd")

var game: Node


func _init() -> void:
	flat = true
	focus_mode = FOCUS_NONE
	custom_minimum_size = Vector2(432, 100)
	size = custom_minimum_size
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())


func _process(_dt: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	if not Session.local:
		return
	var hero: String = Heroes.hero(game.picks.hero_of(Session.local.id)).get("key", "")
	var all := Cards.list(hero)
	if all.is_empty():
		return
	draw_rect(Rect2(Vector2.ZERO, size), Look.FILL if is_hovered() else Look.LIFT)
	Look.wall(self, Vector2(22, size.y / 2.0 - 13), "cards", 26, Look.BONE)
	var points: PackedByteArray = game.shop.mine(hero)
	var x := size.x - 34.0
	for i in range(all.size() - 1, -1, -1):
		if points[i] == 0:
			continue
		Look.icon(self, all[i].icon, Vector2(x, size.y / 2.0 - 10), 40)
		for n in points[i]:
			draw_rect(Rect2(x - points[i] * 5.0 + n * 10.0 + 1, size.y / 2.0 + 20, 8, 8), Look.BONE)
		x -= 60
