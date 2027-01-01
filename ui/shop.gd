extends Control
## The shop and the cards: one page, two tabs. The shop key opens it while you may buy and puts it away;
## it goes by itself when you no longer may. Mouse, or numbers: the column, then the item (5, then the slot,
## sells). Jump buys what is suggested, reload takes back. A pad moves about it: A buys or sells, or gives a
## card a point, X takes one back, the bumpers change tabs, B puts it away.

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
const PresetList := preload("res://ui/preset_list.gd")
const PadMenu := preload("res://ui/pad_menu.gd")

const COLUMN := 446.0
const WIDE := 422.0
const LEFT := 80.0
const TOP := 204.0 # of the first row of items
const ROW := 92.0
const TALL := 84.0
const SELL := 4 # the column number that stands for your own slots
const SLOT := 96.0
const SLOTS_FROM := 960.0 - (SLOT * Items.SLOTS + 16.0 * (Items.SLOTS - 1)) / 2.0

var game: Node
var sound: Node
var up := false ## Asked for. Shown unless something else covers it.
var tab := "shop" ## or "cards"
var column := -1 ## The heading picked by number, SELL for your slots, -1 none.

var tiles: Array = [] ## Items: [heading][place under it] -> Button
var slots: Array[Button] = [] ## Yours: a press sells what is in it.
var next_button: Button ## Buys what is suggested.
var cards: Array[Button] = []
var tabs := {} ## "shop" and "cards" -> Button
var undo_button: Button
var reset_button: Button
var preset_list := PresetList.new() ## Which of your presets, on the cards tab.
var close_button: Button

var _page := Control.new() # 1920x1080, centred
var _face := Control.new() # drawn over the buttons
var _had := PackedByteArray()


func _ready() -> void:
	theme = Look.theme()
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_page.size = Vector2(1920, 1080)
	add_child(_page)
	for heading in Items.HEADINGS.size():
		tiles.append([])
		for place in Items.SHELF:
			var b := _button(Rect2(LEFT + heading * COLUMN, TOP + place * ROW, WIDE, TALL))
			b.pressed.connect(buy.bind(heading * Items.SHELF + place))
			tiles[heading].append(b)
	for i in Items.SLOTS:
		var b := _button(Rect2(SLOTS_FROM + i * (SLOT + 16.0), 896, SLOT, 164))
		b.pressed.connect(sell.bind(i))
		slots.append(b)
	next_button = _button(Rect2(970, 720, 420, 108))
	next_button.pressed.connect(buy_next)
	for i in Cards.COUNT:
		var b := _button(Rect2(LEFT + i % 4 * COLUMN, 160 + i / 4 * 358, WIDE, 336))
		b.button_mask = MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT
		b.set_meta("pad", func() -> void:
			if _can_add(i):
				add_point(i)
			else: # full, or nothing left to give: start this one again
				_set_point(i, 0))
		b.set_meta("pad_x", take_point.bind(i))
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
	preset_list.position = Vector2(LEFT + 210, 938)
	preset_list.size = Vector2(340, 60)
	_page.add_child(preset_list)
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

## Whether cards can be changed now: until a match's doors first open, and for someone still choosing late.
func cards_open() -> bool:
	return Session.local != null and not game.state.is_empty() \
			and (game.state.phase in [RoundRules.Phase.PICK, RoundRules.Phase.VOTE] and game.state.round == 1 or game.picks.late_left() > 0.0)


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
	for under: Array in tiles:
		for b: Button in under:
			b.visible = tab == "shop"
	for b in slots:
		b.visible = tab == "shop"
	next_button.visible = tab == "shop" and suggested() >= 0
	for b in cards:
		b.visible = tab == "cards"
	tabs.cards.visible = cards_open()
	tabs.shop.visible = buying
	tabs.shop.position.x = LEFT - 10 + (Look.wall_width("cards", 52) + 60 if cards_open() else 0.0)
	undo_button.visible = tab == "shop" and mine and game.shop.of(Session.local.id)[3]
	reset_button.visible = tab == "cards" and _points() != Cards.ready_made(_hero())
	preset_list.shop = game.shop
	preset_list.visible = tab == "cards"
	if tab == "cards":
		preset_list.show_hero(_hero())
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
	if tab == "shop" and (event.is_action("jump") or event.is_action("reload")):
		if event.is_pressed():
			if event.is_action("jump"):
				buy_next()
			else:
				undo()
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
	elif column < 0:
		if n <= SELL:
			column = n
	else:
		if column == SELL:
			if n < Items.SLOTS:
				sell(n)
		elif n < Items.SHELF:
			buy(column * Items.SHELF + n)
		column = -1


# ---- buying

func buy(index: int) -> void:
	game.shop.buy(index)


func sell(slot: int) -> void:
	game.shop.sell(slot)


func undo() -> void:
	game.shop.undo()


func buy_next() -> void:
	var index := suggested()
	if index >= 0:
		buy(index)


## What your slots hold.
func _owned() -> PackedByteArray:
	var mine: Array = game.shop.of(Session.local.id) if Session.local else []
	return mine[1] if mine else Items.none()


## The item to buy next with this hero against these others, -1 when there is nothing left to say.
func suggested() -> int:
	if not Session.local or game.state.is_empty():
		return -1
	var foes := []
	for p: Player in Session.players.values():
		if p.crew != Session.local.crew:
			foes.append(p.hero.key)
	return Rules.advice(_owned(), _hero(), foes)


## [level owned, price of the next, 0 if there is none, "" or why not: "full" (no slot free) or "scrap"]
func _offer(index: int) -> Array:
	var mine: Array = game.shop.of(Session.local.id)
	if mine.is_empty():
		return [0, 0, "scrap"]
	var slot := Items.slot_of(mine[1], index)
	var level := Items.level_of(mine[1][slot]) if slot >= 0 else 0
	var price := Rules.price_after(mine[1], index)
	if price <= 0:
		return [level, 0, "full" if level < Items.LEVELS else ""]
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
			Look.wall(_face, at, name, 52, Look.BONE if tab == name else Look.DIM if PadMenu.lit(tabs[name]) else Look.FAINT)
	var clock := _clock(me)
	Look.plain(_face, Vector2(960, 102), clock, 56 if clock == "OVERTIME" else 96, Look.BONE, 0, "black")
	if tab == "shop":
		_draw_items(me)
	else:
		_draw_cards()
	var lit: bool = PadMenu.lit(close_button)
	var wide := Look.wall_width("close", 40)
	Look.wall(_face, Vector2(1840, 948), "close", 40, Look.WHITE if lit else Look.BONE, 1)
	Worn.key(_face, Vector2(1840 - wide - 60, 948), Binds.pad_name(JOY_BUTTON_B) if Binds.on_pad else Binds.label("shop"), 40.0, Look.FILL, Look.BONE)


## Seconds until the doors open or you are back; otherwise what is left of the round.
func _clock(me: Player) -> String:
	if game.practice: # the tutorial's round has none
		return ""
	if game.state.phase == RoundRules.Phase.VOTE:
		return str(ceili(game.state.time_left))
	if game.picks.late_left() > 0.0:
		return str(ceili(game.picks.late_left()))
	if not me.alive:
		return str(maxi(0, ceili(get_parent().hud.back_seconds())))
	if game.state.overtime:
		return "OVERTIME"
	var left := ceili(game.state.time_left)
	return "%d:%02d" % [left / 60, left % 60]


func _draw_items(me: Player) -> void:
	var mine: Array = game.shop.of(me.id)
	if mine.is_empty():
		return
	var wide := Look.plain(_face, Vector2(1840, 94), str(mine[0]), 56, Look.BONE, 1, "black")
	Look.icon(_face, "scrap", Vector2(1840 - wide - 40, 74), 46)
	var next := suggested()
	for heading in tiles.size():
		var x := LEFT + heading * COLUMN
		var on := column == heading
		Worn.key(_face, Vector2(x, 154), Binds.label("slot_%d" % (heading + 1)), 36.0, Look.BONE if on else Look.LIFT, Look.TEAL if on else Look.DIM)
		Look.caps(_face, Vector2(x + 52, 182), Items.HEADINGS[heading], 26, Look.BONE if on else Look.DIM)
		for place in Items.SHELF:
			_draw_item(heading, place, heading * Items.SHELF + place == next)
	_draw_detail(mine, next)
	if next >= 0:
		_draw_next(next)
	_draw_slots(mine)
	if undo_button.visible:
		var ink := Look.WHITE if PadMenu.lit(undo_button) else Look.BONE
		var at := Look.wall(_face, Vector2(LEFT, 948), "undo", 40, ink)
		Worn.key(_face, Vector2(LEFT + at + 20, 950), Binds.label("reload"), 36.0, Look.LIFT, Look.DIM)
	_draw_crew(me)


## A row: the picture, the name and what the next level costs. Yours are pale, with their levels as marks.
func _draw_item(heading: int, place: int, next: bool) -> void:
	var index := heading * Items.SHELF + place
	var it: Dictionary = Items.ALL[index]
	var b: Button = tiles[heading][place]
	var box := Rect2(b.position, b.size)
	var offer := _offer(index)
	var level: int = offer[0]
	var can: bool = offer[2] == "" and offer[1] > 0
	var lit := PadMenu.lit(b)
	var ink := Look.TEAL if level > 0 else Look.BONE if can else Look.FAINT
	_face.draw_rect(box, (Look.WHITE if lit else Look.BONE) if level > 0 else Look.FILL if lit else Look.LIFT)
	Look.icon(_face, it.icon, box.position + Vector2(46, 42), 58, ink)
	Look.plain(_face, box.position + Vector2(90, 43 if level > 0 else 53), it.title, 29, ink)
	if level > 0:
		for i in Items.LEVELS:
			_face.draw_rect(Rect2(box.position + Vector2(90 + i * 30, 57), Vector2(25, 9)), Color(Look.TEAL, 1.0 if i < level else 0.22))
	if offer[1] > 0:
		var pay := ink if can else (Color("6f8285") if level > 0 else Look.FAINT)
		var wide := Look.plain(_face, box.position + Vector2(404, 54), str(offer[1]), 32, pay, 1, "black")
		Look.icon(_face, "scrap", box.position + Vector2(404 - wide - 21, 43), 24, pay)
	if next:
		_face.draw_rect(box.grow(2), Look.AMBER, false, 4.0)
	if column == heading:
		Worn.key(_face, box.position + Vector2(262, 24), Binds.label("slot_%d" % (place + 1)), 36.0, Look.TEAL if level > 0 else Look.BONE, Look.BONE if level > 0 else Look.TEAL)


## The item under the pointer, in the slot or in the list; else the suggested one.
func _draw_detail(mine: Array, next: int) -> void:
	var index := next
	var from_slot := -1
	for heading in tiles.size():
		for place in Items.SHELF:
			if PadMenu.lit(tiles[heading][place]):
				index = heading * Items.SHELF + place
	for i in slots.size():
		if PadMenu.lit(slots[i]) and mine[1][i] > 0:
			index = Items.index_of(mine[1][i])
			from_slot = i
	if index < 0:
		return
	var it: Dictionary = Items.ALL[index]
	var offer := _offer(index)
	var level: int = offer[0]
	var box := Rect2(LEFT, 676, 860, 196)
	_face.draw_rect(box, Look.LIFT)
	Look.icon(_face, it.icon, box.position + Vector2(74, 72), 104, Look.BONE)
	Look.plain(_face, box.position + Vector2(150, 56), it.title, 40, Look.BONE, -1, "black")
	Look.plain(_face, box.position + Vector2(150, 100), it.text, 28, Look.DIM)
	for i in Items.LEVELS:
		var part := Rect2(box.position + Vector2(150 + i * 148, 122), Vector2(138, 54))
		var word := Items.number(it, i + 1)
		var ink := Look.BONE
		if i < level:
			_face.draw_rect(part, Look.BONE)
			ink = Look.TEAL
		else:
			_face.draw_rect(part.grow(-1), Color(Look.BONE, 1.0 if i == level else 0.25), false, 2.0)
			ink = Look.BONE if i == level else Look.FAINT
		Look.plain(_face, Vector2(part.get_center().x, part.position.y + 37), word, 27, ink, 0, "black")
	var right := box.position + Vector2(836, 56)
	if from_slot >= 0:
		Look.caps(_face, right + Vector2(0, -2), "sells for %d" % _refund(mine, from_slot), 22, Look.DIM, 1)
	elif offer[1] > 0:
		var pay: Color = Look.BONE if offer[2] == "" else Look.FAINT
		var wide := Look.plain(_face, right, str(offer[1]), 40, pay, 1, "black")
		Look.icon(_face, "scrap", right + Vector2(-wide - 24, -14), 30, pay)
	else:
		Look.caps(_face, right + Vector2(0, -2), "no slot" if offer[2] == "full" else "full", 22, Look.DIM, 1)


## The one main action: what to buy next, for whoever does not want to think about it.
func _draw_next(next: int) -> void:
	var it: Dictionary = Items.ALL[next]
	var offer := _offer(next)
	var can: bool = offer[2] == ""
	var box := Rect2(next_button.position, next_button.size)
	Look.caps(_face, box.position + Vector2(2, -16), "next", 24, Look.DIM)
	Worn.key(_face, Vector2(box.position.x + 100, box.position.y - 42), "" if Binds.on_pad else Binds.label("jump"), 32.0, Look.LIFT, Look.DIM) # a pad's A takes what it is on
	var shape := Look.pill(box)
	var ink := Look.TEAL if can else Look.DIM
	if can:
		_face.draw_colored_polygon(shape, Look.AMBER.lightened(0.18) if PadMenu.lit(next_button) else Look.AMBER)
	else:
		Look.outline(_face, shape, Color(Look.AMBER, 0.55), 3.0)
	Look.icon(_face, it.icon, box.position + Vector2(56, 54), 68, ink)
	Look.plain(_face, box.position + Vector2(108, 48), it.title, 32, ink, -1, "black")
	Look.icon(_face, "scrap", box.position + Vector2(121, 76), 24, ink)
	Look.plain(_face, box.position + Vector2(140, 86), str(offer[1]), 28, ink, -1, "black")


func _refund(mine: Array, slot: int) -> int:
	return mine[4][slot] if slot < mine[4].size() else 0


## Yours, along the bottom: a press sells.
func _draw_slots(mine: Array) -> void:
	var picking := column == SELL
	Worn.key(_face, Vector2(SLOTS_FROM - 62, 926), Binds.label("slot_%d" % (SELL + 1)), 36.0, Look.BONE if picking else Look.LIFT, Look.TEAL if picking else Look.DIM)
	for i in slots.size():
		var owned: int = mine[1][i]
		var at := slots[i].position + Vector2(0, 4)
		var lit := PadMenu.lit(slots[i]) and owned > 0
		Worn.slot(_face, at, owned, SLOT, Look.TEAL if owned > 0 else Look.BONE, Look.WHITE if lit else Look.BONE if owned > 0 else Look.LIFT)
		if owned == 0:
			continue
		# the marks under the pale box, readable on the dark ground
		for n in Items.LEVELS:
			var each := (SLOT - 4.0) / 3.0
			_face.draw_rect(Rect2(at.x + n * (each + 2), at.y + SLOT + 3, each, 9.6), Color(Look.BONE, 1.0 if n < Items.level_of(owned) else 0.22))
		var under := Vector2(at.x + SLOT / 2.0, at.y + SLOT + 46)
		if picking: # the key in place of the word
			Worn.key(_face, under - Vector2(46, 26), Binds.label("slot_%d" % (i + 1)), 32.0, Look.BONE, Look.TEAL)
			Look.plain(_face, under + Vector2(18, 0), str(_refund(mine, i)), 24, Look.BONE, 0)
		else:
			Look.plain(_face, under, "sell %d" % _refund(mine, i), 24, Look.WHITE if lit else Look.DIM, 0)


## The others of your crew and what they own.
func _draw_crew(me: Player) -> void:
	var ids: Array = game.roster.keys().filter(func(id: int) -> bool: return id != me.id and game.roster[id].crew == me.crew and game.shop.of(id))
	ids.sort()
	if ids:
		Look.caps(_face, Vector2(1840, 696), "crew", 24, Look.DIM, 1)
	for i in mini(ids.size(), 4):
		var at := Vector2(1632, 710 + i * 42)
		var hero := Heroes.hero(game.picks.hero_of(ids[i]))
		if hero:
			Faces.draw(_face, hero, Rect2(at, Vector2(30, 38)))
		Worn.row(_face, at + Vector2(48, 1), game.shop.of(ids[i])[1], 32, 10, Look.BONE, Look.LIFT)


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
		Look.wall(_face, Vector2(LEFT, 948), "reset", 40, Look.WHITE if PadMenu.lit(reset_button) else Look.BONE)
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
	var lit := PadMenu.lit(b) and (can or on)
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
