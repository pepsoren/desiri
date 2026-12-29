extends "res://ui/panel.gd"
## GAMES: make one, type a code, or take one off the list. The list is the meeting point's (net/meet.gd), asked
## for only while this page is out.

signal host_pressed
signal code_entered(code: String) ## Four letters, or a whole invite that was pasted.
signal cancel_pressed

const Go := preload("res://ui/go.gd")
const Drop := preload("res://ui/drop.gd")
const PadMenu := preload("res://ui/pad_menu.gd")

const PITCH := 104.0
const FIRST_ROW := 500.0


## One open game. The one you are on is bone and longer, with JOIN in its end.
class Row extends Button:
	var game := {}
	var long := Glide.new(0.0, 0.35)
	var ink := Glide.new(0.0, 0.2)

	func _init() -> void:
		for state: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		size = Vector2(1180, 92)
		set_meta("pad_plain", true)

	func on(yes: bool, at_once := false) -> void:
		for g: Glide in [long, ink]:
			if at_once:
				g.jump(1.0 if yes else 0.0)
			else:
				g.to(1.0 if yes else 0.0)
		queue_redraw()

	func _process(dt: float) -> void:
		var moved := long.step(dt)
		if ink.step(dt) or moved:
			queue_redraw()

	func _draw() -> void:
		var old: bool = game.get("old", false)
		var wide := lerpf(1080.0, 1180.0, long.value)
		Shape.half_pill(self, Rect2(-2, 0, wide + 2, 92), Look.LIFT.lerp(Look.BONE, ink.value))
		var color := Look.BONE.lerp(Look.TEAL, ink.value)
		if old:
			color.a = 0.45
		Shape.text(self, Vector2(96, 43), Shape.cut(game.get("host", ""), 29, 350, 900), 29, color, 900)
		Shape.text(self, Vector2(96, 71), MapData.TITLES.get(game.get("map", ""), ""), 20, Color(color, color.a * 0.7))
		_crews(color)
		var score: Variant = game.get("score")
		var says := "Update" if old else "Lobby" if not game.get("playing", false) else "%d : %d" % [score[0], score[1]] if score else "Live"
		Shape.text(self, Vector2(921, 55), says, 26, color, 700, 0) # halfway from the crews to where JOIN comes
		if ink.value > 0.0 and not old:
			var join := Go.wide_for("JOIN")
			var at := Rect2(1166 - join, 14, join, 64)
			Shape.half_pill(self, at, Color(Look.AMBER, ink.value))
			Shape.text(self, Vector2(at.get_center().x - 1, 53.5), "JOIN", 21, Color(Look.TEAL, ink.value), 800, 0, 1.7)

	## Two crews of five little doorways. A list that does not say who is where shows only how many there are.
	func _crews(color: Color) -> void:
		var split: Variant = game.get("crews")
		var people: int = game.get("people", 0)
		for i in 10:
			var at := Rect2(470 + i * 30 + (16 if i > 4 else 0), 31, 22, 30)
			var filled: bool = i % 5 < split[i / 5] if split else i < people
			if not filled:
				Shape.door(self, at, Color(Color("7d918f"), 0.56), 2.0)
			elif split:
				Shape.door(self, at, Look.BLUE if i < 5 else Look.foe)
			else:
				Shape.door(self, at, Color(color, color.a * 0.85))


var meet: Node ## The autoload "Meet", null while there is none.
var sound: Node
var host_button: Button
var code := LineEdit.new()
var join_button: Go
var map_filter: Drop
var note := ""
var joining := false: set = set_joining
var _list := ScrollContainer.new()
var _rows := Control.new()
var _made: Array[Row] = []
var _on := "" # the code of the row that is out
var _typed_before := ""
var _clock := 0.0


func _init() -> void:
	super("Games")


func _ready() -> void:
	super()
	backed.connect(func() -> void: show_up(false))
	host_button = Button.new()
	for state: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		host_button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	host_button.position = Vector2(0, 206)
	host_button.size = Vector2(470, 150)
	host_button.set_meta("pad_plain", true)
	host_button.draw.connect(func() -> void:
		var lit := PadMenu.marked(host_button)
		Shape.half_pill(host_button, Rect2(-2, 0, 472, 150), Look.AMBER.lightened(0.25) if lit else Look.AMBER)
		Shape.wall(host_button, Vector2(96, 75), "host", 92, Look.TEAL)
		if lit and (PadMenu.keys or PadMenu.picked == host_button):
			Shape.halo(host_button, Rect2(-20, 0, 490, 150), [0, 75, 75, 0]))
	for s: Signal in [host_button.mouse_entered, host_button.mouse_exited, host_button.focus_entered, host_button.focus_exited]:
		s.connect(host_button.queue_redraw)
	host_button.pressed.connect(func() -> void: host_pressed.emit())
	add_child(host_button)

	# the field is there for its typing, pasting and keyboards; the doorways under it show what is in it
	code.position = Vector2(560, 230)
	code.size = Vector2(398, 126)
	code.context_menu_enabled = false
	for state: String in ["normal", "focus", "read_only"]:
		code.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for color: String in ["font_color", "caret_color", "selection_color", "font_selected_color", "font_uneditable_color"]:
		code.add_theme_color_override(color, Color(0, 0, 0, 0))
	code.text_changed.connect(_typed)
	code.text_submitted.connect(func(_t: String) -> void: _enter())
	code.focus_entered.connect(func() -> void:
		code.caret_column = code.text.length()
		queue_redraw())
	code.focus_exited.connect(queue_redraw)
	code.set_meta("pad_plain", true)
	add_child(code)

	join_button = Go.new("JOIN", Look.BONE, 74)
	join_button.position = Vector2(982, 256)
	join_button.disabled = true
	join_button.pressed.connect(func() -> void:
		if joining:
			cancel_pressed.emit()
		else:
			_enter())
	add_child(join_button)

	map_filter = Drop.new(["All maps"] + MapData.MAPS.map(func(key: String) -> String: return MapData.TITLES[key]))
	map_filter.position = Vector2(840, 412)
	map_filter.item_selected.connect(func(_i: int) -> void: refresh())
	add_child(map_filter)

	_list.position = Vector2(0, FIRST_ROW)
	_list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_list.follow_focus = true
	_list.add_child(_rows)
	add_child(_list)
	_sized()
	if meet:
		meet.changed.connect(refresh)
	refresh()


func _sized() -> void:
	_list.size = Vector2(wide, maxf(PITCH, size.y - FIRST_ROW - 12))


func show_up(yes: bool) -> void:
	super(yes)
	if not yes:
		map_filter.show_list(false)
		code.release_focus()
		note = ""
	else:
		code.text = ""
		_typed_before = ""
		join_button.disabled = not joining
		_list.scroll_vertical = 0
		refresh()


func say(text: String) -> void:
	note = text
	queue_redraw()


func set_joining(yes: bool) -> void:
	if yes == joining:
		return
	joining = yes
	if not join_button:
		return
	join_button.say("CANCEL" if yes else "JOIN")
	join_button.disabled = not yes and code.text.length() < 4
	code.editable = not yes
	queue_redraw()


# ---- the code

## Letters only, in capitals, four of them. A whole invite pasted in goes as it is.
func _typed(now: String) -> void:
	var invite := now.find("desiri1:")
	if invite >= 0:
		code.text = ""
		_typed_before = ""
		code_entered.emit(now.substr(invite).strip_edges())
		return
	var letters := ""
	for c in now.to_upper():
		if c >= "A" and c <= "Z":
			letters += c
	var pasted := now.length() - _typed_before.length() >= 4
	letters = letters.right(4) if pasted else letters.left(4) # a code pasted over half of one is the one meant
	if code.text != letters:
		code.text = letters
	code.caret_column = letters.length()
	_typed_before = letters
	join_button.disabled = letters.length() < 4
	note = ""
	queue_redraw()


func _enter() -> void:
	if code.text.length() == 4 and not joining:
		code_entered.emit(code.text)


## A letter typed anywhere on the page is the start of a code.
func _unhandled_key_input(event: InputEvent) -> void:
	if not up or joining or code.has_focus() or not event.is_pressed() or Drop.open_one:
		return
	var key: InputEventKey = event
	var letter := char(key.unicode).to_upper() if key.unicode else ""
	var paste := key.keycode == KEY_V and key.is_command_or_control_pressed()
	if not paste and (letter < "A" or letter > "Z" or letter.length() != 1 or key.is_command_or_control_pressed()):
		return
	code.grab_focus()
	var added := DisplayServer.clipboard_get() if paste else letter
	code.text += added
	_typed(code.text)
	get_viewport().set_input_as_handled()


# ---- the list

func _wanted() -> Array:
	if not meet:
		return []
	var map := "" if map_filter.selected == 0 else str(MapData.MAPS[map_filter.selected - 1])
	return meet.games.filter(func(game: Dictionary) -> bool: return map == "" or game.map == map)


## The rows as the list is now. A row stays the same button while its game is there, so what is picked stays picked.
func refresh() -> void:
	if not is_node_ready():
		return
	var games := _wanted()
	var had := {}
	for row in _made:
		had[row.game.code] = row
	var next: Array[Row] = []
	for game: Dictionary in games:
		var row: Row = had.get(game.code)
		if row:
			had.erase(game.code)
		else:
			row = _row()
		row.game = game
		row.disabled = game.get("old", false)
		row.queue_redraw()
		next.append(row)
	var held := get_viewport().gui_get_focus_owner()
	for row: Row in had.values():
		if row == held:
			host_button.grab_focus()
		row.hide()
		row.queue_free()
	_made = next
	for i in _made.size():
		_made[i].position = Vector2(0, i * PITCH)
		_rows.move_child(_made[i], i)
	_rows.custom_minimum_size = Vector2(wide, _made.size() * PITCH)
	if not _made.any(func(row: Row) -> bool: return row.game.code == _on):
		_on = _made[0].game.code if _made else ""
		for row in _made:
			row.on(row.game.code == _on, true)
	_links()
	queue_redraw()


func _row() -> Row:
	var row := Row.new()
	_rows.add_child(row)
	var out := func() -> void: _bring_out(row.game.code)
	row.mouse_entered.connect(out)
	row.focus_entered.connect(out)
	row.pressed.connect(func() -> void:
		if sound:
			sound.play("click")
		if not joining:
			code_entered.emit(row.game.code))
	return row


func _bring_out(which: String) -> void:
	_on = which
	for row in _made:
		row.on(row.game.code == which)


## The rows now shown, for tests.
func shown() -> Array[Row]:
	return _made


func _links() -> void:
	var first: Control = _made[0] if _made else null
	_link(back, {bottom = host_button, right = code})
	_link(host_button, {top = back, right = code, bottom = first if first else map_filter, left = host_button})
	_link(code, {top = back, left = host_button, right = join_button, bottom = map_filter})
	_link(join_button, {top = back, left = code, bottom = map_filter})
	_link(map_filter, {top = code, left = host_button, bottom = first if first else map_filter})
	for i in _made.size():
		_link(_made[i], {top = _made[i - 1] if i else host_button, bottom = _made[mini(i + 1, _made.size() - 1)],
				left = _made[i], right = map_filter})


func _link(from: Control, to: Dictionary) -> void:
	for side: String in to:
		from.set("focus_neighbor_" + side, from.get_path_to(to[side]))


func _tick(dt: float) -> void:
	_clock += dt
	if joining or code.has_focus() or (_made.is_empty() and meet and meet.state == meet.State.LOOKING):
		queue_redraw()


func _paint() -> void:
	Shape.label(self, Vector2(560, 196), "code")
	var typed := code.text
	var breathe := 0.62 + 0.38 * cos(_clock * 5.0) if joining else 1.0
	for i in 4:
		var at := Rect2(560 + i * 102, 230, 92, 126)
		if i < typed.length():
			Shape.door(self, at, Color(Look.BONE, breathe))
			Shape.wall(self, Vector2(at.get_center().x, 306), typed[i], 56, Look.TEAL, 0)
		else:
			Shape.door(self, at, Look.AMBER if i == typed.length() and not joining else Look.FILL, 4.0)
			if i == typed.length() and code.has_focus() and fmod(_clock, 1.0) < 0.6:
				draw_rect(Rect2(at.get_center().x - 2, 280, 4, 46), Look.AMBER)
	if note:
		Shape.text(self, Vector2(560, 390), note, 23, Look.AMBER)
	Shape.wall(self, Vector2(96, 449), "open games", 42, Look.BONE)
	if _made.is_empty():
		_nothing()


## No rows: three faint ones where they would be, and the word for why.
func _nothing() -> void:
	var looking: bool = meet != null and meet.state == meet.State.LOOKING
	var why := "" if looking else "Offline" if not meet or meet.state in [meet.State.AWAY, meet.State.OFF] else "No games"
	for i in 3:
		var there := [0.6, 0.35, 0.18][i] as float
		if looking:
			there *= 0.7 + 0.3 * sin(_clock * 4.0 - i * 0.7)
		var y := FIRST_ROW + i * PITCH
		Shape.half_pill(self, Rect2(-2, y, 1082, 92), Color(Look.LIFT, there))
		for k in 10:
			Shape.door(self, Rect2(470 + k * 30 + (16 if k > 4 else 0), y + 31, 22, 30), Color(Color("7d918f"), 0.3 * there), 2.0)
	if why:
		if why == "Offline":
			Shape.disc(self, Vector2(104, FIRST_ROW + 46), 7.0, Look.FAINT)
		Shape.text(self, Vector2(126 if why == "Offline" else 96, FIRST_ROW + 56), why, 29, Look.DIM, 900)
