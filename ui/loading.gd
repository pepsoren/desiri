extends Control
## The screen between pressing PLAY and standing there. It waits for the server's world, then makes ready what
## would otherwise stall a fight: every hero's model, paints and effects, and the map from all over, each drawn
## once. The server holds the first clock until this says it is done (main/game.gd). Once heroes are chosen it
## shows everybody in the match instead of a place (ui/line_up.gd).

signal cancelled
signal failed(why: String)

const Look := preload("res://ui/look.gd")
const Heroes := preload("res://main/heroes_link.gd")
const Finish := preload("res://ui/finish.gd")
const WallButton := preload("res://ui/wall_button.gd")
const Binds := preload("res://player/binds.gd")
const Places := preload("res://ui/places.gd")
const Built := preload("res://heroes/list.gd")
const Drop := preload("res://abilities/drop.gd")
const Things := preload("res://abilities/things.gd")
const LineUp := preload("res://ui/line_up.gd")

const NO_WORLD := 25.0 # seconds without the server's world before it is given up
const AT_MOST := 60.0 # seconds of warming before playing anyway
const SMOOTH := 20 # frames in a row without a stall: it has settled
const SETTLE_AT_MOST := 3.0
const FIGURES_AT_MOST := 4.0 # seconds the warming waits for the figures of ui/line_up.gd
const TINY := 0.0006

const TELL_EVERY := 0.25 # seconds between telling the others how far this is

enum Stage { WORLD, WARM, SETTLE, WAIT } ## WAIT: done here, others are not.

var game: Node
var up := false
var quick := false ## Scripted runs: nothing to warm, up only until the world is there.
var stage := Stage.WORLD
var together := false ## Heroes are chosen and everybody in the match is on this screen.
var line_up := LineUp.new()

var _page := Control.new() # 1920x1080, centred
var _art := TextureRect.new()
var _cancel: WallButton
var _clock := 0.0
var _since := 0.0 # in this stage
var _smooth := 0
var _steps: Array[Callable] = []
var _done := 0
var _shown := 0.0 # how full the bar is
var _told := 0.0
var _ahead: Node3D # holds what is being drawn, a hair's breadth small in front of the camera
var _eye: Camera3D # looks the map over
var _was_eye: Camera3D
var place := {} ## The one being shown.
var _map: Texture2D

static var _keep := [] # read in once, kept for the run
static var _warmed := {} # what has been drawn: "heroes", a map's key


func _ready() -> void:
	theme = Look.theme()
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = MOUSE_FILTER_STOP
	focus_mode = FOCUS_ALL
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_art) # under the page, over the whole screen
	_art.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_page.size = Vector2(1920, 1080)
	_page.mouse_filter = MOUSE_FILTER_IGNORE
	_page.draw.connect(_draw_page)
	add_child(_page)
	_cancel = WallButton.new("cancel", 30, "word")
	_cancel.position = Vector2(1692, 60)
	_cancel.size = Vector2(180, 56)
	_cancel.pressed.connect(cancel)
	_page.add_child(_cancel)
	line_up.hide()
	_page.add_child(line_up)
	hide()


func begin() -> void:
	if up:
		return
	_open(Stage.WORLD)


## Heroes are chosen: the map is made ready behind the screen that shows who plays whom.
func gather() -> void:
	if not up:
		_open(Stage.WARM)
	_together()


func _together() -> void:
	game.loading_here = true
	_show_line_up()
	_plan()
	_go(Stage.WARM)


## Everybody instead of a place, before the place of this map.
func _show_line_up() -> void:
	together = true
	place = {}
	_map = null
	var picture := "res://ui/champ/%s.webp" % MapData.key
	_art.texture = load(picture) if ResourceLoader.exists(picture) else null
	_art.modulate = Color(0.78, 0.78, 0.78)
	_cancel.hide()
	grab_focus.call_deferred()
	line_up.game = game
	line_up.own = _shown
	line_up.show()
	queue_redraw()
	_page.queue_redraw()


func _hide_line_up() -> void:
	together = false
	line_up.drop()
	line_up.hide()
	_art.modulate = Color.WHITE
	_cancel.show()


func _open(at: Stage) -> void:
	up = true
	_hide_line_up()
	stage = at
	_told = 0.0
	_clock = 0.0
	_since = 0.0
	_done = 0
	_shown = 0.0
	_steps = []
	place = Places.next()
	_art.texture = load(Places.picture(place.key))
	_map = load(Places.picture("map-" + place.map)) if place.map else null
	game.loading_here = true
	show()
	# with a mouse nothing is lit; the screen itself takes the keys away from the page under it
	(_cancel if Binds.on_pad else self as Control).grab_focus.call_deferred()
	queue_redraw()
	_page.queue_redraw()


## Away, with nothing said to the server: the game was left or never began.
func close() -> void:
	if not up:
		return
	up = false
	_hide_line_up()
	hide()
	_clear()
	game.loading_here = false


func cancel() -> void:
	close()
	cancelled.emit()


func progress() -> float:
	match stage:
		Stage.WORLD:
			return 0.15 if Session.local else 0.05
		Stage.WARM:
			var seen := line_up.taken() if together else 0
			var all := _done + _steps.size() + (line_up.wanted() if together else 0)
			return 0.2 + 0.75 * (_done + seen) / maxf(1.0, all)
		Stage.WAIT:
			return 1.0
	return 0.97


func _finish() -> void:
	var on: int = game.state.get("phase", -1)
	if on == RoundRules.Phase.GATHER:
		_go(Stage.WAIT)
		game.loaded()
		return
	close()
	if on == RoundRules.Phase.PICK:
		game.seated()
	else:
		game.loaded()


func _go(to: Stage) -> void:
	stage = to
	_since = 0.0
	_smooth = 0


func _process(dt: float) -> void:
	if not up:
		return
	_clock += dt
	_since += dt
	_shown = maxf(_shown, progress())
	if together:
		line_up.own = _shown
		line_up.step()
		if stage != Stage.WAIT:
			_told -= dt
			if _told <= 0.0:
				_told = TELL_EVERY
				game.loading_far(_shown)
	_page.queue_redraw()
	match stage:
		Stage.WORLD:
			if Session.local and not game.state.is_empty():
				if game.state.phase == RoundRules.Phase.PICK: # the map is made ready later, behind the next one
					_finish()
					return
				if game.state.phase == RoundRules.Phase.GATHER:
					_show_line_up()
				if quick or DisplayServer.get_name() == "headless":
					_finish()
					return
				_plan()
				_go(Stage.WARM)
			elif _since > NO_WORLD:
				close()
				failed.emit("No answer")
		Stage.WARM:
			if quick or DisplayServer.get_name() == "headless":
				_clear()
				_finish()
				return
			_hold()
			# everybody is to be seen first: the rest can wait behind them
			if together and line_up.taken() < line_up.wanted() and _since < FIGURES_AT_MOST:
				return
			if _steps.is_empty() or _since > AT_MOST:
				_clear()
				_go(Stage.SETTLE)
			else:
				_done += 1
				(_steps.pop_front() as Callable).call()
		Stage.SETTLE:
			_smooth = _smooth + 1 if dt < 0.04 else 0
			if _smooth >= SMOOTH or _since > SETTLE_AT_MOST:
				_finish()
		Stage.WAIT:
			if game.state.get("phase", -1) != RoundRules.Phase.GATHER:
				close()


# ---- warming

func _plan() -> void:
	_was_eye = get_viewport().get_camera_3d()
	_ahead = Node3D.new()
	game.add_child(_ahead)
	_ahead.scale = Vector3.ONE * TINY
	_hold()
	if not _warmed.has("heroes"):
		_steps.append(func() -> void: _ahead.add_child(load("res://vfx/warm.gd").new()))
		for info: Dictionary in Heroes.list():
			_steps.append(_third.bind(info.key))
			_steps.append(_first.bind(info.key))
			_steps.append(_nothing) # a frame for the card to draw the two
		var view := get_tree().get_first_node_in_group("things_view")
		for hero: RefCounted in Built.all():
			for ability: RefCounted in hero.abilities:
				if view and ability and (ability.thing_view or ability is Drop):
					_steps.append(_placed.bind(view, ability))
					_steps.append(_nothing)
				if ability:
					_steps.append(_thrown.bind(ability))
		_steps.append(func() -> void: _warmed.heroes = true)
	_steps.append(_plan_skins)
	if not _warmed.has(MapData.key):
		var box := MapData.BOUNDS
		var key: String = MapData.key
		for i in 7:
			var x := lerpf(box.position.x + 8.0, box.end.x - 8.0, i / 6.0)
			for turn in 4:
				_steps.append(_look_from.bind(Vector3(x, 7.0, 0.0), turn * PI / 2.0 + PI / 4.0))
		_steps.append(_look_back)
		_steps.append(func() -> void: _warmed[key] = true)
	_steps.append(_nothing)


func _nothing() -> void:
	pass


func _hold() -> void:
	var camera := get_viewport().get_camera_3d()
	if _ahead and camera:
		_ahead.global_position = camera.global_position - camera.global_basis.z * 2.0


## The skins worn in this match. Asked for when its turn comes: by then everybody's choice is here.
func _plan_skins() -> void:
	for path: String in game.picks.scenes():
		if not _warmed.has(path):
			_steps.push_front(_skin.bind(path))


## Read in and drawn once, so that nobody's clothes are met for the first time in a fight.
func _skin(path: String) -> void:
	var scene: PackedScene = load(path)
	_keep.append(scene)
	_ahead.add_child(scene.instantiate())
	_warmed[path] = true


## A hero as others see them: the model, what is in their hands and the body's own effects.
func _third(key: String) -> void:
	var path := "res://heroes/%s_body.gd" % key
	var made: RefCounted = load("res://heroes/%s.gd" % key).make()
	if made.look:
		_keep.append(load(made.look))
	if not ResourceLoader.exists(path):
		return
	var mate := Finish.Mate.new()
	mate.slot = 100
	mate.hero = made
	mate.add_child(mate.view)
	mate.view.add_child(mate.head)
	mate.head.position.y = made.eye
	_ahead.add_child(mate)
	var script: GDScript = load(path)
	_keep.append(script)
	var body: Node3D = script.new()
	body.player = mate
	mate.view.add_child(body)
	body.set_rim((load("res://desiri_look/look.gd") as GDScript).FRIEND)
	body.show_act(-1, 0, 0.0, 0.016)


## And as they see themselves: the arms.
func _first(key: String) -> void:
	var Figure: GDScript = load("res://desiri_look/figure.gd")
	if not Figure.BODY.has(key) or not ResourceLoader.exists(Figure.BODY[key].replace("_rigged", "_arms")):
		return
	_keep.append(load(Figure.BODY[key].replace("_rigged", "_arms")))
	_ahead.add_child(Figure.make(key, true))


## What an ability sends flying.
func _thrown(ability: RefCounted) -> void:
	var node: Node3D = ability.shot_node(Look.BLUE)
	if node:
		_ahead.add_child(node)


## What an ability puts down in the world: its shapes and paints are not the body's.
func _placed(view: Node3D, ability: RefCounted) -> void:
	var thing := Things.Thing.new()
	thing.ability = ability
	thing.crew = Session.local.crew
	thing.gone = 1 << 30
	var made: Array = view._make(thing)
	if made[1].has("view"):
		made[1].view.thing_drop(made[1]) # its marks on the ground go with it
	view._let_go(made[1])
	var node: Node3D = made[0]
	node.reparent(_ahead, false)
	node.position = Vector3.ZERO
	for part: Node3D in node.find_children("*", "Node3D", true, false):
		part.show() # what is hidden until later has to be drawn once as well


## A turn of the head somewhere on the map, so that everything on it has been drawn once.
func _look_from(at: Vector3, yaw: float) -> void:
	if not _eye:
		_eye = Camera3D.new()
		_eye.fov = 100
		game.add_child(_eye)
	_eye.global_transform = Transform3D(Basis.from_euler(Vector3(-0.2, yaw, 0)), at)
	_eye.make_current()


func _look_back() -> void:
	if _eye:
		_eye.queue_free()
		_eye = null
	if is_instance_valid(_was_eye):
		_was_eye.make_current()


func _clear() -> void:
	_steps = []
	_look_back()
	if is_instance_valid(_ahead):
		_ahead.queue_free()
	_ahead = null


# ---- drawing

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_page.position = ((size - _page.size) / 2.0).floor()
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Look.TEAL)


func _draw_page() -> void:
	var from := -_page.position
	var foot := from.y + size.y
	# dark at the edges, so the words stand clear of the picture: [from, to, how dark at each]
	var shades := [[from.y, 190.0, 0.5, 0.0], [660.0, 860.0, 0.0, 0.5], [860.0, foot, 0.5, 0.88]]
	if together:
		shades = [[from.y, 432.0, 0.55, 0.25], [432.0, 648.0, 0.25, 0.3], [648.0, foot, 0.3, 0.75]]
	for part: Array in shades:
		_page.draw_polygon(PackedVector2Array([Vector2(from.x, part[0]), Vector2(from.x + size.x, part[0]), Vector2(from.x + size.x, part[1]), Vector2(from.x, part[1])]),
				PackedColorArray([Color(Look.TEAL, part[2]), Color(Look.TEAL, part[2]), Color(Look.TEAL, part[3]), Color(Look.TEAL, part[3])]))
	if together:
		_page.draw_rect(Rect2(from.x, foot - 10, size.x, 10), Look.LIFT)
		_page.draw_rect(Rect2(from.x, foot - 10, size.x * line_up.all_far(), 10), Look.BONE)
		return
	var name_of: String = MapData.TITLES.get(MapData.key, "Practice")
	var wide := Look.wall(_page, Vector2(96, 72), name_of, 34, Look.BONE, -1, true)
	if stage == Stage.WORLD and not Session.local:
		Look.text(_page, Vector2(96 + wide + 24, 106), "Connecting", 26, Look.BONE, -1)
	if place:
		Look.wall(_page, Vector2(96, 796), place.name, 76, Look.BONE, -1, true)
		_page.draw_multiline_string(Look.font(), Vector2(98, 930), place.line, HORIZONTAL_ALIGNMENT_LEFT, 1240, 34, -1, Look.BONE)
	if _map:
		var box := Rect2(1382, 768, 442, 216)
		_page.draw_rect(box.grow(5), Look.BONE)
		_page.draw_texture_rect(_map, box, false)
		var at: Vector2 = box.position + box.size * (place.at as Vector2)
		_page.draw_colored_polygon(_pin(at, 34.0, 17.0), Look.TEAL)
		_page.draw_colored_polygon(_pin(at - Vector2(0, 8), 26.0, 13.0), Look.BONE)
		_page.draw_circle(at - Vector2(0, 34.0), 5.0, Look.TEAL, true, -1, true)
	_page.draw_rect(Rect2(from.x, foot - 10, size.x, 10), Look.LIFT)
	_page.draw_rect(Rect2(from.x, foot - 10, size.x * _shown, 10), Look.BONE)


## A drop standing on its point.
static func _pin(at: Vector2, up_by: float, wide: float) -> PackedVector2Array:
	var middle := at - Vector2(0, up_by)
	var made := PackedVector2Array([at])
	for i in 25:
		made.append(middle + Vector2.from_angle(deg_to_rad(150.0 + 240.0 * i / 24.0)) * wide)
	return made
