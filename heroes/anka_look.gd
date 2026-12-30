extends Node3D
## Draws Anka: the body, the hands and the hammer in anka_body.gd. All it knows of what she does comes from
## abilities/anka_state.gd, for her own screen and for others alike.

const State := preload("res://abilities/anka_state.gd")
const Body := preload("res://heroes/anka_body.gd")
const Desiri := preload("res://desiri_look/look.gd")
const Eyes := preload("res://motion/eyes.gd")
const Look := preload("res://ui/look.gd")
const Binds := preload("res://player/binds.gd")
const Kit := preload("res://abilities/kit.gd")
const Vfx := preload("res://vfx/vfx.gd")
const Effects := preload("res://vfx/show_anka.gd")

const ARC := 52.0 # pixels from the crosshair, how full the magnet is under it
const FROM := 0.78 # of PI: its left end
const TO := 0.22
const FLOOR := 0.42 # metres over the ground her eyes are, lying there
const ROLL := 0.20 # and how far her head has rolled over
const GETS_UP := [[0.0, 1.0], [0.36, 0.97], [0.86, 0.66], [1.15, 0.70], [1.85, 0.12], [2.05, 0.0]] # seconds into it, how low still

var player: Node
var seen := State.Watch.new()

var _body := Body.new()
var _eyes := Eyes.new()
var _clock := 0.0
var _side := Color.WHITE
var _was := "" # what she did last, with its phase
var _full := 0.0
var _low := 0.0 # her own eyes, 1: on the ground
var _falls := 0.0 # how fast they come down
var _fx := Effects.new() # everything that flies, arcs and cracks: vfx/show_anka.gd


func _ready() -> void:
	name = "ShowAnka"
	_body.player = player
	add_child(_body)
	_fx.player = player
	_fx.body = _body
	add_child(_fx)
	Session.told.connect(_on_told)
	set_crew(_side)


func set_crew(color: Color) -> void:
	_side = color
	_fx.side = color
	if not is_node_ready():
		await ready
	_body.set_rim(Desiri.rim(player.friendly))


func _exit_tree() -> void:
	if is_instance_valid(player) and player.is_local and is_instance_valid(player.camera):
		player.head.rotation.z = 0.0
		_eyes.leave(player.camera)


func show_act(act: int, now: float) -> void:
	if not is_node_ready():
		return
	var dt := clampf((now - _clock) / 60.0, 0.0, 0.1)
	_clock = now
	seen.follow(player, now)
	if player.is_local:
		_lie(dt)
	_body.load = seen.load
	_body.told = seen.side
	if seen.down == State.Down.RISING:
		if _body.restarting < 0.0:
			_body.restarting = seen.down_since
	elif _body.restarting >= 0.0:
		_body.stands_up()
	_body.show_act((act & Kit.ACT_SLOT) - 1, (act & Kit.ACT_PHASE) >> 3, seen.since, dt)
	if seen.caught:
		_body.caught(0.5)
	_heart(dt)
	_effects(dt)
	if player.is_local:
		if player.alive:
			_see(dt)
		else:
			_eyes.leave(player.camera)


## Everything drawn round her, see VFX.md.
func _effects(dt: float) -> void:
	_fx.follow(seen, dt)


## The light in her chest: brighter once she could get up again, beating while she can.
func _heart(_dt: float) -> void:
	var figure: Node3D = _body.figure
	match seen.down:
		State.Down.UP:
			figure.set_glow(1.0 + 0.5 * float(seen.ready) + 1.4 * exp(-3.0 * seen.risen))
		State.Down.CAN: # two beats and a rest
			var beat := fmod(seen.down_since, 0.9)
			figure.set_glow(0.35 + 2.4 * (exp(-18.0 * beat) + 0.7 * exp(-18.0 * absf(beat - 0.22))))
		State.Down.GONE:
			figure.set_glow(0.15)


## What was told to every screen: hers jolts in her hands as it meets something.
func _on_told(what: String, said: Array) -> void:
	if what in ["anka_hit", "anka_slam"] and said[0] == player.slot:
		_body.struck(1.0 if what == "anka_slam" else 0.55)
		if player.is_local:
			_eyes.knock(-0.5 * _body.told if what == "anka_hit" else 0.9)


## Killed with a charge left, her own eyes go down with her and come up again as she does.
func _lie(dt: float) -> void:
	match seen.down:
		State.Down.CAN, State.Down.GONE:
			if seen.down == State.Down.CAN or _low > 0.0:
				_falls += 9.0 * dt
				_low += _falls * dt
				if _low > 1.0: # and once off the ground again, a little
					_low = 1.0
					_falls = -0.22 * _falls if _falls > 0.6 else 0.0
		State.Down.RISING:
			_falls = 0.0
			_low = minf(_low + 6.0 * dt, _still_low(seen.down_since))
		State.Down.UP:
			_falls = 0.0
			_low = move_toward(_low, 0.0, dt * 1.6) if _low < 0.5 else 0.0 # another life: not from the floor
	if _low > 0.0:
		player.head.position.y = lerpf(player.hero.eye, FLOOR, _low)
	player.head.rotation.z = 0.0 if Vfx.reduced else ROLL * smoothstep(0.0, 1.0, _low)


static func _still_low(t: float) -> float:
	for i in range(1, GETS_UP.size()):
		if t < GETS_UP[i][0]:
			return lerpf(GETS_UP[i - 1][1], GETS_UP[i][1], smoothstep(GETS_UP[i - 1][0], GETS_UP[i][0], t))
	return 0.0


## Her own eyes go along: over with a blow, drawn in behind the magnet, open in the charge.
func _see(dt: float) -> void:
	var now := seen.what + str(seen.phase)
	var began := now != _was
	_was = now
	var goal := 0.0
	var rate := 6.0
	match seen.what:
		"hammer":
			if began and seen.phase == 1:
				_eyes.knock(0.30 * seen.side)
			elif began:
				_eyes.knock(-0.95 * seen.side)
		"magnet":
			goal = -2.0 - 2.0 * seen.load
			rate = 8.0
		"charge":
			goal = -2.5 if seen.phase == 1 else 6.0
			rate = 9.0 if seen.phase == 1 else 14.0
	if seen.blast:
		_eyes.knock(0.7)
		goal = 5.0 * seen.force
		rate = 40.0
	_eyes.step(player.camera, goal, rate, dt)


## The magnet by the crosshair: how full it is, and that it is full.
func hud(on: Control) -> void:
	if seen.what != "magnet" or seen.phase == 1:
		return
	on.draw_set_transform(on.size / 2.0, 0.0, Vector2.ONE * on.settings.hud_size)
	var mid := Vector2.ZERO
	on.draw_arc(mid, ARC, FROM * PI, TO * PI, 24, Color(Look.TEAL, 0.75), 11.0, true)
	var color := State.MINT
	if seen.load > 0.0:
		on.draw_arc(mid, ARC, FROM * PI, lerpf(FROM, TO, seen.load) * PI, 24, color, 6.0, true)
	if seen.full:
		Look.wall(on, Vector2(0, 104), "FULL", 36, color, 0, true)
	on.draw_set_transform(Vector2.ZERO)


## Whether he can still get up by himself, or is at it: then the view stays with him.
func gets_up() -> bool:
	return seen.down in [State.Down.CAN, State.Down.RISING]


## Down, and he can get up again: the key and one word. See ui/hud.gd.
func hud_down(on: Control, mid: Vector2) -> bool:
	if seen.down == State.Down.CAN:
		var left: float = player.kit.memory[State.LEFT] / float(State.WINDOW)
		var key := Binds.key("anka", Kit.ULTIMATE)
		var wide := Look.width(key, 90, "black") + 26 + Look.wall_width("RESTART", 90)
		Look.num(on, Vector2(mid.x - wide / 2.0, mid.y + 80), key, 90, Look.BONE, -1)
		Look.wall(on, Vector2(mid.x + wide / 2.0, mid.y + 6), "RESTART", 90, State.MINT, 1, true)
		var bar := Rect2(mid.x - 180, mid.y + 110, 360, 14)
		on.draw_rect(bar.grow(3), Color(Look.TEAL, 0.7))
		on.draw_rect(Rect2(bar.position, Vector2(bar.size.x * left, bar.size.y)), State.MINT)
		return true
	return seen.down == State.Down.RISING
