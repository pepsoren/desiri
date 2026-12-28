extends Control
## The practice yard's part of the screen: what the last burst did, top right, and on a key of its own a
## small panel with the hero and the switches. main/practice.gd does the work.

const Look := preload("res://ui/look.gd")
const Binds := preload("res://player/binds.gd")
const Heroes := preload("res://main/heroes_link.gd")
const WallButton := preload("res://ui/wall_button.gd")
const PresetList := preload("res://ui/preset_list.gd")

const BOX := Rect2(100, 150, 460, 770)
const SWITCHES := [["no_waits", "No waits"], ["dummies_shoot", "Dummies shoot"], ["cart_moves", "Cart moves"]]
const HEAL := Color("7dffa6") ## Healing's green, as on the screen's edge when a lamp sees you.

signal leave_pressed

var game: Node
var settings: RefCounted ## The player's, for the size of the HUD.
var open := false: set = set_open
var hero_list := OptionButton.new()
var preset_list := PresetList.new() ## The hero's card presets: any of them at any time.
var switches := {} # name -> Button

var _page := Control.new()
var _practice: Node # the one the panel is for, to hear its changes


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_page.theme = Look.theme()
	_page.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_page.mouse_filter = MOUSE_FILTER_IGNORE
	_page.draw.connect(_draw_page)
	add_child(_page)
	_page.hide()
	for info: Dictionary in Heroes.list():
		hero_list.add_item(info.title)
	hero_list.position = BOX.position + Vector2(32, 110)
	hero_list.size = Vector2(BOX.size.x - 64, 60)
	hero_list.item_selected.connect(func(i: int) -> void:
		if game.practice:
			game.practice.set_hero(Heroes.list()[i].key))
	_page.add_child(hero_list)
	preset_list.shop = game.shop
	preset_list.position = BOX.position + Vector2(32, 180)
	preset_list.size = Vector2(BOX.size.x - 64, 60)
	preset_list.item_selected.connect(func(_i: int) -> void:
		if game.practice:
			game.practice.wear())
	_page.add_child(preset_list)
	var y := BOX.position.y + 256.0
	for s: Array in SWITCHES:
		var b := _row(s[1], y)
		b.draw.connect(_draw_switch.bind(b, s[0]))
		b.pressed.connect(_flip.bind(s[0]))
		switches[s[0]] = b
		y += 74.0
	y += 12.0
	_row("Ultimate ready", y).pressed.connect(func() -> void:
		if game.practice:
			game.practice.fill_ultimate())
	_row("Reset", y + 74.0).pressed.connect(func() -> void:
		if game.practice:
			game.practice.reset_all())
	var leave := WallButton.new("leave", 48, "word")
	leave.position = BOX.position + Vector2(32, BOX.size.y - 88)
	leave.size = Vector2(240, 62)
	leave.pressed.connect(func() -> void: leave_pressed.emit())
	_page.add_child(leave)


func _row(words: String, y: float) -> Button:
	var b := Button.new()
	b.text = words
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.position = Vector2(BOX.position.x + 32, y)
	b.size = Vector2(BOX.size.x - 64, 62)
	_page.add_child(b)
	return b


func set_open(yes: bool) -> void:
	open = yes and game.practice != null
	_page.visible = open
	if not open:
		hero_list.get_popup().hide()
		preset_list.get_popup().hide()
	refresh()


func refresh() -> void:
	var practice: Node = game.practice if game else null
	if practice and practice != _practice:
		_practice = practice
		practice.changed.connect(refresh)
	if practice and Session.local:
		for i in Heroes.list().size():
			if Heroes.list()[i].key == Session.local.hero.key:
				hero_list.select(i)
		preset_list.show_hero(Session.local.hero.key)
	for b: Button in switches.values():
		b.queue_redraw()


func _flip(name: String) -> void:
	var practice: Node = game.practice
	if not practice:
		return
	match name:
		"no_waits":
			practice.set_no_waits(not practice.no_waits)
		"dummies_shoot":
			practice.set_shooting(not practice.dummies_shoot)
		"cart_moves":
			practice.set_cart(not practice.cart_moves)


## A small slide at the right end of the row: filled and over to the right when on.
func _draw_switch(b: Button, name: String) -> void:
	var on: bool = game.practice != null and game.practice.get(name)
	var at := Rect2(b.size.x - 82, b.size.y / 2 - 14, 62, 28)
	b.draw_rect(at, Look.BONE if on else Look.TEAL)
	b.draw_rect(Rect2(at.position + Vector2(36 if on else 4, 4), Vector2(22, 20)), Look.TEAL if on else Look.DIM)


func _draw_page() -> void:
	_page.draw_rect(Rect2(BOX.position + Vector2(-6, 6), BOX.size + Vector2(12, 6)), Color(0, 0, 0, 0.25))
	_page.draw_rect(BOX, Color(Look.TEAL, 0.96))
	Look.wall(_page, BOX.position + Vector2(32, 32), "practice", 50)


func _process(_dt: float) -> void:
	queue_redraw()


func _draw() -> void:
	var practice: Node = game.practice
	if not practice:
		return
	var k: float = settings.hud_size if settings else 1.0
	# the key of the panel
	var key := Binds.label("practice_panel")
	if key and not open:
		var wide := maxf(34.0, Look.width(key, 20) + 18.0) * k
		draw_rect(Rect2(32, 28, wide, 34 * k), Color(Look.TEAL, 0.8))
		Look.plain(self, Vector2(32 + wide / 2, 28 + 24 * k), key, roundi(20 * k), Look.BONE, 0)
		Look.text(self, Vector2(32 + wide + 12, 28 + 25 * k), "Panel", roundi(22 * k), Look.BONE, -1)
	# what the last burst did
	var y := 76.0 * k
	for row: Array in [[practice.dealt, Look.BONE], [practice.healed, HEAL]]:
		var burst: RefCounted = row[0]
		if burst.total <= 0.0:
			continue
		Look.num(self, Vector2(size.x - 40, y), str(roundi(burst.total)), roundi(54 * k), row[1], 1)
		Look.num(self, Vector2(size.x - 40, y + 34 * k), "%d/s" % roundi(burst.per_second()), roundi(26 * k), Color(row[1], 0.75), 1)
		y += 104.0 * k
