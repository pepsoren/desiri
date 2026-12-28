extends Control
## Behind the shut doors, top right: who you are, how your crew wants to go home, and the keys that
## change either.

const Look := preload("res://ui/look.gd")
const Binds := preload("res://player/binds.gd")
const Faces := preload("res://ui/faces.gd")
const Heroes := preload("res://main/heroes_link.gd")
const Player := preload("res://player/player.gd")

const WIDE := 396.0
const TALL := 196.0 ## Whatever goes under this mark starts below it.

var game: Node
var hud: Control ## For the player's HUD size.


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _process(_dt: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	var me: Player = Session.local
	var state: Dictionary = game.state
	if not me or state.is_empty() or state.phase != RoundRules.Phase.VOTE:
		return
	var by: float = hud.settings.hud_size # it grows and shrinks with the rest of the HUD, from its corner
	draw_set_transform(Vector2(size.x * (1.0 - by), 0.0), 0.0, Vector2(by, by))
	var at := Vector2(size.x - WIDE - 32, 28)
	draw_rect(Rect2(at + Vector2(0, 5), Vector2(WIDE, TALL)), Color(0, 0, 0, 0.3))
	draw_rect(Rect2(at, Vector2(WIDE, TALL)), Look.PANEL)
	draw_rect(Rect2(at, Vector2(WIDE, 6)), Look.BLUE)
	var hero := Heroes.hero(game.picks.hero_of(me.id))
	var face := Rect2(at + Vector2(20, 22), Vector2(70, 94))
	if hero:
		draw_colored_polygon(Look.arch(face, 3), Look.BLUE)
		Faces.draw(self, hero, face)
		var called := Look.fit(hero.title, 22, 100.0, "black", 16)
		Look.plain(self, Vector2(face.get_center().x, face.end.y + 25), called[0], called[1], Look.BONE, 0, "black")
	if state.round == 1:
		_key(Vector2(face.get_center().x, at.y + 150), Binds.label("choose"), true)
	var votes: Dictionary = state.my_votes
	var mine: int = votes.get(me.id, -1)
	var people: bool = game.roster.values().any(func(r: Dictionary) -> bool: return not r.bot and r.crew == me.crew)
	for i in MapData.route_count():
		var y := at.y + 24 + i * 56
		var row := Rect2(at.x + 116, y, WIDE - 128, 48)
		var on := i == mine
		draw_rect(row, Look.BLUE if on else Look.LIFT)
		var ink := Look.TEAL if on else Look.BONE
		var cap := _key(Vector2(row.position.x + 6, y + 6), Binds.label("vote_%d" % (i + 1)))
		Look.plain(self, Vector2(cap.end.x + 12, y + 34), MapData.route_names()[i].to_upper(), 26, ink, -1, "black", 2)
		var voters: Array = votes.keys().filter(func(id: int) -> bool:
			return votes[id] == i and not (game.roster.get(id, {}).get("bot", false) and people))
		for n in mini(voters.size(), 5):
			var mark := Rect2(row.end.x - 24 - n * 17, y + 12, 12, 24)
			draw_colored_polygon(Look.arch(mark), Look.BONE if voters[n] == me.id else (Look.TEAL if on else Look.BLUE))


## A key cap as wide as its name needs, its left edge at `at`, or centred there.
func _key(at: Vector2, name: String, centred := false) -> Rect2:
	var wide := maxf(36.0, Look.width(name, 24, "black") + 12)
	var box := Rect2(at - Vector2(wide / 2.0 if centred else 0.0, 0), Vector2(wide, 36))
	draw_rect(box, Color(Look.BONE, 0.85))
	Look.plain(self, Vector2(box.get_center().x, box.end.y - 10), name, 24, Look.TEAL, 0, "black")
	return box
