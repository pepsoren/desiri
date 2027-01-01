extends Control
## A crate is opened: a page over everything, from the menu or from the end of a match. What is in it is theirs with
## the first blow, and saved there, so that nothing is lost whatever happens after it. The crate itself and all it
## does is ui/crate/stage.gd, which is there only as long as the page is.

signal opened(prize: Array) ## The first blow: [hero, part, skin] is theirs.
signal felt(weak: float, strong: float, seconds: float) ## For a pad.
signal closed

const Look := preload("res://ui/look.gd")
const Shape := preload("res://ui/shape.gd")
const Glide := preload("res://ui/glide.gd")
const Faces := preload("res://ui/faces.gd")
const Heroes := preload("res://main/heroes_link.gd")
const Skins := preload("res://main/skins.gd")
const Binds := preload("res://player/binds.gd")
const PadMenu := preload("res://ui/pad_menu.gd")
const WallButton := preload("res://ui/wall_button.gd")
const Settings := preload("res://ui/settings.gd")
const Sound := preload("res://ui/sound.gd")
const Stage := preload("res://ui/crate/stage.gd")
const Warm := preload("res://ui/crate/warm.gd")

const TALLEST := 1440 ## The picture has no more lines than this.
const BED := 0.5 ## How much of the yard's air is heard.
const HINT_AFTER := 1.1 ## Seconds without a blow before it is shown what to press.
const WARM_AFTER := 1.5 ## Seconds on a page before the first crate is tried out behind it.
const CALM := 0.35 ## Seconds the buttons wait, so that the last blow does not press one.
const NEXT_AFTER := 0.5 ## Seconds after the name until the next crate is built: nothing moves then.
const STICK := 1.7 ## How fast a stick or the arrows move the hand, in halves of the picture a second.
const SHAKES := {"blow1": [0.3, 0.3, 0.09], "blow2": [0.3, 0.5, 0.11], "blow3": [0.4, 0.8, 0.16], "blow4": [0.5, 0.2, 0.42],
		"burst": [0.8, 1.0, 0.3], "slam": [0.5, 0.9, 0.22], "tarp": [0.35, 0.1, 0.2]}

var game: Node
var sound: Sound
var settings: Settings
var up := false ## Meant to be there; `visible` stays on a moment longer.
var prize := [] ## What the one on the stage holds,
var taken := false ## and whether it is theirs yet.
var stage: Stage ## Null while the page is away.
var wear_button := WallButton.new("wear", 37, "amber")
var next_button := Button.new() ## On to the next one, or back to where they came from.
var back := Button.new()

var _at_end := false # opened from the end of a match
var _view := TextureRect.new()
var _shade := Control.new()
var _hint := Control.new()
var _end := Control.new()
var _air: Node # the yard
var _here := Glide.new(0.0, 0.3)
var _seen := Glide.new(0.0, 0.45) # the picture on it
var _named := 0.0 # seconds since the name came up
var _waited := 0.0 # seconds since the crate was touched
var _hinted := 0.0
var _on := false # the next one is wanted and not ready yet
var _coming := [] # what the one being built holds
var _worn := false
var _no_world := false # this page has switched the world under it off
var _warm: Node
var _still := 0.0 # seconds in which nothing is at stake


func _ready() -> void:
	theme = Look.theme()
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = MOUSE_FILTER_STOP
	hide()
	_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_view.texture_filter = TEXTURE_FILTER_LINEAR
	for c: Control in [_view, _shade, _hint]:
		c.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(c)
		c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_shade.draw.connect(_draw_shade)
	_hint.draw.connect(_draw_hint)
	_end.mouse_filter = MOUSE_FILTER_IGNORE
	_end.draw.connect(_draw_end)
	add_child(_end)
	wear_button.size = Vector2(252, 104)
	wear_button.pressed.connect(wear)
	_end.add_child(wear_button)
	for b: Button in [next_button, back]:
		for state: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
			b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		for s: Signal in [b.mouse_entered, b.mouse_exited, b.focus_entered, b.focus_exited]:
			s.connect(b.queue_redraw)
	next_button.draw.connect(_draw_next)
	next_button.pressed.connect(next)
	_end.add_child(next_button)
	back.position = Vector2(84, 66)
	back.size = Vector2(70, 90)
	back.focus_mode = FOCUS_NONE # Esc and B do it
	back.set_meta("pad_skip", true)
	back.draw.connect(func() -> void: Shape.chevron(back, Vector2(29, 45), Look.AMBER.lightened(0.3) if back.is_hovered() else Look.AMBER))
	back.pressed.connect(close)
	add_child(back)
	resized.connect(_fit)
	_fit()


# ---- there and away

func open(at_end := false) -> void:
	if up or not game.locker.can_open():
		return
	_drop_stage()
	_at_end = at_end
	up = true
	show()
	_here.to(1.0)
	_seen.jump(0.0)
	_view.modulate.a = 0.0
	_air = sound.looper(self, "crate_bed")
	stage = Stage.new()
	stage.shakes = settings.shake
	stage.sound.connect(_heard)
	stage.finished.connect(_name_it)
	add_child(stage)
	_view.texture = stage.get_texture()
	_fit()
	_clear()
	_order()
	_lay()
	if not Binds.on_pad and not PadMenu.keys:
		_follow(get_local_mouse_position())
	if get_viewport().gui_get_focus_owner():
		get_viewport().gui_release_focus()


func close() -> void:
	if not up:
		return
	up = false
	_here.to(0.0)
	_world(true)
	_lay()
	closed.emit()


## Gone at once: a match is on the screen.
func drop() -> void:
	if not visible:
		return
	close()
	_here.jump(0.0)
	_leave()


func _leave() -> void:
	hide()
	_drop_stage()


func _drop_stage() -> void:
	if stage:
		stage.forget()
		_view.texture = null
		stage.queue_free()
		stage = null
	if _air:
		_air.queue_free()
		_air = null
	sound.hush = false


## Whether it is still the time for it.
func _may() -> bool:
	if not game.locker.on:
		return false
	if _at_end:
		return Session.local != null and game.state.get("phase", -1) == RoundRules.Phase.MATCH_END
	return Session.local == null


## Nobody sees the world under this page: it is not drawn.
func _world(yes: bool) -> void:
	if _no_world == yes:
		_no_world = not yes
		get_viewport().disable_3d = not yes


func _exit_tree() -> void:
	_world(true)
	if stage:
		stage.forget()


func _lay() -> void:
	mouse_behavior_recursive = MOUSE_BEHAVIOR_INHERITED if up else MOUSE_BEHAVIOR_DISABLED
	focus_behavior_recursive = FOCUS_BEHAVIOR_INHERITED if up else FOCUS_BEHAVIOR_DISABLED
	modulate.a = _here.value


func _fit() -> void:
	_end.position = Vector2(roundf(size.x * 0.6406), roundf((size.y - 1080.0) / 2.0))
	_end.size = Vector2(620, 1080)
	if stage:
		var dots := size * get_viewport().get_final_transform().get_scale()
		stage.size = Vector2i((dots * minf(1.0, TALLEST / maxf(dots.y, 1.0))).round()).maxi(16)
	_shade.queue_redraw()


# ---- one crate after the other

func _order() -> void:
	_coming = game.locker.coming()
	if _coming:
		stage.order(_coming)


func _clear() -> void:
	prize = []
	taken = false
	_on = true
	_worn = false
	_named = 0.0
	_waited = 0.0
	_hinted = 0.0
	wear_button.word = "wear"
	_end.hide()
	_shade.modulate.a = 0.0
	_hint.modulate.a = 0.0


## It stands there.
func _put() -> void:
	prize = _coming
	_coming = []
	_on = false
	stage.put()
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_seen.to(1.0)


## A blow, or whatever there is to do just now.
func press() -> void:
	if not up or prize.is_empty() or stage.done:
		return
	_waited = -1e9
	if not taken:
		var got: Array = game.locker.open()
		if got != prize: # what was won before this has gone from the locker, or it was never theirs
			close()
			return
		game.locker.save()
		taken = true
		opened.emit(got)
	stage.box.press()


func _name_it() -> void:
	_end.show()
	_named = 0.0
	_lay_end()


## Puts on what was in it.
func wear() -> void:
	if not stage or not stage.done or _named < CALM or _worn:
		return
	_worn = game.locker.wear(prize[0], prize[1], prize[2])
	if not _worn:
		return
	game.locker.save()
	wear_button.word = "worn"
	wear_button.disabled = true
	sound.play("crate_wear")
	stage.kick(0.25)
	felt.emit(0.2, 0.0, 0.08)
	if PadMenu.keys and not Binds.on_pad:
		next_button.grab_focus()


## The next crate, or away if there is none.
func next() -> void:
	if not stage or not stage.done or _named < CALM:
		return
	if not more():
		close()
		return
	sound.play("click")
	if get_viewport().gui_get_focus_owner():
		get_viewport().gui_release_focus()
	_clear()
	if _coming.is_empty():
		_order()


## Another one can be opened after this.
func more() -> bool:
	return game.locker.can_open()


func _heard(what: String) -> void:
	sound.play("crate_" + what)
	if SHAKES.has(what):
		felt.emit(SHAKES[what][0], SHAKES[what][1], SHAKES[what][2])


# ---- hands

## Everything that comes in while the page is up, from ui.gd. True when it was for this page.
func takes(event: InputEvent) -> bool:
	if event is InputEventMouse:
		return false # by _gui_input
	if (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")) and not event.is_echo():
		close()
		return true
	if stage and stage.done: # the buttons have it
		if event.is_action_pressed("ui_accept") and not get_viewport().gui_get_focus_owner():
			return true # not before they can be pressed
		return not (event is InputEventKey and ["ui_accept", "ui_left", "ui_right", "ui_focus_next", "ui_focus_prev"].any(
				func(a: String) -> bool: return event.is_action(a)))
	if event.is_action_pressed("ui_accept") and not event.is_echo():
		press()
	return true


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouse and stage:
		_follow(event.position)
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			press()


func _follow(at: Vector2) -> void:
	stage.hand = Vector2(at.x / size.x * 2.0 - 1.0, 1.0 - at.y / size.y * 2.0)


## The bar is the pointer until there is something to press.
func hides_pointer() -> bool:
	return up and not (stage and stage.done) and not back.is_hovered()


## It covers all there is.
func covers() -> bool:
	return up and _here.value >= 1.0


# ---- time

func _process(dt: float) -> void:
	if not visible:
		_get_warm(dt)
		return
	if up and not _may():
		if _at_end or Session.local == null:
			close()
		else:
			drop()
		if not visible:
			return
	if _here.step(dt):
		_lay()
	_world(not covers())
	if not up and _here.value <= 0.0:
		_leave()
		return
	if not stage:
		return
	if up and (_on or stage.done and _coming) and stage.ready_to_put() and _on:
		_put()
	if _seen.step(dt):
		_view.modulate.a = _seen.value
	sound.run(_air, BED * _seen.value * _here.value)
	sound.hush = up
	stage.run(dt)
	if prize.is_empty():
		return
	if not stage.done:
		var way := Input.get_vector("ui_left", "ui_right", "ui_down", "ui_up", 0.2)
		if way != Vector2.ZERO:
			stage.hand = (stage.hand + way * STICK * dt).clamp(Vector2(-0.95, -0.95), Vector2(0.95, 0.95))
	_waited += dt
	_hinted = move_toward(_hinted, 1.0 if _waited > HINT_AFTER and not stage.done else 0.0, dt / 0.3)
	_hint.modulate.a = _hinted
	if _hinted > 0.0:
		_hint.queue_redraw()
	if stage.done and _end.visible:
		var before := _named
		_named += dt
		_lay_end()
		if before < CALM and _named >= CALM and PadMenu.keys and not Binds.on_pad:
			wear_button.grab_focus()
		if before < NEXT_AFTER and _named >= NEXT_AFTER and _coming.is_empty() and more():
			_order()


## The name, whose it is and the buttons rise one after the other.
func _lay_end() -> void:
	_shade.modulate.a = Glide.ease_as_drawn(_named / 0.5, 0.25, 0.1, 0.25, 1.0)
	var calm := _named >= CALM
	wear_button.disabled = _worn
	for b: Button in [wear_button, next_button]:
		b.mouse_filter = MOUSE_FILTER_STOP if calm else MOUSE_FILTER_IGNORE
		b.set_meta("pad_skip", true) if not calm else b.remove_meta("pad_skip")
		b.focus_mode = FOCUS_ALL if calm else FOCUS_NONE
		b.modulate.a = _share(0.24)
	wear_button.position = Vector2(0, 678 + _under(0.24))
	next_button.size = Vector2(Shape.text_width(_next_word(), 32) + 32, 76)
	next_button.position = Vector2(292, 692 + _under(0.24))
	_end.queue_redraw()


func _share(after: float) -> float:
	return clampf((_named - after) / 0.22, 0.0, 1.0)


func _under(after: float) -> float:
	return 14.0 * (1.0 - Glide.ease_as_drawn((_named - after) / 0.3, 0.2, 0.9, 0.3, 1.0))


# ---- drawing

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Look.TEAL)


func _draw_shade() -> void:
	var c := Look.TEAL
	Shape.slope(_shade, Rect2(size.x * 0.48, 0, size.x * 0.52, size.y), [[0.0, Color(c, 0.0)], [16.0 / 52.0, Color(c, 0.8)], [1.0, Color(c, 0.95)]])


func _draw_end() -> void:
	if prize.is_empty():
		return
	var word := Skins.title(prize[0], prize[2])
	var big := 138
	while big > 60 and Shape.wall_width(word, big) > size.x - _end.position.x - 60.0:
		big -= 4
	Shape.wall(_end, Vector2(0, 421 + _under(0.0)), word, big, Color(Look.BONE, _share(0.0)))
	var hero := Heroes.hero(Heroes.find(prize[0]))
	var down := _under(0.1)
	var box := Rect2(0, 516 + down, 78, 98)
	var tint := Color(1, 1, 1, _share(0.1))
	Shape.door(_end, box, Color(Look.LIFT, tint.a))
	Faces.draw(_end, hero, box, tint)
	Shape.door(_end, box.grow_individual(4, 4, 4, 0), Color(Look.FILL, tint.a), 4.0)
	Shape.text(_end, Vector2(100, 577 + down), hero.get("title", ""), 34, Color(Look.BONE, tint.a), 900)


func _next_word() -> String:
	return "Next" if more() else "Back"


func _draw_next() -> void:
	var lit := PadMenu.marked(next_button)
	Shape.text(next_button, Vector2(16, 49), _next_word(), 32, Look.BONE if lit else Look.DIM, 700)


## What to press, over the corner of the crate: the mouse with its button blinking, or the pad's.
func _draw_hint() -> void:
	if not stage or not stage.box:
		return
	var s: Vector3 = stage.box.size
	var at: Vector2 = stage.on_picture(Vector3(s.x / 2.0 + 0.52, s.y * 0.92, s.z / 2.0)) * size
	at = at.clamp(Vector2(60, 60), size - Vector2(60, 60)).round()
	var beat := fmod(_waited, 1.1) / 1.1
	var tap := 0.18 if beat < 0.55 or beat > 0.9 else 1.0
	if Binds.on_pad:
		Shape.disc(_hint, at, 34, Color(Look.TEAL, 0.8))
		Shape.disc(_hint, at, 30, Color(Look.BONE, 0.25 + 0.75 * tap))
		Look.plain(_hint, at + Vector2(0, 12), Binds.pad_name(JOY_BUTTON_A), 34, Look.TEAL, 0, "black")
		return
	var body := Rect2(at - Vector2(27, 37), Vector2(54, 74))
	Shape.block(_hint, body, Color(Look.TEAL, 0.8), [27, 27, 27, 27])
	Shape.block(_hint, Rect2(at - Vector2(20, 30), Vector2(18, 25)), Color(Look.BONE, tap), [18, 0, 0, 0])
	Shape.block(_hint, body, Look.BONE, [27, 27, 27, 27], 5.0)
	_hint.draw_rect(Rect2(at.x - 2, at.y - 32, 4, 29), Look.BONE)
	_hint.draw_rect(Rect2(at.x - 22, at.y - 5, 44, 4), Look.BONE)


# ---- beforehand

## Opens the first one once where nobody sees it, so that nothing stutters when it is done in earnest: in the menu or at
## the end of a match, while nothing is at stake.
func _get_warm(dt: float) -> void:
	if Warm.done or _warm:
		return
	var calm: bool = Session.client == null if Session.local == null else game.state.get("phase", -1) == RoundRules.Phase.MATCH_END
	_still = _still + dt if calm else 0.0
	if _still < WARM_AFTER:
		return
	_still = 0.0
	var first: Array = game.locker.coming()
	if first:
		_warm = Warm.new()
		_warm.prize = first
		add_child(_warm)
