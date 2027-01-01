extends Control
## The first screen, over the live picture of main/menu_stage.gd: the logo, Play, four words, and one amber half pill
## out of the screen's edge that glides to the word you are on. Over Solo it grows long and holds what is played
## alone. When a page comes out, all of it slides off; the shade over the picture stays.

signal play_pressed ## Onto the shared server, or the crew's game.
signal games_pressed
signal bots_pressed ## A match on this machine alone.
signal practice_pressed ## The practice yard.
signal tutorial_pressed
signal heroes_pressed
signal settings_pressed
signal quit_pressed
signal leave_pressed ## Out of the crew.
signal cancel_pressed ## Not to join after all.
signal crate_pressed ## To the crates not opened yet.
signal map_chosen(key: String) ## For a match on this machine.

const Look := preload("res://ui/look.gd")
const Shape := preload("res://ui/shape.gd")
const Glide := preload("res://ui/glide.gd")
const Drop := preload("res://ui/drop.gd")
const PadMenu := preload("res://ui/pad_menu.gd")
const Door := preload("res://net/door.gd")
const Version := preload("res://net/version.gd")
const Binds := preload("res://player/binds.gd")
const CrateIcon := preload("res://ui/crate/icon.gd")

const WORDS := [["play", 352.0, 150.0, 420.0, 118], ["games", 560.0, 84.0, 360.0, 60], ["solo", 680.0, 84.0, 920.0, 60],
		["heroes", 800.0, 84.0, 390.0, 60], ["settings", 920.0, 84.0, 440.0, 60]] ## [word, top, height, the pill's length, size]
const PLAY := 0
const SOLO := 2
const LEFT := 96.0
const STEP_OUT := 10.0 ## The word on the pill stands this far further in.
const AWAY := -620.0 ## Where all of it goes when a page comes out.


## One of the words: ink and a step in while the pill is under it.
class Word extends Button:
	var word := ""
	var letters := 60
	var on := Glide.new(0.0, 0.38) ## How far it has stepped.
	var under := 0.0: ## How much of it the pill is behind, and so how dark its letters are.
		set(share):
			if share != under:
				under = share
				queue_redraw()
	var hot := false: ## The best one to press just now.
		set(yes):
			hot = yes
			queue_redraw()

	func _init(says: String, size_of: int) -> void:
		word = says
		letters = size_of
		for state: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		set_meta("pad_plain", true) # the pill says where the pad is

	func say(to: String) -> void:
		if to != word:
			word = to
			queue_redraw()

	func _draw() -> void:
		var rest := Look.AMBER if hot else Look.BONE
		if disabled:
			rest = Color(Look.BONE, 0.42)
		var color := rest.lerp(Look.BONE if disabled else Look.TEAL, under)
		Shape.wall(self, Vector2(LEFT + on.value * STEP_OUT, size.y / 2.0), word, letters, color)

	func _process(dt: float) -> void:
		if on.step(dt):
			queue_redraw()


var door: Door ## What is known of the shared server.
var message := Label.new()
var name_field := LineEdit.new()
var name_button := Button.new()
var name_box := Control.new()
var play_button: Word
var games_button: Word
var solo_button: Word
var heroes_button: Word
var _settings: Word
var solo_box := Control.new() ## What the long pill holds.
var tutorial_button: Button
var practice_button: Button
var bots_button: Button
var map_list: Drop ## The map for Bots.
var quit_button: Button
var leave_button: Button
var cancel_button: Button
var crate_button := Button.new() ## Only there while a crate waits.
var locker: RefCounted ## main/locker.gd: looked at live, since grapple may answer after the menu stands.
var solo_open := false

var waits_for := "": set = set_waits ## In a crew somebody else leads: their name.
var crewed := false: set = set_crewed
var social_there := false: set = set_social_there ## With friends, the name moves down out of the tab's way.
var others := 0: set = set_others ## People in players' own games, for the number under Play.
var joining := false: set = set_joining
var tutorial_hot := false: set = set_tutorial_hot

var _shade := Control.new()
var _tags := Control.new()
var _home := Control.new()
var _words: Array[Word] = []
var _at := PLAY ## The word the pill is under.
var _map_shown := false
var _home_up := true
var _shown_name := ""
var _named := {} # key -> [Glide, tag] of the names over the crew
var _pill_top := Glide.new(0.0, 0.38)
var _pill_tall := Glide.new(0.0, 0.38)
var _pill_long := Glide.new(0.0, 0.45)
var _pill_lit := Glide.new(1.0, 0.2) # amber or, over a Play that cannot be pressed, dull
var _solo_in := Glide.new(0.0, 0.2)
var _map_in := Glide.new(0.0, 0.2)
var _slid := Glide.new(0.0, 0.55)
var _seen := Glide.new(1.0, 0.3)
var _dim := Glide.new(1.0, 0.5)
var _crates := [] # what the crate button says: [crates, level, can be opened]


func _ready() -> void:
	theme = Look.theme()
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for c: Control in [_tags, _shade, _home]:
		c.mouse_filter = MOUSE_FILTER_IGNORE
		c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		add_child(c)
	_tags.draw.connect(_draw_tags)
	_shade.draw.connect(_draw_shade)
	_home.draw.connect(_draw_home)

	for i in WORDS.size():
		var w := Word.new(WORDS[i][0], WORDS[i][4])
		_home.add_child(w)
		_words.append(w)
		w.mouse_entered.connect(_point.bind(i))
		w.focus_entered.connect(_point.bind(i))
	play_button = _words[0]
	games_button = _words[1]
	solo_button = _words[2]
	heroes_button = _words[3]
	_settings = _words[4]
	play_button.pressed.connect(func() -> void: play_pressed.emit())
	games_button.pressed.connect(func() -> void: games_pressed.emit())
	solo_button.pressed.connect(func() -> void:
		_point(SOLO)
		if PadMenu.keys:
			tutorial_button.grab_focus())
	heroes_button.pressed.connect(func() -> void: heroes_pressed.emit())
	_settings.pressed.connect(func() -> void: settings_pressed.emit())

	solo_box.mouse_filter = MOUSE_FILTER_IGNORE
	solo_box.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_home.add_child(solo_box)
	tutorial_button = _plain(solo_box, "Tutorial", 28, 800, Look.TEAL, func() -> void: tutorial_pressed.emit())
	practice_button = _plain(solo_box, "Practice", 28, 800, Look.TEAL, func() -> void: practice_pressed.emit())
	bots_button = _plain(solo_box, "Bots", 28, 800, Look.TEAL, func() -> void: bots_pressed.emit())
	map_list = Drop.new(MapData.MAPS.map(func(key: String) -> String: return MapData.TITLES[key]), Vector2(200, 56), true)
	map_list.item_selected.connect(func(i: int) -> void: map_chosen.emit(MapData.MAPS[i]))
	map_list.hide()
	solo_box.add_child(map_list)
	for b: Button in [tutorial_button, practice_button, bots_button, map_list]:
		b.mouse_entered.connect(_point.bind(SOLO))
		b.focus_entered.connect(_point.bind(SOLO))
	for b: Button in [tutorial_button, practice_button]:
		b.mouse_entered.connect(func() -> void: _map_shown = false)
		b.focus_entered.connect(func() -> void: _map_shown = false)
	bots_button.mouse_entered.connect(func() -> void: _map_shown = true)
	bots_button.focus_entered.connect(func() -> void: _map_shown = true)

	quit_button = _plain(_home, "quit", 30, 0, Color(Look.BONE, 0.85), func() -> void: quit_pressed.emit())
	leave_button = _plain(_home, "leave", 30, 0, Color(Look.BONE, 0.85), func() -> void: leave_pressed.emit())
	leave_button.hide()
	cancel_button = _plain(_home, "Cancel", 21, 800, Look.BONE, func() -> void: cancel_pressed.emit())
	cancel_button.hide()

	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		name_button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	name_button.pressed.connect(func() -> void: open_name(not name_box.visible))
	name_button.draw.connect(_draw_name)
	for s: Signal in [name_button.mouse_entered, name_button.mouse_exited, name_button.focus_entered, name_button.focus_exited]:
		s.connect(name_button.queue_redraw)
	_home.add_child(name_button)
	for state: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		crate_button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	crate_button.hide()
	crate_button.pressed.connect(func() -> void: crate_pressed.emit())
	crate_button.draw.connect(_draw_crates)
	for s: Signal in [crate_button.mouse_entered, crate_button.mouse_exited, crate_button.focus_entered, crate_button.focus_exited]:
		s.connect(crate_button.queue_redraw)
	_home.add_child(crate_button)
	for b: Button in [quit_button, leave_button, name_button, cancel_button, crate_button]:
		b.focus_entered.connect(_point.bind(PLAY))

	name_box.size = Vector2(400, 96)
	name_box.hide()
	name_box.draw.connect(func() -> void: Shape.block(name_box, Rect2(Vector2.ZERO, name_box.size), Look.LIFT, [24, 24, 24, 24], 0.0, 40.0, Color(0, 0, 0, 0.3)))
	name_field.position = Vector2(32, 20)
	name_field.size = Vector2(336, 56)
	name_field.max_length = 16
	name_field.text_submitted.connect(func(_t: String) -> void: open_name(false))
	name_box.add_child(name_field)
	_home.add_child(name_box)

	message.add_theme_color_override("font_color", Look.AMBER)
	message.add_theme_font_override("font", Look.inter(700, 23))
	message.add_theme_font_size_override("font_size", 23)
	message.hide()
	_home.add_child(message)

	visibility_changed.connect(_appear)
	resized.connect(_place)
	if door:
		door.changed.connect(_heard)
		_heard()
	_place()
	_pill(true)


## A button that is only its words, underlined while it is the one. `weight` 0: the heading letters.
func _plain(on: Control, word: String, tall: int, weight: int, color: Color, pressed: Callable) -> Button:
	var b := Button.new()
	for state: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	b.set_meta("says", word)
	b.set_meta("pad_plain", weight > 0 and color == Look.TEAL)
	b.size = Vector2(Shape.wall_width(word, tall) if weight == 0 else Shape.text_width(word, tall, weight), 84 if tall >= 28 else 40)
	b.draw.connect(func() -> void:
		var lit := PadMenu.marked(b)
		var middle := b.size.y / 2.0
		if weight == 0:
			Shape.wall(b, Vector2(0, middle), word, tall, Look.AMBER if lit else color)
			return
		if b == tutorial_button and tutorial_hot: # the one to press first
			Shape.block(b, Rect2(-16, middle - 25, b.size.x + 32, 50), Look.BONE, [25, 25, 25, 25])
		var base := roundf(middle + tall * 0.36)
		Shape.text(b, Vector2(0, base), word, tall, color, weight)
		if lit:
			b.draw_rect(Rect2(0, base + 8, b.size.x, 4), color))
	for s: Signal in [b.mouse_entered, b.mouse_exited, b.focus_entered, b.focus_exited]:
		s.connect(b.queue_redraw)
	b.pressed.connect(pressed)
	on.add_child(b)
	return b


func _low() -> float: # how far the column sits down on a screen taller than 16:9
	return maxf(0.0, size.y - 1080.0)


func _place() -> void:
	var down := roundf(_low() * 0.5)
	for i in WORDS.size():
		var w := _words[i]
		w.position = Vector2(0, WORDS[i][1] + down)
		w.size = Vector2(LEFT + STEP_OUT + Shape.wall_width(w.word, w.letters) + 30, WORDS[i][2])
	var x := 330.0
	for b: Button in [tutorial_button, practice_button, bots_button]:
		b.position = Vector2(x, 680 + down)
		x += b.size.x + 44.0
	map_list.position = Vector2(x - 8, 694 + down)
	quit_button.position = Vector2(size.x - 46 - quit_button.size.x, size.y - 91)
	leave_button.position = Vector2(quit_button.position.x - 52 - leave_button.size.x, quit_button.position.y)
	message.position = Vector2(98, 513 + down)
	_place_cancel()
	_place_crates()
	_place_name()
	_tags.queue_redraw()
	_shade.queue_redraw()
	_home.queue_redraw()


func _place_cancel() -> void:
	cancel_button.position = Vector2(message.position.x + message.get_minimum_size().x + 28, message.position.y - 6)


func _place_name() -> void:
	if social_there: # the top right is the tab's
		name_button.size = Vector2(Shape.text_width(_shown_name, 22) + 24, 44)
		name_button.position = Vector2(quit_button.position.x - 44 - name_button.size.x, size.y - 71)
		name_box.position = Vector2(size.x - 46 - name_box.size.x, size.y - 190)
	else:
		name_button.size = Vector2(Look.width(_shown_name, 32) + 130, 62)
		name_button.position = Vector2(size.x - 60 - name_button.size.x, 44)
		name_box.position = Vector2(size.x - 46 - name_box.size.x, 40)
	name_button.queue_redraw()


# ---- crates that wait

func _mind_crates() -> void:
	var now := [locker.crates, locker.level, locker.can_open()] if locker and locker.on and locker.crates > 0 else []
	if now == _crates:
		return
	_crates = now
	crate_button.visible = not now.is_empty()
	if now:
		crate_button.disabled = not now[2]
		crate_button.focus_mode = FOCUS_ALL if now[2] else FOCUS_NONE
		_place_crates()
	_links()


func _crate_words() -> String:
	return "Level %d" % _crates[1] if _crates[2] else "No new skins yet"


func _place_crates() -> void:
	if _crates:
		var wide := 88.0 + Shape.text_width(str(_crates[0]), 30, 800) + 18.0 + Shape.text_width(_crate_words(), 22, 700) + 28.0
		crate_button.size = Vector2(wide, 64)
		crate_button.position = Vector2(size.x - 46 - wide, size.y - 170)
		crate_button.queue_redraw()


func _draw_crates() -> void:
	if not _crates:
		return
	var lit: bool = PadMenu.marked(crate_button) and _crates[2]
	var faint := 1.0 if _crates[2] else 0.55
	Shape.block(crate_button, Rect2(Vector2.ZERO, crate_button.size), Color(Look.FILL if lit else Look.TEAL, 0.95 if lit else 0.816), [32, 32, 32, 32])
	CrateIcon.draw(crate_button, Rect2(28, 11, 44, 41), faint)
	var x := 88.0
	x += Shape.text(crate_button, Vector2(x, 43), str(_crates[0]), 30, Color(Look.WHITE if lit else Look.BONE, faint), 800) + 18.0
	Shape.text(crate_button, Vector2(x, 40), _crate_words(), 22, Look.BONE if lit else Look.DIM)


# ---- the pill

## The pill goes under a word.
func _point(word: int) -> void:
	if map_list.opened():
		word = SOLO
	_at = word
	if word != SOLO:
		_map_shown = false
	_pill()


## Back under Play.
func rest() -> void:
	_point(PLAY)


func pill_on() -> int:
	return _at


## The word the pill is under, where the keys begin.
func word_on() -> Button:
	return _words[_at]


func _pill(at_once := false) -> void:
	var down := roundf(_low() * 0.5)
	var word: Array = WORDS[_at]
	var long: float = word[3]
	if _at == PLAY: # Waiting is longer than Play
		long = maxf(long, LEFT + STEP_OUT + Shape.wall_width(play_button.word, play_button.letters) + 70)
	var dull := _at == PLAY and play_button.disabled
	for g: Array in [[_pill_top, word[1] + down], [_pill_tall, word[2]], [_pill_long, long], [_pill_lit, 0.0 if dull else 1.0]]:
		if at_once:
			g[0].jump(g[1])
		else:
			g[0].to(g[1])
	for i in _words.size():
		var there := 1.0 if i == _at else 0.0
		if at_once:
			_words[i].on.jump(there)
		else:
			_words[i].on.to(there)
		_words[i].queue_redraw()
	var open := _at == SOLO and _home_up
	if open != solo_open:
		solo_open = open
		_solo_in.to(1.0 if open else 0.0, 0.18 if open else 0.0)
		solo_box.focus_behavior_recursive = FOCUS_BEHAVIOR_INHERITED if open else FOCUS_BEHAVIOR_DISABLED
		solo_box.mouse_behavior_recursive = MOUSE_BEHAVIOR_INHERITED if open else MOUSE_BEHAVIOR_DISABLED
	_links()
	_ink()
	_home.queue_redraw()


## A word darkens as the amber comes behind it, never before: ink on the scene could not be read.
func _ink() -> void:
	for w in _words:
		var half := w.size.y * 0.22 # of the letters, about their middle
		var middle := w.position.y + w.size.y / 2.0
		var covered := minf(middle + half, _pill_top.value + _pill_tall.value) - maxf(middle - half, _pill_top.value)
		w.under = clampf(covered / (half * 2.0), 0.0, 1.0)


## Keys go up and down the words, and from Solo into what it holds.
func _links() -> void:
	for i in _words.size():
		var w := _words[i]
		if i > 0:
			w.focus_neighbor_top = w.get_path_to(_words[i - 1])
		w.focus_neighbor_bottom = w.get_path_to(_words[i + 1] if i + 1 < _words.size() else quit_button)
		w.focus_neighbor_left = w.get_path_to(w)
	quit_button.focus_neighbor_top = quit_button.get_path_to(crate_button if crate_button.visible and not crate_button.disabled else _settings)
	crate_button.focus_neighbor_top = crate_button.get_path_to(_settings)
	crate_button.focus_neighbor_left = crate_button.get_path_to(_settings)
	crate_button.focus_neighbor_bottom = crate_button.get_path_to(quit_button)
	solo_button.focus_neighbor_right = solo_button.get_path_to(tutorial_button)
	var row := [solo_button, tutorial_button, practice_button, bots_button, map_list]
	for i in range(1, row.size()):
		var b: Button = row[i]
		b.focus_neighbor_left = b.get_path_to(row[i - 1])
		b.focus_neighbor_right = b.get_path_to(row[mini(i + 1, row.size() - 1 if map_list.visible else row.size() - 2)])
		b.focus_neighbor_top = b.get_path_to(games_button)
		b.focus_neighbor_bottom = b.get_path_to(heroes_button)


# ---- what is said and known

## A page is out, or all of this is there again.
func home(yes: bool) -> void:
	if yes == _home_up:
		return
	_home_up = yes
	_slid.to(0.0 if yes else AWAY)
	_seen.to(1.0 if yes else 0.0)
	_home.focus_behavior_recursive = FOCUS_BEHAVIOR_INHERITED if yes else FOCUS_BEHAVIOR_DISABLED
	_home.mouse_behavior_recursive = MOUSE_BEHAVIOR_INHERITED if yes else MOUSE_BEHAVIOR_DISABLED
	if not yes:
		open_name(false)
		map_list.show_list(false)
	_point(PLAY)


func is_home() -> bool:
	return _home_up


## The friends' list is out: less shade over the picture.
func dim(less: bool) -> void:
	_dim.to(0.62 if less else 1.0)


## Coming back from a match or starting: it all slides in from a little way off.
func _appear() -> void:
	map_list.show_list(false)
	open_name(false)
	if not is_visible_in_tree():
		return
	_slid.jump(-60.0 if _home_up else AWAY)
	_slid.to(0.0 if _home_up else AWAY)
	_seen.jump(0.0)
	_seen.to(1.0 if _home_up else 0.0)
	_point(PLAY)
	_pill(true)


func open_name(yes: bool) -> void:
	if yes == name_box.visible:
		return
	name_box.visible = yes
	crate_button.modulate.a = 0.0 if yes and social_there else 1.0 # the box opens over it
	name_button.visible = not yes or social_there
	if yes:
		name_field.grab_focus()
		name_field.caret_column = name_field.text.length()
	else:
		if name_field.has_focus():
			name_field.release_focus()
			if PadMenu.keys:
				name_button.grab_focus()


func show_map(key: String) -> void:
	map_list.selected = MapData.MAPS.find(key)


func say(text: String) -> void:
	message.text = text
	message.visible = text != ""
	_place_cancel()
	_home.queue_redraw()


func set_waits(who: String) -> void:
	if who == waits_for:
		return
	waits_for = who
	_heard()


func set_crewed(yes: bool) -> void:
	if yes == crewed:
		return
	crewed = yes
	_heard()
	if leave_button:
		leave_button.visible = yes and not social_there


func set_social_there(yes: bool) -> void:
	social_there = yes
	if leave_button:
		leave_button.visible = crewed and not yes
		_place_name()
		if not yes: # the name is what is above Play
			play_button.focus_neighbor_top = play_button.get_path_to(name_button)


func set_others(count: int) -> void:
	if count != others:
		others = count
		_home.queue_redraw()


func set_joining(yes: bool) -> void:
	joining = yes
	if cancel_button:
		cancel_button.visible = yes
		_place_cancel()


func set_tutorial_hot(yes: bool) -> void:
	tutorial_hot = yes
	if tutorial_button:
		tutorial_button.queue_redraw()


## The shared server is there or not: under the big word, and in which one is the best to press.
func _heard() -> void:
	if not door or not play_button:
		return
	var leading := crewed and waits_for == "" # the crew's own game: the shared server has no say in it
	var old := door.state == Door.State.OLD and not leading
	var shut := not leading and (door.state in [Door.State.AWAY, Door.State.FULL] or old and door.link == "")
	play_button.say("waiting" if waits_for else "update" if old and door.link else "play")
	play_button.disabled = waits_for != "" or shut
	solo_button.hot = play_button.disabled and waits_for == ""
	play_button.queue_redraw()
	solo_button.queue_redraw()
	_place()
	_pill()


## What stands under Play: [words, the dot's colour].
func number() -> Array:
	if waits_for:
		return [Shape.cut(waits_for, 23, 260) + " starts", Look.BLUE]
	if not door:
		return ["", Look.DIM]
	var there := door.people + others
	match door.state:
		Door.State.OPEN:
			return ["%d playing" % there if there else "Online", Look.BLUE]
		Door.State.FULL:
			return ["Full", Look.DIM]
		Door.State.AWAY:
			return ["%d playing" % others, Look.BLUE] if others else ["Offline", Look.DIM]
		Door.State.OLD:
			return ["New version" if door.link else "Old version", Look.DIM]
	return ["%d playing" % others, Look.BLUE] if others else ["", Look.DIM]


# ---- the names over the crew

## [{key, name, you, at}] with `at` on the screen, over each head.
func show_tags(list: Array) -> void:
	var there := {}
	for tag: Dictionary in list:
		there[tag.key] = true
		if not _named.has(tag.key):
			var glide := Glide.new(0.0, 0.45)
			glide.to(1.0, 0.25)
			_named[tag.key] = [glide, tag]
		else:
			_named[tag.key][0].to(1.0)
			_named[tag.key][1] = tag
	for key: Variant in _named:
		if not there.has(key):
			_named[key][0].to(0.0)
	if not _named.is_empty():
		_tags.queue_redraw()


## The names now on the screen.
func named() -> Array:
	var out := []
	for key: Variant in _named:
		if _named[key][0].goal > 0.0:
			out.append(_named[key][1].name)
	return out


func _draw_tags() -> void:
	for key: Variant in _named:
		var share: float = _named[key][0].value
		var tag: Dictionary = _named[key][1]
		if share <= 0.0:
			continue
		var word := Shape.cut(tag.name, 25, 260, 800)
		var wide := Shape.text_width(word, 25, 800) + 40.0
		var at: Vector2 = tag.at + Vector2(0, 14.0 * (1.0 - share))
		var box := Rect2(roundf(at.x - wide / 2.0), roundf(at.y - 47.0), roundf(wide), 47)
		Shape.block(_tags, box, Color(Look.TEAL, 0.816 * share), [24, 24, 24, 24])
		Shape.text(_tags, Vector2(box.get_center().x, box.position.y + 32), word, 25,
				Color(Look.BLUE if tag.you else Look.BONE, share), 800, 0)


# ---- drawing

func _draw_shade() -> void:
	var full := Look.TEAL
	Shape.slope(_shade, Rect2(0, 0, 883, size.y), [[0.0, Color(full, 0.941)], [384.0 / 883.0, Color(full, 0.722)], [1.0, Color(full, 0.0)]])
	Shape.slope(_shade, Rect2(0, size.y - 238, size.x, 238), [[0.0, Color(full, 0.565)], [1.0, Color(full, 0.0)]], false)


func _draw_home() -> void:
	var logo := Look.picture("res://ui/art/logo.png")
	_home.draw_texture_rect(logo, Rect2(LEFT, 72 + roundf(_low() * 0.25), 360, 360.0 * logo.get_height() / logo.get_width()), false)
	var down := roundf(_low() * 0.5)
	var color := Look.FILL.lerp(Look.AMBER, _pill_lit.value)
	Shape.half_pill(_home, Rect2(-2, _pill_top.value, _pill_long.value + 2, _pill_tall.value), color)
	if not message.visible:
		var said := number()
		if said[0]:
			Shape.disc(_home, Vector2(104.5, 528.5 + down), 6.5, said[1])
			Shape.text(_home, Vector2(123, 536 + down), said[0], 23, Look.BONE if said[1] == Look.BLUE else Look.DIM)
	Shape.text(_home, Vector2(size.x - 46, size.y - 16), Version.number(), 14, Color(Look.BONE, 0.4), 700, 1)


func _draw_name() -> void:
	var lit := PadMenu.marked(name_button) or name_box.visible
	if social_there:
		Shape.text(name_button, Vector2(12, 29), _shown_name, 22, Look.WHITE if lit else Look.DIM)
		if lit:
			name_button.draw_rect(Rect2(12, 36, name_button.size.x - 24, 3), Look.WHITE)
		return
	# on the same dark ground as the names over heads: the scene behind it is bright
	Shape.block(name_button, Rect2(-6, 2, Look.width(_shown_name, 32) + 128, 60), Color(Look.TEAL, 0.816), [30, 30, 30, 30])
	Look.icon(name_button, "crew", Vector2(28, 32), 44, Look.BLUE)
	var wide := Look.text(name_button, Vector2(64, 42), _shown_name, 32, Look.WHITE if lit else Look.BONE, -1)
	Shape.point_down(name_button, Vector2(64 + wide + 26, 33), Look.WHITE if lit else Look.BONE)


# ----

## A click beside the open name box closes it.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		open_name(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT and is_inside_tree() and not PadMenu.keys and not Binds.on_pad:
		rest()


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	_mind_crates()
	var moved := false
	for g: Glide in [_pill_top, _pill_tall, _pill_long, _pill_lit]:
		moved = g.step(dt) or moved
	if moved:
		_ink()
		_home.queue_redraw()
	_slid.step(dt)
	_home.position.x = _slid.value
	_seen.step(dt)
	_home.modulate.a = _seen.value
	_home.visible = _seen.value > 0.0
	_solo_in.step(dt)
	solo_box.modulate.a = _solo_in.value
	solo_box.visible = solo_open or _solo_in.value > 0.0
	_map_in.to(1.0 if _map_shown or map_list.opened() else 0.0)
	_map_in.step(dt)
	map_list.modulate.a = _map_in.value
	var mapped := _map_shown or map_list.opened()
	if mapped != map_list.visible and (mapped or _map_in.value <= 0.0):
		map_list.visible = mapped
		_links()
	if _dim.step(dt):
		_shade.modulate.a = _dim.value
	for key: Variant in _named.keys():
		var glide: Glide = _named[key][0]
		if glide.step(dt):
			_tags.queue_redraw()
		if glide.value <= 0.0 and glide.goal <= 0.0:
			_named.erase(key)
			_tags.queue_redraw()
	var now := name_field.text.strip_edges()
	if not now:
		now = "Player"
	if now != _shown_name:
		_shown_name = now
		_place_name()
