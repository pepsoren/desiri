extends RefCounted
## The numbers of everyone in the match just ended, your crew over them: see main/flow.gd, rows(). The best of
## each column stands on its own block, in whichever crew it is.

const Look := preload("res://ui/look.gd")
const Faces := preload("res://ui/faces.gd")
const Heroes := preload("res://main/heroes_link.gd")
const Worn := preload("res://ui/worn.gd")
const Player := preload("res://player/player.gd")

const LEFT := 80.0
const WIDE := 1760.0
const TOPS := [168.0, 554.0]
const HEAD := 50.0
const ROW := 62.0
const ITEMS := 398.0 # where the items begin
## Key, heading, the right end of its numbers.
const COLUMNS := [["kills", "Kills", 708.0], ["deaths", "Deaths", 814.0], ["assists", "Assists", 926.0], ["damage", "Damage", 1084.0],
		["taken", "Taken", 1244.0], ["healed", "Healing", 1404.0], ["shielded", "Shielded", 1574.0], ["cart", "At cart", 1736.0]]


## `age`: seconds it has been up; the rows come in one after the other.
static func draw(on: CanvasItem, rows: Array, me: Player, age: float) -> void:
	var best := {}
	for column: Array in COLUMNS:
		for row: Dictionary in rows:
			if column[0] != "deaths":
				best[column[0]] = maxi(best.get(column[0], 1), row[column[0]])
	for theirs in 2:
		var crew := me.crew if theirs == 0 else 1 - me.crew
		var of_crew: Array = rows.filter(func(r: Dictionary) -> bool: return r.crew == crew)
		of_crew.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return a.kills > b.kills or a.kills == b.kills and (a.damage > b.damage or a.damage == b.damage and a.id > b.id))
		_crew(on, of_crew, me, theirs == 0, TOPS[theirs], best, age - theirs * 0.15)


static func _crew(on: CanvasItem, rows: Array, me: Player, mine: bool, top: float, best: Dictionary, age: float) -> void:
	var color := Look.side(mine)
	on.draw_rect(Rect2(LEFT, top, WIDE, 7), color)
	Look.crew_mark(on, mine, Vector2(LEFT + 36, top + 30), 24)
	Look.caps(on, Vector2(LEFT + 60, top + 38), "Your crew" if mine else "Them", 22, color, -1)
	for column: Array in COLUMNS:
		Look.caps(on, Vector2(LEFT + column[2], top + 37), column[1], 17, Look.DIM, 1)
	for i in mini(rows.size(), 5):
		var seen := clampf(age * 6.0 - i * 0.5, 0.0, 1.0)
		if seen > 0.0:
			_row(on, rows[i], rows[i].id == me.id, Vector2(LEFT + 24.0 * (1.0 - seen), top + HEAD + i * ROW), best, seen)


static func _row(on: CanvasItem, row: Dictionary, you: bool, at: Vector2, best: Dictionary, seen: float) -> void:
	var ink := Color(Look.TEAL if you else Look.BONE, seen)
	var ground := Color(Look.BONE if you else Look.LIFT, seen)
	on.draw_rect(Rect2(at, Vector2(WIDE, ROW - 2)), ground)
	var hero := Heroes.hero(Heroes.find(row.hero))
	if hero:
		Faces.draw(on, hero, Rect2(at.x + 18, at.y + 4, 46, 54), Color(1, 1, 1, seen))
	var name: String = "You" if you else row.name
	var title: String = hero.get("title", "") if hero else ""
	var room := ITEMS - 82.0 - 30.0 - Look.width(title, 20)
	var size := 28
	while size > 15 and Look.width(name, size) > room:
		size -= 1
	Look.plain(on, at + Vector2(82, 40), name, size, ink)
	Look.plain(on, at + Vector2(82 + Look.width(name, size) + 14, 40), title, 20, Color(ink, 0.62 * seen))
	Worn.row(on, at + Vector2(ITEMS, 10), row.items, 34, 5, ink, Color(ink, 0.13 * seen), false)
	for column: Array in COLUMNS:
		var value: int = row[column[0]]
		var words := _words(column[0], value)
		var end := Vector2(at.x + column[2], at.y + 41)
		var top: bool = value > 0 and value == best.get(column[0], -1)
		if top:
			var wide := Look.width(words, 28, "black")
			on.draw_rect(Rect2(end.x - wide - 11, at.y + 9, wide + 22, 42), ink)
		Look.plain(on, end, words, 28, ground if top else Color(ink, (0.3 if words == "-" else 1.0) * seen), 1, "black")


## Seconds as minutes, thousands apart, and a dash for nothing at all.
static func _words(key: String, value: int) -> String:
	if key == "cart":
		return "%d:%02d" % [value / 60, value % 60]
	if value == 0 and key in ["damage", "taken", "healed", "shielded"]:
		return "-"
	return "%d %03d" % [value / 1000, value % 1000] if value >= 1000 else str(value)
