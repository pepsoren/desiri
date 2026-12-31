extends Control
## Who you play: the heroes as doorways, your crew's choices live, your abilities, the lock and the clock.
## The way home is chosen on the next screen, ui/routes.gd. Also shown for a moment to someone who
## joins after the vote.

signal route_wanted ## The route tab.
signal hero_chosen(index: int) ## Looked at, not yet taken.
signal hero_locked(index: int)
signal abilities_wanted ## What they do.

const Look := preload("res://ui/look.gd")
const Heroes := preload("res://main/heroes_link.gd")
const WallButton := preload("res://ui/wall_button.gd")
const Player := preload("res://player/player.gd")
const Worn := preload("res://ui/worn.gd")
const Binds := preload("res://player/binds.gd")
const PadMenu := preload("res://ui/pad_menu.gd")
const Kit := preload("res://abilities/kit.gd")

var game: Node
var looking := -1 ## The hero you are looking at.
var late := false ## Choosing after the vote.
var loadout := false ## The first vote is on: locked, you can still come back here for your cards.
var has_route := false ## The route tab is offered: you have been there.
var role := "" ## The filter, "" for all.
var doors := {} ## hero index -> Button
var lock: WallButton
var route_tab: Button
var abilities_button: Button ## The row of abilities: opens the page that says what they do.
var card_slot := Control.new() ## Bottom right, empty: for what goes with the hero (card sets).
var role_button := Button.new()
var roles := PopupMenu.new()

var _page := Control.new() # 1920x1080, centred
var _face := Control.new() # what is drawn over the doors' buttons
var _round := -1
var _shown: Array = []
var _many := false


func _ready() -> void:
	theme = Look.theme()
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_page.size = Vector2(1920, 1080)
	add_child(_page)
	_face.size = _page.size
	_face.mouse_filter = MOUSE_FILTER_IGNORE
	_face.draw.connect(_draw_face)
	lock = WallButton.new("lock", 50, "amber")
	lock.position = Vector2(780, 932)
	lock.size = Vector2(360, 104)
	lock.focus_mode = FOCUS_NONE
	lock.pressed.connect(func() -> void:
		if looking >= 0:
			hero_locked.emit(looking))
	_page.add_child(lock)
	route_tab = _clear_button(Rect2(1206, 946, 190, 76))
	route_tab.pressed.connect(func() -> void: route_wanted.emit())
	abilities_button = _clear_button(Rect2(80, 900, 660, 160))
	abilities_button.pressed.connect(func() -> void: abilities_wanted.emit())
	card_slot.position = Vector2(1408, 900)
	card_slot.size = Vector2(432, 136)
	card_slot.mouse_filter = MOUSE_FILTER_IGNORE
	_page.add_child(card_slot)
	role_button = _clear_button(Rect2(1560, 40, 290, 68))
	role_button.pressed.connect(func() -> void:
		roles.position = Vector2i(get_screen_transform() * (_page.position + Vector2(1560, 108)))
		roles.popup())
	roles.theme = theme
	roles.add_item("All roles")
	for key: String in Heroes.ROLES:
		roles.add_item(Heroes.ROLES[key])
	roles.index_pressed.connect(choose_role)
	add_child(roles)
	_page.add_child(_face)


func _clear_button(at: Rect2) -> Button:
	var b := Button.new()
	b.flat = true
	b.focus_mode = FOCUS_NONE
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	b.position = at.position
	b.size = at.size
	_page.add_child(b)
	return b


## 0 for every role, then Heroes.ROLES in order.
func choose_role(index: int) -> void:
	role = "" if index == 0 else Heroes.ROLES.keys()[index - 1]
	_shown = []


func clear() -> void:
	looking = -1
	role = ""
	_round = -1
	_shown = []


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_page.position = ((size - _page.size) / 2.0).floor()
		queue_redraw()


func _process(_dt: float) -> void:
	var me: Player = Session.local
	if not me or game.state.is_empty():
		return
	if game.state.round != _round:
		_round = game.state.round
		looking = -1
	var picks: Node = game.picks
	if not visible:
		looking = -1 # next time it opens on the hero you have
		return
	if picks.locked(me.id) or looking < 0:
		looking = picks.hero_of(me.id)
	_lay_out()
	route_tab.visible = has_route and not late
	var held: int = picks.holder(me.crew, looking) if looking >= 0 else 0
	var taken: bool = held != 0 and held != me.id and not game.roster.get(held, {}).get("bot", false)
	var yours: bool = picks.locked(me.id) and looking == picks.hero_of(me.id)
	# Yours already, and reopened: the button takes you back.
	var shut: bool = picks.locked(me.id) and not loadout
	lock.disabled = looking < 0 or shut or taken
	var word := "back" if yours and loadout else "locked" if picks.locked(me.id) else "lock"
	if lock.word != word:
		lock.word = word
	queue_redraw()
	_face.queue_redraw()


## Which doors stand where.
func _lay_out() -> void:
	var all := Heroes.list()
	var want: Array = range(all.size()).filter(func(i: int) -> bool: return role == "" or all[i].role == role)
	var key := [want, all.size()]
	if key == _shown:
		return
	_shown = key
	for b: Button in doors.values():
		b.queue_free()
	doors = {}
	_many = want.size() > 8
	for n in want.size():
		var index: int = want[n]
		var box: Rect2
		if _many:
			var a_row := ceili(want.size() / 2.0) # as many in the one row as in the other, both in the middle
			var here := a_row if n < a_row else want.size() - a_row
			var wide := minf(230.0, floorf((1780.0 - 17.0 * (a_row - 1)) / a_row))
			var x0 := (1920.0 - (here * (wide + 17.0) - 17.0)) / 2.0
			box = Rect2(x0 + n % a_row * (wide + 17.0), 150.0 + n / a_row * 366, wide, 310)
		else: # one row, narrower from the sixth hero on, up to eight
			var wide := minf(332.0, floorf((1780.0 - 25.0 * (want.size() - 1)) / want.size()))
			var x0 := (1920.0 - (want.size() * (wide + 25.0) - 25.0)) / 2.0
			box = Rect2(x0 + n * (wide + 25.0), 150, wide, 640)
		var b := _clear_button(box)
		b.pressed.connect(look.bind(index))
		doors[index] = b
	_page.move_child(_face, -1)


## Click a door.
func look(index: int) -> void:
	var me: Player = Session.local
	if not me or game.picks.locked(me.id):
		return
	looking = index
	hero_chosen.emit(index)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Look.TEAL)
	draw_rect(Rect2(0, _page.position.y + 130, size.x, 754), Look.WALL_TEAL)


func _draw_face() -> void:
	var me: Player = Session.local
	var state: Dictionary = game.state
	if not me or state.is_empty():
		return
	Look.wall(_face, Vector2(80, 46), "loadout" if loadout else "hero", 52)
	var left: float = game.picks.late_left() if late else state.time_left
	Look.plain(_face, Vector2(960, 102), str(ceili(left)), 96, Look.BONE, 0, "black")
	var filter: String = "All roles" if role == "" else Heroes.ROLES[role]
	Look.caps(_face, Vector2(1804, 83), filter, 26, Look.BONE, 1)
	_face.draw_colored_polygon(PackedVector2Array([Vector2(1820, 68), Vector2(1840, 68), Vector2(1830, 81)]), Look.BONE)
	for index: int in doors:
		_draw_door(me, index, Rect2(doors[index].position, doors[index].size))
	_draw_abilities()
	if route_tab.visible:
		var box := Rect2(route_tab.position, route_tab.size)
		_face.draw_rect(box, Look.FILL if PadMenu.lit(route_tab) else Look.LIFT)
		Look.wall(_face, Vector2(box.get_center().x, box.position.y + 24), "route", 28, Look.BONE, 0)


## The crew mates on hero `index`: [who has it locked (0 none), who else looks at it], you left out.
func _mates(me: Player, index: int) -> Array:
	var locked := 0
	var looking_at: Array = []
	for id: int in game.picks.view:
		if id == me.id or game.picks.hero_of(id) != index or game.roster.get(id, {}).get("crew", -1) != me.crew:
			continue
		if game.picks.locked(id):
			locked = id
		else:
			looking_at.append(id)
	looking_at.sort_custom(func(a: int, b: int) -> bool: return int(game.roster[a].bot) < int(game.roster[b].bot))
	return [locked, looking_at]


func _draw_door(me: Player, index: int, box: Rect2) -> void:
	var hero := Heroes.hero(index)
	var mates := _mates(me, index)
	var other: int = mates[0]
	var mine := looking == index and other == 0
	if hero.art:
		var zoom := 1.0 if hero.focus.z >= 1.0 else 1.05 if _many else 1.08
		Look.portrait(_face, hero, box, zoom)
		if other != 0 or game.picks.locked(me.id) and not mine:
			_face.draw_colored_polygon(Look.arch(box), Color(0.031, 0.086, 0.102, 0.52))
	else:
		_face.draw_colored_polygon(Look.arch(box), Color("0a1a1e"))
		Look.plain(_face, Vector2(box.get_center().x, box.get_center().y + 14), "?", 56, Color("3d5a61"), 0, "black")

	var who := 0 # whose name goes at the foot
	if other != 0:
		who = other
		Look.outline(_face, Look.arch(box, -3), Look.BLUE, 6.0, false)
	elif not mine and game.picks.locked(me.id) and game.picks.hero_of(me.id) == index:
		who = me.id
	elif mine:
		who = me.id
		Look.outline(_face, Look.arch(box, -5), Look.BONE, 10.0, false)
	elif mates[1]:
		who = mates[1][0]
		_dashes(Look.arch(box, -3))
	if not mine and PadMenu.lit(doors[index]) and not game.picks.locked(me.id):
		Look.outline(_face, Look.arch(box, -5), Color(Look.BONE, 0.55), 5.0, false) # it can be clicked
	if who != 0:
		var high := 38.0 if _many else 56.0
		var size_of := 22 if _many else 28
		var bar := Rect2(box.position.x, box.end.y - high, box.size.x, high)
		var locked: bool = game.picks.locked(who)
		var ground := Look.BONE if who == me.id else (Look.BLUE if locked else Look.TEAL)
		var ink := Look.TEAL if who == me.id or locked else Look.BLUE
		_face.draw_rect(bar, ground)
		var text: String = "You" if who == me.id else game.roster.get(who, {}).get("name", "")
		if who != me.id and other == 0 and mates[1].size() > 1:
			text += " +%d" % (mates[1].size() - 1)
		var mark := 20.0 if _many else 28.0
		while size_of > 14 and Look.width(text, size_of, "black") + mark + 18 > bar.size.x:
			size_of -= 1
		if Look.width(text, size_of, "black") + mark + 18 > bar.size.x:
			while text.length() > 1 and Look.width(text + "..", size_of, "black") + mark + 18 > bar.size.x:
				text = text.left(-1)
			text += ".."
		var wide := Look.width(text, size_of, "black") + mark + 10
		var x := bar.get_center().x - wide / 2.0
		Look.icon(_face, "lock" if locked else "crew", Vector2(x + mark / 2.0, bar.get_center().y - 1), mark, ink)
		Look.plain(_face, Vector2(x + mark + 10, bar.get_center().y + size_of * 0.36), text, size_of, ink, -1, "black")

	if _many:
		var ink := Look.BONE if hero.art else Look.FAINT
		var whole := Look.width(hero.title, 24) + 26
		var from := box.get_center().x - whole / 2.0
		Look.icon(_face, "role-" + hero.role, Vector2(from + 9, box.end.y + 26), 18, Look.DIM)
		Look.plain(_face, Vector2(from + 26, box.end.y + 35), hero.title, 24, ink)
		return
	var middle := box.get_center().x
	Look.wall(_face, Vector2(middle, box.end.y + 16), hero.title, 38, Color(Look.BONE, 0.68 if other != 0 else 1.0), 0)
	var name_of: String = Heroes.ROLES[hero.role].to_upper()
	var wide := Look.width(name_of, 22, "text", 3) - 3 + 30
	Look.icon(_face, "role-" + hero.role, Vector2(middle - wide / 2.0 + 10, box.end.y + 72), 20, Look.DIM)
	Look.caps(_face, Vector2(middle - wide / 2.0 + 30, box.end.y + 80), name_of, 22, Look.DIM, -1)


func _dashes(line: PackedVector2Array) -> void:
	var on := 22.0
	var off := 14.0
	var run := 0.0 # how far into the current dash or gap
	var drawing := true
	for i in line.size() - 1:
		var from := line[i]
		var step := line[i + 1] - from
		var length := step.length()
		var at := 0.0
		while at < length:
			var span := minf((on if drawing else off) - run, length - at)
			if drawing:
				_face.draw_line(from + step * (at / length), from + step * ((at + span) / length), Look.BLUE, 6.0, true)
			at += span
			run += span
			if run >= (on if drawing else off) - 0.01:
				run = 0.0
				drawing = not drawing


func _draw_abilities() -> void:
	var hero := Heroes.hero(looking)
	if hero.is_empty():
		return
	# side by side, further apart only where two names would touch
	var at: PackedFloat32Array = [139.0]
	var half := 0.0
	for i in hero.abilities.size():
		var was := half
		half = Look.font("text").get_string_size(hero.abilities[i].title, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x / 2.0
		if i > 0:
			at.append(at[i - 1] + maxf(132.0, was + half + 22.0))
	var end := at[-1] + maxf(66.0, half + 8.0)
	abilities_button.size.x = end - abilities_button.position.x + 35.0
	if PadMenu.lit(abilities_button):
		_face.draw_rect(Rect2(abilities_button.position, abilities_button.size), Look.LIFT)
	Worn.key(_face, Vector2(end + 7.0, 906), Binds.label("abilities"), 28.0, Look.FILL, Look.BONE)
	for i in hero.abilities.size():
		var a: Dictionary = hero.abilities[i]
		Look.icon(_face, a.icon, Vector2(at[i], 946), 64)
		Look.plain(_face, Vector2(at[i], 1008), a.title, 23, Look.BONE, 0)
		if a.slot != Kit.WEAPON:
			Look.plain(_face, Vector2(at[i], 1041), Binds.key(hero.key, a.slot), 20, Look.DIM, 0, "black")
