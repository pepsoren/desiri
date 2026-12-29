extends CanvasLayer
## grapple's logo at the start of the game: a green sheet over everything, the hook flies in on its cord, bites, the
## word slides out, and then the hook pulls the torn sheet away. The shapes, times and colours are those of the mock-up
## work/grapple/intro/intro.py, in its 1280x720; drawn in the screen's own pixels, so it is sharp on every one.
##
## Between the word and the pull the picture stands still and the sound is silent (STILL). There it waits until
## go_on(): whoever loads can stop every frame in that time and nobody sees it. See main/start.gd.

signal rests ## Nothing moves any more.
signal stands ## The logo is whole and still: now the heavy work can be done.
signal gone ## The sheet is off the screen.

const Shapes := preload("res://ui/logo_shapes.gd")

const GREEN := Color("4ade80")
const EDGE := Color("1d7a44")
const THROW := 0.10
const BITE := 0.36
const WORD := 0.50
const WORD_TIME := 0.24
const REST_AT := 0.80 # from here on less than half a pixel
const STILL := 1.04
const PULL := 1.36
const OFF := 1.80
const LEAVE := 0.22 ## Seconds the sheet takes when somebody does not want to see it.
const HUSH := 0.08 ## And in which the sound is gone.
const FAR := 1500.0 # how far the sheet is pulled

const PAGE := Vector2(1280, 720)
const MARK := 2.75 # times the mark's box of 100
const REST := Vector2(252, 226) # where that box begins
const EYE := Vector2(68.5, 71.5) # in the box: what the hook turns about
const CORD := Vector2(67.86, 72.14) # and where the cord ends
const UP := Vector2(0.7071, -0.7071) # the way of the cord
const WORD_AT := Vector2(REST.x + 79.0 * MARK + 38.0, REST.y + 82.0 * MARK - 28.0)
const DROP := 5.0 # how far below the white its hard edge lies

var sound := "res://sounds/grapple.ogg"
var calm := false ## No shake, and the sheet fades: for those who asked for fewer flashes.
var playing := false
var clock := 0.0 ## Seconds along the times above.

var _began := 0 # usec at which the clock would have been 0
var _wait := true # at STILL, until go_on()
var _stood := false
var _rested := false
var _hurry := -1.0 # the clock when it was skipped before it stood
var _left := -1.0 # seconds since it was told to leave early
var _from := 0.0 # how far it was pulled by then
var _over := false
var _voice := AudioStreamPlayer.new()
var _sheet: Node2D # all of it
var _ground := Node2D.new() # the green
var _shade := Node2D.new() # the hard edge of cord and mark
var _mark := Node2D.new()
var _window := Control.new() # the word comes out from behind its left side
var _word := Node2D.new()
var _px := 1.0 # pixels to one of the mock-up's
var _origin := Vector2.ZERO
var _screen := Vector2.ZERO
var _shapes := {}


func _init() -> void:
	layer = 100 # over the menu, and over what ui/apply.gd lays on top of that
	process_mode = PROCESS_MODE_ALWAYS


func _ready() -> void:
	_sheet = CanvasGroup.new() if calm else Node2D.new() # fades as one piece
	add_child(_sheet)
	_sheet.add_child(_ground)
	_ground.draw.connect(_draw_sheet)
	_window.clip_contents = true
	_window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.add_child(_window)
	_window.add_child(_word)
	_word.draw.connect(_draw_word)
	for one: Array in [[_shade, EDGE], [_mark, Color.WHITE]]:
		_sheet.add_child(one[0])
		one[0].draw.connect(_draw_mark.bind(one[0], one[1]))
	_shapes.mark = _read(Shapes.MARK)
	for key: String in Shapes.LETTERS:
		_shapes[key] = _read(Shapes.LETTERS[key])
	if ResourceLoader.exists(sound):
		_voice.stream = load(sound)
	_voice.bus = "Interface"
	add_child(_voice)
	_fit()
	_pose()


## The clock and the sound start, on the same frame.
func play() -> void:
	playing = true
	_began = Time.get_ticks_usec()
	if _voice.stream:
		_voice.play()


## What it waits for is there: the sheet may be pulled.
func go_on() -> void:
	if not _wait:
		return
	_wait = false
	if _hurry >= 0.0:
		_leave()
	elif _stood:
		_began = Time.get_ticks_usec() - roundi(STILL * 1000000.0)
		if _voice.stream:
			_voice.play(STILL)


## Away with it, as soon as there is something behind it.
func skip() -> void:
	if _hurry >= 0.0 or _over:
		return
	_hurry = clock
	_began = Time.get_ticks_usec()
	if _voice.playing:
		create_tween().tween_property(_voice, "volume_db", -60.0, HUSH)
	if not _wait:
		_leave()


func hurried() -> bool:
	return _hurry >= 0.0


func _leave() -> void:
	_left = 0.0
	_from = _pulled()
	_began = Time.get_ticks_usec()


func _process(_dt: float) -> void:
	if not playing or _over:
		return
	_fit()
	var now := (Time.get_ticks_usec() - _began) / 1000000.0
	if _left >= 0.0:
		_left = now
	elif _hurry >= 0.0: # what is left of the way to the whole logo, while the sound goes
		clock = maxf(clock, lerpf(_hurry, STILL, minf(now / HUSH, 1.0)))
	else:
		clock = minf(now, STILL) if _wait else now
	_pose()
	if clock >= REST_AT and not _rested:
		_rested = true
		rests.emit()
	if clock >= STILL and not _stood:
		_stood = true
		_voice.stop()
		stands.emit()
	if _left >= LEAVE or clock >= OFF:
		_over = true
		_sheet.hide()
		gone.emit()
		if _voice.playing and _left < 0.0: # its tail rings on over the menu
			_voice.finished.connect(queue_free)
		else:
			queue_free()


## Everything is for whoever skips, until the sheet is gone: a click meant for it must not press PLAY.
func _input(event: InputEvent) -> void:
	if _over:
		return
	var key := event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton or event is InputEventScreenTouch
	if key and event.is_pressed() and not event.is_echo():
		skip()
	if key or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()


# ---- the picture

static func _out(x: float) -> float:
	return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), 3.0)


## How far the sheet is gone, 0 to FAR: first a short give up the line, then all of it.
func _pulled() -> float:
	if _left >= 0.0:
		return lerpf(_from, FAR, pow(clampf(_left / LEAVE, 0.0, 1.0), 1.6))
	if clock <= PULL:
		return 0.0
	var u := (clock - PULL) / (OFF - PULL)
	return -14.0 * sin(u / 0.28 * PI) if u < 0.28 else FAR * pow((u - 0.28) / 0.72, 2.3)


## What depends on the size of the screen. The page is as large as fits, in its middle; the sheet covers all.
func _fit() -> void:
	var whole := get_viewport().get_final_transform()
	var screen := get_viewport().get_visible_rect().size * whole.get_scale()
	if screen == _screen:
		return
	_screen = screen
	transform = whole.affine_inverse()
	_px = minf(screen.x / PAGE.x, screen.y / PAGE.y)
	_origin = (screen - PAGE * _px) / 2.0
	_window.position = _place(Vector2(WORD_AT.x - 34.0, 0.0)) * Vector2(1, 0)
	_window.size = Vector2(900.0 * _px, screen.y)
	for one: Node2D in [_ground, _shade, _mark, _word]:
		one.queue_redraw()


func _place(at: Vector2) -> Vector2:
	return _origin + at * _px


func _pose() -> void:
	var t := clock
	var pull := _pulled()
	var shake := 0.0
	if t >= BITE and t < BITE + 0.12 and not calm:
		shake = 5.0 * exp((BITE - t) * 24.0) * (1.0 if int(t * 60.0) % 2 == 0 else -1.0)
	var away := maxf(_screen.x / PAGE.x, _screen.y / PAGE.y) # a wider or taller screen has further to go
	if calm:
		_sheet.self_modulate.a = 1.0 - smoothstep(0.0, 1.0, _left / LEAVE if _left >= 0.0 else (t - PULL) / (OFF - PULL))
	else:
		var foot := Vector2(0, _screen.y)
		var turn := Transform2D(deg_to_rad(-pull * 0.006), Vector2.ZERO)
		var by := Vector2(-0.78, 0.62) * pull * away + UP * shake * 0.99 * _px
		_sheet.transform = Transform2D(turn.x, turn.y, foot - turn * foot + by)
	var out := _out((t - WORD) / WORD_TIME)
	_window.clip_contents = out < 1.0
	# before its time it is drawn all the same, out of sight: its first frame is a slow one
	_word.position = _place(WORD_AT + Vector2(-430.0 * (1.0 - out) if t > WORD else -600.0, 0.0)) - _window.position
	_shade.position.y = DROP * clampf((t - BITE) / 0.05, 0.0, 1.0) * _px # falls in when it bites
	if t <= STILL and playing:
		_shade.queue_redraw()
		_mark.queue_redraw()


func _draw_sheet() -> void:
	var page := _screen / _px
	var w := page.x
	var torn := PackedVector2Array([Vector2(-1700, -40), Vector2(w - 520, -40), Vector2(w - 430, -14), Vector2(w - 300, -52), Vector2(w + 60, -60),
			Vector2(w + 46, 150), Vector2(w + 84, 262), Vector2(w + 30, 330), Vector2(w + 60, 560), Vector2(w + 44, page.y + 1580), Vector2(-1700, page.y + 1580)])
	var shape := _solid([torn], Geometry2D.triangulate_polygon(torn))
	for one: Array in [[EDGE, Vector2(12, -10)], [GREEN, Vector2.ZERO]]:
		_draw_shape(_ground, shape, Transform2D(0.0, Vector2(_px, _px), 0.0, one[1] * _px), one[0])


func _draw_word() -> void:
	for one: Array in [[EDGE, DROP], [Color.WHITE, 0.0]]:
		for letter: Array in Shapes.WORD:
			_draw_shape(_word, _shapes[letter[0]], Transform2D(0.0, Vector2(_px, _px), 0.0, Vector2(letter[1], one[1]) * _px), one[0])


func _draw_mark(on: Node2D, color: Color) -> void:
	var t := clock
	if t < THROW:
		return
	# how far the mark is from its rest, on the line of its cord, and how it hangs
	var off := lerpf(-820.0 * maxf(_screen.y / _px / PAGE.y, 1.0), 70.0, _out((t - THROW) / (BITE - THROW)))
	var turn := lerpf(-38.0, 10.0, clampf((t - THROW) / (BITE - THROW), 0.0, 1.0))
	if t >= BITE:
		off = 70.0 * exp((BITE - t) * 17.0) * cos((t - BITE) * 24.0)
		turn = 10.0 * exp((BITE - t) * 15.0) * cos((t - BITE) * 22.0)
	# the cord: loose while it flies, a straight line once it holds
	var loose := 26.0 * clampf((BITE + 0.05 - t) / 0.2, 0.0, 1.0)
	var end := REST + CORD * MARK + UP * off
	var side := Vector2(0.7071, 0.7071)
	var line := PackedVector2Array()
	for i in 41:
		var along := i / 40.0 * 1100.0
		line.append(_place(end - UP * along + side * loose * sin(along / 95.0 - t * 34.0) * clampf(along / 160.0, 0.0, 1.0)))
	on.draw_polyline(line, color, 4.2 * MARK * _px, true)
	var pose := Transform2D(deg_to_rad(turn), Vector2(MARK, MARK) * _px, 0.0, _place(REST + EYE * MARK + UP * off)).translated_local(-EYE)
	_draw_shape(on, _shapes.mark, pose, color)


## The sides of plain triangles are hard steps. Here they end half a pixel inside the outline, and from there a rim one
## pixel wide fades out.
func _draw_shape(on: CanvasItem, shape: Dictionary, pose: Transform2D, color: Color) -> void:
	var half := 0.5 / pose.get_scale().x
	var points := PackedVector2Array()
	for side: float in [-half, half]:
		for i in shape.points.size():
			points.append(shape.points[i] + shape.out[i] * side)
	var colors := PackedColorArray()
	colors.resize(points.size())
	colors.fill(color)
	for i in shape.points.size():
		colors[shape.points.size() + i] = Color(color, 0.0)
	RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), shape.fill, pose * points, colors)


static func _read(shape: Dictionary) -> Dictionary:
	var rings: Array[PackedVector2Array] = []
	for numbers: Array in shape.rings:
		var ring := PackedVector2Array()
		for i in range(0, numbers.size(), 2):
			ring.append(Vector2(numbers[i], numbers[i + 1]) / 100.0)
		rings.append(ring)
	return _solid(rings, PackedInt32Array(shape.fill))


## {points, out (from each of them the way out of the shape), fill}: `fill` with the rim's triangles, which go from the
## points to as many again outside.
static func _solid(rings: Array[PackedVector2Array], fill: PackedInt32Array) -> Dictionary:
	var made := {"points": PackedVector2Array(), "out": PackedVector2Array(), "fill": fill}
	for ring in rings:
		made.points.append_array(ring)
	var first := 0
	for ring in rings:
		var n := ring.size()
		var turn := 1.0 if Geometry2D.is_polygon_clockwise(ring) == (first > 0) else -1.0 # a hole's way out is into it
		for i in n:
			var a := (ring[i] - ring[i - 1]).normalized().orthogonal() * turn
			var b := (ring[(i + 1) % n] - ring[i]).normalized().orthogonal() * turn
			var middle := (a + b).normalized()
			made.out.append(middle / maxf(middle.dot(b), 0.4))
			var next := (i + 1) % n
			var rim := made.points.size() as int
			made.fill.append_array([first + i, first + next, rim + first + next, first + i, rim + first + next, rim + first + i])
		first += n
	return made
