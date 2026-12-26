extends RefCounted
## A hero's face, for places too small to show the whole figure.

const Look := preload("res://ui/look.gd")

const ICON := "res://ui/art/icon-%s.webp"

static var _icons := {} # hero -> whether there is one


static func draw(on: CanvasItem, hero: Dictionary, box: Rect2, tint := Color.WHITE) -> void:
	var key: String = hero.get("key", "")
	if not _icons.has(key):
		_icons[key] = ResourceLoader.exists(ICON % key)
	if _icons[key]:
		var side := maxf(box.size.x, box.size.y)
		Look.through(on, Look.arch(box), ICON % key, Rect2(box.get_center() - Vector2(side, side) / 2.0, Vector2(side, side)), tint)
		return
	Look.portrait(on, hero, box, 1.6, 0.5, 0.42, tint)
