extends RefCounted
## One card, small, as the heroes page shows it: what it is, what these points give, and its points as doorways.

const Look := preload("res://ui/look.gd")
const Cards := preload("res://abilities/cards.gd")


## A number and its unit stay on one line.
static func _whole(text: String) -> String:
	var unit := RegEx.create_from_string("(\\d) (s|m)\\b")
	return unit.sub(text, "$1\u00a0$2", true)


## `can`: a point more may be put on it. `lit`: the pointer or the focus is on it.
static func draw(on: CanvasItem, box: Rect2, card: Dictionary, points: int, can: bool, lit: bool) -> void:
	var taken := points > 0
	var live := lit and (can or taken)
	var ink := Look.TEAL if taken else Look.BONE if can else Look.DIM
	var soft := Color("3b5257") if taken else Look.DIM if can else Look.FAINT
	on.draw_rect(box, (Look.WHITE if live else Look.BONE) if taken else Look.FILL if live else Look.LIFT)
	Look.icon(on, card.icon, box.position + Vector2(36, 34), 48, ink)
	var tall := 24
	while tall > 17 and Look.width(card.title, tall, "black") > box.size.x - 74.0:
		tall -= 1
	Look.plain(on, box.position + Vector2(66, 43), card.title, tall, ink, -1, "black")
	on.draw_multiline_string(Look.font(), box.position + Vector2(14, 82), _whole(Cards.says(card, points)), HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 24.0, 20, 3, soft)
	for n in Cards.MOST:
		var door := Rect2(box.position + Vector2(16 + n * 32, box.size.y - 52), Vector2(24, 38))
		if n < points:
			on.draw_colored_polygon(Look.arch(door), ink)
		else:
			Look.outline(on, Look.arch(door, -1.5), (Look.BONE if taken else Look.LIFT).lerp(ink, 0.45), 2.5)
