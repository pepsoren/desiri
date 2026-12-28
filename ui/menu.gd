extends Control
## The first screen, over the live picture of main/menu_stage.gd: the logo, Play, and three words that hold the rest.
## Friends: host, or join an address. Solo: the tutorial, the practice yard, a match against bots. Your name is in the other corner.

signal play_pressed ## Onto the shared server.
signal bots_pressed ## A match on this machine alone.
signal practice_pressed ## The practice yard.
signal tutorial_pressed
signal join_pressed
signal host_pressed
signal heroes_pressed
signal settings_pressed
signal quit_pressed
signal map_chosen(key: String) ## For a match on this machine.

const Look := preload("res://ui/look.gd")
const WallButton := preload("res://ui/wall_button.gd")
const PadMenu := preload("res://ui/pad_menu.gd")
const Door := preload("res://net/door.gd")
const Version := preload("res://net/version.gd")

const LEFT := 100.0
const PLAY := Vector2(420, 136)
const STEP := 78.0 ## From one word to the next.
const WORD := 46.0
const PANEL := 500.0 ## Where the boxes beside the words begin.
const COME := 0.45 ## Seconds until all of it is there.

var name_field := LineEdit.new()
var address := LineEdit.new()
var message := Label.new()
var join_box: Control ## What Friends opens.
var solo_box: Control
var name_box: Control
var play_button: WallButton
var friends_button: WallButton
var solo_button: WallButton
var heroes_button: WallButton
var bots_button: WallButton
var practice_button: WallButton
var tutorial_button: WallButton
var join_button: WallButton ## Goes to the address.
var host_button: WallButton
var door: Door ## What is known of the shared server.
var name_button := Button.new()
var map_lists: Array[OptionButton] = [] ## The same choice beside Bots.

var _shown_name := ""
var _settings: WallButton
var _quit: WallButton
var _come := 0.0


func _ready() -> void:
	theme = Look.theme()
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	play_button = _wall(self, "play", 78, "amber", PLAY, func() -> void: play_pressed.emit())
	friends_button = _wall(self, "friends", WORD, "word", Vector2(320, 66), func() -> void: _open(join_box, address))
	solo_button = _wall(self, "solo", WORD, "word", Vector2(320, 66), func() -> void: _open(solo_box))
	heroes_button = _wall(self, "heroes", WORD, "word", Vector2(320, 66), func() -> void:
		close_boxes()
		heroes_pressed.emit())
	_settings = _wall(self, "settings", WORD, "word", Vector2(320, 66), func() -> void:
		close_boxes()
		settings_pressed.emit())
	_quit = _wall(self, "quit", 26, "word", Vector2(96, 44), func() -> void: quit_pressed.emit())
	_quit.modulate.a = 0.8

	name_button.flat = true
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		name_button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	name_button.pressed.connect(func() -> void: _open(name_box, name_field))
	name_button.draw.connect(_draw_name)
	for s: Signal in [name_button.mouse_entered, name_button.mouse_exited]:
		s.connect(name_button.queue_redraw)
	add_child(name_button)

	join_box = _box(Vector2(460, 244), true)
	host_button = _wall(join_box, "host", 26, "bone", Vector2(396, 60), func() -> void:
		close_boxes()
		host_pressed.emit())
	host_button.position = Vector2(32, 32)
	join_box.draw.connect(func() -> void: Look.caps(join_box, Vector2(32, 144), "Address", 20))
	address.max_length = 64
	address.position = Vector2(32, 156)
	address.size = Vector2(268, 56)
	address.text_submitted.connect(func(_t: String) -> void: join_pressed.emit())
	join_box.add_child(address)
	join_button = _wall(join_box, "join", 26, "bone", Vector2(116, 56), func() -> void: join_pressed.emit())
	join_button.position = Vector2(312, 156)

	solo_box = _box(Vector2(460, 244), true)
	tutorial_button = _wall(solo_box, "tutorial", 36, "word", Vector2(396, 60), func() -> void: _go(tutorial_pressed))
	practice_button = _wall(solo_box, "practice", 36, "word", Vector2(396, 60), func() -> void: _go(practice_pressed))
	bots_button = _wall(solo_box, "bots", 36, "word", Vector2(170, 60), func() -> void: _go(bots_pressed))
	for i in 3:
		[tutorial_button, practice_button, bots_button][i].position = Vector2(32, 26 + i * 66)
	_map_list(solo_box, Rect2(208, 162, 220, 52))

	name_box = _box(Vector2(400, 120), false)
	name_field.position = Vector2(32, 32)
	name_field.size = Vector2(336, 56)
	name_field.max_length = 16
	name_field.text_submitted.connect(func(_t: String) -> void: close_boxes())
	name_box.add_child(name_field)

	message.add_theme_color_override("font_color", Look.AMBER)
	message.add_theme_font_size_override("font_size", 26)
	message.hide()
	add_child(message)
	visibility_changed.connect(func() -> void:
		close_boxes()
		_come = 0.0)
	resized.connect(_place)
	_place()
	if door:
		door.changed.connect(_heard)
		_heard()


## The words stand in the lower half whatever the shape of the screen, so the logo and the picture have the upper one.
func _place() -> void:
	var y := size.y / 2.0 - 124.0
	play_button.position = Vector2(LEFT, y)
	message.position = Vector2(LEFT, y + PLAY.y + 12)
	y += PLAY.y + 76.0
	for b: WallButton in [friends_button, solo_button, heroes_button, _settings]:
		b.position = Vector2(LEFT, y)
		y += STEP
	_quit.position = Vector2(LEFT, size.y - 92)
	join_box.position = Vector2(PANEL, friends_button.position.y - 22)
	solo_box.position = Vector2(PANEL, solo_button.position.y - 60)
	name_box.position = Vector2(size.x - 60 - name_box.size.x, 122)
	name_button.position = Vector2(size.x - 60 - name_button.size.x, 44)
	queue_redraw()


func _go(what: Signal) -> void:
	close_boxes()
	what.emit()


## The shared server is there or not: under the big button, and in which one is the best to press.
func _heard() -> void:
	play_button.word = "update" if door.state == Door.State.OLD and door.link else "play"
	play_button.disabled = door.state in [Door.State.AWAY, Door.State.FULL] or door.state == Door.State.OLD and door.link == ""
	solo_button.hot = play_button.disabled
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
		var y := play_button.position.y + PLAY.y + 32.0
		draw_circle(Vector2(LEFT + 9, y - 9), 6, dot)
		Look.plain(self, Vector2(LEFT + 28, y), words, 26, Look.BONE if dot == Look.BLUE else Look.DIM)


func _wall(on: Control, word: String, tall: float, kind: String, big: Vector2, pressed: Callable) -> WallButton:
	var b := WallButton.new(word, tall, kind)
	b.size = big
	b.pressed.connect(pressed)
	on.add_child(b)
	return b


## A box beside the words, with a point toward the one that opened it, or below the name.
func _box(big: Vector2, beside: bool) -> Control:
	var box := Control.new()
	box.size = big
	box.mouse_filter = MOUSE_FILTER_STOP
	box.draw.connect(func() -> void:
		box.draw_rect(Rect2(Vector2(-6, 6), box.size + Vector2(12, 6)), Color(0, 0, 0, 0.25))
		box.draw_rect(Rect2(Vector2.ZERO, box.size), Look.LIFT)
		var y: float = (friends_button if box == join_box else solo_button).position.y + 33.0 - box.position.y
		if beside:
			box.draw_colored_polygon(PackedVector2Array([Vector2(1, y - 18), Vector2(1, y + 18), Vector2(-28, y)]), Look.LIFT)
		else:
			box.draw_colored_polygon(PackedVector2Array([Vector2(big.x - 74, 1), Vector2(big.x - 38, 1), Vector2(big.x - 56, -20)]), Look.LIFT))
	box.hide()
	add_child(box)
	return box


func _map_list(parent: Control, at: Rect2) -> void:
	var list := OptionButton.new()
	for key in MapData.MAPS:
		list.add_item(MapData.TITLES[key])
	list.position = at.position
	list.add_theme_font_size_override("font_size", 26)
	for state: String in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		var ground_of := StyleBoxFlat.new()
		ground_of.bg_color = Look.FILL if state.begins_with("hover") else Look.TEAL
		ground_of.content_margin_left = 16
		ground_of.content_margin_right = 12
		ground_of.content_margin_top = 6
		ground_of.content_margin_bottom = 6
		list.add_theme_stylebox_override(state, ground_of)
	list.size = at.size
	list.item_selected.connect(func(i: int) -> void: map_chosen.emit(MapData.MAPS[i]))
	parent.add_child(list)
	map_lists.append(list)


func show_map(key: String) -> void:
	for list in map_lists:
		list.selected = MapData.MAPS.find(key)


func _open(box: Control, field: LineEdit = null) -> void:
	var was := box.visible
	close_boxes()
	box.visible = not was
	friends_button.held = join_box.visible
	solo_button.held = solo_box.visible
	if box.visible and field:
		field.grab_focus()
		field.caret_column = field.text.length()


func close_boxes() -> void:
	for box: Control in [join_box, solo_box, name_box]:
		if box:
			box.hide()
	if solo_button:
		friends_button.held = false
		solo_button.held = false


## A click beside an open box closes it.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		close_boxes()


func say(text: String) -> void:
	message.text = text
	message.visible = text != ""
	queue_redraw()


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	if _come < COME + 0.4:
		_come += dt
		var i := 0
		for b: Control in [play_button, friends_button, solo_button, heroes_button, _settings]:
			var t := ease(clampf((_come - i * 0.06) / COME, 0.0, 1.0), 0.3)
			b.modulate.a = t
			b.position.x = LEFT - (1.0 - t) * 60.0
			i += 1
	var now := name_field.text.strip_edges()
	if not now:
		now = "Player"
	if now != _shown_name:
		_shown_name = now
		name_button.size = Vector2(Look.width(now, 32) + 130, 62)
		name_button.position = Vector2(size.x - 60 - name_button.size.x, 44)
		name_button.queue_redraw()


func _draw_name() -> void:
	var lit := PadMenu.lit(name_button) or name_box.visible
	Look.icon(name_button, "crew", Vector2(28, 32), 44, Look.BLUE)
	var wide := Look.text(name_button, Vector2(64, 42), _shown_name, 32, Look.WHITE if lit else Look.BONE, -1)
	var x := 64 + wide + 16
	var down := PackedVector2Array([Vector2(x, 27), Vector2(x + 20, 27), Vector2(x + 10, 40)])
	Look.outline(name_button, down, Color(Look.TEAL, 0.8), 6.0)
	name_button.draw_colored_polygon(down, Look.WHITE if lit else Look.BONE)


## The shade over the live picture, for every page outside a match: dark on the left where the words are, clear on the right.
## `over`: how much of the rest it covers as well.
static func ground(on: Control, over := 0.0) -> void:
	var page := on.size
	var full := Color(Look.TEAL, 0.94)
	var clear := Color(Look.TEAL, over)
	var steps := 12
	for i in steps: # an eased slope: a straight one shows its two edges
		var a := i / float(steps)
		var b := (i + 1) / float(steps)
		var from := full.lerp(clear, smoothstep(0.0, 1.0, a))
		var to := full.lerp(clear, smoothstep(0.0, 1.0, b))
		var x0 := 1040.0 * a
		var x1 := 1040.0 * b
		on.draw_polygon(PackedVector2Array([Vector2(x0, 0), Vector2(x1, 0), Vector2(x1, page.y), Vector2(x0, page.y)]),
				PackedColorArray([from, to, to, from]))
	if over > 0.0:
		on.draw_rect(Rect2(1040, 0, page.x - 1040, page.y), clear)
	# and a little at the foot and the top, for the small things in the corners
	var none := Color(Look.TEAL, 0.0)
	for edge: Array in [[page.y, page.y - 220.0, 0.5], [0.0, 200.0, 0.6]]:
		var dark := Color(Look.TEAL, edge[2])
		on.draw_polygon(PackedVector2Array([Vector2(0, edge[1]), Vector2(page.x, edge[1]), Vector2(page.x, edge[0]), Vector2(0, edge[0])]),
				PackedColorArray([none, none, dark, dark]))


func _draw() -> void:
	ground(self)
	var logo := Look.picture("res://ui/art/logo.png")
	draw_texture_rect(logo, Rect2(LEFT, 84, 400, 400.0 * logo.get_height() / logo.get_width()), false)
	if door and not message.visible:
		_draw_house()
	Look.plain(self, Vector2(size.x - 60, size.y - 58), Version.number(), 20, Color(Look.BONE, 0.45), 1)
