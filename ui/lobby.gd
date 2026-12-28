extends Control
## The page of a lobby, see main/lobby.gd: who is there and on which side, what will be played, and for the
## host the address friends need and the button that starts it.

const Look := preload("res://ui/look.gd")
const Menu := preload("res://ui/menu.gd")
const WallButton := preload("res://ui/wall_button.gd")
const PadMenu := preload("res://ui/pad_menu.gd")
const Settings := preload("res://ui/settings.gd")
const Sound := preload("res://ui/sound.gd")

const SIDE := 5
const LISTS := Rect2(800, 150, 1020, 616)
const GAP := 28.0
const HEAD := 76.0
const ROW := 104.0
const BOT_WORDS := ["Easy", "Normal", "Hard"]

signal picked(key: String, value: String) ## "map" or "bots", by the host.
signal settings_pressed
signal leave_pressed

var lobby: Node
var sound: Sound
var port := Session.DEFAULT_PORT
var play_button: WallButton
var maps: OptionButton
var bots: OptionButton
var copy_button: WallButton
var leave_button: WallButton
var networks := OptionButton.new()
var rows: Array[Button] = [] ## Five of your own crew, then five of the other.
var person_menu := PopupMenu.new()

var _address := "" # with the port when it is not the usual one
var _ways: Array = [] # [name, address]
var _asked := 0 # whose row the menu is open for
var _copied := 0.0
var _count := 0


func _ready() -> void:
	theme = Look.theme()
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	play_button = _wall("play", 74, "amber", Rect2(100, 330, 420, 148))
	play_button.pressed.connect(func() -> void: lobby.start())
	maps = _list(Rect2(100, 592, 420, 64), MapData.MAPS.map(func(m: String) -> String: return MapData.TITLES[m]))
	maps.item_selected.connect(func(i: int) -> void: picked.emit("map", MapData.MAPS[i]))
	bots = _list(Rect2(100, 712, 420, 64), BOT_WORDS)
	bots.item_selected.connect(func(i: int) -> void: picked.emit("bots", Settings.CHOICES.bots[i]))
	copy_button = _wall("copy", 20, "bone", Rect2(396, 832, 124, 64))
	copy_button.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(_address)
		_copied = 1.5)
	networks.position = Vector2(100, 900)
	networks.size = Vector2(200, 44)
	networks.add_theme_font_size_override("font_size", 22)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		networks.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	networks.item_selected.connect(_use_way)
	add_child(networks)
	leave_button = _wall("leave", 40, "word", Rect2(100, 968, 170, 60))
	leave_button.pressed.connect(func() -> void: leave_pressed.emit())
	var settings := _wall("settings", 40, "word", Rect2(300, 968, 250, 60))
	settings.pressed.connect(func() -> void: settings_pressed.emit())
	for i in SIDE * 2:
		var row := Button.new()
		row.flat = true
		for state: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
			row.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		row.draw.connect(_draw_row.bind(i))
		row.pressed.connect(_press.bind(i))
		for s: Signal in [row.mouse_entered, row.mouse_exited, row.focus_entered, row.focus_exited]:
			s.connect(row.queue_redraw)
		add_child(row)
		rows.append(row)
	person_menu.add_item("Move across", 0)
	person_menu.add_item("Remove", 1)
	person_menu.id_pressed.connect(func(what: int) -> void:
		if what == 0:
			lobby.move(_asked)
		else:
			lobby.remove(_asked))
	person_menu.add_theme_stylebox_override("panel", Look.box(Look.FILL, 14))
	person_menu.add_theme_stylebox_override("hover", Look.box(Look.LIFT, 6))
	add_child(person_menu)
	resized.connect(_place)
	visibility_changed.connect(_opened)
	lobby.changed.connect(_refresh)
	_place()


func _wall(word: String, tall: float, kind: String, at: Rect2) -> WallButton:
	var b := WallButton.new(word, tall, kind)
	b.position = at.position
	b.size = at.size
	add_child(b)
	return b


func _list(at: Rect2, words: Array) -> OptionButton:
	var list := OptionButton.new()
	for word: String in words:
		list.add_item(word)
	list.position = at.position
	list.size = at.size
	add_child(list)
	return list


## On a wide screen the lists stay by the right edge, on a narrow one by the wall.
func _place() -> void:
	var from := _lists()
	for i in rows.size():
		var column := i / SIDE
		rows[i].size = Vector2((from.size.x - GAP) / 2.0, ROW)
		rows[i].position = from.position + Vector2(column * (rows[i].size.x + GAP), HEAD + (i % SIDE) * (ROW + 4.0) + 4.0)
	queue_redraw()


func _lists() -> Rect2:
	var at := LISTS
	at.position.x = maxf(740.0, size.x - 100.0 - at.size.x)
	at.position.y = maxf(40.0, (size.y - at.size.y) / 2.0 - 60.0)
	return at


# ---- what it shows

func _opened() -> void:
	person_menu.hide()
	_count = 0
	if not is_visible_in_tree():
		return
	if Session.server:
		_ways = ways()
		networks.clear()
		for way: Array in _ways:
			networks.add_item(way[0])
		_use_way(0)
	_refresh()


func _use_way(i: int) -> void:
	_address = _ways[i][1] if i < _ways.size() else "No network"
	if i < _ways.size() and port != Session.DEFAULT_PORT:
		_address += ":%d" % port
	queue_redraw()


## The addresses of this machine that a friend can use, the best first: [[network, address]].
static func ways() -> Array:
	var out := []
	for card: Dictionary in IP.get_local_interfaces():
		var card_name := (str(card.name) + " " + str(card.friendly)).to_lower()
		if ["docker", "br-", "veth", "virbr", "vethernet", "virtualbox", "vmware"].any(func(w: String) -> bool: return w in card_name):
			continue
		for address: String in card.addresses:
			var way := network(address, card_name)
			if way[0] and not out.any(func(o: Array) -> bool: return o[2] == address):
				out.append([way[0], way[1], address])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
	return out.map(func(o: Array) -> Array: return [o[0], o[2]])


## What kind of network an address belongs to, and how early in the list: ["", 0] for none a friend can use.
static func network(address: String, card_name := "") -> Array:
	var parts := address.split(".")
	if parts.size() != 4:
		return ["", 0]
	var a := int(parts[0])
	var b := int(parts[1])
	if a == 25:
		return ["Hamachi", 0]
	if a == 26:
		return ["Radmin", 1]
	if card_name.begins_with("zt") or "zerotier" in card_name:
		return ["ZeroTier", 2]
	if a == 100 and b >= 64 and b < 128:
		return ["Tailscale", 3]
	if a == 192 and b == 168 or a == 10 or a == 172 and b >= 16 and b < 32:
		return ["Same house", 4]
	return ["", 0]


func _refresh() -> void:
	if not lobby.on or not is_visible_in_tree():
		return
	var host: bool = Session.server != null
	play_button.word = "play" if host else "waiting"
	play_button.tall = 74.0 if host else 58.0
	play_button.disabled = not host
	for control: Control in [maps, bots, copy_button, networks]:
		control.visible = host
	maps.selected = MapData.MAPS.find(lobby.map)
	bots.selected = Settings.CHOICES.bots.find(lobby.bots)
	for i in rows.size():
		var who := _who(i)
		rows[i].disabled = not (who[0] == "open" or host and who[0] == "person" and who[1] != 1)
		rows[i].mouse_default_cursor_shape = CURSOR_ARROW if rows[i].disabled else CURSOR_POINTING_HAND
		rows[i].queue_redraw()
	if not lobby.people.has(_asked):
		person_menu.hide()
	var there: int = lobby.people.size()
	if _count and there > _count:
		sound.play("vote")
	_count = there
	queue_redraw()


## What stands in row `i`: ["person", id, name], ["open"] where you can go over, or ["bot"].
func _who(i: int) -> Array:
	var me: Dictionary = lobby.mine()
	if me.is_empty():
		return ["bot"]
	var there: Array = lobby.side(me.crew if i < SIDE else 1 - me.crew)
	var at := i % SIDE
	if at < there.size():
		return ["person", there[at][0], there[at][1]]
	return ["open"] if i >= SIDE and at == there.size() else ["bot"]


func _press(i: int) -> void:
	var who := _who(i)
	if who[0] == "open":
		lobby.switch()
	elif who[0] == "person":
		_asked = who[1]
		var row := rows[i]
		person_menu.position = Vector2i(row.get_screen_position() + Vector2(0, row.size.y) * row.get_global_transform_with_canvas().get_scale())
		person_menu.popup()


func _process(dt: float) -> void:
	_copied -= dt
	copy_button.word = "copied" if _copied > 0.0 else "copy"


# ---- drawing

func _draw() -> void:
	Menu.ground(self, 0.72)
	Look.wall(self, Vector2(100, 96), "lobby", 80)
	if not lobby or not lobby.on or not lobby.people.has(1):
		return
	var host: bool = Session.server != null
	draw_circle(Vector2(109, 514), 6, Look.BLUE)
	Look.plain(self, Vector2(128, 523), "%d here" % lobby.people.size() if host else "%s starts the match" % lobby.people[1].name, 26, Look.DIM)
	Look.caps(self, Vector2(100, 580), "Map", 20)
	Look.caps(self, Vector2(100, 700), "Bots", 20)
	if host:
		Look.caps(self, Vector2(100, 820), "Address", 20)
		draw_rect(Rect2(100, 832, 296, 64), Look.LIFT)
		var tall := 30
		while Look.width(_address, tall, "black") > 260.0:
			tall -= 1
		Look.plain(self, Vector2(118, 875), _address, tall, Look.BONE, -1, "black")
	else:
		Look.plain(self, Vector2(100, 628), MapData.TITLES.get(lobby.map, ""), 36)
		Look.plain(self, Vector2(100, 748), BOT_WORDS[maxi(0, Settings.CHOICES.bots.find(lobby.bots))], 36)
	var me: Dictionary = lobby.mine()
	if me.is_empty():
		return
	for column in 2:
		var top := rows[column * SIDE].position - Vector2(0, HEAD + 4.0)
		var wide := rows[0].size.x
		var color := Look.side(column == 0)
		draw_rect(Rect2(top, Vector2(wide, LISTS.size.y)), Color(Look.TEAL, 0.92))
		draw_rect(Rect2(top, Vector2(wide, 8)), color)
		Look.crew_mark(self, column == 0, top + Vector2(40, 43), 34)
		Look.caps(self, top + Vector2(70, 53), "Your crew" if column == 0 else "Them", 28, color)
		Look.plain(self, top + Vector2(wide - 24, 53), str(lobby.side(me.crew if column == 0 else 1 - me.crew).size()), 30, Look.BONE, 1, "black")


func _draw_row(i: int) -> void:
	var row := rows[i]
	var box := Rect2(Vector2.ZERO, row.size)
	var lit := (PadMenu.lit(row) or row.has_focus()) and not row.disabled
	var who := _who(i)
	match who[0]:
		"person":
			var you: bool = who[1] == multiplayer.get_unique_id()
			var ink := Look.TEAL if you else Look.BONE
			row.draw_rect(box, Look.BONE if you else Look.FILL if lit else Look.LIFT)
			var coming: bool = who[2] == ""
			var called: String = "Joining" if coming else who[2]
			var tall := 34
			while Look.width(called, tall) > box.size.x - 24.0 - (120.0 if who[1] == 1 else 64.0):
				tall -= 1
			Look.plain(row, Vector2(24, 64), called, tall, Look.FAINT if coming else ink)
			if who[1] == 1:
				Look.caps(row, Vector2(box.size.x - 24, 61), "Host", 20, Color(ink, 0.65), 1)
			elif not row.disabled:
				var x := box.size.x - 44.0
				row.draw_colored_polygon(PackedVector2Array([Vector2(x, 45), Vector2(x + 22, 45), Vector2(x + 11, 59)]), Look.DIM)
		"open":
			var color := Look.foe if not lit else Look.BONE
			row.draw_rect(box, Look.WALL_TEAL)
			var edge := box.grow(-6)
			var corners := [edge.position, Vector2(edge.end.x, edge.position.y), edge.end, Vector2(edge.position.x, edge.end.y)]
			for c in 4:
				row.draw_dashed_line(corners[c], corners[(c + 1) % 4], color, 3.0, 12.0)
			Look.plain(row, Vector2(24, 62), "Switch here", 28, Look.pale(color))
		_:
			row.draw_rect(box, Look.WALL_TEAL)
			Look.plain(row, Vector2(24, 62), "Bot", 28, Look.FAINT)
