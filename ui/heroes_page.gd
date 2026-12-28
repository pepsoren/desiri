extends Control
## The heroes, from the main menu: every one of them, the one looked at standing there, what they can do, and
## the card presets. Editing follows the same rules as in a match (abilities/cards.gd); ui/presets.gd keeps them.

signal closed

const Look := preload("res://ui/look.gd")
const Heroes := preload("res://main/heroes_link.gd")
const Cards := preload("res://abilities/cards.gd")
const Presets := preload("res://ui/presets.gd")
const CardFace := preload("res://ui/card_face.gd")
const KitPage := preload("res://ui/kit_page.gd")
const Faces := preload("res://ui/faces.gd")
const Finish := preload("res://ui/finish.gd")
const WallButton := preload("res://ui/wall_button.gd")
const PadMenu := preload("res://ui/pad_menu.gd")

const TILE := Vector2(108, 134)
const RIGHT := 870.0
const WIDE := 970.0
const FIGURE := Rect2(330, 122, 510, 658)
const PRESETS_AT := 372.0
const STAGE := Vector3(0, 500, 0) # far from any place on the map
const SURE := 3.0 # seconds "delete" waits for its second press

var game: Node
var hero := "sunday"
var tiles := {} ## hero key -> Button
var cards: Array[Button] = []
var abilities: Array[Button] = []
var list := OptionButton.new() ## This hero's presets.
var name_field := LineEdit.new()
var rename_button: WallButton
var new_button: WallButton
var copy_button: WallButton
var delete_button: WallButton
var start_button: WallButton
var back: WallButton

var _page := Control.new() # 1920x1080, centred
var _face := Control.new() # drawn over the buttons
var _rows: Array = [] # KitPage.rows of this hero
var _sure := 0.0
var _scroll := ScrollContainer.new()
var _view := TextureRect.new()
var _stage: SubViewport
var _figures := Node3D.new()
var _mate: Node3D
var _body: Node3D
var _stands := "" # whose figure is built
var _clock := 0.0


func _ready() -> void:
	theme = Look.theme()
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_page.size = Vector2(1920, 1080)
	add_child(_page)
	_view.position = FIGURE.position
	_view.size = FIGURE.size
	_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_view.mouse_filter = MOUSE_FILTER_IGNORE
	_page.add_child(_view)
	# small enough that everybody is there at once
	var rows := ceilf(Heroes.list().size() / 2.0)
	var tile := (TILE * minf(1.0, (760.0 - 12.0 * (rows - 1.0)) / rows / TILE.y)).floor()
	_scroll.position = Vector2(72, 140)
	_scroll.size = Vector2(2 * TILE.x + 26, 760)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	_scroll.add_child(grid)
	_page.add_child(_scroll)
	for info: Dictionary in Heroes.list():
		var b := _clear(Rect2(Vector2.ZERO, tile), grid)
		b.custom_minimum_size = tile
		b.pressed.connect(look.bind(info.key))
		b.draw.connect(_draw_tile.bind(b, info.key))
		tiles[info.key] = b
	for i in 6:
		var b := _clear(Rect2(RIGHT, 140, 100, 132), _page)
		abilities.append(b)
	list.position = Vector2(RIGHT, PRESETS_AT)
	list.size = Vector2(320, 68)
	list.fit_to_longest_item = false
	list.clip_text = true
	list.item_selected.connect(func(i: int) -> void: show_preset(i))
	_page.add_child(list)
	name_field.position = list.position
	name_field.size = list.size
	name_field.max_length = Presets.NAME
	name_field.text_submitted.connect(func(_t: String) -> void: _renamed())
	name_field.focus_exited.connect(_renamed)
	name_field.hide()
	_page.add_child(name_field)
	var box := list.get_theme_stylebox("normal")
	name_field.add_theme_stylebox_override("normal", box)
	name_field.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	name_field.add_theme_font_size_override("font_size", list.get_theme_font_size("font_size"))
	var x := RIGHT + 330.0
	rename_button = _bone("rename", x, rename)
	new_button = _bone("new", x + 130.5, make)
	copy_button = _bone("copy", x + 261, duplicate_preset)
	delete_button = _bone("delete", x + 391.5, delete)
	start_button = _bone("default", x + 522, mark_start)
	for i in Cards.COUNT:
		var wide := (WIDE - 3 * 14.0) / 4.0
		var b := _clear(Rect2(RIGHT + i % 4 * (wide + 14.0), 492 + i / 4 * 212, wide, 200), _page)
		b.button_mask = MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT
		b.gui_input.connect(_card_input.bind(i))
		b.set_meta("pad", func() -> void:
			if _can_add(i):
				add_point(i)
			else: # full: start this one again
				set_point(i, 0))
		b.set_meta("pad_x", take_point.bind(i))
		cards.append(b)
	back = WallButton.new("back", 50, "amber")
	back.position = Vector2(780, 932)
	back.size = Vector2(360, 104)
	back.pressed.connect(close)
	_page.add_child(back)
	_face.size = _page.size
	_face.mouse_filter = MOUSE_FILTER_IGNORE
	_face.draw.connect(_draw_face)
	_page.add_child(_face)
	for b: Button in abilities + cards:
		b.focus_entered.connect(_face.queue_redraw)


func _clear(at: Rect2, on: Control) -> Button:
	var b := Button.new()
	b.flat = true
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	b.position = at.position
	b.size = at.size
	on.add_child(b)
	return b


func _bone(word: String, x: float, pressed: Callable) -> WallButton:
	var b := WallButton.new(word, 20, "bone")
	b.position = Vector2(x, PRESETS_AT)
	b.size = Vector2(118, 68)
	b.pressed.connect(pressed)
	_page.add_child(b)
	return b


func _presets() -> Presets:
	return game.shop.presets


func open() -> void:
	show()
	look(hero)
	tiles[hero].grab_focus.call_deferred()


func close() -> void:
	if not visible:
		return
	_renamed()
	list.get_popup().hide()
	hide()
	_dismiss()
	_presets().forget_used() # in a match one starts on the marked one, whatever was looked at here
	game.shop.read_sets()
	closed.emit()


func look(key: String) -> void:
	_renamed()
	hero = key
	_sure = 0.0
	_rows = KitPage.rows(Heroes.find(key))
	for i in abilities.size():
		abilities[i].visible = i < _rows.size()
		if i < _rows.size():
			var wide := (WIDE + 8.0) / _rows.size()
			abilities[i].position.x = RIGHT + i * wide
			abilities[i].size.x = wide - 8.0
	_presets().used.erase(key) # what is edited here is the preset looked at, from the one you start with
	_fill()
	for b: Button in tiles.values():
		b.queue_redraw()


## The dropdown as the presets are.
func _fill() -> void:
	var presets := _presets()
	list.clear()
	var start := presets.start_of(hero)
	var all := presets.of(hero)
	for i in all.size():
		list.add_item(all[i].name + ("  · default" if i == start and all.size() > 1 else ""))
	list.selected = presets.current(hero)
	new_button.disabled = all.size() >= Presets.MOST
	copy_button.disabled = all.size() >= Presets.MOST
	delete_button.disabled = all.size() < 2
	start_button.disabled = presets.current(hero) == start
	delete_button.word = "delete"
	_face.queue_redraw()


func show_preset(index: int) -> void:
	_renamed()
	_sure = 0.0
	_presets().use(hero, index)
	_fill()


func _keep() -> void:
	game.shop.refresh(hero)
	_fill()


func rename() -> void:
	name_field.text = _presets().name_of(hero)
	name_field.show()
	list.hide()
	name_field.grab_focus()
	name_field.select_all()


func _renamed() -> void:
	if not name_field.visible:
		return
	name_field.hide()
	list.show()
	if _presets().rename(hero, _presets().current(hero), name_field.text):
		_keep()


func make() -> void:
	var at := _presets().add(hero)
	if at >= 0:
		_presets().use(hero, at)
		_keep()


func duplicate_preset() -> void:
	var at := _presets().copy(hero, _presets().current(hero))
	if at >= 0:
		_presets().use(hero, at)
		_keep()


## A second press within a moment does it.
func delete() -> void:
	if _sure <= 0.0:
		_sure = SURE
		delete_button.word = "sure?"
		return
	_sure = 0.0
	if _presets().remove(hero, _presets().current(hero)):
		_keep()


func mark_start() -> void:
	_presets().set_start(hero, _presets().current(hero))
	_keep()


func _points() -> PackedByteArray:
	return _presets().points(hero)


func _can_add(i: int) -> bool:
	var points := _points()
	points[i] += 1
	return Cards.legal(hero, points)


func set_point(i: int, to: int) -> void:
	var points := _points()
	if to < 0 or points[i] == to:
		return
	points[i] = to
	if _presets().set_points(hero, _presets().current(hero), points):
		_keep()


func add_point(i: int) -> void:
	if _can_add(i):
		set_point(i, _points()[i] + 1)


func take_point(i: int) -> void:
	set_point(i, _points()[i] - 1)


func _card_input(e: InputEvent, i: int) -> void:
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_LEFT:
			add_point(i)
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			take_point(i)
	elif e.is_action_pressed("ui_accept") and not e.is_echo(): # keys and controller: full means start it again
		if _can_add(i):
			add_point(i)
		else:
			set_point(i, 0)
		accept_event()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_page.position = ((size - _page.size) / 2.0).floor()
		queue_redraw()


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	_clock += dt
	if _sure > 0.0:
		_sure -= dt
		if _sure <= 0.0:
			delete_button.word = "delete"
	_stand()
	if _body:
		_body.show_act(-1, 0, 0.0, dt)
		_mate.view.rotation.y = PI + sin(_clock * 0.45) * 0.35
	_face.queue_redraw()


# ---- the figure

func _make_stage() -> void:
	_stage = SubViewport.new()
	_stage.size = Vector2i(FIGURE.size)
	_stage.own_world_3d = true
	_stage.transparent_bg = true
	_stage.msaa_3d = Viewport.MSAA_2X
	add_child(_stage)
	_view.texture = _stage.get_texture()
	var Desiri: GDScript = load("res://desiri_look/look.gd")
	Desiri.setup()
	var sun: DirectionalLight3D = Desiri.sun()
	sun.rotation_degrees = Vector3(-38, -34, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = false
	_stage.add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var camera := Camera3D.new()
	camera.environment = env
	camera.fov = 30
	camera.position = STAGE + Vector3(0, 1.15, 4.9)
	_stage.add_child(camera)
	var ground := StaticBody3D.new() # the feet look for it
	ground.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6, 1, 6)
	shape.shape = box
	ground.add_child(shape)
	ground.position = STAGE + Vector3(0, -0.5, 0)
	_stage.add_child(ground)
	_stage.add_child(_figures)
	camera.current = true


## The one looked at, as they are in the game.
func _stand() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _stage:
		_stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if _stands == hero:
		return
	if not _stage:
		_make_stage()
	_dismiss()
	_stands = hero
	var path := "res://heroes/%s_body.gd" % hero
	if not ResourceLoader.exists(path):
		return
	_mate = Finish.Mate.new()
	_mate.slot = 100
	_mate.hero = load("res://heroes/%s.gd" % hero).make()
	_mate.add_child(_mate.view)
	_mate.view.add_child(_mate.head)
	_mate.head.position.y = _mate.hero.eye
	_mate.position = STAGE
	_mate.view.rotation.y = PI
	_figures.add_child(_mate)
	_body = load(path).new()
	_body.player = _mate
	_mate.view.add_child(_body)
	var Desiri: GDScript = load("res://desiri_look/look.gd")
	_body.set_rim(Desiri.FRIEND)


func _dismiss() -> void:
	_stands = ""
	_body = null
	_mate = null
	for c in _figures.get_children():
		c.queue_free()
	if _stage:
		_stage.render_target_update_mode = SubViewport.UPDATE_DISABLED


# ---- drawing

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Look.TEAL)
	draw_rect(Rect2(0, _page.position.y + 120, size.x, 796), Look.WALL_TEAL)


func _draw_tile(b: Button, key: String) -> void:
	var info := Heroes.hero(Heroes.find(key))
	var box := Rect2(Vector2(3, 3), b.size - Vector2(6, 6))
	var on := key == hero
	Faces.draw(b, info, box)
	if on:
		Look.outline(b, Look.arch(box, 1), Look.BONE, 6.0, false)
	elif PadMenu.lit(b) or b.has_focus():
		Look.outline(b, Look.arch(box, 1), Color(Look.BONE, 0.6), 4.0, false)


func _draw_face() -> void:
	var info := Heroes.hero(Heroes.find(hero))
	if not info:
		return
	Look.wall(_face, Vector2(80, 46), "heroes", 52)
	if _stands == "" or not _body:
		Look.portrait(_face, info, Rect2(FIGURE.position + Vector2(55, 40), Vector2(400, 620)), 1.0)
	var middle := FIGURE.get_center().x
	Look.wall(_face, Vector2(middle, 830), info.title, 46, Look.BONE, 0, true)
	var role: String = Heroes.ROLES[info.role].to_upper()
	var wide := Look.width(role, 22, "text", 3) + 30
	Look.icon(_face, "role-" + info.role, Vector2(middle - wide / 2.0 + 10, 893), 20, Look.DIM)
	Look.caps(_face, Vector2(middle - wide / 2.0 + 30, 901), role, 22, Look.DIM)
	_draw_abilities()
	var points := _points()
	var left := Cards.POINTS
	for p in points:
		left -= p
	var x := RIGHT + WIDE
	var number := Look.plain(_face, Vector2(x, 476), str(left), 34, Look.BONE if left > 0 else Look.FAINT, 1, "black")
	_face.draw_colored_polygon(Look.arch(Rect2(x - number - 30, 450, 18, 27)), Look.BONE if left > 0 else Look.FAINT)
	var all := Cards.list(hero)
	for i in all.size():
		var b := cards[i]
		CardFace.draw(_face, Rect2(b.position, b.size), all[i], points[i], _can_add(i), PadMenu.lit(b) or b.has_focus())
		if b.has_focus():
			_face.draw_rect(Rect2(b.position, b.size).grow(3), Look.AMBER, false, 3.0)


func _draw_abilities() -> void:
	var shown := -1
	for i in _rows.size():
		var b := abilities[i]
		var a: Dictionary = _rows[i]
		var box := Rect2(b.position, b.size)
		var lit := PadMenu.lit(b) or b.has_focus()
		if lit:
			shown = i
		_face.draw_rect(box, Look.FILL if lit else Look.LIFT)
		var middle := box.get_center().x
		Look.icon(_face, a.icon, Vector2(middle, box.position.y + 48), 60)
		var tall := 22
		while tall > 15 and Look.width(a.title, tall, "black") > box.size.x - 10.0:
			tall -= 1
		Look.plain(_face, Vector2(middle, box.position.y + 100), a.title, tall, Look.BONE, 0, "black")
		Look.plain(_face, Vector2(middle, box.position.y + 124), a.key if a.key else "always", 17, Look.DIM, 0)
	if shown < 0:
		return
	var lines := KitPage._even(_rows[shown].text, 23, WIDE)
	for i in mini(lines.size(), 3):
		Look.plain(_face, Vector2(RIGHT, 310 + i * 30), lines[i], 23, Look.DIM)
