extends Control
## The way home, chosen: your half of the real map with its three routes, who on your crew wants which,
## and nothing else. A terrain map is its picture, on your side of the page, with the plates beside it. Mouse on a path or its plate, or the keys on the plates.

signal route_chosen(route: int)
signal cards_wanted ## Your own picture, in the first vote: the way to your cards.

const Look := preload("res://ui/look.gd")
const Binds := preload("res://player/binds.gd")
const PadMenu := preload("res://ui/pad_menu.gd")
const Faces := preload("res://ui/faces.gd")
const Heroes := preload("res://main/heroes_link.gd")
const Player := preload("res://player/player.gd")

const SCALE := 14.0 # pixels to a metre
const AREA := Rect2(302, 143, 1316, 728) # where the half lands on the 1920x1080 page
const PLATE := Vector2(404, 172)
# world x (crew 0's half, the other is turned) and z of each plate's middle
const PLATE_AT := [Vector2(-39, -20), Vector2(-39, 0), Vector2(-39, 20)]
const NEAR := 34.0 # how close to a path the pointer counts as on it
const WATER := Color("17444f")

var game: Node
var buttons: Array[Button] = [] ## One per route, over its plate.
var hero_button: Button

var _page := Control.new() # 1920x1080, centred
var _crew := 0
var _solids: Array = [] # [polygon, colour] for this crew's half
var _made := [] # [crew, MapData.edition]
var _picture: Texture2D # of a terrain map
var _hover := -1


func _ready() -> void:
	theme = Look.theme()
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_page.size = Vector2(1920, 1080)
	_page.draw.connect(_draw_page)
	_page.gui_input.connect(_on_page_input)
	add_child(_page)
	for i in PLATE_AT.size():
		var b := _clear_button()
		b.size = PLATE
		b.pressed.connect(func() -> void: route_chosen.emit(i))
		buttons.append(b)
	hero_button = _clear_button()
	hero_button.position = Vector2(72, 912)
	hero_button.size = Vector2(172, 140)
	hero_button.pressed.connect(func() -> void: cards_wanted.emit())


func _clear_button() -> Button:
	var b := Button.new()
	b.flat = true
	b.focus_mode = FOCUS_NONE
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_page.add_child(b)
	return b


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_page.position = ((size - _page.size) / 2.0).floor()
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Look.TEAL)
	draw_rect(Rect2(0, _page.position.y + 130, size.x, 754), Look.WALL_TEAL)


## The world's x range of this crew's half: its base to just past the point.
func _range() -> Vector2:
	if MapData.terrain:
		var out: float = MapData.terrain.box.position.x + 4.0
		return Vector2(out, 12) if _crew == 0 else Vector2(-12, -out)
	return Vector2(-82, 12) if _crew == 0 else Vector2(-12, 82)


## World x, z to the page.
func at(x: float, z: float) -> Vector2:
	if MapData.terrain:
		return _shown().position + Vector2(x - _range().x, z - MapData.terrain.box.position.y) * _scale()
	return AREA.position + Vector2((x - _range().x) * SCALE, (z + 26.0) * SCALE)


## Pixels to a metre of a terrain map: as tall as the space is.
func _scale() -> float:
	return AREA.size.y / MapData.terrain.box.size.y


## Where a terrain map's half is on the page.
func _shown() -> Rect2:
	var wide := (_range().y - _range().x) * _scale()
	return Rect2(AREA.position + Vector2(90.0 if _crew == 0 else AREA.size.x - wide - 90.0, 0), Vector2(wide, AREA.size.y))


func path_points(route: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in MapData.route_path(_crew, route):
		out.append(at(p.x, p.z))
	return out


func plate(route: int) -> Rect2:
	if MapData.terrain:
		var path := MapData.route_path(_crew, route)
		var shown := _shown()
		var x_at := shown.end.x + 70.0 if _crew == 0 else shown.position.x - 70.0 - PLATE.x
		var above := path[path.size() / 2].z < MapData.route_path(_crew, 1 - route)[MapData.route_path(_crew, 1 - route).size() / 2].z
		return Rect2(Vector2(x_at, AREA.get_center().y + (-PLATE.y - 40.0 if above else 40.0)), PLATE)
	var spot: Vector2 = PLATE_AT[route]
	var x: float = spot.x if _crew == 0 else -spot.x
	var z: float = spot.y # the arcade and canal stay north and south for both crews
	return Rect2(at(x, z) - PLATE / 2.0, PLATE)


func _build() -> void:
	_made = [_crew, MapData.edition]
	_solids = []
	_picture = MapData.terrain.picture() if MapData.terrain else null
	if _picture:
		return
	var span := _range()
	var frame := PackedVector2Array([at(span.x, -26), at(span.y, -26), at(span.y, 26), at(span.x, 26)])
	var items := []
	for b in MapData.water_areas():
		items.append([b, WATER])
	for item in MapData.solid_items():
		var color: Variant = {"wall": Color("3d666e"), "block": Color("274950"), "cover": Color("456a70"),
				"raised": Color("35585f"), "pillar": Color("456a70"), "inner": Color("2a4c53")}.get(item.kind)
		if color != null:
			items.append([item.box, color])
	for r in MapData.ramps():
		items.append([r.box, Color("41636a")])
	for item: Array in items:
		var box: AABB = item[0]
		var from := at(box.position.x, box.position.z)
		var to := at(box.end.x, box.end.z)
		var rect := PackedVector2Array([from, Vector2(to.x, from.y), to, Vector2(from.x, to.y)])
		for piece in Geometry2D.intersect_polygons(frame, rect):
			if piece.size() > 2 and not Geometry2D.triangulate_polygon(piece).is_empty():
				_solids.append([piece, item[1]])


func _process(_dt: float) -> void:
	var me: Player = Session.local
	if not visible or not me or game.state.is_empty():
		return
	_crew = me.crew
	if _made != [_crew, MapData.edition]:
		_build()
		for i in buttons.size():
			buttons[i].visible = i < MapData.route_count()
			if buttons[i].visible:
				buttons[i].position = plate(i).position
	var mouse := _page.get_local_mouse_position()
	_hover = -1
	if Binds.on_pad:
		_hover = buttons.find(PadMenu.picked)
	else:
		for i in MapData.route_count():
			if plate(i).has_point(mouse):
				_hover = i
		if _hover < 0:
			_hover = route_near(mouse)
	queue_redraw()
	_page.queue_redraw()


## The route whose path runs nearest `spot` on the page, -1 if none is close. Where they share a stretch,
## none.
func route_near(spot: Vector2) -> int:
	var best := -1
	var nearest := NEAR
	var second := INF
	for i in MapData.route_count():
		var path := path_points(i)
		var far := INF
		for n in path.size() - 1:
			far = minf(far, Geometry2D.get_closest_point_to_segment(spot, path[n], path[n + 1]).distance_to(spot))
		if far < nearest - 0.5:
			second = nearest
			nearest = far
			best = i
		else:
			second = minf(second, far)
	return best if second - nearest > 1.0 else -1


func _on_page_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var route := route_near(e.position)
		if route >= 0:
			route_chosen.emit(route)


func _draw_page() -> void:
	var me: Player = Session.local
	var state: Dictionary = game.state
	if not me or state.is_empty() or _made.is_empty():
		return
	var mine: int = state.my_votes.get(me.id, -1)
	Look.wall(_page, Vector2(80, 46), "way home", 52)
	Look.plain(_page, Vector2(960, 102), str(ceili(state.time_left)), 96, Look.BONE, 0, "black")
	var span := _range()
	if _picture:
		var box := MapData.terrain.box
		var part := Rect2((span.x - box.position.x) / box.size.x, 0, (span.y - span.x) / box.size.x, 1)
		var whole := _picture.get_size()
		_page.draw_texture_rect_region(_picture, _shown(), Rect2(part.position * whole, part.size * whole), Color(0.62, 0.72, 0.76))
	else:
		_page.draw_rect(Rect2(at(span.x, -26), Vector2(AREA.size.x, AREA.size.y)), Color("0e272e"))
	for s: Array in _solids:
		_page.draw_colored_polygon(s[0], s[1])
	_draw_ground()
	var order := range(MapData.route_count())
	order.sort_custom(func(a: int, b: int) -> bool: return _weight(a, mine) < _weight(b, mine))
	for i: int in order:
		_draw_path(i, mine)
	_draw_ends()
	for i: int in order:
		_draw_plate(me, state, i, mine)
	_draw_hero(me)


func _weight(route: int, mine: int) -> int:
	return 2 if route == mine else 1 if route == _hover else 0


func _draw_ground() -> void:
	var half := MapData.POINT_HALF
	if _picture:
		_page.draw_arc(at(0, 0), half * _scale(), 0.0, TAU, 40, Color("54787c"), 3.0, true)
		return
	var from := at(-half, -half)
	var to := at(half, half)
	_page.draw_rect(Rect2(from, to - from), Color("54787c"), false, 3.0)


func _draw_path(route: int, mine: int) -> void:
	var path := path_points(route)
	var on := route == mine
	var hot := route == _hover
	var color := Look.BLUE if on else (Look.BONE if hot else Color("7fa0a3"))
	var wide := 22.0 if on else (16.0 if hot else 11.0)
	_page.draw_polyline(path, Color(Look.TEAL, 0.85), wide + 8.0, true)
	_page.draw_polyline(path, color, wide, true)
	for p in path:
		_page.draw_circle(p, wide / 2.0, color)
	# chevrons going home
	var run := 40.0
	for n in path.size() - 1:
		var from := path[n]
		var step := path[n + 1] - from
		var length := step.length()
		var dir := step / maxf(length, 0.01)
		while run < length:
			var c := from + dir * run
			var side := Vector2(-dir.y, dir.x)
			_page.draw_polyline(PackedVector2Array([c - dir * 6 + side * 7, c + dir * 4, c - dir * 6 - side * 7]), Look.TEAL, 4.0, true)
			run += 74.0
		run -= length


## The cart waiting on the point, and your door at the far end.
func _draw_ends() -> void:
	var path := MapData.route_path(_crew, 1)
	var home: Vector3 = MapData.terrain.base_middle[_crew] if MapData.terrain else path[path.size() - 1]
	var at_home := at(home.x, home.z)
	var door := Rect2(at_home - Vector2(34, 46), Vector2(68, 92))
	_page.draw_colored_polygon(Look.arch(door, 5), Look.TEAL)
	_page.draw_colored_polygon(Look.arch(door), Look.BLUE)
	Look.icon(_page, "crew", at_home + Vector2(0, 6), 44, Look.TEAL)
	Look.cart_chip(_page, at(0, 0), 92)


func _draw_plate(me: Player, state: Dictionary, route: int, mine: int) -> void:
	var box := plate(route)
	var on := route == mine
	var hot := route == _hover
	var ground := Look.BLUE if on else (Look.FILL if hot else Look.LIFT)
	_page.draw_rect(Rect2(box.position + Vector2(0, 8), box.size), Color(0, 0, 0, 0.35))
	_page.draw_rect(box, ground)
	_page.draw_rect(box, Look.BONE if on else Color(Look.BONE, 0.35), false, 4.0 if on else 2.0)
	var ink := Look.TEAL if on else Look.BONE
	var key := Binds.label("vote_%d" % (route + 1))
	var cap := Rect2(box.position + Vector2(14, 14), Vector2(maxf(50.0, Look.width(key, 34, "black") + 16), 50))
	_page.draw_rect(cap, Look.TEAL if on else Look.BONE)
	Look.plain(_page, Vector2(cap.get_center().x, cap.end.y - 13), key, 34,
			Look.BONE if on else Look.TEAL, 0, "black")
	Look.wall(_page, Vector2(cap.end.x + 16, box.position.y + 16), MapData.route_names()[route].to_upper(), 38, ink)
	# who wants it
	var votes: Dictionary = state.my_votes
	var people: bool = game.roster.values().any(func(r: Dictionary) -> bool: return not r.bot and r.crew == me.crew)
	var voters: Array = votes.keys().filter(func(id: int) -> bool:
		return votes[id] == route and not (game.roster.get(id, {}).get("bot", false) and people))
	voters.sort_custom(func(a: int, b: int) -> bool: return int(a != me.id) < int(b != me.id))
	for n in mini(voters.size(), 5):
		var face := Rect2(box.position.x + 14 + n * 77, box.position.y + 74, 68, 70)
		var hero := Heroes.hero(game.picks.hero_of(voters[n]))
		_page.draw_colored_polygon(Look.arch(face, 3), Look.BONE if voters[n] == me.id else Look.TEAL)
		if hero:
			Faces.draw(_page, hero, face)
		else:
			_page.draw_colored_polygon(Look.arch(face), Look.WALL_TEAL)
		var who: String = "You" if voters[n] == me.id else game.roster.get(voters[n], {}).get("name", "")
		while who.length() > 1 and Look.width(who, 17, "black") > 74:
			who = who.left(-1)
		Look.plain(_page, Vector2(face.get_center().x, box.end.y - 8), who, 17, ink, 0, "black")


## Your hero, at the foot: in the first vote, click for your cards.
func _draw_hero(me: Player) -> void:
	var index: int = game.picks.hero_of(me.id)
	var hero := Heroes.hero(index)
	if not hero:
		return
	var face := Rect2(hero_button.position + Vector2(8, 0), Vector2(86, 118))
	var first: bool = game.state.round == 1
	hero_button.disabled = not first
	var hot := first and PadMenu.lit(hero_button)
	_page.draw_colored_polygon(Look.arch(face, 5), Look.BONE if hot else Look.BLUE)
	Faces.draw(_page, hero, face)
	Look.wall(_page, Vector2(face.end.x + 18, face.position.y + 26), hero.title, 30, Look.BONE, -1, true)
	if not first:
		return
	var key := Binds.label("choose")
	var cap := Rect2(face.end.x + 18, face.position.y + 72, maxf(40.0, Look.width(key, 26, "black") + 16), 40)
	_page.draw_rect(cap, Look.BONE if hot else Color(Look.BONE, 0.75))
	Look.plain(_page, Vector2(cap.get_center().x, cap.end.y - 11), key, 26, Look.TEAL, 0, "black")
