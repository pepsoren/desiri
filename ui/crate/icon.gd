extends RefCounted
## A crate the size of a letter: nailed boards, a lid and an iron band.

const WOOD := Color("a8865a")
const PALE := Color("c9a877")
const DARK := Color("6b5237")
const IRON := Color("3b4a4c")


static func draw(on: CanvasItem, box: Rect2, alpha := 1.0) -> void:
	var k := box.size.y / 44.0
	var at := box.position
	var wide := box.size.x
	var lid := Rect2(at.x - 2.0 * k, at.y, wide + 4.0 * k, 9.0 * k)
	var body := Rect2(at.x, at.y + 9.0 * k, wide, 35.0 * k)
	on.draw_rect(body, Color(WOOD, alpha))
	for i in 2: # between the boards
		on.draw_rect(Rect2(at.x, body.position.y + (11.0 + 12.0 * i) * k, wide, 2.0 * k), Color(DARK, alpha))
	for x: float in [0.0, wide - 8.0 * k]: # what they are nailed to
		on.draw_rect(Rect2(at.x + x, body.position.y, 8.0 * k, body.size.y), Color(PALE, alpha))
		for y: float in [5.0, 28.0]:
			on.draw_rect(Rect2(at.x + x + 2.75 * k, body.position.y + y * k, 2.5 * k, 2.5 * k), Color(DARK, alpha))
	on.draw_rect(Rect2(at.x, body.position.y, wide, 2.5 * k), Color(DARK, alpha * 0.7))
	on.draw_rect(lid, Color(PALE, alpha))
	on.draw_rect(Rect2(at.x + wide / 2.0 - 3.5 * k, at.y, 7.0 * k, 44.0 * k), Color(IRON, alpha))
