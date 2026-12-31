extends Control
## The real map, north up. Shows your crew, the cart and the way it goes. Of enemies only where one was pinged.

const Look := preload("res://ui/look.gd")
const Player := preload("res://player/player.gd")
const Pings := preload("res://main/pings.gd")
const PingMarks := preload("res://ui/ping_marks.gd")
const AREA := Rect2(-84, -28, 168, 56) # metres: x, z
# the stepped plate, in 400x140 units
const PLATE := [Vector2(42, 8), Vector2(358, 8), Vector2(358, 34), Vector2(392, 34), Vector2(392, 106), Vector2(358, 106),
		Vector2(358, 132), Vector2(42, 132), Vector2(42, 106), Vector2(8, 106), Vector2(8, 34), Vector2(42, 34)]
const INNER := Rect2(17, 9, 366, 122) # where AREA lands
const SIZE := Vector2(420, 147)
const TERRAIN_SIZE := Vector2(336, 209) # a terrain map is less long, and a picture
const SEEN := 0.92 # how solid the ground is; what moves on it is fully drawn

var game: Node

var _shapes: Array = [] # [polygon in this control's units, colour]
var _made_for := -1 # MapData.edition
var _picture: Texture2D
var _ground: Control # the map itself, drawn once; only what moves is drawn again
var _left := 0.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_ground = Control.new()
	_ground.mouse_filter = MOUSE_FILTER_IGNORE
	_ground.show_behind_parent = true
	_ground.modulate.a = SEEN
	_ground.hide()
	add_child(_ground)
	_ground.draw.connect(_draw_ground)


func _k() -> float:
	return size.x / 400.0


func _plate() -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Vector2 in PLATE:
		out.append(p * _k())
	return out


func _build() -> void:
	_made_for = MapData.edition
	_shapes = []
	_picture = null
	size = TERRAIN_SIZE if MapData.terrain else SIZE
	if MapData.terrain:
		_picture = MapData.terrain.plain_picture()
		return
	var items := []
	for b in MapData.water_areas():
		items.append([b, Color("184049")])
	for item in MapData.solid_items():
		var color: Variant = {"wall": Color("5b8790"), "block": Color("3f656d"), "cover": Color("4c757d"),
				"raised": Color("2c4d54"), "pillar": Color("4c757d"), "inner": Color("3f656d")}.get(item.kind)
		if color != null:
			items.append([item.box, color])
	for r in MapData.ramps():
		items.append([r.box, Color("2c4d54")])
	var plate := _plate()
	for item: Array in items:
		var b: AABB = item[0]
		var from := _at(b.position)
		var to := _at(b.end)
		var rect := PackedVector2Array([from, Vector2(to.x, from.y), to, Vector2(from.x, to.y)])
		for piece in Geometry2D.intersect_polygons(plate, rect):
			if piece.size() > 2 and not Geometry2D.triangulate_polygon(piece).is_empty():
				_shapes.append([piece, item[1]])


func _at(world: Vector3) -> Vector2:
	if MapData.terrain:
		return (Vector2(world.x, world.z) - MapData.terrain.box.position) / MapData.terrain.box.size * size
	return (INNER.position + (Vector2(world.x, world.z) - AREA.position) / AREA.size * INNER.size) * _k()


func _process(dt: float) -> void:
	_left -= dt
	if _left <= 0.0 and is_visible_in_tree():
		_left = 1.0 / 30.0
		queue_redraw()


func _draw_ground() -> void:
	if _picture:
		_ground.draw_texture_rect(_picture, Rect2(Vector2(0, 3), size), false, Color(0, 0, 0, 0.35))
		_ground.draw_texture_rect(_picture, Rect2(Vector2.ZERO, size), false)
		return
	var shadow := _plate()
	for i in shadow.size():
		shadow[i] += Vector2(0, 5)
	_ground.draw_colored_polygon(shadow, Color(0, 0, 0, 0.3))
	_ground.draw_colored_polygon(_plate(), Look.PANEL)
	for s: Array in _shapes:
		_ground.draw_colored_polygon(s[0], s[1])


func _draw() -> void:
	var me: Player = Session.local
	var state: Dictionary = game.state if game else {}
	_ground.visible = me != null and not state.is_empty()
	if not _ground.visible:
		return
	if _made_for != MapData.edition:
		_build()
		_ground.queue_redraw()
	var k := _k()
	var holder: int = state.holder
	var side := -1.0 if me.crew == 0 else 1.0
	if holder >= 0:
		_line(MapData.route_path(holder, state.holder_route), Look.side(holder == me.crew), 7 * k)
		if state.tunnels_open: # where you will come back
			var route: int = state.my_route if state.path_crew == me.crew else state.enemy_route
			for room in MapData.rooms_for(route, state.progress * MapData.route_length(route)): # two: either, whichever is quieter
				for door in MapData.room_doors(state.path_crew, room):
					draw_circle(_at(door.box.get_center()), 3.5 * k, Look.BONE, true, -1.0, true)
	elif state.my_route >= 0:
		_line(MapData.route_path(me.crew, state.my_route), Color(Look.BLUE, 0.75), 6 * k)
	var home := Vector3(side * 74.0, 0, 0)
	if MapData.terrain:
		home = MapData.terrain.base_middle[me.crew]
	Look.icon(self, "crew", _at(home), 30 * k, Look.BLUE)
	Look.icon(self, "foe", _at(MapData.rotate_point(home)), 28 * k, Look.foe)
	var cart := _at(state.cart_pos)
	var r := 14.0 * k
	var diamond := PackedVector2Array([cart + Vector2(0, -r), cart + Vector2(r, 0), cart + Vector2(0, r), cart + Vector2(-r, 0)])
	draw_colored_polygon(diamond, Look.AMBER)
	Look.outline(self, diamond, Look.TEAL, 2.0 * k)
	for p: Player in Session.players.values():
		if p.crew == me.crew and p != me and p.alive:
			var at := _at(p.global_position)
			Look.icon(self, "crew", at, 15 * k, Look.TEAL)
			Look.icon(self, "crew", at, 12 * k, Look.BLUE)
	if me.alive:
		var at := _at(me.global_position)
		var f := Vector2(-sin(me.look.x), -cos(me.look.x))
		var right := Vector2(-f.y, f.x)
		var arrow := PackedVector2Array([at + f * 11 * k, at + (-f * 7 + right * 7) * k, at - f * 3 * k, at + (-f * 7 - right * 7) * k])
		draw_colored_polygon(arrow, Look.WHITE)
		Look.outline(self, arrow, Look.TEAL, 1.5 * k)
	for ping: Dictionary in game.pings.live.values():
		_ping(ping, k)


## A ping: a mint dot for a place, a warning sign for an enemy, an amber ring round the cart. Each rings out as it lands.
func _ping(ping: Dictionary, k: float) -> void:
	var at := _at(game.state.cart_pos if ping.kind == Pings.CART else ping.at)
	var color: Color = {Pings.PLACE: PingMarks.MINT, Pings.ENEMY: Look.foe, Pings.CART: Look.AMBER}[ping.kind]
	var land: float = ping.age / 0.5
	if land < 1.0:
		draw_circle(at, (8.0 + 26.0 * land) * k, Color(color, 1.0 - land), false, 2.5 * k, true)
	match ping.kind:
		Pings.PLACE:
			draw_circle(at, 8.0 * k, Look.TEAL, true, -1.0, true)
			draw_circle(at, 6.0 * k, color, true, -1.0, true)
		Pings.ENEMY:
			var sign := PackedVector2Array([at + Vector2(0, -10) * k, at + Vector2(10, 8) * k, at + Vector2(-10, 8) * k])
			draw_colored_polygon(sign, color)
			Look.outline(self, sign, Look.TEAL, 2.0 * k)
		Pings.CART:
			draw_circle(at, 20.0 * k, color, false, 3.0 * k, true)


func _line(path: PackedVector3Array, color: Color, wide: float) -> void:
	var points := PackedVector2Array()
	for p in path:
		points.append(_at(p))
	draw_polyline(points, color, wide, true)
