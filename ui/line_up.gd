extends Control
## Who plays whom, while everybody is waited for: your crew's five doors above, theirs below, each with the hero
## standing in it as that player wears them, and how far that player's machine is. It lies on the page of
## ui/loading.gd, which steps it. The figures are photographed here, a little each frame, and then only drawn.

const Look := preload("res://ui/look.gd")
const Shape := preload("res://ui/shape.gd")
const Heroes := preload("res://main/heroes_link.gd")
const Skins := preload("res://main/skins.gd")
const FigureStage := preload("res://ui/figure_stage.gd")

const SEAT := Vector2(300, 420)
const STEP := 340.0 # from one seat to the next
const ROWS: Array[float] = [44.0, 592.0] # yours, theirs
const DOOR := Rect2(10, 60, 280, 290)
const CUT := Rect2(-80, -112, 460, 456) # where a figure may show, round its seat: out over the door, not below it
const SHOT := Vector2i(800, 960)
const MINE := Color("12303a")
const ROLE := Color("c6cdc4")
## Seen closer than the rest: how much of their height the door takes, and where a tall thing is left to stick out.
const NEAR := {"koshen": 0.8, "sella": 0.72}
const OVER := {"bali": 0.125, "azza": 0.15, "anka": 0.14}
const SETTLE := 40 # turns of the body until it stands as it does
const COMING := 0.35 # seconds a figure takes to come in

var game: Node
var own := 0.0 ## How far this machine is, 0 to 1.

var _seats: Array = [] # {id, name, hero, skins, foe, at}
var _made := {} # [hero, outfit, weapon, foe] -> {texture, used, since}
var _stage: SubViewport
var _building: Array = [] # the key being photographed
var _mate: Array = [] # [who, body] of it
var _turn := 0


func _init() -> void:
	size = Vector2(1920, 1080)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


## Every frame it is up.
func step() -> void:
	_seat()
	if DisplayServer.get_name() != "headless":
		_photograph()
	queue_redraw()


## Away, and the pictures with it.
func drop() -> void:
	_seats = []
	_made = {}
	_building = []
	_mate = []
	if _stage:
		_stage.queue_free()
		_stage = null


## How many there are to be photographed, and how many of them are.
func wanted() -> int:
	return _seats.size()


func taken() -> int:
	return _seats.filter(func(seat: Dictionary) -> bool: return _made.has(_key(seat))).size()


## How full the bar over the whole screen is: everybody's waiting taken together.
func all_far() -> float:
	if _seats.is_empty():
		return own
	return _seats.reduce(func(sum: float, seat: Dictionary) -> float: return sum + _far(seat.id), 0.0) / _seats.size()


func _far(id: int) -> float:
	if Session.local and id == Session.local.id:
		return own
	return game.state.get("far", {}).get(id, 0) / 100.0


## Who there is, yours first and you at the left.
func _seat() -> void:
	var me: Node = Session.local
	if not me:
		return
	var seats := []
	for foe in [false, true]:
		var ids: Array = game.roster.keys().filter(func(id: int) -> bool: return (game.roster[id].crew != me.crew) == foe)
		if not foe and me.id in ids:
			ids.erase(me.id)
			ids.push_front(me.id)
		ids.resize(mini(ids.size(), Tuning.TEAM_SIZE))
		for i in ids.size():
			var id: int = ids[i]
			var index: int = game.picks.hero_of(id)
			if index < 0 and Session.players.has(id):
				index = Session.players[id].hero.index
			var hero: Dictionary = Heroes.hero(index)
			if hero.is_empty():
				continue
			seats.append({"id": id, "name": "You" if id == me.id else game.roster[id].name, "hero": hero,
					"skins": [game.picks.skin_of(id, Skins.OUTFIT), game.picks.skin_of(id, Skins.WEAPON)], "foe": foe,
					"at": Vector2(960.0 - ids.size() * STEP / 2.0 + i * STEP + (STEP - SEAT.x) / 2.0, ROWS[int(foe)])})
	_seats = seats


func _key(seat: Dictionary) -> Array:
	return [seat.hero.key, seat.skins[0], seat.skins[1], seat.foe]


## One figure at a time: put up, left to stand, drawn, taken as a picture.
func _photograph() -> void:
	if _building.is_empty():
		for seat: Dictionary in _seats:
			if not _made.has(_key(seat)):
				_building = _key(seat)
				_turn = 0
				break
		if _building.is_empty():
			return
	if not _stage:
		_stage = FigureStage.stage(SHOT, 26.0, Vector3(0, 1.12, 5.6), Viewport.MSAA_4X)
		_stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(_stage)
	_turn += 1
	if _turn == 1:
		var rim: Color = Look.foe if _building[3] else (load("res://desiri_look/look.gd") as GDScript).FRIEND
		_mate = FigureStage.figure(_building[0], {Skins.OUTFIT: _building[1], Skins.WEAPON: _building[2]}, rim, _stage)
		if _mate.is_empty():
			_made[_building] = {}
			_building = []
			return
		_mate[0].view.rotation.y = PI + 0.38
	elif _turn == 3: # the ground under the feet is there by now
		for i in SETTLE:
			_mate[1].show_act(-1, 0, 0.0, 1.0 / 60.0)
		_stage.render_target_update_mode = SubViewport.UPDATE_ONCE
	elif _turn == 4:
		var image := _stage.get_texture().get_image()
		var used := image.get_used_rect()
		var picture := {}
		if used.has_area():
			image = image.get_region(used)
			image.generate_mipmaps()
			picture = {"texture": ImageTexture.create_from_image(image), "used": Rect2(used), "since": Time.get_ticks_msec()}
		_made[_building] = picture
		_mate[0].queue_free()
		_mate = []
		_building = []
		_photograph() # the next is put up in the same frame


func _draw() -> void:
	for seat: Dictionary in _seats:
		_draw_seat(seat)
	var name_of: String = MapData.TITLES.get(MapData.key, "")
	Shape.wall(self, Vector2(960, 540), name_of, 62, Color(Look.TEAL, 0.6), 0)
	Shape.wall(self, Vector2(960, 537), name_of, 62, Look.BONE, 0)


func _draw_seat(seat: Dictionary) -> void:
	var colour: Color = Look.foe if seat.foe else Look.BLUE
	var door := Rect2(seat.at + DOOR.position, DOOR.size)
	draw_colored_polygon(Look.arch(door), Look.foe.darkened(0.72) if seat.foe else MINE)
	var far := clampf(_far(seat.id), 0.0, 1.0)
	draw_rect(Rect2(door.position.x, door.end.y - 6.0, door.size.x * far, 6.0), colour)
	_draw_figure(seat)
	var middle: float = seat.at.x + SEAT.x / 2.0
	var called := Shape.cut(seat.name, 27, 280.0, 900)
	var mine: bool = Session.local and seat.id == Session.local.id
	if mine:
		var pill := Rect2(seat.at.x + 60, seat.at.y + 361, 180, 31)
		pill = pill.grow_individual(maxf(0.0, (Shape.text_width(called, 27, 900) + 30 - pill.size.x) / 2.0), 0,
				maxf(0.0, (Shape.text_width(called, 27, 900) + 30 - pill.size.x) / 2.0), 0)
		Shape.block(self, pill, Look.BONE, [0, 16, 16, 0])
		Shape.text(self, Vector2(middle, seat.at.y + 386), called, 27, Look.TEAL, 900, 0)
	else:
		Shape.text(self, Vector2(middle, seat.at.y + 388), called, 27, Color(Look.TEAL, 0.8), 900, 0)
		Shape.text(self, Vector2(middle, seat.at.y + 386), called, 27, Look.BONE, 900, 0)
	var title: String = seat.hero.title
	var wide := 18.0 + 9.0 + Shape.text_width(title, 19)
	var from := roundf(middle - wide / 2.0)
	Look.icon(self, "role-" + seat.hero.role, Vector2(from + 9, seat.at.y + 406), 18, ROLE)
	Shape.text(self, Vector2(from + 27, seat.at.y + 414), title, 19, Color(Look.TEAL, 0.8))
	Shape.text(self, Vector2(from + 27, seat.at.y + 413), title, 19, ROLE)


## Standing in the door, their head over its top.
func _draw_figure(seat: Dictionary) -> void:
	var picture: Dictionary = _made.get(_key(seat), {})
	if picture.is_empty():
		return
	var key: String = seat.hero.key
	var used: Rect2 = picture.used
	var above: float = used.size.y * OVER.get(key, 0.0)
	var s := minf(344.0 / ((used.size.y - above) * NEAR.get(key, 0.6)), 380.0 / used.size.x)
	var come := ease(clampf((Time.get_ticks_msec() - picture.since) / (COMING * 1000.0), 0.0, 1.0), 0.4)
	var left := 160.0 - 400.0 * s - (used.position.x + used.size.x / 2.0 - 400.0) * s * 0.6
	var top := 26.0 - (used.position.y + above) * s
	var at: Vector2 = seat.at + Vector2(-10, -20) + Vector2(left, top) + used.position * s
	at.y = maxf(at.y, 8.0) # a hammer or a staff in the upper row would leave the screen
	var whole := Rect2(at + Vector2(0, (1.0 - come) * 24.0), used.size * s)
	var cut := Rect2(seat.at + CUT.position, CUT.size).intersection(whole)
	if cut.has_area():
		draw_texture_rect_region(picture.texture, cut, Rect2((cut.position - whole.position) / s, cut.size / s), Color(1, 1, 1, come))
