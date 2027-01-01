extends Control
## Who you play, chosen before anybody stands in the map: your crew down the left, the hero you look at standing
## in the middle before a place of the map, what they can do and wear on the right, every hero along the foot,
## and LOCK. Also shown to somebody who joins after the first doors, for a moment, and during the first vote to
## whoever has not chosen yet.

signal hero_chosen(index: int) ## Looked at, not yet taken.
signal hero_locked(index: int)
signal cards_wanted ## The whole page of the cards.

const Look := preload("res://ui/look.gd")
const Shape := preload("res://ui/shape.gd")
const Heroes := preload("res://main/heroes_link.gd")
const Skins := preload("res://main/skins.gd")
const Cards := preload("res://abilities/cards.gd")
const WallButton := preload("res://ui/wall_button.gd")
const Player := preload("res://player/player.gd")
const Worn := preload("res://ui/worn.gd")
const Binds := preload("res://player/binds.gd")
const PadMenu := preload("res://ui/pad_menu.gd")
const KitPage := preload("res://ui/kit_page.gd")
const Face := preload("res://ui/face.gd")
const FigureStage := preload("res://ui/figure_stage.gd")
const PresetList := preload("res://ui/preset_list.gd")
const CardStrip := preload("res://ui/card_strip.gd")

const PICTURES := "res://ui/champ/"
const FIGURE := Rect2(367, -4, 860, 924) # wider than the drawing's: a long gun turned aside has to fit
const CREW_TOP := 190.0
const CREW_ROW := 112.0
const STRIP := Rect2(80, 922, 1466, 116) # every hero along the foot
const TILE := Vector2(92, 116)
const THUMB := Vector2(92, 106)
const PANEL := 1230.0 # the right side's left edge
const ROWS := Rect2(PANEL, 288, 610, 434) # where the abilities have to fit
## Those whose spear, staff or lamp would stick out over the picture: seen from a little further off.
const FAR := {"azza": 1.124, "anka": 1.124, "merjensy": 1.124}
const COUNTED := 3 ## The last seconds are counted aloud.

var game: Node
var sound: Node ## ui/sound.gd
var pad: Node ## player/pad.gd
var looking := -1 ## The hero you are looking at.
var late := false ## Choosing after the doors.
var doors := {} ## hero index -> Button
var thumbs := {} ## "outfit" and "weapon" -> [[skin, Button]] of the one looked at.
var lock: WallButton
var cards := CardStrip.new()
var list := PresetList.new()
var preview := {} ## part -> a skin that is only looked at: one they have not won.
var figure := FigureStage.new()

var _page := Control.new() # 1920x1080, centred
var _under := Control.new() # behind the figure
var _face := Control.new() # drawn over the buttons
var _wear := Control.new() # holds the little pictures of skins
var _drag := Control.new()
var _disc := GradientTexture2D.new()
var _shade := ShaderMaterial.new()
var _round := -1
var _shown := -1 # whose skins and words are laid out
var _laid := 0 # how many heroes the strip was laid out for
var _sent: Array = [] # [hero, outfit, weapon] last said to the server
var _clock := 0.0
var _turned := 0.0 # by hand
var _seen := 0.0 # how far the figure has come in
var _left := 99 # the last second counted
var _texts := {} # hero -> [size, gap, lines of each row]
var _skins := true # whether this player has any to choose from: levels and skins are for those who play through grapple


func _ready() -> void:
	theme = Look.theme()
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_page.size = Vector2(1920, 1080)
	_page.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_page)
	# the faces along the foot are big files: read while the menu is up, or the page's first frame stands still
	for hero: Dictionary in Heroes.list():
		if hero.art != "":
			ResourceLoader.load_threaded_request(hero.art)
	var fade := Gradient.new()
	fade.set_color(0, Color(0.02, 0.055, 0.067, 0.72))
	fade.set_color(1, Color(0.02, 0.055, 0.067, 0.0))
	_disc.gradient = fade
	_disc.fill = GradientTexture2D.FILL_RADIAL
	_disc.fill_from = Vector2(0.5, 0.5)
	_disc.fill_to = Vector2(1.0, 0.5)
	_under.mouse_filter = MOUSE_FILTER_IGNORE
	_under.draw.connect(func() -> void: _under.draw_texture_rect(_disc, Rect2(597, 838, 400, 60), false))
	_page.add_child(_under)
	figure.position = FIGURE.position
	figure.size = FIGURE.size
	figure.lens = 26.0
	figure.from = Vector3(0, 1.12, 5.6)
	figure.samples = Viewport.MSAA_4X
	_shade.shader = load("res://ui/shaders/figure_shadow.gdshader")
	figure.material = _shade
	_page.add_child(figure)
	_drag.position = Vector2(440, 150)
	_drag.size = Vector2(720, 750)
	_drag.mouse_default_cursor_shape = CURSOR_HSIZE
	_drag.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_turned += e.relative.x * 0.012)
	_page.add_child(_drag)
	_wear.mouse_filter = MOUSE_FILTER_IGNORE
	_page.add_child(_wear)
	_lay_out()
	lock = WallButton.new("lock", 36, "amber")
	lock.position = Vector2(1588, 928)
	lock.size = Vector2(252, 104)
	lock.pressed.connect(func() -> void:
		if looking >= 0:
			preview = {}
			hero_locked.emit(looking))
	_page.add_child(lock)
	cards.position = Vector2(1610, 222)
	cards.pressed.connect(func() -> void: cards_wanted.emit())
	_page.add_child(cards)
	_face.size = _page.size
	_face.mouse_filter = MOUSE_FILTER_IGNORE
	_face.draw.connect(_draw_face)
	_page.add_child(_face)
	_build_list()


## The card presets, as a dropdown that says what it is.
func _build_list() -> void:
	list.position = Vector2(1610, 158)
	list.size = Vector2(230, 56)
	list.focus_mode = FOCUS_ALL
	list.add_theme_font_override("font", Look.font("black"))
	list.add_theme_font_size_override("font_size", 20)
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var box := Look.box(Look.LIFT if state == "normal" else Look.FILL, 0)
		if state == "focus":
			box.bg_color = Color(0, 0, 0, 0)
			box.set_border_width_all(3)
			box.border_color = Look.BONE
		box.content_margin_left = 88
		box.content_margin_right = 12
		list.add_theme_stylebox_override(state, box)
	list.draw.connect(func() -> void: Shape.text(list, Vector2(18, 35), "Cards:", 20, Look.BONE, 900))
	_page.add_child(list)


func _button(at: Rect2, on: Control) -> Button:
	var b := Button.new()
	b.flat = true
	b.focus_mode = FOCUS_ALL
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	b.position = at.position
	b.size = at.size
	on.add_child(b)
	return b


## The strip along the foot: by role, a little apart from one another.
func _lay_out() -> void:
	var all := Heroes.list()
	_laid = all.size()
	for b: Button in doors.values():
		b.queue_free()
	doors = {}
	var groups: Array = Heroes.ROLES.keys().map(func(role: String) -> Array:
		return range(all.size()).filter(func(i: int) -> bool: return all[i].role == role))
	var gaps := (all.size() - 1) * 10.0 + (groups.size() - 1) * 16.0
	var wide := minf(TILE.x, floorf((STRIP.size.x - gaps) / all.size()))
	var tall := roundf(wide * TILE.y / TILE.x)
	var x := STRIP.position.x
	for group: Array in groups:
		for index: int in group:
			var b := _button(Rect2(x, STRIP.end.y - tall, wide, tall), _page)
			b.pressed.connect(look.bind(index))
			doors[index] = b
			x += wide + 10.0
		x += 16.0
	if _face.is_inside_tree():
		_page.move_child(_face, -1)
		_page.move_child(list, -1)


func clear() -> void:
	looking = -1
	preview = {}
	_round = -1
	_shown = -1
	_sent = []
	_left = 99
	_turned = 0.0
	_seen = 0.0
	figure.drop()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_RESIZED:
			_page.position = ((size - _page.size) / 2.0).floor()
			queue_redraw()
		NOTIFICATION_VISIBILITY_CHANGED:
			if is_inside_tree(): # the page covers everything: the world under it need not be drawn
				get_viewport().disable_3d = is_visible_in_tree()
				queue_redraw()


## Click a hero.
func look(index: int) -> void:
	var me: Player = Session.local
	if not me or game.picks.locked(me.id) or index < 0:
		return
	if index != looking:
		_turned = 0.0
	looking = index
	hero_chosen.emit(index)


## Say to the server what they wear as the hero looked at.
func dress() -> void:
	var key: String = Heroes.hero(looking).get("key", "")
	if key == "":
		return
	_sent = [looking, _wears(key, Skins.OUTFIT), _wears(key, Skins.WEAPON)]
	game.picks.dress(_sent[1], _sent[2])


func _wears(key: String, part: String) -> String:
	return game.locker.wearing(key, part) if _skins else ""


## The skin shown for `part` of the hero looked at.
func shown_skin(key: String, part: String) -> String:
	return preview.get(part, _wears(key, part))


## Click a little picture. What they have is worn; the rest can only be looked at.
func choose_skin(part: String, skin: String) -> void:
	var key: String = Heroes.hero(looking).get("key", "")
	if sound:
		sound.play("click")
	if not game.locker.wear(key, part, skin):
		preview[part] = skin
		return
	preview.erase(part)
	game.locker.save()
	dress()


func _process(dt: float) -> void:
	var me: Player = Session.local
	if not me or game.state.is_empty():
		return
	if game.state.round != _round:
		_round = game.state.round
		looking = -1
	if not visible:
		if looking >= 0 or _shown >= 0:
			looking = -1 # next time it opens on the hero you have
			_shown = -1
			_sent = []
			_seen = 0.0
			figure.drop()
		_left = 99
		return
	if _laid != Heroes.list().size():
		_lay_out()
	var picks: Node = game.picks
	var mine: int = picks.hero_of(me.id)
	if picks.locked(me.id) or looking < 0:
		looking = mine
	if looking < 0 and picks.view.has(me.id):
		look(_first_choice(me))
	# a hero the server gave, or one looked at before the server knew
	if looking >= 0 and mine == looking:
		var key: String = Heroes.hero(looking).key
		if _sent != [looking, _wears(key, Skins.OUTFIT), _wears(key, Skins.WEAPON)]:
			dress()
	var hero := Heroes.hero(looking)
	var skins: bool = game.locker.get("on") != false
	if skins != _skins:
		_skins = skins
		_texts = {}
		_shown = -1
	if looking != _shown:
		_shown = looking
		preview = {}
		_seen = 0.0
		_lay_thumbs()
		figure.read_ahead(Heroes.list().map(func(h: Dictionary) -> String: return h.key))
	var key: String = hero.get("key", "")
	cards.game = game
	if cards.hero != key:
		cards.hero = key
	list.shop = game.shop
	list.visible = cards.visible
	if list.visible:
		list.show_hero(key)
	var held: int = picks.holder(me.crew, looking) if looking >= 0 else 0
	var taken: bool = held != 0 and held != me.id and not game.roster.get(held, {}).get("bot", false)
	lock.disabled = looking < 0 or picks.locked(me.id) or taken
	var word := "locked" if picks.locked(me.id) else "lock"
	if lock.word != word:
		lock.word = word
		lock.tall = 28.0 if word == "locked" else 36.0
	lock.centre = 0.6 if Binds.on_pad and not lock.disabled else 0.0 # beside the pad's sign
	_stand(key, dt)
	_count()
	queue_redraw()
	_under.queue_redraw()
	_face.queue_redraw()


## The one last played, if nobody of the crew has them, else the first who is free.
func _first_choice(me: Player) -> int:
	var free := func(i: int) -> bool:
		var held: int = game.picks.holder(me.crew, i)
		return held == 0 or game.roster.get(held, {}).get("bot", false)
	var last := Heroes.find(game.my_hero)
	if last >= 0 and free.call(last):
		return last
	for i in Heroes.list().size():
		if free.call(i):
			return i
	return 0


func _stand(key: String, dt: float) -> void:
	if key == "":
		return
	_clock += dt
	if pad and Binds.on_pad:
		_turned += pad.stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y).x * dt * 3.0
	figure.want(key, shown_skin(key, Skins.OUTFIT), shown_skin(key, Skins.WEAPON))
	figure.back = FAR.get(key, 1.0)
	figure.yaw = PI + 0.38 + sin(_clock * 0.45) * 0.12 + _turned
	figure.step(dt)
	# a change of skin keeps the one that stands there until the other is built
	_seen = minf(1.0, _seen + dt / 0.16) if figure.there() or _seen > 0.0 else 0.0
	_shade.set_shader_parameter("seen", _seen)
	figure.visible = _seen > 0.0


func _seconds() -> float:
	return game.picks.late_left() if late else game.state.time_left


func _count() -> void:
	var n := ceili(_seconds())
	if n == _left:
		return
	var counts: bool = late or game.state.phase == RoundRules.Phase.PICK # during a vote the doors count themselves
	if counts and n < _left and n >= 1 and n <= COUNTED and sound:
		sound.play("count_%d" % n)
	_left = n


## The little pictures of what the one looked at can wear.
func _lay_thumbs() -> void:
	for part: String in thumbs:
		for one: Array in thumbs[part]:
			one[1].queue_free()
	thumbs = {}
	var key: String = Heroes.hero(looking).get("key", "")
	if key == "" or not _skins:
		return
	var x := PANEL
	for part: String in Skins.PARTS:
		var row: Array = []
		for skin: String in [""] + Skins.of(key, part).map(func(s: Array) -> String: return s[0]):
			var b := _button(Rect2(x, 768, THUMB.x, THUMB.y), _wear)
			b.pressed.connect(choose_skin.bind(part, skin))
			b.tooltip_text = Skins.title(key, skin)
			row.append([skin, b])
			x += THUMB.x + 12.0
		thumbs[part] = row
		x += 44.0 - 12.0


## The little picture of `hero`'s `skin` for `part`, null where there is none (tests/look/skin_pictures.gd).
static func picture(hero: String, part: String, skin: String) -> Texture2D:
	var path := PICTURES + "%s-%s-%s.webp" % [hero, part, skin if skin else "own"]
	return Look.picture(path) if ResourceLoader.exists(path) else null


func _input(event: InputEvent) -> void:
	# the first arrow of the keys starts at the hero looked at, and the engine takes it from there
	if not is_visible_in_tree() or not event is InputEventKey or not event.pressed or get_viewport().gui_get_focus_owner():
		return
	if doors.has(looking) and ["ui_left", "ui_right", "ui_up", "ui_down"].any(func(a: String) -> bool: return event.is_action_pressed(a)):
		doors[looking].grab_focus()
		get_viewport().set_input_as_handled()


# ---- drawing

## The place behind everything, over the whole screen, dark where words stand.
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Look.TEAL)
	var path := PICTURES + "%s.webp" % MapData.key
	if ResourceLoader.exists(path):
		var place := Look.picture(path)
		var whole := place.get_size()
		var by := maxf(size.x / whole.x, size.y / whole.y)
		draw_texture_rect(place, Rect2((size - whole * by) / 2.0, whole * by), false)
	var from := _page.position
	_band(true, [[-from.x, 0.94], [0.0, 0.94], [384.0, 0.72], [691.0, 0.0], [998.0, 0.0], [1267.0, 0.86], [1920.0, 0.96], [size.x - from.x, 0.96]])
	_band(false, [[-from.y, 0.75], [0.0, 0.75], [173.0, 0.0], [799.0, 0.0], [907.0, 0.97], [size.y - from.y, 0.97]])


## A shade that runs across (or down) the screen: [place on the page, how dark].
func _band(across: bool, stops: Array) -> void:
	var from := _page.position
	for i in stops.size() - 1:
		var a: float = stops[i][0]
		var b: float = stops[i + 1][0]
		if b - a < 0.5:
			continue
		var box := Rect2(from.x + a, 0, b - a, size.y) if across else Rect2(0, from.y + a, size.x, b - a)
		var first := Color(Look.TEAL, stops[i][1])
		var last := Color(Look.TEAL, stops[i + 1][1])
		draw_polygon(PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]),
				PackedColorArray([first, last, last, first] if across else [first, first, last, last]))


func _draw_face() -> void:
	var me: Player = Session.local
	if not me or game.state.is_empty():
		return
	Shape.wall(_face, Vector2(80, 73), MapData.TITLES.get(MapData.key, ""), 46, Look.BONE)
	_draw_clock()
	if not late:
		_draw_foes()
	_draw_crew(me)
	var hero := Heroes.hero(looking)
	if hero:
		_draw_hero(hero)
		_draw_abilities()
		_draw_thumbs(hero.key)
	_draw_strip(me)
	if Binds.on_pad and not lock.disabled:
		Worn.key(_face, Vector2(1606, 963), Binds.pad_name(JOY_BUTTON_X), 34.0, Look.TEAL, Look.BONE)


func _draw_clock() -> void:
	var font := Look.font("black")
	var what := str(ceili(_seconds()))
	var wide := font.get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, 92).x
	var at := Vector2(960 - wide / 2.0, Shape.baseline(font, 92, 74))
	_face.draw_string_outline(font, at + Vector2(0, 2), what, HORIZONTAL_ALIGNMENT_LEFT, -1, 92, 14, Color(Look.TEAL, 0.3))
	_face.draw_string_outline(font, at + Vector2(0, 2), what, HORIZONTAL_ALIGNMENT_LEFT, -1, 92, 6, Color(Look.TEAL, 0.35))
	_face.draw_string(font, at, what, HORIZONTAL_ALIGNMENT_LEFT, -1, 92, Look.BONE)


## The other crew: only how many of them have locked.
func _draw_foes() -> void:
	var locked: int = game.state.get("foes_locked", 0)
	var there: int = game.roster.values().filter(func(r: Dictionary) -> bool: return r.crew != Session.local.crew).size()
	var n := clampi(there, 0, Tuning.TEAM_SIZE)
	for i in n:
		var box := Rect2(1840 - n * 60 + 10 + i * 60, 40, 50, 64)
		var shut := i < locked
		_face.draw_colored_polygon(Look.arch(box), Look.foe if shut else Look.LIFT)
		if shut:
			Look.icon(_face, "lock", box.get_center() + Vector2(0, 2), 22, Look.TEAL)
		else:
			Shape.text(_face, Vector2(box.get_center().x, box.get_center().y + 10), "?", 24, Color("4d6a70"), 900, 0)


## A hero's face in a doorway.
static func draw_face(on: CanvasItem, hero: Dictionary, box: Rect2, tint := Color.WHITE) -> void:
	on.draw_colored_polygon(Look.arch(box), Color("0a1a1e"))
	if not hero or hero.art == "":
		return
	var picture_of := Look.picture(hero.art)
	var high := box.size.y * 2.3
	var wide := high * picture_of.get_width() / picture_of.get_height()
	var spot: Vector2 = Face.FACE.get(hero.key, Vector2(hero.focus.x, 0.25))
	var x := minf(0.0, maxf(box.size.x - wide, box.size.x * 0.5 - spot.x * wide))
	var y := minf(0.0, maxf(box.size.y - high, box.size.y * 0.42 - spot.y * high))
	Look.through(on, Look.arch(box), hero.art, Rect2(box.position + Vector2(x, y), Vector2(wide, high)), tint)


## You first, then the others of your crew.
func crew_ids(me: Player) -> Array:
	return [me.id] + game.roster.keys().filter(func(id: int) -> bool: return id != me.id and game.roster[id].crew == me.crew)


func _draw_crew(me: Player) -> void:
	var ids := crew_ids(me)
	for i in mini(ids.size(), 6):
		var id: int = ids[i]
		var mine: bool = id == me.id
		var index: int = looking if mine else game.picks.hero_of(id)
		var locked: bool = game.picks.locked(id)
		var top := CREW_TOP + i * CREW_ROW
		var box := Rect2(80, top + 7, 78, 98)
		var ring := Look.BONE if mine else Look.BLUE if locked else Look.FILL
		var wide := 5.0 if mine else 4.0
		Look.outline(_face, Look.arch(box, wide / 2.0), ring, wide)
		draw_face(_face, Heroes.hero(index), box, Color(1, 1, 1, 1.0 if mine or locked else 0.65))
		var called: String = "You" if mine else game.roster[id].name
		Shape.text(_face, Vector2(178, top + 52), Shape.cut(called, 26, 230, 900), 26, Look.BONE, 900)
		var hero := Heroes.hero(index)
		if not hero:
			continue
		var x := 178.0
		if locked:
			Look.icon(_face, "lock", Vector2(x + 8, top + 73), 17, Look.DIM)
			x += 24.0
		Shape.text(_face, Vector2(x, top + 80), hero.title, 20, Look.DIM)


func _draw_hero(hero: Dictionary) -> void:
	var size_of := 76
	while size_of > 48 and Shape.wall_width(hero.title, size_of) > 360.0:
		size_of -= 2
	Shape.wall(_face, Vector2(PANEL, 188), hero.title, size_of, Look.BONE)
	Look.icon(_face, "role-" + hero.role, Vector2(PANEL + 11, 250), 22, Look.DIM)
	var x := PANEL + 34
	x += Shape.text(_face, Vector2(x, 257), Heroes.ROLES[hero.role].to_upper(), 20, Look.DIM, 700, -1, 3.0) + 29.0
	var built := KitPage._built(hero.key)
	if built:
		Shape.text(_face, Vector2(x, 257), "%d HEALTH" % built.health, 20, Look.DIM)


## [letters, gap, [lines of each row]], small enough that all of them fit.
func _fitted(index: int, rows: Array) -> Array:
	if _texts.has(index):
		return _texts[index]
	var size_of := 18
	var gap := 20.0 if rows.size() <= 4 else 12.0
	while true:
		var font := Look.inter(600, size_of)
		var lines: Array = rows.map(func(a: Dictionary) -> PackedStringArray: return KitPage._even(a.text, size_of, ROWS.size.x - 82.0, font))
		var high := -gap
		for one: PackedStringArray in lines:
			high += _row_height(size_of, one.size()) + gap
		if high <= _rows_room() or size_of <= 13:
			_texts[index] = [size_of, gap, lines]
			break
		if gap > 12.0:
			gap -= 4.0
		else:
			size_of -= 1
	return _texts[index]


static func _row_height(size_of: int, lines: int) -> float:
	return maxf(62.0, 25.3 + lines * size_of * 1.3)


## Where each ability's words stand on the page.
func _rows_room() -> float:
	return ROWS.size.y if _skins else STRIP.position.y - 42.0 - ROWS.position.y # down to the foot, without the skins


func ability_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	var rows := KitPage.rows(looking)
	if rows.is_empty():
		return out
	var made := _fitted(looking, rows)
	var y := ROWS.position.y
	for i in rows.size():
		var high := _row_height(made[0], made[2][i].size())
		out.append(Rect2(PANEL, y, ROWS.size.x, high))
		y += high + made[1]
	return out


func _draw_abilities() -> void:
	var rows := KitPage.rows(looking)
	if rows.is_empty():
		return
	var made := _fitted(looking, rows)
	var size_of: int = made[0]
	var font := Look.inter(600, size_of)
	var at := ability_rects()
	for i in rows.size():
		var a: Dictionary = rows[i]
		var top: float = at[i].position.y
		var box := Rect2(PANEL, top, 62, 62)
		_face.draw_rect(box, Look.BONE if a.ultimate else Look.LIFT)
		Look.icon(_face, a.icon, box.get_center(), 44, Look.TEAL if a.ultimate else Look.BONE)
		var x := PANEL + 82
		var wide := Shape.text(_face, Vector2(x, top + 20), a.title, 22, Look.BONE, 900)
		Look.plain(_face, Vector2(x + wide + 12, top + 20), a.key if a.key else "always", 16, Look.DIM)
		for n in made[2][i].size():
			var middle: float = top + 25.3 + (n + 0.5) * size_of * 1.3
			_face.draw_string(font, Vector2(x, Shape.baseline(font, size_of, middle)), made[2][i][n], HORIZONTAL_ALIGNMENT_LEFT, -1, size_of, Color("c6cdc4"))


func _draw_thumbs(key: String) -> void:
	for part: String in thumbs:
		var row: Array = thumbs[part]
		var first: Button = row[0][1]
		Shape.text(_face, Vector2(first.position.x, 752), part.to_upper(), 17, Look.DIM, 700, -1, 3.0)
		var on := shown_skin(key, part)
		for one: Array in row:
			var skin: String = one[0]
			var b: Button = one[1]
			var box := Rect2(b.position, b.size)
			var lit := PadMenu.marked(b)
			_face.draw_rect(box, Color("4a7079") if lit else Look.FILL)
			var made := picture(key, part, skin)
			if made:
				_face.draw_texture_rect(made, box, false)
			else: # nothing in their hands to show
				Look.icon(_face, Heroes.hero(looking).abilities[0].icon, box.get_center(), 52)
			var owned: bool = game.locker.has(key, part, skin)
			if not owned:
				_face.draw_rect(box, Color(Look.TEAL, 0.5))
				var mark := Vector2(box.end.x - 18, box.end.y - 18)
				Shape.disc(_face, mark, 14.0, Look.TEAL)
				Look.icon(_face, "lock", mark, 18, Look.BONE)
			if skin == on:
				_face.draw_rect(box.grow(2), Look.BONE if owned else Look.DIM, false, 4.0)


## The crew mate who has locked `index` (0 none), and those who only look at it; people before bots.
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


func _draw_strip(me: Player) -> void:
	for index: int in doors:
		var b: Button = doors[index]
		var box := Rect2(b.position, b.size)
		var mates := _mates(me, index)
		var other: int = mates[0]
		var who: int = other if other else mates[1][0] if mates[1] else 0
		var mine := looking == index
		if mine:
			Look.outline(_face, Look.arch(box, 2.5), Look.BONE, 5.0)
		elif other:
			Look.outline(_face, Look.arch(box, 2.0), Look.BLUE, 4.0)
		draw_face(_face, Heroes.hero(index), box, Color(1, 1, 1, 0.35 if other else 1.0))
		if who and not mine and not other:
			_dashes(Look.arch(box, -2.0))
		if PadMenu.marked(b) and not mine and not game.picks.locked(me.id):
			Look.outline(_face, Look.arch(box, 2.0), Color(Look.BONE, 0.55), 4.0)
		if not who:
			continue
		var bar := Rect2(box.position.x, box.end.y - 26, box.size.x, 26)
		_face.draw_rect(bar, Look.BLUE if other else Look.TEAL)
		var called: String = game.roster.get(who, {}).get("name", "")
		if not other and mates[1].size() > 1:
			called += " +%d" % (mates[1].size() - 1)
		Shape.text(_face, Vector2(bar.get_center().x, bar.end.y - 8), Shape.cut(called, 15, bar.size.x - 6, 900), 15,
				Look.TEAL if other else Look.BLUE, 900, 0)


func _dashes(line: PackedVector2Array) -> void:
	var on := 14.0
	var off := 9.0
	var run := 0.0 # how far into the current dash or gap
	var drawing := true
	line.append(line[0])
	for i in line.size() - 1:
		var from := line[i]
		var step := line[i + 1] - from
		var length := step.length()
		var at := 0.0
		while at < length:
			var span := minf((on if drawing else off) - run, length - at)
			if drawing:
				_face.draw_line(from + step * (at / length), from + step * ((at + span) / length), Look.BLUE, 4.0, true)
			at += span
			run += span
			if run >= (on if drawing else off) - 0.01:
				run = 0.0
				drawing = not drawing
