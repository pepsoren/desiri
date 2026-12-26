extends Control
## The shop and the cards: one page, two tabs. The shop key opens it while you may buy and puts it away;
## it goes by itself when you no longer may. Mouse, or numbers: the column, then the item.

signal opened

const Look := preload("res://ui/look.gd")
const Faces := preload("res://ui/faces.gd")
const Worn := preload("res://ui/worn.gd")
const Items := preload("res://abilities/items.gd")
const Cards := preload("res://abilities/cards.gd")
const Rules := preload("res://sim/shop_rules.gd")
const Heroes := preload("res://main/heroes_link.gd")
const Player := preload("res://player/player.gd")
const Binds := preload("res://player/binds.gd")

const COLUMN := 446.0
const WIDE := 422.0
const LEFT := 80.0

var game: Node
var sound: Node
var up := false ## Asked for. Shown unless something else covers it.
var tab := "shop" ## or "cards"
var column := -1 ## The category picked by number, -1 none.

var tiles: Array = [] ## Items: [category][kind] -> Button
var cards: Array[Button] = []
var tabs := {} ## "shop" and "cards" -> Button
var undo_button: Button
var reset_button: Button
var close_button: Button

var _page := Control.new() # 1920x1080, centred
var _face := Control.new() # drawn over the buttons
var _had := PackedByteArray()


func _ready() -> void:
	theme = Look.theme()
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_page.size = Vector2(1920, 1080)
	add_child(_page)
	for category in Items.ALL.size():
		tiles.append([])
		for kind: int in Items.ALL[category].size():
			var b := _button(Rect2(LEFT + category * COLUMN, 236 + kind * 212, WIDE, 196))
			b.pressed.connect(buy.bind(category, kind))
			tiles[category].append(b)
	for i in Cards.COUNT:
		var b := _button(Rect2(LEFT + i % 4 * COLUMN, 160 + i / 4 * 358, WIDE, 336))
		b.button_mask = MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT
		b.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed:
				if e.button_index == MOUSE_BUTTON_LEFT:
					add_point(i)
				elif e.button_index == MOUSE_BUTTON_RIGHT:
					take_point(i))
		cards.append(b)
	var x := LEFT
	for name: String in ["cards", "shop"]:
		var b := _button(Rect2(x - 10, 30, Look.wall_width(name, 52) + 20, 84))
		b.pressed.connect(func() -> void: show_tab(name))
		tabs[name] = b
		x += Look.wall_width(name, 52) + 60
	undo_button = _button(Rect2(LEFT - 10, 926, 160, 84))
	undo_button.pressed.connect(undo)
	reset_button = _button(Rect2(LEFT - 10, 926, 180, 84))
	reset_button.pressed.connect(reset_cards)
	close_button = _button(Rect2(1600, 926, 250, 84))
	close_button.pressed.connect(close)
	_face.size = _page.size
	_face.mouse_filter = MOUSE_FILTER_IGNORE
	_face.draw.connect(_draw_face)
	_page.add_child(_face)


func _button(at: Rect2) -> Button:
	var b := Button.new()
	b.flat = true
	b.focus_mode = FOCUS_NONE
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	b.position = at.position
	b.size = at.size
	_page.add_child(b)
	return b


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_page.position = ((size - _page.size) / 2.0).floor()
		queue_redraw()


# ---- open and shut

## Whether cards can be changed now: until the round starts, and for someone choosing late.
func cards_open() -> bool:
	return Session.local != null and not game.state.is_empty() \
			and (game.state.phase == RoundRules.Phase.VOTE or game.picks.late_left() > 0.0)


func open(at := "shop") -> void:
	if not game.shop.open() and not cards_open():
		return
	up = true
	column = -1
	tab = at if at == "shop" and game.shop.open() or not cards_open() else "cards"
	_play("click")
	opened.emit()


func close() -> void:
	if up:
		_play("click")
	up = false


func show_tab(name: String) -> void:
	tab = name
	column = -1
	_play("click")


func _play(what: String) -> void:
	if sound:
		sound.play(what)


## Every frame, from ui.gd. `free`: nothing more important is on the screen.
func mind(free: bool) -> void:
	var buying: bool = Session.local != null and game.shop.open()
	if up and not buying and not cards_open():
		up = false
	if up and tab == "shop" and not buying:
		tab = "cards"
	elif up and tab == "cards" and not cards_open():
		tab = "shop"
	visible = up and free
	if not visible:
		_had = PackedByteArray()
		return
	var mine: PackedByteArray = game.shop.of(Session.local.id)[1] if game.shop.of(Session.local.id) else PackedByteArray()
	if _had and mine != _had:
		_play("vote")
	_had = mine
	for category in tiles.size():
		for b: Button in tiles[category]:
			b.visible = tab == "shop"
	for b in cards:
		b.visible = tab == "cards"
	tabs.cards.visible = cards_open()
	tabs.shop.visible = buying
	tabs.shop.position.x = LEFT - 10 + (Look.wall_width("cards", 52) + 60 if cards_open() else 0.0)
	undo_button.visible = tab == "shop" and mine and game.shop.of(Session.local.id)[3]
	reset_button.visible = tab == "cards" and _points() != Cards.ready_made(_hero())
	queue_redraw()
	_face.queue_redraw()


## True if the key was for this page.
func key(event: InputEvent) -> bool:
	if event.is_echo():
		return false
	if event.is_action_pressed("shop"):
		if up:
			close()
		else:
			open()
		return true
	if not visible:
		return false
	if event.is_action_pressed("pause"):
		close()
		return true
	for n in Cards.COUNT:
		if event.is_action("slot_%d" % (n + 1)):
			if event.is_pressed():
				_number(n)
			return true
	return false


func _number(n: int) -> void:
	if tab == "cards":
		if _can_add(n):
			add_point(n)
		else: # full, or nothing left to give: start this one again
			_set_point(n, 0)
	elif column < 0 or column >= tiles.size():
		if n < tiles.size():
			column = n
	elif n < tiles[column].size():
		buy(column, n)
		column = -1
	else:
		column = -1


# ---- buying

func buy(category: int, kind: int) -> void:
	game.shop.buy(category, kind)


func undo() -> void:
	game.shop.undo()


## [level owned, price of the next, 0 if there is none, "" or why not: "other" or "scrap"]
func _offer(category: int, kind: int) -> Array:
	var mine: Array = game.shop.of(Session.local.id)
	if mine.is_empty():
		return [0, 0, "scrap"]
	var owned: int = mine[1][category]
	if owned > 0 and Items.kind_of(owned) != kind:
		return [0, 0, "other"]
	var level := Items.level_of(owned)
	if level >= Items.LEVELS:
		return [level, 0, ""]
	var price := Items.price(category, kind, level + 1)
	return [level, price, "scrap" if price > mine[0] else ""]


# ---- cards

func _hero() -> String:
	return Heroes.hero(game.picks.hero_of(Session.local.id)).get("key", Session.local.hero.key)


func _points() -> PackedByteArray:
	return game.shop.mine(_hero())


static func _sum(points: PackedByteArray) -> int:
	var n := 0
	for p in points:
		n += p
	return n


func _can_add(i: int) -> bool:
	var points := _points().duplicate()
	points[i] += 1
	return Cards.legal(_hero(), points)


func add_point(i: int) -> void:
	if _can_add(i):
		_set_point(i, _points()[i] + 1)


func take_point(i: int) -> void:
	if _points()[i] > 0:
		_set_point(i, _points()[i] - 1)


func _set_point(i: int, to: int) -> void:
	var points := _points().duplicate()
	if points[i] == to:
		return
	points[i] = to
	_play("click")
	game.shop.choose_cards(_hero(), points)


func reset_cards() -> void:
	_play("click")
	game.shop.choose_cards(_hero(), Cards.ready_made(_hero()))


# ---- drawing

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Look.TEAL)
	draw_rect(Rect2(0, _page.position.y + 130, size.x, 754), Look.WALL_TEAL)


func _draw_face() -> void:
	var me: Player = Session.local
	if not me or game.state.is_empty():
		return
	for name: String in tabs:
		if tabs[name].visible:
			var at := Vector2(tabs[name].position.x + 10, 46)
			Look.wall(_face, at, name, 52, Look.BONE if tab == name else Look.DIM if tabs[name].is_hovered() else Look.FAINT)
	Look.plain(_face, Vector2(960, 102), _clock(me), 96, Look.BONE, 0, "black")
	if tab == "shop":
		_draw_items(me)
	else:
		_draw_cards()
	var lit: bool = close_button.is_hovered()
	var wide := Look.wall_width("close", 40)
	Look.wall(_face, Vector2(1840, 948), "close", 40, Look.WHITE if lit else Look.BONE, 1)
	Worn.key(_face, Vector2(1840 - wide - 60, 948), Binds.label("shop"), 40.0, Look.FILL, Look.BONE)


## Seconds until the doors open or you are back; otherwise what is left of the round.
func _clock(me: Player) -> String:
	if game.state.phase == RoundRules.Phase.VOTE:
		return str(ceili(game.state.time_left))
	if game.picks.late_left() > 0.0:
		return str(ceili(game.picks.late_left()))
	if not me.alive:
		return str(maxi(0, ceili(get_parent().hud.back_seconds())))
	var left := ceili(game.state.time_left)
	return "%d:%02d" % [left / 60, left % 60]


func _draw_items(me: Player) -> void:
	var mine: Array = game.shop.of(me.id)
	if mine.is_empty():
		return
	var wide := Look.plain(_face, Vector2(1840, 94), str(mine[0]), 56, Look.BONE, 1, "black")
	Look.icon(_face, "scrap", Vector2(1840 - wide - 40, 74), 46)
	for category in tiles.size():
		var x := LEFT + category * COLUMN
		var on := column == category
		Worn.key(_face, Vector2(x, 178), Binds.label("slot_%d" % (category + 1)), 36.0, Look.BONE if on else Look.LIFT, Look.TEAL if on else Look.DIM)
		Look.caps(_face, Vector2(x + 52, 206), Items.CATEGORIES[category], 26, Look.BONE if on else Look.DIM)
		for kind: int in tiles[category].size():
			_draw_item(category, kind)
	if undo_button.visible:
		Look.wall(_face, Vector2(LEFT, 948), "undo", 40, Look.WHITE if undo_button.is_hovered() else Look.BONE)
	_draw_crew(me)


func _draw_item(category: int, kind: int) -> void:
	var it: Dictionary = Items.ALL[category][kind]
	var b: Button = tiles[category][kind]
	var box := Rect2(b.position, b.size)
	var offer := _offer(category, kind)
	var level: int = offer[0]
	var other: bool = offer[2] == "other"
	var can: bool = offer[2] == "" and offer[1] > 0
	var lit := can and b.is_hovered()
	var ink := Look.TEAL if level > 0 else Look.BONE
	var soft := Color("3b5257") if level > 0 else Look.DIM
	if other:
		ink = Color("6b8286")
		soft = Color("5b7378")
	_face.draw_rect(box, Look.WHITE if lit and level > 0 else Look.BONE if level > 0 else Look.FILL if lit else Look.LIFT)
	Look.icon(_face, it.icon, box.position + Vector2(60, 64), 76, ink)
	Look.plain(_face, box.position + Vector2(116, 50), it.title, 32, ink)
	_words(it.text, box.position + Vector2(116, 82), 290, 23, soft)
	for i in Items.LEVELS:
		var part := Rect2(box.position + Vector2(22 + i * 78, 144), Vector2(72, 34))
		var word := Items.number(it, i + 1)
		var letters := 19 if word.length() > 3 else 22
		if i < level:
			_face.draw_rect(part, Look.TEAL)
			Look.plain(_face, Vector2(part.get_center().x, part.position.y + 25), word, letters, Look.BONE, 0, "black")
		else:
			var next := i == level and lit
			if next:
				_face.draw_rect(part, Color(ink, 0.25))
			_face.draw_rect(part.grow(-1), Color(ink, 1.0 if next else 0.4), false, 2.0)
			Look.plain(_face, Vector2(part.get_center().x, part.position.y + 25), word, letters, ink if next else soft, 0, "black")
	if offer[1] > 0:
		var pay := ink if can else (Color("8d9a96") if level > 0 else Look.FAINT)
		var wide := Look.plain(_face, box.position + Vector2(400, 174), str(offer[1]), 34, pay, 1, "black")
		Look.icon(_face, "scrap", box.position + Vector2(400 - wide - 22, 162), 26, pay)
	if column == category and not other and offer[1] > 0:
		Worn.key(_face, Vector2(box.end.x - 46, box.position.y + 10), Binds.label("slot_%d" % (kind + 1)), 36.0, ink, Look.BONE if level > 0 else Look.TEAL)


## The others of your crew and what they own.
func _draw_crew(me: Player) -> void:
	var ids: Array = game.roster.keys().filter(func(id: int) -> bool: return id != me.id and game.roster[id].crew == me.crew and game.shop.of(id))
	ids.sort()
	for i in mini(ids.size(), 4):
		var at := Vector2(420 + i * 284, 916)
		var hero := Heroes.hero(game.picks.hero_of(ids[i]))
		if hero:
			Faces.draw(_face, hero, Rect2(at, Vector2(72, 92)))
		Worn.row(_face, at + Vector2(84, 40), game.shop.of(ids[i])[1], 38, 6, Look.BONE, Look.LIFT)


func _words(what: String, at: Vector2, wide: float, size_of: int, color: Color) -> void:
	_face.draw_multiline_string(Look.font(), at, what, HORIZONTAL_ALIGNMENT_LEFT, wide, size_of, 4, color)


func _draw_cards() -> void:
	var hero := _hero()
	var all := Cards.list(hero)
	var points := _points()
	var left := Cards.POINTS - _sum(points)
	var wide := Look.plain(_face, Vector2(1840, 94), str(left), 56, Look.BONE if left > 0 else Look.FAINT, 1, "black")
	_face.draw_colored_polygon(Look.arch(Rect2(1840 - wide - 48, 52, 30, 43)), Look.BONE if left > 0 else Look.FAINT)
	for i in all.size():
		_draw_card(i, all[i], points[i])
	if reset_button.visible:
		Look.wall(_face, Vector2(LEFT, 948), "reset", 40, Look.WHITE if reset_button.is_hovered() else Look.BONE)
	var info := Heroes.hero(Heroes.find(hero))
	if info:
		var name_wide := Look.wall_width(info.title, 44)
		Faces.draw(_face, info, Rect2(960 - (name_wide + 110) / 2.0, 908, 88, 116))
		Look.wall(_face, Vector2(960 - (name_wide + 110) / 2.0 + 110, 946), info.title, 44)


func _draw_card(i: int, card: Dictionary, points: int) -> void:
	var b := cards[i]
	var box := Rect2(b.position, b.size)
	var can := _can_add(i)
	var on := points > 0
	var lit := b.is_hovered() and (can or on)
	var ink := Look.TEAL if on else Look.BONE if can else Look.DIM
	var soft := Color("3b5257") if on else Look.DIM if can else Look.FAINT
	_face.draw_rect(box, (Look.WHITE if lit else Look.BONE) if on else Look.FILL if lit else Look.LIFT)
	Look.icon(_face, card.icon, box.position + Vector2(64, 70), 80, ink)
	Look.plain(_face, box.position + Vector2(122, 82), card.title, 34, ink)
	_words(Cards.says(card, points), box.position + Vector2(24, 158), 374, 28, soft)
	for n in Cards.MOST:
		var door := Rect2(box.position + Vector2(26 + n * 50, 252), Vector2(38, 56))
		if n < points:
			_face.draw_colored_polygon(Look.arch(door), ink)
		else:
			Look.outline(_face, Look.arch(door, -2), (Look.BONE if on else Look.LIFT).lerp(ink, 0.45), 3.0)
	Worn.key(_face, Vector2(box.end.x - 46, box.position.y + 10), Binds.label("slot_%d" % (i + 1)), 36.0, Color(ink, 0.14), soft)
