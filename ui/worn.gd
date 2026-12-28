extends RefCounted
## What somebody owns, small: four doorways with the items in them, for the HUD, the scoreboard and the
## shop. And the scrap, with the key of the shop while it is open to you.

const Look := preload("res://ui/look.gd")
const Items := preload("res://abilities/items.gd")
const Player := preload("res://player/player.gd")
const Binds := preload("res://player/binds.gd")

const WIDE := 870.0 ## How far from the left edge what hud() draws beside the health reaches, with some air.


## A key drawn as a key, `at` its top left. Returns how wide it is.
static func key(on: CanvasItem, at: Vector2, name: String, size := 36.0, ground := Look.BONE, ink := Look.TEAL) -> float:
	if name == "": # nothing is bound to it, on the pad for one
		return 0.0
	var wide := maxf(size, Look.width(name, roundi(size * 0.66), "black") + size * 0.4)
	on.draw_rect(Rect2(at, Vector2(wide, size)), ground)
	Look.plain(on, at + Vector2(wide / 2.0, size * 0.74), name, roundi(size * 0.66), ink, 0, "black")
	return wide


## One slot, `size` wide from `at`: the item with its levels as marks underneath, or the empty place if `empty`.
static func slot(on: CanvasItem, at: Vector2, owned: int, size: float, ink := Look.BONE, ground := Look.PANEL, empty := true) -> void:
	var box := Rect2(at, Vector2(size, size))
	if owned == 0:
		if empty:
			on.draw_rect(box, Color(ground, ground.a * 0.55))
		return
	on.draw_rect(box, ground)
	Look.icon(on, Items.item(owned).icon, box.get_center(), size * 0.76, ink)
	var each := (size - 4.0) / 3.0
	for i in Items.LEVELS:
		on.draw_rect(Rect2(box.position.x + i * (each + 2), box.end.y + 3, each, maxf(4.0, size * 0.12)),
				ink if i < Items.level_of(owned) else Color(ink, 0.22))


## The slots in a row from `at`.
static func row(on: CanvasItem, at: Vector2, items: PackedByteArray, size: float, gap: float, ink := Look.BONE, ground := Look.PANEL, empty := true) -> void:
	for i in items.size():
		slot(on, at + Vector2(i * (size + gap), 0), items[i], size, ink, ground, empty)


## Beside the health: what you own, and what you have to spend. `over`: above it, where there is no room beside it.
static func hud(on: Control, game: Node, me: Player, over := false) -> void:
	var mine: Array = game.shop.of(me.id)
	if mine.is_empty():
		return
	var at := Vector2(48, on.size.y - 256) if over else Vector2(640, on.size.y - 90)
	row(on, at, mine[1], 44, 6, Look.BONE, Look.PANEL)
	Look.icon(on, "scrap", at + Vector2(14, -27), 28, Look.BONE)
	var wide := Look.num(on, at + Vector2(36, -16), str(mine[0]), 32, Look.BONE, -1)
	if game.shop.open():
		key(on, at + Vector2(36 + wide + 16, -44), Binds.label("shop"))
