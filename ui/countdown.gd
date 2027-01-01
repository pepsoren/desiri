extends Control
## Every countdown of a match: the doors, the end of a round, coming back after a death and the next
## round. Seconds are worked out from the shared clock, so the tick and the number land on the same
## moment for everyone, however late the server's messages are.

const Look := preload("res://ui/look.gd")
const Player := preload("res://player/player.gd")
const Sound := preload("res://ui/sound.gd")

const OPENING := 2.4 ## Seconds the moment after the doors open lasts.
const LAST := {"doors": 10, "round": 10, "next": 3} ## The first second each counts aloud.

signal ticked(kind: String, n: int) ## A second has begun: "doors", "round", "next" or "back".
signal released(kind: String) ## It has reached nothing.

var game: Node
var sound: Sound
var hud: Control
var covered := false ## A full screen is up: nothing is drawn here, the sounds go on.

var kind := "" ## What is being counted now.
var left := 0.0 ## Seconds of it.

var _key: Array = []
var _last := 99
var _done := false
var _back_at := -1 # the server tick this player comes back at
var _back_last := 99
var _dead := false # seen down since: the news of it can arrive a moment before the state does
var _opened := -1.0 # seconds since the doors opened, -1 long ago


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	process_mode = PROCESS_MODE_PAUSABLE
	Session.told.connect(func(what: String, data: Array) -> void:
		if what == "down":
			_back_at = data[0]
			_back_last = 99
			_dead = false)


func clear() -> void:
	kind = ""
	_key = []
	_last = 99
	_done = false
	_back_at = -1
	_opened = -1.0
	queue_redraw()


## Seconds until the server's tick `end`, by the shared clock.
static func until(end: float) -> float:
	return (end - NetworkTime.tick - NetworkTime.tick_factor) / 60.0


## What is left of the phase in `state`.
static func phase_left(state: Dictionary) -> float:
	var out: float = state.time_left
	if NetworkTime.tick - state.tick < 120: # else the clock and the state are not to be compared
		out = minf(out, until(state.tick + 1 + state.time_left * 60.0))
	return maxf(out, 0.0)


func _process(dt: float) -> void:
	var me: Player = Session.local
	var state: Dictionary = game.state
	if not me or state.is_empty() or game.practice:
		if _key:
			clear()
		return
	if _opened >= 0.0:
		_opened += dt
		if _opened > OPENING:
			_opened = -1.0
	_phase(state)
	_back(me)
	hud.mark_top = 440.0 if state.phase == RoundRules.Phase.PLAY and left > 0.0 and left <= 10.0 else 320.0
	queue_redraw()


func _phase(state: Dictionary) -> void:
	if state.phase in [RoundRules.Phase.PICK, RoundRules.Phase.GATHER]: # their screens have clocks of their own
		_key = []
		left = 0.0
		hud.counting = false
		return
	var now: String = ["doors", "round", "next", "next"][state.phase]
	var key := [now, state.round, state.phase]
	if key != _key:
		if _key and not _done:
			# the server got there first
			if _key[0] == "doors" and state.phase == RoundRules.Phase.PLAY:
				_release("doors")
			elif _key[0] == "round" and state.result.get("reason", "") == "time":
				_release("round")
		_key = key
		kind = now
		_last = 99
		_done = false
	left = phase_left(state)
	var n := ceili(left)
	hud.counting = state.phase == RoundRules.Phase.VOTE and n > 0 and n <= 3
	if n > _last: # more time than there was: count again when it comes to it
		_last = 99
		_done = false
	if left <= 0.0:
		if not _done and _last <= 3 and kind != "next":
			_release(kind)
	elif n < _last and n <= LAST[kind]:
		_last = n
		ticked.emit(kind, n)
		_tick_sound(kind, n)


func _tick_sound(what: String, n: int) -> void:
	if what == "next":
		sound.play("count_tick", -3.0)
	elif n <= 3:
		sound.play("count_%d" % n)
	elif n <= 5:
		sound.play("count_near")


func _release(what: String) -> void:
	_done = true
	released.emit(what)
	if what == "doors":
		_opened = 0.0
		hud.hush = OPENING
		sound.play("count_go")
	elif not (what == "round" and runs_on(game.state)): # overtime is told with a sound of its own
		sound.play("count_end")


## Whether the clock running out starts overtime, as far as this side can tell (RoundRules._runs_on).
static func runs_on(state: Dictionary) -> bool:
	if state.overtime:
		return true
	return state.holder >= 0 and state.holder == state.path_crew and state.progress > 0.0 and state.at_cart & 1 << state.holder != 0


func _back(me: Player) -> void:
	if _back_at < 0:
		return
	var wait := until(_back_at + 1)
	if me.alive:
		if _dead and wait < 0.5: # not a new round bringing everyone back early
			sound.play("count_back")
			released.emit("back")
		if _dead or wait < 0.5 or game.state.phase != RoundRules.Phase.PLAY:
			_back_at = -1
		return
	_dead = true
	hud.back_in(wait)
	var n := ceili(wait)
	if n >= 1 and n <= 3 and n < _back_last:
		_back_last = n
		ticked.emit("back", n)


# ---- drawing

func _draw() -> void:
	var me: Player = Session.local
	var state: Dictionary = game.state
	if covered or not me or state.is_empty() or hud.board or hud.quiet:
		return
	var mid := size / 2
	var n := ceili(left)
	# how long ago this second began, for the number to land with its tick
	var into := n - left
	if _opened >= 0.0:
		_draw_opening(me, state, mid)
	if state.phase == RoundRules.Phase.VOTE:
		if n <= 0:
			return
		if n > 3:
			_label(Vector2(mid.x, 130), "DOORS") # the clock over it has the seconds, until they are the last
		else:
			_number(Vector2(mid.x, mid.y - 40), n, 380, Look.BONE, into, 0.3)
	elif state.phase == RoundRules.Phase.PLAY:
		if n > 0 and n <= 10:
			var y := 330.0 if state.holder < 0 or state.tunnels_open or state.enemy_tunnels_open else 300.0
			_number(Vector2(mid.x, y), n, 160 if n <= 3 else 92, Look.pale(Look.foe), into, 0.25, 0.85)
	elif state.phase == RoundRules.Phase.RESULT:
		_label(Vector2(mid.x, mid.y + 34), "NEXT ROUND")
		if n > 0 and n <= 3:
			_number(Vector2(mid.x, mid.y + 132), n, 110, Look.BONE, into, 0.25)


func _label(at: Vector2, words: String) -> void:
	var f := Look.font("text", 5)
	var wide := f.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x - 5
	var from := at - Vector2(wide / 2.0, 0)
	draw_string_outline(f, from + Vector2(0, 2), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, 8, Color(Look.TEAL, 0.85))
	draw_string(f, from, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Look.BONE)


## A number centred on `at` that lands a little too big and settles.
func _number(at: Vector2, n: int, tall: int, color: Color, into: float, punch: float, alpha := 1.0) -> void:
	var f := Look.font("black")
	var grown := 1.0 + punch * exp(-into * 14.0)
	var text := str(n)
	var wide := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall).x
	draw_set_transform(at, 0.0, Vector2(grown, grown))
	var from := Vector2(-wide / 2.0, tall * 0.36)
	draw_string_outline(f, from + Vector2(0, 4), text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, clampi(tall / 14, 6, 26), Color(Look.TEAL, 0.8 * alpha))
	draw_string(f, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, Color(color, alpha))
	draw_set_transform(Vector2.ZERO)


## The doors are open: what to do, and the way home your crew chose.
func _draw_opening(me: Player, state: Dictionary, mid: Vector2) -> void:
	var t := _opened
	if t < 0.35:
		draw_rect(Rect2(Vector2.ZERO, size), Color(Look.BONE, 0.3 * (1.0 - t / 0.35)))
	var alpha := clampf((OPENING - t) * 2.5, 0.0, 1.0)
	var grown := 1.0 + 0.25 * exp(-t * 12.0)
	draw_set_transform(Vector2(mid.x, 330), 0.0, Vector2(grown, grown))
	Look.wall(self, Vector2(0, -60), "CAPTURE", 120, Color(Look.BONE, alpha), 0, true)
	draw_set_transform(Vector2.ZERO)
	if state.my_route >= 0:
		var words: String = MapData.route_names()[state.my_route].to_upper()
		var wide := Look.wall_width(words, 40) + 66
		Look.icon(self, "crew", Vector2(mid.x - wide / 2.0 + 22, 454), 44, Color(Look.BLUE, alpha))
		Look.wall(self, Vector2(mid.x - wide / 2.0 + 66, 434), words, 40, Color(Look.pale(Look.BLUE), alpha), -1, true)
