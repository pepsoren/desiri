extends RefCounted
## The scoreboard: your crew and them, with who plays whom and what they own.

const Look := preload("res://ui/look.gd")
const Faces := preload("res://ui/faces.gd")
const Heroes := preload("res://main/heroes_link.gd")
const Player := preload("res://player/player.gd")
const Worn := preload("res://ui/worn.gd")

const WIDE := 940.0
const HEAD := 68.0
const ROW := 72.0
const TALL := HEAD + 5 * ROW


static func stacked(on: CanvasItem, game: Node, me: Player, mid: Vector2) -> void:
	var top := mid.y - (TALL * 2 + 34) / 2.0
	_crew(on, game, me, me.crew, Vector2(mid.x - WIDE / 2.0, top))
	_crew(on, game, me, 1 - me.crew, Vector2(mid.x - WIDE / 2.0, top + TALL + 34))


static func side_by_side(on: CanvasItem, game: Node, me: Player, mid: Vector2) -> void:
	_crew(on, game, me, me.crew, Vector2(mid.x - WIDE - 8, mid.y - 90))
	_crew(on, game, me, 1 - me.crew, Vector2(mid.x + 8, mid.y - 90))


## Smaller until it fits.
static func _fit(what: String, size: int, room: float) -> int:
	while size > 16 and Look.width(what, size) > room:
		size -= 1
	return size


static func _crew(on: CanvasItem, game: Node, me: Player, crew: int, at: Vector2) -> void:
	var mine := crew == me.crew
	var color := Look.side(mine)
	on.draw_rect(Rect2(at, Vector2(WIDE, HEAD - 2)), Look.PANEL)
	on.draw_rect(Rect2(at, Vector2(WIDE, 8)), color)
	Look.crew_mark(on, mine, at + Vector2(38, 37), 30)
	Look.caps(on, at + Vector2(66, 47), "Your crew" if mine else "Them", 28, color, -1)
	Look.caps(on, at + Vector2(792, 45), "Kills", 20, Look.DIM, 0)
	Look.caps(on, at + Vector2(890, 45), "Down", 20, Look.DIM, 0)
	var ids: Array = game.roster.keys().filter(func(id: int) -> bool: return game.roster[id].crew == crew)
	ids.sort_custom(func(a: int, b: int) -> bool: return game.roster[a].kills > game.roster[b].kills)
	var y := at.y + HEAD
	for id: int in ids.slice(0, 5):
		var r: Dictionary = game.roster[id]
		var you := id == me.id
		var ink := Look.TEAL if you else Look.BONE
		on.draw_rect(Rect2(at.x, y, WIDE, ROW - 2), Look.BONE if you else Color(Look.LIFT, 0.94))
		var hero := Heroes.hero(game.picks.hero_of(id))
		if hero:
			Faces.draw(on, hero, Rect2(at.x + 20, y + 6, 52, 64))
		var name: String = "You" if you else r.name
		Look.plain(on, Vector2(at.x + 96, y + 45), name, _fit(name, 30, 256), ink)
		if hero:
			Look.icon(on, "role-" + hero.role, Vector2(at.x + 372, y + 35), 20, ink if you else Look.DIM)
			# your own crew's have their scrap under the hero's name
			var scrap: int = game.shop.of(id)[0] if game.shop.of(id) else -1
			Look.plain(on, Vector2(at.x + 392, y + (33 if scrap >= 0 else 43)), hero.title, 24, ink if you else Color("c3ccc5"))
			if scrap >= 0:
				Look.icon(on, "scrap", Vector2(at.x + 402, y + 52), 18, Color(ink, 0.8))
				Look.plain(on, Vector2(at.x + 415, y + 59), str(scrap), 20, ink, -1, "black")
		Look.plain(on, Vector2(at.x + 792, y + 46), str(r.kills), 32, ink, 0, "black")
		Look.plain(on, Vector2(at.x + 890, y + 46), str(r.deaths), 32, ink, 0, "black")
		var owned: Array = game.shop.of(id)
		if owned:
			Worn.row(on, Vector2(at.x + 512, y + 14), owned[1], 36, 6, ink, Color(ink, 0.13))
		y += ROW
