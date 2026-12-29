extends Control
## Friends on the menu, only with an account (net/social.gd): the tab flush with the right edge, the bell beside it,
## and the sidebar either of them slides in: invitations, your crew, who is on and who is away.

signal toggled(open: bool)
signal leave_pressed ## Out of the crew.

const Look := preload("res://ui/look.gd")
const Shape := preload("res://ui/shape.gd")
const Glide := preload("res://ui/glide.gd")
const Go := preload("res://ui/go.gd")
const Face := preload("res://ui/face.gd")
const PadMenu := preload("res://ui/pad_menu.gd")

const WIDE := 500.0
const TOP := 170.0 ## Where the list begins under the title.
const FOOT := 86.0
const ROW := 98.0
const SIDE := 5
const RING := [[0.0, 0.0], [0.2, 14.0], [0.45, -11.0], [0.7, 6.0], [1.0, 0.0]] ## [share of a swing, degrees]
const SWING := 0.7
const SAID_FOR := 2.5


## One piece of the list, which glides to where it belongs and fades in and out.
class Piece extends Control:
	var y := Glide.new(0.0, 0.4)
	var there := Glide.new(0.0, 0.25)
	var seen := true # still in the list
	var shows := "" # what it was made from

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE

	func _process(dt: float) -> void:
		if y.step(dt):
			position.y = y.value
		if there.step(dt):
			modulate.a = there.value
		if not seen and there.value <= 0.0:
			queue_free()


var social: Node ## The autoload "Social".
var lobby: Node
var meet: Node
var sound: Node
var open_now := false
var tucked := false: set = set_tucked ## A page as wide as the screen is up: tab and bell make way.
var bell := Button.new()
var tab := Button.new()
var shut := Button.new()
var add_button := Button.new()
var add_field := LineEdit.new()

var _bar := Control.new()
var _scroll := ScrollContainer.new()
var _list := Control.new()
var _foot := Control.new()
var _pieces := {} # key -> Piece
var _order: Array[Control] = [] # what can be pressed, top to bottom
var _faces: Array[Face] = [] # on the tab
var _slide := Glide.new(0.0, 0.6)
var _tab_out := Glide.new(0.0, 0.45)
var _bell_out := Glide.new(0.0, 0.45)
var _badge := Glide.new(0.0, 0.35)
var _badge_count := 0
var _rung := -1.0 # seconds into the ringing, -1 while it is still
var _known := {} # notes already rung for
var _said := ""
var _said_ok := true
var _said_for := 0.0


func _ready() -> void:
	theme = Look.theme()
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = MOUSE_FILTER_IGNORE
	_bare(bell)
	bell.size = Vector2(76, 76)
	bell.pivot_offset = bell.size / 2.0
	bell.draw.connect(_draw_bell)
	bell.pressed.connect(show_bar.bind(true))
	add_child(bell)
	_bare(tab)
	tab.size = Vector2(300, 96)
	tab.draw.connect(_draw_tab)
	tab.pressed.connect(show_bar.bind(true))
	add_child(tab)
	for i in 3:
		# each arch lies on the one before, parted from it by an edge of the tab's own colour
		var edge := Control.new()
		edge.mouse_filter = MOUSE_FILTER_IGNORE
		edge.position = Vector2(30 + i * 36 - 4, 13)
		edge.size = Vector2(58, 70)
		var face := Face.new(Vector2(50, 62))
		face.position = Vector2(30 + i * 36, 17)
		face.hide()
		edge.draw.connect(func() -> void:
			if face.visible:
				Shape.block(edge, Rect2(Vector2.ZERO, edge.size), _tab_ground(), [29, 29, 0, 0]))
		tab.draw.connect(edge.queue_redraw)
		face.visibility_changed.connect(edge.queue_redraw)
		tab.add_child(edge)
		tab.add_child(face)
		_faces.append(face)

	_bar.mouse_filter = MOUSE_FILTER_STOP
	_bar.draw.connect(func() -> void:
		Shape.block(_bar, Rect2(0, 0, WIDE + 250, _bar.size.y), Look.WALL_TEAL, [250, 0, 0, 0], 0.0, 70.0, Color(0, 0, 0, 0.25 * _slide.value)))
	add_child(_bar)
	_bare(shut)
	shut.position = Vector2(190, 56)
	shut.size = Vector2(240, 66)
	shut.draw.connect(func() -> void:
		var lit := PadMenu.marked(shut)
		var wide := Shape.wall(shut, Vector2(10, 33), "social", 54, Look.WHITE if lit else Look.BONE)
		Shape.cross(shut, Vector2(10 + wide + 22 + 13, 33), 26, Look.WHITE if lit else Look.DIM))
	shut.pressed.connect(show_bar.bind(false))
	_bar.add_child(shut)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.follow_focus = true
	_scroll.add_child(_list)
	_bar.add_child(_scroll)
	_foot.draw.connect(_draw_foot)
	_scroll.get_v_scroll_bar().value_changed.connect(func(_to: float) -> void: _foot.queue_redraw())
	_bar.add_child(_foot)
	_bare(add_button)
	add_button.set_meta("says", "Add friend")
	add_button.size = Vector2(Shape.text_width("Add friend", 21) + 8, 44)
	add_button.draw.connect(func() -> void:
		var lit := PadMenu.marked(add_button)
		Shape.text(add_button, Vector2(4, 29), "Add friend", 21, Look.WHITE if lit else Look.BONE)
		if lit:
			add_button.draw_rect(Rect2(4, 36, add_button.size.x - 8, 3), Look.WHITE))
	add_button.pressed.connect(func() -> void: open_add(not add_field.visible))
	_foot.add_child(add_button)
	add_field.size = Vector2(250, 48)
	add_field.max_length = 24
	add_field.placeholder_text = "Name"
	add_field.add_theme_font_size_override("font_size", 26)
	add_field.hide()
	add_field.text_submitted.connect(func(text: String) -> void:
		if text.strip_edges() != "":
			social.add(text.strip_edges())
		open_add(false))
	_foot.add_child(add_field)

	social.changed.connect(refresh)
	social.said.connect(say)
	lobby.changed.connect(refresh)
	get_viewport().size_changed.connect(_place)
	visibility_changed.connect(func() -> void:
		if not visible:
			show_bar(false, true))
	_place()
	refresh()


func _bare(b: Button) -> void:
	for state: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	b.set_meta("pad_plain", true)
	for s: Signal in [b.mouse_entered, b.mouse_exited, b.focus_entered, b.focus_exited]:
		s.connect(b.queue_redraw)


func _place() -> void:
	if not is_inside_tree():
		return
	size = get_viewport().get_visible_rect().size
	_bar.size = Vector2(WIDE, size.y)
	_scroll.position = Vector2(0, TOP)
	_scroll.size = Vector2(WIDE, maxf(100.0, size.y - TOP - FOOT))
	_foot.position = Vector2(0, size.y - FOOT)
	_foot.size = Vector2(WIDE, FOOT)
	add_button.position = Vector2(WIDE - 28 - add_button.size.x, FOOT - 26 - 34)
	add_field.position = Vector2(78, 20)
	_move()


## Where the sidebar, the tab and the bell are, part of the way or all of it.
func _move() -> void:
	_bar.position.x = size.x - WIDE + (1.0 - _slide.value) * WIDE * 1.04
	_bar.visible = _slide.value > 0.0 or open_now
	tab.position = Vector2(size.x - tab.size.x + _tab_out.value * tab.size.x * 1.1, 56)
	tab.visible = _tab_out.value < 1.0
	var out := _bell_out.value
	bell.position = Vector2(size.x - 356 - 76 + 120 * out, 66)
	bell.scale = Vector2.ONE * (1.0 - 0.4 * out)
	bell.modulate.a = clampf(1.0 - out * 1.8, 0.0, 1.0)
	bell.visible = bell.modulate.a > 0.0


func set_tucked(yes: bool) -> void:
	if yes == tucked:
		return
	tucked = yes
	if open_now:
		return
	for g: Glide in [_tab_out, _bell_out]:
		g.to(1.0 if yes else 0.0)
	_handles()


## The tab and the bell are there to be pressed only while the list is away and nothing has tucked them.
func _handles() -> void:
	for b: Button in [bell, tab]:
		b.focus_mode = FOCUS_NONE if open_now or tucked else FOCUS_ALL
		b.mouse_filter = MOUSE_FILTER_IGNORE if open_now or tucked else MOUSE_FILTER_STOP


func show_bar(yes: bool, at_once := false) -> void:
	if at_once:
		_slide.jump(1.0 if yes else 0.0)
		for g: Glide in [_tab_out, _bell_out]:
			g.jump(1.0 if yes or tucked else 0.0)
		_move()
	if yes == open_now:
		return
	open_now = yes
	_slide.to(1.0 if yes else 0.0)
	for g: Glide in [_tab_out, _bell_out]:
		g.to(1.0 if yes or tucked else 0.0)
	_bar.focus_behavior_recursive = FOCUS_BEHAVIOR_INHERITED if yes else FOCUS_BEHAVIOR_DISABLED
	_bar.mouse_behavior_recursive = MOUSE_BEHAVIOR_INHERITED if yes else MOUSE_BEHAVIOR_DISABLED
	_handles()
	social.open(yes)
	if yes:
		refresh()
		_scroll.scroll_vertical = 0
		if PadMenu.keys:
			first().grab_focus.call_deferred()
	else:
		open_add(false)
		var held := get_viewport().gui_get_focus_owner()
		if held and _bar.is_ancestor_of(held):
			held.release_focus()
			if PadMenu.keys and visible and not tucked:
				tab.grab_focus.call_deferred()
	_move()
	toggled.emit(yes)


## A button of the list, which clicks by itself.
func built(b: Node) -> bool:
	return _list.is_ancestor_of(b)


## Where keys and a pad start on the open sidebar.
func first() -> Control:
	return _order[0] if _order else shut


## The sidebar's own page, for a pad.
func bar() -> Control:
	return _bar


func open_add(yes: bool) -> void:
	if yes == add_field.visible:
		return
	add_field.visible = yes
	add_field.text = ""
	if yes:
		add_field.grab_focus()
	elif add_field.has_focus():
		add_field.release_focus()
		if PadMenu.keys:
			add_button.grab_focus()
	_foot.queue_redraw()


func say(text: String, ok: bool) -> void:
	_said = text
	_said_ok = ok
	_said_for = SAID_FOR
	_foot.queue_redraw()


# ---- the list

## In a lobby: the people of your crew, you first.
func crew() -> Array:
	var me: Dictionary = lobby.mine()
	if me.is_empty():
		return [{"id": 0, "name": "You", "hero": "", "you": true}]
	var mine := multiplayer.get_unique_id()
	var out := []
	for id: int in lobby.people:
		var person: Dictionary = lobby.people[id]
		if person.crew != me.crew:
			continue
		var one := {"id": id, "name": "You" if id == mine else str(person.name), "hero": str(person.get("hero", "")), "you": id == mine}
		if id == mine:
			out.push_front(one)
		else:
			out.append(one)
	return out


var my_hero := "": ## Shown in your own doorway while you are in no lobby.
	set(key):
		if key != my_hero:
			my_hero = key
			refresh()


func refresh() -> void:
	if not is_node_ready():
		return
	_tab_faces()
	_ring_for_new()
	if not social.on:
		return
	for piece: Piece in _pieces.values():
		piece.seen = false
	_order = [shut]
	var y := 196.0
	var notes: Array = social.notes
	if notes:
		_head("h:invites", y, "invites")
		for i in notes.size():
			_note(notes[i], y + 26 + i * ROW)
		y += 26.0 + notes.size() * ROW + 30.0
	var there := crew()
	var crewed: bool = not lobby.mine().is_empty()
	_crew_head(y, there.size(), crewed)
	_doors(y + 34, there)
	y += 208.0
	var here: Array = social.friends.filter(func(f: Dictionary) -> bool: return f.online)
	var away: Array = social.friends.filter(func(f: Dictionary) -> bool: return not f.online)
	_head("h:online", y, "online" if here or social.friends else "friends")
	y += 30.0
	var in_crew := there.map(func(p: Dictionary) -> String: return p.name)
	for friend: Dictionary in here:
		_friend(friend, y, friend.name in in_crew)
		y += ROW
	if not here:
		_word("w:nobody", y + 30, "Nobody on" if social.friends else "Nobody yet")
		y += 52.0
	if away:
		y += 22.0
		_head("h:offline", y, "offline")
		_away(y + 34, away)
		y += 34.0 + 84.0 * ceilf(away.size() / 6.0)
	_list.custom_minimum_size = Vector2(WIDE, y - TOP + 12)
	for key: String in _pieces.keys():
		var piece: Piece = _pieces[key]
		if not piece.seen:
			piece.there.to(0.0)
			piece.focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED
			piece.mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
			_pieces.erase(key)
	if social.can_add:
		_order.append(add_button)
	_links()
	_foot.queue_redraw()


## The piece for `key` at `y` on the screen, made anew only when what it shows is another thing.
func _piece(key: String, y: float, shows: String, build: Callable) -> Piece:
	var piece: Piece = _pieces.get(key)
	if piece and piece.shows != shows:
		var held := get_viewport().gui_get_focus_owner()
		var had := held != null and piece.is_ancestor_of(held)
		piece.queue_free()
		piece.hide()
		var made := _make(key, y, shows, build)
		made.there.jump(1.0)
		made.modulate.a = 1.0
		if had:
			var buttons := made.find_children("*", "Button", true, false)
			if buttons:
				(buttons[0] as Button).grab_focus.call_deferred()
		piece = made
	elif not piece:
		piece = _make(key, y, shows, build)
		piece.modulate.a = 0.0
		piece.there.to(1.0)
	piece.seen = true
	piece.y.to(y - TOP)
	for b: Button in piece.find_children("*", "Button", true, false):
		if not b.disabled:
			_order.append(b)
	return piece


func _make(key: String, y: float, shows: String, build: Callable) -> Piece:
	var piece := Piece.new()
	piece.shows = shows
	piece.size = Vector2(WIDE, ROW)
	piece.y.jump(y - TOP)
	piece.position.y = y - TOP
	_list.add_child(piece)
	_pieces[key] = piece
	build.call(piece)
	return piece


func _head(key: String, y: float, word: String) -> void:
	_piece(key, y, word, func(piece: Piece) -> void:
		piece.size.y = 24
		piece.draw.connect(func() -> void: Shape.label(piece, Vector2(36, 0), word)))


func _word(key: String, y: float, word: String) -> void:
	_piece(key, y, word, func(piece: Piece) -> void:
		piece.draw.connect(func() -> void: Shape.text(piece, Vector2(36, 0), word, 21, Look.FAINT)))


func _crew_head(y: float, count: int, crewed: bool) -> void:
	_piece("h:crew", y, "%d %s" % [count, crewed], func(piece: Piece) -> void:
		piece.size.y = 24
		var says := "%d / %d" % [count, SIDE]
		piece.draw.connect(func() -> void:
			Shape.label(piece, Vector2(36, 0), "crew")
			Shape.label(piece, Vector2(WIDE - 32, 0), says, 1))
		if crewed:
			var leave := Button.new()
			_bare(leave)
			leave.set_meta("says", "Leave")
			leave.size = Vector2(Shape.text_width("Leave", 18) + 20, 36)
			leave.position = Vector2(WIDE - 32 - Shape.text_width(says, 18, 700, 1.8) - 20 - leave.size.x, -6)
			leave.draw.connect(func() -> void:
				var lit := PadMenu.marked(leave)
				Shape.text(leave, Vector2(10, 24), "Leave", 18, Look.WHITE if lit else Look.BONE)
				if lit:
					leave.draw_rect(Rect2(10, 29, leave.size.x - 20, 3), Look.WHITE))
			leave.pressed.connect(func() -> void:
				_click()
				leave_pressed.emit())
			piece.add_child(leave))


func _doors(y: float, there: Array) -> void:
	_piece("crew", y, var_to_str([there, my_hero]), func(piece: Piece) -> void:
		piece.size.y = 134
		for i in SIDE:
			var at := Rect2(36 + i * 88, 0, 78, 100)
			if i < there.size():
				var person: Dictionary = there[i]
				var ring := Control.new()
				ring.mouse_filter = MOUSE_FILTER_IGNORE
				ring.draw.connect(func() -> void:
					if person.you:
						Shape.block(ring, at.grow(4), Look.BLUE, [43, 43, 0, 0])
					Shape.door(ring, at, Look.TEAL))
				piece.add_child(ring)
				var face := Face.new(at.size)
				face.position = at.position
				var key: String = person.hero if person.hero else my_hero if person.you else ""
				if key in Face.FACE:
					face.hero(key, 2.2, 0.46)
				elif person.you:
					face.friend(str(social.me.get("avatar", "")), str(social.me.get("name", "You")))
				else:
					face.friend("", person.name)
				piece.add_child(face)
			elif i == there.size():
				var more := Button.new()
				_bare(more)
				more.set_meta("says", "+")
				more.position = at.position
				more.size = at.size
				more.draw.connect(func() -> void:
					var lit := PadMenu.marked(more)
					if lit:
						Shape.door(more, Rect2(Vector2.ZERO, at.size), Look.LIFT)
					Shape.door(more, Rect2(Vector2.ZERO, at.size), Look.AMBER if lit else Look.FILL, 3.0)
					Shape.plus(more, Vector2(at.size.x / 2.0, 56), 22, Look.BONE if lit else Look.DIM))
				more.pressed.connect(func() -> void:
					_click()
					_ask_one())
				piece.add_child(more)
		var names := Control.new()
		names.mouse_filter = MOUSE_FILTER_IGNORE
		names.draw.connect(func() -> void:
			for i in SIDE:
				var at := Rect2(36 + i * 88, 0, 78, 100)
				if i < there.size():
					Shape.text(names, Vector2(at.get_center().x, 126), Shape.cut(there[i].name, 19, 84), 19, Look.BLUE if there[i].you else Look.BONE, 700, 0)
				elif i > there.size():
					Shape.door(names, at, Look.FILL, 3.0))
		piece.add_child(names))


## The + of the crew: to the first friend who can be asked.
func _ask_one() -> void:
	for c in _order:
		if c is Go and c.word == "INVITE" and not c.disabled:
			c.grab_focus()
			return
	if social.can_add:
		open_add(true)


func _row_ground(piece: Piece) -> void:
	piece.mouse_filter = MOUSE_FILTER_PASS
	var ground := Control.new()
	ground.mouse_filter = MOUSE_FILTER_IGNORE
	ground.show_behind_parent = true
	ground.size = Vector2(WIDE, ROW)
	ground.modulate.a = 0.0
	ground.draw.connect(func() -> void: ground.draw_rect(Rect2(Vector2.ZERO, ground.size), Look.LIFT))
	piece.add_child(ground)
	var light := func(to: float) -> void:
		ground.create_tween().tween_property(ground, "modulate:a", to, 0.2)
	piece.mouse_entered.connect(light.bind(1.0))
	piece.mouse_exited.connect(func() -> void:
		if not Rect2(Vector2.ZERO, piece.size).has_point(piece.get_local_mouse_position()):
			light.call(0.0))
	piece.child_entered_tree.connect(func(n: Node) -> void:
		if n is Button:
			n.focus_entered.connect(light.bind(1.0))
			n.focus_exited.connect(light.bind(0.0)))


func _friend(friend: Dictionary, y: float, in_crew: bool) -> void:
	_piece("f:" + friend.id, y, var_to_str([friend, in_crew]), func(piece: Piece) -> void:
		_row_ground(piece)
		var face := Face.new(Vector2(60, 74))
		face.position = Vector2(36, 12)
		face.friend(str(friend.avatar), friend.name)
		piece.add_child(face)
		var ask: Go = null
		if not in_crew:
			ask = Go.new("SENT" if friend.asked else "INVITE")
			ask.disabled = friend.asked
			ask.position = Vector2(WIDE - 28 - ask.size.x, 21)
			ask.pressed.connect(func() -> void:
				_click()
				social.invite(friend.id))
		var words := Control.new()
		words.mouse_filter = MOUSE_FILTER_IGNORE
		var room := (ask.position.x if ask else WIDE - 28) - 114 - 14
		words.draw.connect(func() -> void:
			Shape.text(words, Vector2(114, 46), Shape.cut(friend.name, 26, room, 900), 26, Look.BONE, 900)
			var doing: String = str(friend.get("doing", ""))
			var says := "In your crew" if in_crew else "Online" if friend.playing else doing if doing != "" else "On Grapple"
			var x := 114.0
			if not friend.playing and not in_crew:
				Shape.hook(words, Vector2(x, 55), 22)
				x += 30.0
			Shape.text(words, Vector2(x, 73), Shape.cut(says, 19, room - x + 114, 600), 19, Look.DIM, 600))
		piece.add_child(words)
		if ask:
			piece.add_child(ask))


func _note(note: Dictionary, y: float) -> void:
	_piece("n:" + note.id, y, var_to_str(note), func(piece: Piece) -> void:
		_row_ground(piece)
		var face := Face.new(Vector2(60, 74))
		face.position = Vector2(36, 12)
		face.friend(str(note.avatar), note.name)
		piece.add_child(face)
		var game: bool = note.kind == "game"
		var yes := Go.new("JOIN" if game else "ADD", Look.AMBER)
		yes.position = Vector2(420 - yes.size.x, 21)
		yes.pressed.connect(func() -> void:
			_click()
			social.answer(note.id, true)
			if game:
				show_bar(false))
		var no := Button.new()
		_bare(no)
		no.set_meta("says", "x")
		no.size = Vector2(44, 56)
		no.position = Vector2(438, 21)
		no.draw.connect(func() -> void:
			var lit := PadMenu.marked(no)
			Shape.cross(no, no.size / 2.0, 20, Look.WHITE if lit else Look.DIM))
		no.pressed.connect(func() -> void:
			_click()
			social.answer(note.id, false))
		var words := Control.new()
		words.mouse_filter = MOUSE_FILTER_IGNORE
		var room := yes.position.x - 114 - 14
		words.draw.connect(func() -> void:
			Shape.text(words, Vector2(114, 46), Shape.cut(note.name, 26, room, 900), 26, Look.BONE, 900)
			var says := "Game invite" if game else "Friend request"
			Shape.text(words, Vector2(114, 73), Shape.cut(says, 19, room, 600), 19, Look.DIM, 600))
		piece.add_child(words)
		piece.add_child(yes)
		piece.add_child(no))


func _away(y: float, away: Array) -> void:
	_piece("away", y, var_to_str(away.map(func(f: Dictionary) -> Array: return [f.id, f.avatar, f.name])), func(piece: Piece) -> void:
		for i in away.size():
			var face := Face.new(Vector2(60, 74))
			face.position = Vector2(36 + (i % 6) * 74, (i / 6) * 84)
			face.friend(str(away[i].avatar), away[i].name)
			face.away()
			face.tooltip_text = away[i].name
			face.mouse_filter = MOUSE_FILTER_PASS
			piece.add_child(face))


func _click() -> void:
	if sound:
		sound.play("click")


func _links() -> void:
	var there := _order.filter(func(c: Control) -> bool: return is_instance_valid(c) and not c.is_queued_for_deletion())
	for i in there.size():
		var c: Control = there[i]
		var up: Control = there[posmod(i - 1, there.size())]
		var down: Control = there[(i + 1) % there.size()]
		c.focus_neighbor_top = c.get_path_to(up)
		c.focus_neighbor_bottom = c.get_path_to(down)
		c.focus_neighbor_left = c.get_path_to(c)
		c.focus_neighbor_right = c.get_path_to(c)
		c.focus_previous = c.focus_neighbor_top
		c.focus_next = c.focus_neighbor_bottom
		# side by side on one line: left and right go between them
		for other: Control in [up, down]:
			if other.get_parent() == c.get_parent() and c.get_parent() is Piece:
				if other.position.x < c.position.x:
					c.focus_neighbor_left = c.get_path_to(other)
				else:
					c.focus_neighbor_right = c.get_path_to(other)


# ---- the tab and the bell

func _tab_faces() -> void:
	var some: Array = social.friends.slice(0, 3) if social.on else []
	for i in 3:
		_faces[i].visible = i < some.size()
		if i < some.size():
			_faces[i].friend(str(some[i].avatar), some[i].name)
			_faces[i].covered = 18.0 if i < some.size() - 1 else 0.0
	var faces := 50.0 + (some.size() - 1) * 36.0 + 20.0 if some else 0.0
	tab.size = Vector2(30 + faces + Shape.wall_width("social", 40) + 34, 96)
	tab.queue_redraw()
	_move()


func _ring_for_new() -> void:
	var notes: Array = social.notes if social.on else []
	var fresh := false
	var now := {}
	for note: Dictionary in notes:
		now[note.id] = true
		fresh = fresh or not _known.has(note.id)
	_known = now
	if notes.size():
		_badge_count = notes.size()
		_badge.to(1.0)
	else:
		_badge.to(0.0)
	if fresh:
		_rung = 0.0
		if sound and is_visible_in_tree():
			sound.play("vote")
	bell.queue_redraw()


func _tab_ground() -> Color:
	return Look.FILL if PadMenu.marked(tab) else Look.LIFT


func _draw_tab() -> void:
	var lit := PadMenu.marked(tab)
	Shape.block(tab, Rect2(0, 0, tab.size.x + 2, 96), _tab_ground(), [48, 0, 0, 48])
	Shape.wall(tab, Vector2(tab.size.x - 34, 48), "social", 40, Look.BONE, 1)
	if lit and (PadMenu.keys or PadMenu.picked == tab):
		Shape.halo(tab, Rect2(0, 0, tab.size.x + 20, 96), [48, 0, 0, 48])


## Degrees the bell hangs at, `t` seconds into its ringing: two swings after half a second.
static func swung(t: float) -> float:
	var at := t - 0.5
	if at < 0.0 or at >= SWING * 2.0:
		return 0.0
	var share := fmod(at, SWING) / SWING
	for i in RING.size() - 1:
		if share <= RING[i + 1][0]:
			var part: float = (share - RING[i][0]) / (RING[i + 1][0] - RING[i][0])
			return lerpf(RING[i][1], RING[i + 1][1], smoothstep(0.0, 1.0, part))
	return 0.0


func _draw_bell() -> void:
	var lit := PadMenu.marked(bell)
	var middle := Vector2(38, 38)
	Shape.disc(bell, middle, 38, Look.FILL if lit else Look.LIFT)
	var origin := middle - Vector2(18, 19)
	var hang := origin + Vector2(18, 3.8)
	bell.draw_set_transform(hang, deg_to_rad(swung(_rung) if _rung >= 0.0 else 0.0))
	var p := func(x: float, y: float) -> Vector2: return origin + Vector2(x, y) - hang
	var shape := PackedVector2Array()
	_bend(shape, p.call(18, 2), p.call(10.5, 2), p.call(7, 7.5), p.call(7, 14))
	for point: Vector2 in [p.call(7, 23), p.call(3, 29), p.call(33, 29), p.call(29, 23)]:
		shape.append(point)
	_bend(shape, p.call(29, 14), p.call(29, 7.5), p.call(25.5, 2), p.call(18, 2))
	shape.remove_at(shape.size() - 1) # back where it began
	bell.draw_colored_polygon(shape, Look.BONE)
	shape.append(shape[0])
	bell.draw_polyline(shape, Look.BONE, 0.8, true)
	var tongue := PackedVector2Array()
	for i in 17:
		var a := PI * (1.0 - i / 16.0)
		tongue.append(p.call(18.0 + cos(a) * 5.5, 32.0 + sin(a) * 5.0))
	bell.draw_colored_polygon(tongue, Look.BONE)
	bell.draw_polyline(tongue, Look.BONE, 0.8, true)
	bell.draw_set_transform(Vector2.ZERO)
	if lit and (PadMenu.keys or PadMenu.picked == bell):
		bell.draw_arc(middle, 44, 0, TAU, 64, Look.BONE, 3.0, true)
	var grown := _badge.value
	if grown > 0.0:
		var at := Vector2(65, 11)
		bell.draw_set_transform(at, 0.0, Vector2.ONE * grown)
		Shape.disc(bell, Vector2.ZERO, 21, Look.TEAL)
		Shape.disc(bell, Vector2.ZERO, 17, Look.AMBER)
		Shape.text(bell, Vector2(0, 7.5), str(mini(_badge_count, 99)), 21 if _badge_count < 10 else 18, Look.TEAL, 900, 0)
		bell.draw_set_transform(Vector2.ZERO)


static func _bend(into: PackedVector2Array, a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> void:
	for i in 13:
		into.append(a.bezier_interpolate(b, c, d, i / 12.0))


func _draw_foot() -> void:
	if _list.custom_minimum_size.y - _scroll.scroll_vertical > _scroll.size.y + 4.0: # more below: it goes under softly
		var clear := Color(Look.WALL_TEAL, 0.0)
		_foot.draw_polygon(PackedVector2Array([Vector2(0, -56), Vector2(WIDE, -56), Vector2(WIDE, 0), Vector2.ZERO]),
				PackedColorArray([clear, clear, Look.WALL_TEAL, Look.WALL_TEAL]))
	_foot.draw_rect(Rect2(Vector2.ZERO, _foot.size), Look.TEAL)
	Shape.hook(_foot, Vector2(36, FOOT - 24 - 36), 36)
	if add_field.visible:
		return
	var says: String = _said if _said_for > 0.0 else str(social.me.get("name", "")) if social.on else ""
	var color := Look.DIM if _said_for <= 0.0 else Color("7ff0c4") if _said_ok else Look.AMBER
	var end := add_button.position.x - 12 if social.on and social.can_add else WIDE - 28.0
	Shape.text(_foot, Vector2(86, FOOT - 35), Shape.cut(says, 22, end - 86), 22, color)


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	var moved := _slide.step(dt)
	moved = _tab_out.step(dt) or moved
	moved = _bell_out.step(dt) or moved
	if moved:
		_move()
		_bar.queue_redraw()
	if _badge.step(dt):
		bell.queue_redraw()
	if _rung >= 0.0:
		_rung += dt
		bell.queue_redraw()
		if _rung > 0.5 + SWING * 2.0:
			_rung = -1.0
	if _said_for > 0.0:
		_said_for -= dt
		if _said_for <= 0.0:
			_foot.queue_redraw()
	add_button.visible = social.on and social.can_add
