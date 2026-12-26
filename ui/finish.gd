extends Control
## The end of a match: who won, your crew standing there, the best numbers of the match, then Again or
## Leave. The next match starts by itself whatever anyone presses.

signal again_pressed
signal leave_pressed


## What a hero's body needs to know about its player. This one just stands there.
class Mate extends Node3D:
	signal shot(from: Vector3, to: Vector3) # warning-ignore:unused_signal
	signal hurt(damage: int) # warning-ignore:unused_signal
	var is_local := false
	var slot := 0 # none of a real player, so that nothing in the match is taken for theirs
	var crew := 0
	var hero: RefCounted
	var alive := true
	var grounded := true
	var velocity := Vector3.ZERO
	var track: RefCounted = null
	var kit: RefCounted = null
	var view := Node3D.new()
	var head := Node3D.new()

	func is_reloading() -> bool:
		return false


const Look := preload("res://ui/look.gd")
const WallButton := preload("res://ui/wall_button.gd")
const Heroes := preload("res://main/heroes_link.gd")
const Faces := preload("res://ui/faces.gd")
const Player := preload("res://player/player.gd")

const LINE := Rect2(160, 268, 1600, 470) # where your crew stands
const SPACING := 1.85 # metres between two of them
const STAGE := Vector3(0, 500, 0) # far from any place on the map, which a body would take for the cart
const WORDS := {"hauled": ["HAULED", "%d m"], "healed": ["HEALED", "%d"], "damage": ["DAMAGE", "%d"], "steals": ["STEALS", "%d"]}

var game: Node
var again: WallButton
var leave: WallButton

var _page := Control.new() # 1920x1080, centred
var _stage: SubViewport
var _view := TextureRect.new()
var _camera := Camera3D.new()
var _figures := Node3D.new()
var _mates: Array = [] # [Mate, body]
var _crew: Array = [] # [id, name, hero key], in the order they stand
var _built := ""
var _age := 0.0
var _said := false


func _ready() -> void:
	theme = Look.theme()
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_page.size = Vector2(1920, 1080)
	_page.draw.connect(_draw_page)
	add_child(_page)
	_view.position = LINE.position
	_view.size = LINE.size
	_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_view.mouse_filter = MOUSE_FILTER_IGNORE
	_page.add_child(_view)
	again = WallButton.new("again", 50, "amber")
	again.position = Vector2(700, 934)
	again.size = Vector2(340, 104)
	again.focus_mode = FOCUS_NONE
	again.pressed.connect(func() -> void:
		_said = true
		again_pressed.emit())
	_page.add_child(again)
	leave = WallButton.new("leave", 44, "word")
	leave.position = Vector2(1100, 950)
	leave.size = Vector2(240, 72)
	leave.focus_mode = FOCUS_NONE
	leave.pressed.connect(func() -> void: leave_pressed.emit())
	_page.add_child(leave)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_page.position = ((size - _page.size) / 2.0).floor()
		queue_redraw()


func clear() -> void:
	_said = false
	_built = ""
	_age = 0.0
	_dismiss()


func _dismiss() -> void:
	_mates.clear()
	for c in _figures.get_children():
		c.queue_free()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Look.TEAL)
	draw_rect(Rect2(0, _page.position.y + 268, size.x, 470), Look.WALL_TEAL)


func _process(dt: float) -> void:
	var me: Player = Session.local
	var state: Dictionary = game.state
	if not visible or not me or state.is_empty() or state.phase != RoundRules.Phase.MATCH_END:
		if _built != "":
			clear()
		if _stage:
			_stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	_age += dt
	_gather(me)
	var said: bool = _said or me.id in state.get("again", [])
	again.disabled = said
	again.word = "ready" if said else "again"
	_page.queue_redraw() # first: who won is told whatever the figures do
	for mate: Array in _mates:
		mate[1].show_act(-1, 0, 0.0, dt)


## Your crew, you in the middle; rebuilt only if it changes.
func _gather(me: Player) -> void:
	var mates: Array = Session.players.values().filter(func(p: Player) -> bool: return p.crew == me.crew and p != me)
	mates.sort_custom(func(a: Player, b: Player) -> bool: return a.slot < b.slot)
	var line: Array = mates.slice(0, 4)
	line.insert(line.size() / 2, me)
	_crew = line.map(func(p: Player) -> Array:
		return [p.id, "You" if p == me else game.roster.get(p.id, {}).get("name", ""), p.hero.key])
	var key := str(_crew.map(func(c: Array) -> Array: return [c[0], c[2]]))
	if _stage:
		_stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if key == _built:
		return
	_built = key
	_stand(me.crew)


func _make_stage() -> void:
	_stage = SubViewport.new()
	_stage.size = Vector2i(LINE.size)
	_stage.own_world_3d = true
	_stage.transparent_bg = true
	_stage.msaa_3d = Viewport.MSAA_2X
	add_child(_stage)
	_view.texture = _stage.get_texture()
	var Desiri: GDScript = load("res://desiri_look/look.gd")
	Desiri.setup()
	var sun: DirectionalLight3D = Desiri.sun()
	sun.rotation_degrees = Vector3(-38, -34, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = false
	_stage.add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_camera.environment = env
	_camera.fov = 28
	_camera.position = STAGE + Vector3(0, 1.35, 6.0)
	_stage.add_child(_camera)
	var ground := StaticBody3D.new() # the feet look for it
	ground.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(20, 1, 6)
	shape.shape = box
	ground.add_child(shape)
	ground.position = STAGE + Vector3(0, -0.5, 0)
	_stage.add_child(ground)
	_stage.add_child(_figures)
	_camera.current = true


## Each of them in their own body, which shows by itself whether their crew has won: see motion/actor.gd.
func _stand(crew: int) -> void:
	if not _stage:
		_make_stage()
	_dismiss()
	var Desiri: GDScript = load("res://desiri_look/look.gd")
	for i in _crew.size():
		var key: String = _crew[i][2]
		var path := "res://heroes/%s_body.gd" % key
		if not ResourceLoader.exists(path):
			continue
		var mate := Mate.new()
		mate.crew = crew
		mate.slot = 100 + i
		mate.hero = load("res://heroes/%s.gd" % key).make()
		mate.add_child(mate.view)
		mate.view.add_child(mate.head)
		mate.head.position.y = mate.hero.eye
		var x := (i - (_crew.size() - 1) / 2.0) * SPACING
		mate.position = STAGE + Vector3(x, 0, 0.0 if i == _crew.size() / 2 else -0.35)
		mate.view.rotation.y = PI - x * 0.07 # turned to the middle of the floor
		_figures.add_child(mate)
		var body: Node3D = load(path).new()
		body.player = mate
		mate.view.add_child(body)
		body.set_rim(Desiri.FRIEND)
		_mates.append([mate, body])


## Where the figure at `index` of the line stands, on the page.
func _spot(index: int) -> float:
	var metres := (index - (_crew.size() - 1) / 2.0) * SPACING
	var half_height := 6.0 * tan(deg_to_rad(14.0))
	return LINE.get_center().x + metres / (half_height * 2.0) * LINE.size.y


func _draw_page() -> void:
	var me: Player = Session.local
	var state: Dictionary = game.state
	if not me or state.is_empty() or state.phase != RoundRules.Phase.MATCH_END:
		return
	var won: bool = state.match_winner == me.crew
	var grown := 1.0 + 0.3 * exp(-_age * 9.0)
	_page.draw_set_transform(Vector2(960, 110), 0.0, Vector2(grown, grown))
	Look.wall(_page, Vector2(0, -70), "victory" if won else "defeat", 130, Look.side(won), 0)
	_page.draw_set_transform(Vector2.ZERO)
	Look.score(_page, Rect2(960 - 130, 188, 96, 86), true, state.scores[me.crew])
	Look.score(_page, Rect2(960 + 34, 188, 96, 86), false, state.scores[1 - me.crew])
	for i in _crew.size():
		var x := _spot(i)
		var you: bool = _crew[i][0] == me.id
		var hero := Heroes.hero(Heroes.find(_crew[i][2]))
		var words: String = _crew[i][1]
		var wide := maxf(Look.width(words, 28, "black"), 120.0) + 28
		_page.draw_rect(Rect2(x - wide / 2.0, 746, wide, 40), Look.BONE if you else Look.LIFT)
		Look.plain(_page, Vector2(x, 776), words, 28, Look.TEAL if you else Look.BONE, 0, "black")
		if hero:
			Look.plain(_page, Vector2(x, 812), hero.title, 22, Look.DIM, 0)
	_draw_best(me, state.get("best", []))
	var seconds := ceili(state.time_left)
	Look.plain(_page, Vector2(960, 1062), "next match %d" % seconds, 24, Look.DIM, 0)
	var people: int = state.get("people", 1)
	if people > 1:
		var ready: int = state.get("again", []).size()
		for n in people:
			var mark := Rect2(560 + n * 24 - (people - 1) * 12, 972, 18, 28)
			_page.draw_colored_polygon(Look.arch(mark), Look.BLUE if n < ready else Look.LIFT)


func _draw_best(me: Player, best: Array) -> void:
	var wide := 340.0
	var from := 960.0 - (best.size() * (wide + 20) - 20) / 2.0
	for i in best.size():
		var entry: Dictionary = best[i]
		var shown := clampf(_age * 3.0 - 1.2 - i * 0.5, 0.0, 1.0) # one after the other
		if shown <= 0.0:
			continue
		var box := Rect2(from + i * (wide + 20), 828 + 20 * (1.0 - shown), wide, 90)
		var ours: bool = entry.crew == me.crew
		_page.draw_rect(box, Color(Look.LIFT, shown))
		_page.draw_rect(Rect2(box.position, Vector2(6, box.size.y)), Color(Look.side(ours), shown))
		var hero := Heroes.hero(Heroes.find(entry.hero))
		if hero:
			Faces.draw(_page, hero, Rect2(box.position.x + 20, box.position.y + 10, 62, 72), Color(1, 1, 1, shown))
		var words: Array = WORDS[entry.key]
		Look.caps(_page, box.position + Vector2(92, 34), words[0], 20, Color(Look.DIM, shown), -1)
		var who: String = "You" if entry.id == me.id else entry.name
		var size_of := 28
		while size_of > 16 and Look.width(who, size_of, "black") > 140:
			size_of -= 1
		Look.plain(_page, box.position + Vector2(92, 70), who, size_of, Color(Look.pale(Look.side(ours)), shown), -1, "black")
		Look.plain(_page, Vector2(box.end.x - 18, box.position.y + 62), words[1] % entry.value, 40, Color(Look.BONE, shown), 1, "black")
