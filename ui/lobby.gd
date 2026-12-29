extends "res://ui/panel.gd"
## YOUR GAME, the page of a lobby (main/lobby.gd): its code, whether it is on the list, the map, the two crews in
## their doorways, and for whoever leads the bots and START. Guests see the same without the leader's controls.

signal picked(key: String, value: String) ## "map" or "bots", by the leader.
signal leave_pressed
signal invite_pressed ## The + of an empty doorway of your own crew.

const Go := preload("res://ui/go.gd")
const Drop := preload("res://ui/drop.gd")
const Face := preload("res://ui/face.gd")
const PadMenu := preload("res://ui/pad_menu.gd")
const Settings := preload("res://ui/settings.gd")
const Sound := preload("res://ui/sound.gd")

const SIDE := 5
const BOT_WORDS := ["Easy bots", "Bots fill up", "Hard bots"] ## In the order of Settings.CHOICES.bots.
const DOOR := Vector2(176, 212)
const CREWS := [372.0, 654.0] ## The top of each row of doorways.

var lobby: Node
var meet: Node ## The autoload "Meet", null while there is none.
var social: Node ## And "Social".
var sound: Sound
var play_button: Button ## START.
var listing: Drop
var maps: Drop
var bots: Drop
var copy_button: Go
var leave_button: Button ## The back arrow.
var rows: Array[Button] = [] ## Five of your own crew, then five of the other.
var person_menu := PopupMenu.new()
var note := ""

var _faces: Array[Face] = []
var _seats: Array = [] ## What each doorway shows: see _who.
var _leads := false
var _leader := "" ## Their name, for a guest.
var _code := ""
var _asked := 0 # whose row the menu is open for
var _copied := 0.0
var _count := 0


func _init() -> void:
	super("Your game")


func _ready() -> void:
	super()
	leave_button = back
	backed.connect(func() -> void: leave_pressed.emit())

	copy_button = Go.new("COPY", Look.BONE, 74)
	copy_button.position = Vector2(518, 222)
	copy_button.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(_code)
		_copied = 1.5
		copy_button.word = "COPIED")
	add_child(copy_button)

	listing = Drop.new(["On the list", "Code only"], Vector2(380, 64))
	listing.position = Vector2(716, 190)
	listing.item_selected.connect(func(i: int) -> void:
		if meet:
			meet.listed = i == 0)
	add_child(listing)
	maps = Drop.new(MapData.MAPS.map(func(m: String) -> String: return MapData.TITLES[m]), Vector2(380, 64))
	maps.position = Vector2(716, 264)
	maps.item_selected.connect(func(i: int) -> void: picked.emit("map", MapData.MAPS[i]))
	add_child(maps)

	for i in SIDE * 2:
		_seats.append(["invite"])
		var row := Button.new()
		for state: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
			row.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		row.size = Vector2(DOOR.x, 252)
		row.set_meta("pad_plain", true)
		row.draw.connect(_draw_row.bind(i))
		row.pressed.connect(_press.bind(i))
		for s: Signal in [row.mouse_entered, row.mouse_exited, row.focus_entered, row.focus_exited]:
			s.connect(row.queue_redraw)
		var face := Face.new(DOOR)
		face.hide()
		row.add_child(face)
		_faces.append(face)
		add_child(row)
		rows.append(row)

	play_button = Button.new()
	for state: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		play_button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	play_button.size = Vector2(470, 120)
	play_button.set_meta("pad_plain", true)
	play_button.draw.connect(func() -> void:
		var lit := PadMenu.marked(play_button)
		Shape.half_pill(play_button, Rect2(-2, 0, 472, 120), Look.AMBER.lightened(0.25) if lit else Look.AMBER)
		Shape.wall(play_button, Vector2(96, 62), "start", 78, Look.TEAL)
		if lit and (PadMenu.keys or PadMenu.picked == play_button):
			Shape.halo(play_button, Rect2(-20, 0, 490, 120), [0, 60, 60, 0]))
	for s: Signal in [play_button.mouse_entered, play_button.mouse_exited, play_button.focus_entered, play_button.focus_exited]:
		s.connect(play_button.queue_redraw)
	play_button.pressed.connect(func() -> void: lobby.start())
	add_child(play_button)

	bots = Drop.new(BOT_WORDS, Vector2(380, 64))
	bots.item_selected.connect(func(i: int) -> void: picked.emit("bots", Settings.CHOICES.bots[i]))
	add_child(bots)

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

	visibility_changed.connect(func() -> void:
		person_menu.hide()
		if not visible:
			_count = 0)
	lobby.changed.connect(_refresh)
	if meet:
		meet.changed.connect(_refresh)
	_sized()


func _sized() -> void:
	if not play_button:
		return
	var down := roundf(maxf(0.0, size.y - 1080.0) * 0.4)
	for i in rows.size():
		rows[i].position = Vector2(96 + (i % SIDE) * 200, CREWS[i / SIDE] + down)
	play_button.position = Vector2(0, size.y - 150)
	bots.position = Vector2(716, size.y - 122)


func show_up(yes: bool) -> void:
	super(yes)
	if yes:
		note = ""
		_refresh()
	else:
		person_menu.hide()
		for list: Drop in [listing, maps, bots]:
			list.show_list(false)


func say(text: String) -> void:
	note = text
	queue_redraw()


# ---- what it shows

## Read from the lobby while it is one; a page sliding away keeps what it showed.
func _refresh() -> void:
	if not is_node_ready() or not lobby.on or not up:
		return
	_leads = lobby.leads()
	_leader = str(lobby.people.get(lobby.leader, {}).get("name", ""))
	var called := "Your game" if _leads else "Lobby"
	if title != called:
		title = called
		_fit_screen() # the way back is as wide as the word
	_code = str(meet.code) if meet else ""
	listing.visible = meet != null and Session.server != null
	if meet:
		listing.selected = 0 if meet.listed else 1
	maps.selected = MapData.MAPS.find(lobby.map)
	bots.selected = Settings.CHOICES.bots.find(lobby.bots)
	for list: Drop in [maps, bots]:
		list.fixed = not _leads
		list.disabled = not _leads
		list.queue_redraw()
	copy_button.visible = _code != ""
	play_button.visible = _leads
	play_button.disabled = not _leads
	for i in rows.size():
		var who := _who(i)
		_seats[i] = who
		var row := rows[i]
		row.disabled = who[0] == "none" or who[0] == "person" and (not _leads or who[1] == lobby.leader) \
				or who[0] == "invite" and not _asks()
		row.mouse_default_cursor_shape = CURSOR_ARROW if row.disabled else CURSOR_POINTING_HAND
		var face := _faces[i]
		face.visible = who[0] == "person" and who[2] != ""
		if face.visible:
			if str(who[3]) in Face.FACE:
				face.hero(who[3], 1.7, 0.43)
			else:
				face.friend("", who[2])
		row.queue_redraw()
	if not lobby.people.has(_asked):
		person_menu.hide()
	var there: int = lobby.people.size()
	if _count and there > _count:
		sound.play("vote")
	_count = there
	_links()
	queue_redraw()


## An empty doorway of your own crew can bring somebody: a friend asked over, or the code to pass on.
func _asks() -> bool:
	return social != null and social.on or _code != ""


## What stands in doorway `i`: ["person", id, name, hero], ["invite"], ["open"] where you can go over, or ["none"].
func _who(i: int) -> Array:
	var me: Dictionary = lobby.mine()
	if me.is_empty():
		return ["none"]
	var there: Array = lobby.side(me.crew if i < SIDE else 1 - me.crew)
	var at := i % SIDE
	if at < there.size():
		var id: int = there[at][0]
		return ["person", id, there[at][1], str(lobby.people[id].get("hero", ""))]
	return ["open"] if i >= SIDE else ["invite"]


func _press(i: int) -> void:
	var who := _who(i)
	match who[0]:
		"open":
			lobby.switch()
		"invite":
			if social and social.on:
				invite_pressed.emit()
			elif _code != "":
				DisplayServer.clipboard_set(_code)
				_copied = 1.5
				copy_button.word = "COPIED"
		"person":
			if not _leads or who[1] == lobby.leader:
				return
			_asked = who[1]
			var row := rows[i]
			person_menu.position = Vector2i(row.get_screen_position() + Vector2(0, DOOR.y + 6) * row.get_global_transform_with_canvas().get_scale())
			person_menu.popup()


func _links() -> void:
	var top: Control = listing if listing.visible else maps
	_link(back, {bottom = copy_button if copy_button.visible else top, right = top})
	_link(copy_button, {top = back, right = top, bottom = rows[0], left = copy_button})
	_link(listing, {top = back, left = copy_button, bottom = maps})
	_link(maps, {top = top if top != maps else back, left = copy_button, bottom = rows[2]})
	for i in rows.size():
		var column := i % SIDE
		_link(rows[i], {
			top = (maps if not maps.disabled else copy_button) if i < SIDE else rows[i - SIDE],
			bottom = rows[i + SIDE] if i < SIDE else play_button if _leads else back,
			left = rows[i - 1] if column else rows[i], right = rows[i + 1] if column < SIDE - 1 else rows[i]})
	_link(play_button, {top = rows[SIDE], right = bots, left = play_button, bottom = play_button})
	_link(bots, {top = rows[SIDE + 3], left = play_button, bottom = bots})


func _link(from: Control, to: Dictionary) -> void:
	for side: String in to:
		from.set("focus_neighbor_" + side, from.get_path_to(to[side]))


func _tick(dt: float) -> void:
	if _copied > 0.0:
		_copied -= dt
		if _copied <= 0.0:
			copy_button.word = "COPY"


# ---- drawing

func _paint() -> void:
	var down := roundf(maxf(0.0, size.y - 1080.0) * 0.4)
	if _code != "":
		for i in mini(4, _code.length()):
			var at := Rect2(96 + i * 102, 196, 92, 126)
			Shape.door(self, at, Look.BONE)
			Shape.wall(self, Vector2(at.get_center().x, 272), _code[i], 56, Look.TEAL, 0)
	elif meet and Session.server: # no code yet, or no way to get one
		for i in 4:
			Shape.door(self, Rect2(96 + i * 102, 196, 92, 126), Color(Look.FILL, 0.6), 4.0)
		if meet.state == meet.State.AWAY:
			Shape.text(self, Vector2(518, 268), "Offline", 29, Look.DIM, 900)
	for side in 2:
		Shape.half_pill(self, Rect2(-2, CREWS[side] + down + 76, 62, 60), Look.BLUE if side == 0 else Look.foe)
	if not _leads and _leader != "":
		Shape.text(self, Vector2(96, size.y - 80), Shape.cut(_leader, 29, 420) + " starts", 29, Look.DIM, 900)
	if note:
		Shape.text(self, Vector2(96, size.y - 170), note, 23, Look.AMBER)


func _draw_row(i: int) -> void:
	var row := rows[i]
	var who: Array = _seats[i]
	var door := Rect2(Vector2.ZERO, DOOR)
	var lit := PadMenu.marked(row) and not row.disabled
	var middle := DOOR.x / 2.0
	var ringed := lit and (PadMenu.keys or PadMenu.picked == row)
	match who[0]:
		"person":
			var you: bool = who[1] == multiplayer.get_unique_id()
			var coming: bool = who[2] == ""
			if you:
				Shape.block(row, door.grow(5), Look.BLUE, [93, 93, 0, 0])
			if coming:
				Shape.door(row, door, Look.FILL, 4.0)
			var called: String = "Joining" if coming else "You" if you else who[2]
			var color := Look.BLUE if you else Look.DIM if coming else Look.WHITE if lit else Look.BONE
			Shape.text(row, Vector2(middle, 247), Shape.cut(called, 26, DOOR.x + 16), 26, color, 700, 0)
		"invite", "open":
			var first: bool = i % SIDE == 0 or _seats[i - 1][0] == "person"
			if lit:
				Shape.door(row, door, Color(Look.foe, 0.18) if who[0] == "open" else Look.LIFT)
			Shape.door(row, door, Look.FILL, 4.0)
			if first or lit:
				Shape.plus(row, Vector2(middle, 116), 30, Look.BONE if lit else Look.FILL)
			if lit:
				var says := "Switch" if who[0] == "open" else "Invite" if social and social.on else "Copy code"
				Shape.text(row, Vector2(middle, 247), says, 26, Look.DIM, 700, 0)
		_:
			Shape.door(row, door, Look.FILL, 4.0)
	if ringed:
		Shape.halo(row, door, [88, 88, 0, 0], Look.AMBER)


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
