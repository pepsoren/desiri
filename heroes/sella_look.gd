extends Node3D
## Draws Sella: the body in sella_body.gd, the seed head over her and what her hands give off. show_act() is
## told what she does and when it is now, for her own screen and for others alike. What she puts in the world
## is drawn by abilities/sella_view.gd and abilities/sella_world.gd.

const Kit := preload("res://abilities/kit.gd")
const Ability := preload("res://abilities/ability.gd")
const Body := preload("res://heroes/sella_body.gd")
const Pod := preload("res://abilities/sella_pod.gd")
const Seed := preload("res://abilities/sella_seed.gd")
const Desiri := preload("res://desiri_look/look.gd")
const Figure := preload("res://desiri_look/figure.gd")
const Vfx := preload("res://vfx/vfx.gd")
const Eyes := preload("res://motion/eyes.gd")
const Look := preload("res://ui/look.gd")
const Fork := preload("res://heroes/sella_fork.gd")

const HEAD := "res://art/sella_seed.glb"
const CAP := "res://art/sella_rain_seed.glb" # with a stem as thick as her fist, which she has to have hold of
const OVER := 1.46 # metres over her feet where the foot of the seed head is, just over her coral

var player: Node

var _body := Body.new()
var _eyes := Eyes.new()
var _head := Node3D.new() # the seed head, in the world
var _fork: Fork # the stem of a cap, down into her hands
var _side := Color.WHITE
var _slot := -1
var _phase := 0
var _was_phase := 0
var _since := 0.0
var _clock := 0.0
var _shown := 0
var _open := 0.0 # how far the seed head is open
var _beat := -1
var _last := Vector3.INF # where she was, for how the seed head leans
var _lean := Vector3.ZERO
var _planted := {} # thing id -> born, those already looked after


func _ready() -> void:
	name = "ShowSella"
	_body.player = player
	if Figure.worn(HEAD, player) == CAP:
		_fork = Fork.new(Body.BONE, Desiri.rim(player.friendly), player.is_local)
		_fork.hide()
		_body.fork = _fork
	add_child(_body)
	add_child(_head)
	_head.top_level = true
	var model := Figure.thing("sella", HEAD, Desiri.rim(player.friendly), player.is_local, player)
	_head.add_child(model)
	_head.hide()
	if _fork:
		add_child(_fork)
	player.hurt.connect(_on_hurt)
	set_crew(_side)


func set_crew(color: Color) -> void:
	_side = color
	if not is_node_ready():
		await ready
	_body.set_rim(Desiri.rim(player.friendly))
	if _body.cord and not player.is_local:
		_body.cord.set_rim(Desiri.rim(player.friendly))
	Figure.rim_thing("sella", _head.get_child(0), Desiri.rim(player.friendly), player.is_local)
	if _fork:
		_fork.paint(Figure.paint("sella", Body.BONE, Desiri.rim(player.friendly), player.is_local))


## Where her right hand is, or the `big` pod in her sling: what leaves it starts there.
func hand(big := false) -> Vector3:
	return _body.hand(big) if _body.figure and player.view.visible else Vector3.INF


## The seed in her own hand flies, or the `big` one in her sling: where it is, INF seen from outside or with nothing of her drawn.
func let_go(big := false) -> Transform3D:
	if not _body.held or not _body.figure.is_visible_in_tree():
		return Transform3D(Basis.IDENTITY, Vector3.INF)
	return _body.let_go(big)


func _feet() -> Vector3:
	return player.view.global_position


func _palm(own: bool) -> Vector3:
	if own and player.camera:
		return player.camera.global_transform * Vector3(0.16, -0.16, -0.40)
	var at := hand()
	return at if at != Vector3.INF else _feet() + Vector3(0, 0.8, 0)


func _bits() -> int:
	var own: bool = player.is_local
	if not (player.alive if own else player.track.alive):
		return 0
	return player.kit.shown() if own else player.track.shown


func show_act(act: int, now: float) -> void:
	if not is_node_ready():
		return
	var dt := clampf((now - _clock) / 60.0, 0.0, 0.1)
	_clock = now
	var own: bool = player.is_local
	var bits := _bits()
	var gone := act & Kit.ACT_WHAT == Kit.ACT_GONE or act & Kit.ACT_WHAT == Kit.ACT_UNDER
	var slot := (act & Kit.ACT_SLOT) - 1
	var phase := (act & Kit.ACT_PHASE) >> 3
	var began := slot != _slot or phase != _phase
	if began:
		_slot = slot
		_phase = phase
		_since = now
		if not gone:
			_starts(slot, phase, own)
	var up := bits & (Seed.SHOWN_UP | Seed.SHOWN_DOWN) != 0
	_body.floating = up
	_body.filling = bits & Pod.SHOWN_FILLING != 0
	_body.show_act(-1 if gone else slot, 0 if gone else phase, maxf(0.0, (now - _since) / 60.0), dt)
	if gone:
		_body.figure.visible = false
	if own:
		_eye_moves(-1 if gone else slot, phase, up, dt)
	_marks(bits, own, gone)
	if not gone and slot == Kit.ULTIMATE and phase == Ability.Phase.WINDUP:
		var beat := int(now / 5.0)
		if beat != _beat:
			_beat = beat
			Vfx.play("sella_seed_windup", _feet() + Vector3(0, player.hero.eye + (0.3 if own else 0.5), 0), {"own": own})
	_seed_head(bits, now, dt, own, gone)
	_watch(now)
	_shown = bits


func _exit_tree() -> void:
	if is_instance_valid(player) and player.is_local:
		_eyes.leave(player.camera)


## Under the seed head the world opens as it takes her up, and she hangs over as she swings; a throw pulls her
## head round a little.
func _eye_moves(slot: int, phase: int, up: bool, dt: float) -> void:
	var goal := 0.0
	var rate := 5.0
	if slot == Kit.ULTIMATE and phase == Ability.Phase.WINDUP:
		goal = -4.0
	elif up:
		goal = 6.0 + 3.0 * clampf(player.velocity.y / 8.0, -1.0, 1.0)
	if slot in [Kit.WEAPON, Kit.ONE] and phase == Ability.Phase.RECOVER and _was_phase == Ability.Phase.WINDUP:
		_eyes.knock(0.30 if slot == Kit.WEAPON else 0.80)
	_was_phase = phase if slot in [Kit.WEAPON, Kit.ONE] else 0
	_eyes.lean = _body.hangs if absf(_body.hangs) > 0.0004 else 0.0
	_eyes.step(player.camera, goal, rate, dt)


## Effects as an ability begins.
func _starts(slot: int, phase: int, own: bool) -> void:
	var more := {"side": _side, "own": own}
	if slot == Kit.ALT:
		Vfx.play("sella_harvest", _feet() + Vector3(0, 0.75, 0) if not own else _palm(true), more)
	elif slot == Kit.ONE and phase == Ability.Phase.WINDUP:
		Vfx.play("sella_sling_wind", _palm(own), more)


func _marks(bits: int, own: bool, gone: bool) -> void:
	var more := {"side": _side, "own": own}
	if gone:
		return
	if bits & Pod.SHOWN_FILLING and not _shown & Pod.SHOWN_FILLING:
		Vfx.play("sella_fill", _palm(own), more)
	elif _shown & Pod.SHOWN_FILLING and not bits & Pod.SHOWN_FILLING:
		Vfx.play("sella_full", _palm(own), more)
	var top := _feet() + Vector3(0, OVER + 0.7, 0)
	if bits & Seed.SHOWN_UP and not _shown & Seed.SHOWN_UP:
		Vfx.play("sella_seed_open", top, more)
	if bits & Seed.SHOWN_DOWN and not _shown & Seed.SHOWN_DOWN:
		Vfx.play("sella_seed_down", top, more)
	if bits & Seed.SHOWN_TORN and not _shown & Seed.SHOWN_TORN:
		Vfx.play("sella_seed_tear", top, more)
	var held := Seed.SHOWN_UP | Seed.SHOWN_DOWN | Seed.SHOWN_TORN
	if _shown & held and not bits & held and (player.alive if own else player.track.alive):
		Vfx.play("sella_seed_land", _feet(), more)


## The head over her: it swells open, turns slowly, nods as she steers and lets spores fall.
func _seed_head(bits: int, now: float, dt: float, own: bool, gone: bool) -> void:
	var up := bits & (Seed.SHOWN_UP | Seed.SHOWN_DOWN) != 0 and not gone
	_open = move_toward(_open, 1.0 if up else 0.0, dt * (3.5 if up else 5.0))
	if bits & Seed.SHOWN_TORN:
		_open = 0.0
	_head.visible = _open > 0.0
	if _fork and not _head.visible:
		_fork.open = 0.0
		_fork.hide()
	if not _head.visible:
		_last = Vector3.INF
		_lean = Vector3.ZERO
		return
	var at := _feet() + Vector3(0, OVER, 0)
	_head.global_position = at + Vector3(0, sin(now * 0.05) * 0.05, 0)
	var swell := _open * (1.0 + 0.22 * sin(_open * PI))
	_head.scale = Vector3.ONE * maxf(0.01, swell)
	# it leans the way it goes, and she comes after
	var now_at := _feet()
	var v := ((now_at - _last) / maxf(dt, 0.001)).limit_length(12.0) if _last != Vector3.INF else Vector3.ZERO
	_last = now_at
	_lean = _lean.lerp(Vector3(v.z, 0, -v.x) * 0.050, 1.0 - exp(-3.5 * dt))
	_head.rotation = Vector3(sin(now * 0.031) * 0.07, now * 0.008, sin(now * 0.043) * 0.07)
	_head.basis = Basis.from_euler(_lean) * _head.basis
	if _fork:
		_fork.foot = _head.global_position
		_fork.open = smoothstep(0.0, 1.0, _open)
		_body.hold_fork()
	if up:
		if int(now / 6.0) != int((now - dt * 60.0) / 6.0):
			Vfx.play("sella_seed_drift", at + Vector3(0, 0.6, 0), {"own": own})


func _on_hurt(_damage: int) -> void:
	if _bits() & Seed.SHOWN_UP:
		var at := _feet() + Vector3(0, OVER + 0.7, 0)
		Vfx.play("sella_seed_hit", at, {"side": _side})


## A new pod of hers: she watches it for a moment.
func _watch(now: float) -> void:
	for t: RefCounted in Session.things.all:
		if t.owner == player.slot and t.ability is Pod and _planted.get(t.id) != t.lands: # (not born, which a late resend moves)
			_planted[t.id] = t.lands
			if now - t.lands < 30.0:
				_body.watch(t.pos)


## Her own screen under the seed head: how much more it takes, and how long she has.
func hud(on: Control) -> void:
	if not Seed.up(player.kit):
		return
	on.draw_set_transform(on.size / 2.0, 0.0, Vector2.ONE * on.settings.hud_size)
	var mid := Vector2(0, 118)
	var left := clampf(1.0 - player.kit.memory[Seed.HURT] / float(Seed.TEAR), 0.0, 1.0)
	on.draw_rect(Rect2(mid + Vector2(-90, 0), Vector2(180, 10)), Color(Look.INK, 0.7))
	on.draw_rect(Rect2(mid + Vector2(-90, 0), Vector2(180 * left, 10)), Color("f29aa5"))
	on.draw_set_transform(Vector2.ZERO)
