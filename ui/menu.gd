extends Control
## The first screen: the logo on the cracked wall, Play, Bots, Join, Settings, Quit and your name.

signal play_pressed ## Onto the shared server.
signal bots_pressed ## A match on this machine alone.
signal join_pressed
signal host_pressed
signal settings_pressed
signal quit_pressed
signal map_chosen(key: String) ## For a match on this machine.

const Look := preload("res://ui/look.gd")
const WallButton := preload("res://ui/wall_button.gd")
const Door := preload("res://net/door.gd")
const Version := preload("res://net/version.gd")

var name_field := LineEdit.new()
var address := LineEdit.new()
var message := Label.new()
var join_box: Control
var name_box: Control
var play_button: WallButton
var bots_button: WallButton
var join_button: WallButton
var host_button: WallButton
var door: Door ## What is known of the shared server.
var go_button: WallButton
var name_button := Button.new()
var map_lists: Array[OptionButton] = [] ## The same choice beside Bots.

var _shown_name := ""


func _ready() -> void:
	theme = Look.theme()
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	play_button = _wall("play", 74, "amber", Rect2(100, 380, 420, 148))
	play_button.pressed.connect(func() -> void: play_pressed.emit())
	bots_button = _wall("bots", 48, "word", Rect2(100, 590, 170, 66))
	bots_button.pressed.connect(func() -> void: bots_pressed.emit())
	host_button = _wall("host", 48, "word", Rect2(100, 662, 170, 66))
	host_button.pressed.connect(func() -> void:
		close_boxes()
		host_pressed.emit())
	join_button = _wall("join", 48, "word", Rect2(100, 734, 150, 66))
	join_button.pressed.connect(func() -> void: _open(join_box, address))
	var settings := _wall("settings", 48, "word", Rect2(100, 806, 290, 66))
	settings.pressed.connect(func() -> void:
		close_boxes()
		settings_pressed.emit())
	var quit := _wall("quit", 40, "word", Rect2(100, 878, 120, 60))
	quit.modulate.a = 0.6
	quit.pressed.connect(func() -> void: quit_pressed.emit())

	name_button.flat = true
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		name_button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	name_button.position = Vector2(96, 944)
	name_button.pressed.connect(func() -> void: _open(name_box, name_field))
	name_button.draw.connect(_draw_name)
	add_child(name_button)

	join_box = _popover(Vector2(560, 713), "Address", address, "join")
	address.max_length = 64
	go_button = join_box.get_node("Go")
	go_button.pressed.connect(func() -> void: join_pressed.emit())
	_map_list(self, Rect2(300, 602, 200, 46))
	address.text_submitted.connect(func(_t: String) -> void: join_pressed.emit())
	name_box = _popover(Vector2(400, 862), "Name", name_field, "done")
	name_field.max_length = 16
	name_box.get_node("Go").pressed.connect(close_boxes)
	name_field.text_submitted.connect(func(_t: String) -> void: close_boxes())

	message.position = Vector2(560, 420)
	message.add_theme_color_override("font_color", Look.AMBER)
	message.hide()
	add_child(message)
	visibility_changed.connect(close_boxes)
	if door:
		door.changed.connect(_heard)
		_heard()


## The shared server is there or not: under the big button, and in which one is the best to press.
func _heard() -> void:
	play_button.word = "update" if door.state == Door.State.OLD else "play"
	play_button.disabled = door.state in [Door.State.AWAY, Door.State.FULL] or door.state == Door.State.OLD and door.link == ""
	bots_button.hot = play_button.disabled
	queue_redraw()


func _draw_house() -> void:
	var words := ""
	var dot := Look.DIM
	match door.state:
		Door.State.OPEN:
			words = "%d playing" % door.people if door.people else "Online"
			dot = Look.BLUE
		Door.State.FULL:
			words = "Full"
		Door.State.AWAY:
			words = "Offline"
		Door.State.OLD:
			words = "New version" if door.link else "Old version"
	if words:
		draw_circle(Vector2(109, 560), 6, dot)
		Look.plain(self, Vector2(128, 569), words, 26, Look.BONE if dot == Look.BLUE else Look.DIM)


func _wall(word: String, tall: float, kind: String, at: Rect2) -> WallButton:
	var b := WallButton.new(word, tall, kind)
	b.position = at.position
	b.size = at.size
	add_child(b)
	return b


func _popover(at: Vector2, title: String, field: LineEdit, action: String) -> Control:
	var box := Control.new()
	box.position = at
	box.size = Vector2(520, 196)
	box.draw.connect(func() -> void:
		box.draw_rect(Rect2(Vector2(-6, 6), box.size + Vector2(12, 6)), Color(0, 0, 0, 0.25))
		box.draw_rect(Rect2(Vector2.ZERO, box.size), Look.LIFT)
		box.draw_colored_polygon(PackedVector2Array([Vector2(1, 36), Vector2(1, 72), Vector2(-30, 54)]), Look.LIFT)
		Look.caps(box, Vector2(32, 46), title, 22))
	field.position = Vector2(32, 62)
	field.size = Vector2(456, 56)
	box.add_child(field)
	var go := WallButton.new(action, 24, "bone")
	go.name = "Go"
	go.position = Vector2(32, 134)
	go.size = Vector2(220, 44)
	box.add_child(go)
	box.hide()
	add_child(box)
	return box


func _map_list(parent: Control, at: Rect2) -> void:
	var list := OptionButton.new()
	for key in MapData.MAPS:
		list.add_item(MapData.TITLES[key])
	list.position = at.position
	list.size = at.size
	list.item_selected.connect(func(i: int) -> void: map_chosen.emit(MapData.MAPS[i]))
	parent.add_child(list)
	map_lists.append(list)


func show_map(key: String) -> void:
	for list in map_lists:
		list.selected = MapData.MAPS.find(key)


func _open(box: Control, field: LineEdit) -> void:
	var was := box.visible
	close_boxes()
	box.visible = not was
	if box.visible:
		field.grab_focus()
		field.caret_column = field.text.length()


func close_boxes() -> void:
	if join_box:
		join_box.hide()
		name_box.hide()


func say(text: String) -> void:
	message.text = text
	message.visible = text != ""


func _process(_dt: float) -> void:
	var now := name_field.text.strip_edges()
	if not now:
		now = "Player"
	if now != _shown_name:
		_shown_name = now
		name_button.size = Vector2(Look.width(now, 32) + 130, 62)
		name_button.queue_redraw()


func _draw_name() -> void:
	Look.icon(name_button, "crew", Vector2(28, 32), 48, Look.BLUE)
	var wide := Look.plain(name_button, Vector2(70, 42), _shown_name, 32)
	var x := 70 + wide + 18
	name_button.draw_colored_polygon(PackedVector2Array([Vector2(x, 26), Vector2(x + 22, 26), Vector2(x + 11, 40)]), Look.DIM)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


## The picture and the wall in front of it, for every page outside a match.
static func ground(on: Control) -> void:
	var page := on.size
	on.draw_rect(Rect2(Vector2.ZERO, page), Look.TEAL)
	var art := Look.picture("res://ui/art/menu.webp")
	var room := Rect2(90, 0, maxf(page.x - 90, 1830), page.y)
	var scale_by := maxf(room.size.x / art.get_width(), room.size.y / art.get_height())
	on.draw_texture_rect(art, Rect2(room.position + (room.size - art.get_size() * scale_by) / 2.0, art.get_size() * scale_by), false)
	var shade := Color(Look.TEAL, 0.75)
	var clear := Color(Look.TEAL, 0.0)
	on.draw_polygon(PackedVector2Array([Vector2(560, 0), Vector2(1000, 0), Vector2(1000, page.y), Vector2(560, page.y)]),
			PackedColorArray([shade, clear, clear, shade]))
	on.draw_rect(Rect2(0, 0, 560, page.y), shade)
	# the wall, split by one crack: wide where it opens, thin where it stops
	var wall := PackedVector2Array([Vector2(0, 0), Vector2(714, 0), Vector2(706, 244), Vector2(502, 286), Vector2(501, 293),
			Vector2(703, 322), Vector2(668, page.y), Vector2(0, page.y)])
	on.draw_colored_polygon(wall, Look.TEAL)
	Look.outline(on, wall, Look.TEAL, 1.0)


func _draw() -> void:
	ground(self)
	var logo := Look.picture("res://ui/art/logo.png")
	draw_texture_rect(logo, Rect2(100, 96, 480, 480.0 * logo.get_height() / logo.get_width()), false)
	if door:
		_draw_house()
	Look.plain(self, Vector2(size.x - 40, size.y - 32), Version.number(), 20, Color(Look.BONE, 0.45), 1)
