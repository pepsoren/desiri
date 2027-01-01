extends Node3D
## Draws Reva: the body in reva_body.gd, the blade in the air and what the abilities do to the air round them.
## show_act() is told what the player does and when it is now, for themselves and for others alike.
## Others draw the blade from what everyone may see: where they stood and looked as it left, whether it is
## on its way back (Kit.shown) and where they are now. Their own screen reads it from their own state.

const Kit := preload("res://abilities/kit.gd")
const Ability := preload("res://abilities/ability.gd")
const Body := preload("res://heroes/reva_body.gd")
const Blade := preload("res://abilities/reva_blade.gd")
const Dash := preload("res://abilities/reva_dash.gd")
const Desiri := preload("res://desiri_look/look.gd")
const Gun := preload("res://player/gun.gd")
const Vfx := preload("res://vfx/vfx.gd")
const Look := preload("res://ui/look.gd")

const Figure := preload("res://desiri_look/figure.gd")
const Eyes := preload("res://motion/eyes.gd")
const WIDE := 11.0 # degrees more to be seen at the start of a dash
const WIDE_RUSH := 5.0 # and all through Rush
const TURNS := 24.0 # radians a second the blade spins
const LEAVES := 4.0 # metres in which the blade he sees comes from his hand onto its true line
const COMES := 5.0 # and leaves it again for his hand
const LURCH := 9.0 # fewer as he runs into something

var player: Node

var _body := Body.new()
var _world := Node3D.new() # what does not move with them
var _flying := Node3D.new()
var _blade_model: Node3D
var _spin := Node3D.new()
var _side := Color.WHITE
var _slot := -1
var _phase := 0
var _since := 0.0
var _clock := 0.0
var _shown := 0
var _was_at := Vector3.ZERO
var _speed := 0.0
# the blade as this screen has it
var _from := Vector3.ZERO
var _way := Vector3.FORWARD
var _far := 0.0
var _born := 0.0 # when it left
var _turned := Vector3.INF # where it turned
var _turned_at := 0.0
var _last := Vector3.ZERO # their own: where it was a tick ago and is now
var _next := Vector3.ZERO
var _ticked := -1
var _whirl := 0.0
var _streak := Vector3.ZERO # where the last bit of its streak ended
var _falling := 0.0 # seconds left of dropping to the floor
var _fall := Vector3.ZERO
# his own: it flies out of his very hand and back into it, though the rules have it start at his eye
var _bank := Quaternion.IDENTITY # how it lies in the air
var _turn := 0.0 # how far it has spun, round its own middle
var _tilt := Quaternion.IDENTITY # how it lay in the hand, over and above that
var _size := Vector3.ONE
var _off := Vector3.ZERO # from the rules' place to where it left the hand
var _flown := 0.0 # seconds since then
# his own eye: how much wider it sees, and how it rolls
var _eyes := Eyes.new()
var _hit := 9.0 # seconds since he ran into something
var _air := 0.0
var _torn := Vector3.ZERO # where the last piece of the trail of a dash ended


func _ready() -> void:
	_body.player = player
	add_child(_body)
	player.add_child(_world)
	_world.top_level = true
	_world.global_transform = Transform3D.IDENTITY
	_world.add_child(_flying)
	_flying.add_child(_spin)
	# the same boomerang as the one in the hand, flat and spinning round its middle
	_blade_model = Figure.thing("reva", Body.MODEL, Desiri.rim(player.friendly), false, player)
	for m: MeshInstance3D in _blade_model.find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spin.add_child(_blade_model)
	_flying.hide()
	_was_at = player.view.global_position
	set_crew(_side)


func _exit_tree() -> void:
	if is_instance_valid(player) and player.is_local:
		_eyes.leave(player.camera)
		player.camera.rotation.z = 0.0
	if is_instance_valid(_world):
		_world.queue_free()


func set_crew(color: Color) -> void:
	_side = color
	if not is_node_ready():
		await ready
	_body.set_rim(Desiri.rim(player.friendly))
	Figure.rim_thing("reva", _blade_model, Desiri.rim(player.friendly))


func show_act(act: int, now: float) -> void:
	if not is_node_ready():
		return
	var dt := clampf((now - _clock) / 60.0, 0.0, 0.1)
	_clock = now
	var own: bool = player.is_local
	var alive: bool = player.alive if own else player.track.alive
	var bits: int = (player.kit.shown() if own else player.track.shown) if alive else 0
	var gone := act & Kit.ACT_WHAT == Kit.ACT_GONE or act & Kit.ACT_WHAT == Kit.ACT_UNDER
	var slot := (act & Kit.ACT_SLOT) - 1
	var phase := (act & Kit.ACT_PHASE) >> 3
	if slot != _slot or phase != _phase:
		_slot = slot
		_phase = phase
		_since = now
		if slot == Kit.ULTIMATE and phase == Ability.Phase.WINDUP and not gone:
			Vfx.play("unseen_windup", player.view.global_position, {"side": _side, "own": own})

	var at: Vector3 = player.view.global_position
	var moved := at - _was_at
	_was_at = at
	if dt > 0.0 and moved.length() < 2.0:
		_speed = lerpf(_speed, Vector2(moved.x, moved.z).length() / dt, minf(1.0, dt * 12.0))
	_marks(bits, at, now, own, gone)

	_body.out = bits & Blade.OUT != 0
	_body.dashing = bits & Blade.DASHING != 0
	_body.rushing = bits & Blade.RUSHING != 0
	_body.show_act(-1 if gone else slot, 0 if gone else phase, maxf(0.0, (now - _since) / 60.0), dt)
	var as_what := 0
	if bits & Blade.HIDDEN:
		if own or player.friendly:
			as_what = 1
		elif not bits & Blade.FLICKER or int(now / 4.0) % 2 == 1:
			as_what = 2
	_body.show_as(as_what, now / 60.0)
	if own:
		_eye_moves(bits if alive and not gone else 0, at, dt)
	if gone:
		_body.figure.visible = false
	_blade(bits, now, dt, own, alive, gone)
	_shown = bits


## One-off effects as something begins or ends.
func _marks(bits: int, at: Vector3, _now: float, own: bool, gone: bool) -> void:
	var more := {"side": _side, "own": own}
	var hidden := bits & Blade.HIDDEN != 0
	var chest := at + Vector3(0, 1.0, 0)
	if hidden and not _shown & Blade.HIDDEN:
		Vfx.play("vanish", chest, more)
	elif _shown & Blade.HIDDEN and not hidden and not gone and bits >= 0 and player.view.visible:
		Vfx.play("appear", chest, more)
	if gone or hidden and not own and not player.friendly: # nothing of an enemy's feet or moves gives them away
		return
	if bits & Blade.DASHING:
		if not _shown & Blade.DASHING:
			Vfx.play("dash", chest, more.merged({"way": Basis(Vector3.UP, player.view.rotation.y) * Vector3.FORWARD}))
		elif not own:
			Vfx.play("dash_ghost", chest, more.merged({"from": _torn}))
		_torn = chest
	if bits & Blade.BUMPED and not _shown & Blade.BUMPED:
		_bumped(chest, more)
	if bits & Blade.RUSHING:
		if not _shown & Blade.RUSHING:
			Vfx.play("rush", at, more)
		elif not own and _speed > 3.0 and Engine.get_frames_drawn() % 3 == 0:
			Vfx.play("rush_wisp", at + Vector3(0, 0.3, 0), more)


## The dash met something. Where it is, is looked for just ahead: what is no wall gets the knock in the air.
func _bumped(chest: Vector3, more: Dictionary) -> void:
	var way := Basis(Vector3.UP, player.view.rotation.y) * Vector3.FORWARD
	if player.is_local:
		way = Dash._flat(player.kit)
	var far := 1.4
	var met := Gun.wall_point(player.get_world_3d().direct_space_state, chest, way, far)
	var wall := met.distance_to(chest) < far - 0.01
	_body.bump()
	_hit = 0.0
	if player.is_local: # before their eyes, or they would not see it
		var up := Vector3(0, player.hero.eye - 1.05, 0)
		met += up
		chest += up
	Vfx.play("dash_bump", met - way * 0.06 if wall else chest + way * 0.5, more.merged({"way": way, "wall": wall, "feet": player.view.global_position}))


## A dash pulls the view open and leaves it slowly, running into something shuts it with a knock, Rush holds
## it open. The crosshair stays where it aims: the camera only rolls round it.
func _eye_moves(bits: int, at: Vector3, dt: float) -> void:
	var camera: Camera3D = player.camera
	_hit += dt
	var times: Vector2 = _body.since()
	var goal := WIDE_RUSH if bits & Blade.RUSHING else 0.0
	if bits & Blade.RUSHING and times.y < 0.12: # it draws in before it lets go
		goal = -3.0
	if times.x < 0.20:
		goal = WIDE
	if _hit < 0.08:
		goal = -LURCH
	if _hit == dt:
		_eyes.knock(1.5 if player._tick % 2 else -1.5)
	if times.x == 0.0:
		_eyes.knock(-0.35 * clampf((player.view.global_basis.inverse() * (player.velocity as Vector3)).x, -1.0, 1.0))
	_eyes.step(camera, goal, 38.0 if _hit < 0.08 or times.x < 0.2 else 9.0, dt)
	_air -= dt
	if bits & Blade.DASHING and _air <= 0.0:
		_air = 0.016
		Vfx.play("dash_air", at + Vector3(0, player.hero.eye, 0), {"way": (player.velocity as Vector3).normalized(), "side": _side})
	if bits & Blade.RUSHING and _speed > 5.0 and _air <= 0.0: # the air goes by at the edges
		_air = 0.07
		Vfx.play("rush_air", at + Vector3(0, player.hero.eye, 0), {"way": Vector3(player.velocity.x, 0, player.velocity.z).normalized(), "side": _side})


func _eye() -> Vector3:
	return player.view.global_position + Vector3(0, player.hero.eye, 0)


func _hand() -> Vector3:
	return player.view.global_position + Vector3(0, Blade.HAND, 0)


## His own blade leaves the hand: where it is, how it lies and how big it is drawn go on from there.
func _let_go() -> void:
	var at: Transform3D = _body.held.global_transform
	_bank = _flying.basis.get_rotation_quaternion()
	_off = at.origin - _from
	_flown = 0.0
	_size = at.basis.get_scale()
	var its := _spun(at)
	_turn = its[0]
	_tilt = its[1]


## A place of the blade as its spin round its own middle and the tilt that is left: [radians, Quaternion].
func _spun(at: Transform3D) -> Array:
	var q := _bank.inverse() * at.basis.orthonormalized().get_rotation_quaternion()
	var spin := Quaternion(0, q.y, 0, q.w)
	spin = spin.normalized() if spin.length() > 0.01 else Quaternion.IDENTITY
	return [2.0 * atan2(spin.y, spin.w), spin.inverse() * q]


## His own blade in the air, `at` where the rules have it: off the hand in the first metres, on the way back into it.
func _fly(at: Vector3, coming: bool, dt: float) -> void:
	_flown += dt
	_turn += dt * TURNS
	var tilt := _tilt.slerp(Quaternion.IDENTITY, smoothstep(0.0, 0.14, _flown))
	var size := _size.lerp(Vector3.ONE, smoothstep(0.0, 0.16, _flown))
	at += _off * (1.0 - smoothstep(0.0, LEAVES, at.distance_to(_from)))
	_body.home = 9.0
	if coming:
		var far := at.distance_to(_hand())
		var speed := maxf(20.0, _last.distance_to(_next) * 60.0)
		_body.home = far / speed
		var held: Transform3D = _body.held.global_transform
		var its := _spun(held)
		# it comes round just so that the grip meets the hand
		_turn += wrapf(its[0] - TURNS * _body.home - _turn, -PI, PI) * (1.0 - exp(-dt * 14.0))
		var near := 1.0 - smoothstep(0.0, COMES, far)
		at = at.lerp(held.origin + (at - _hand()) * 0.35, near)
		var last := 1.0 - smoothstep(0.0, 0.11, _body.home)
		tilt = tilt.slerp(its[1], last)
		size = size.lerp(held.basis.get_scale(), 1.0 - smoothstep(0.0, 0.15, _body.home))
	_flying.global_transform = Transform3D(Basis(_bank * Quaternion(Vector3.UP, _turn) * tilt) * Basis.from_scale(size), at)


## Out of the hand, not out of the eye: the first metres are drawn from low on the right.
func _off_hand(at: Vector3, from: Vector3) -> Vector3:
	var near := clampf(1.0 - at.distance_to(from) / 4.0, 0.0, 1.0)
	var basis: Basis = player.view.global_basis
	return at + (basis.x * 0.3 + Vector3.DOWN * 0.28) * near


func _blade(bits: int, now: float, dt: float, own: bool, alive: bool, gone: bool) -> void:
	var out := bits & Blade.OUT != 0 and not gone
	if out and not _shown & Blade.OUT:
		_body.threw()
		_born = now
		_from = _eye()
		_way = Basis.from_euler(Vector3(player.head.rotation.x, player.view.rotation.y, 0)) * Vector3.FORWARD
		if own:
			_from = Blade.take(player.kit, Blade.FROM)
			_way = Blade.way(player.kit)
			_last = _from
			_next = _from
		var reach: float = player.hero.abilities[Kit.WEAPON].reach
		_far = _from.distance_to(Gun.wall_point(player.get_world_3d().direct_space_state, _from, _way, reach))
		_turned = Vector3.INF
		_falling = 0.0
		# banked like a real sidearm throw: flat at eye height it would be a line to its thrower
		_flying.basis = Basis(Vector3.UP, atan2(-_way.x, -_way.z)) * Basis(Vector3.RIGHT, 0.55) * Basis(Vector3.BACK, 0.3)
		_flying.global_position = _off_hand(_from, _from)
		_streak = _flying.global_position
		_spin.basis = Basis.IDENTITY if own else _spin.basis
		if own:
			_let_go()
			_flying.global_position = _from + _off
			_streak = _flying.global_position
		_flying.show()
		Vfx.play("blade_throw", _flying.global_position, {"way": _way, "side": _side, "own": own})
	if out:
		var coming := bits & Blade.COMING != 0
		if coming and _turned == Vector3.INF:
			_turned = _next if own else _from + _way * minf(_far, 26.0 * (now - _born + 1.0) / 60.0)
			_turned_at = now
			Vfx.play("blade_turn", _turned, {"way": _way, "side": _side})
		var at: Vector3
		if own:
			if player._tick != _ticked:
				_ticked = player._tick
				_last = _next
				_next = Blade.take(player.kit, Blade.AT)
			at = _last.lerp(_next, player.drawn_frac)
		elif _turned == Vector3.INF:
			at = _from + _way * minf(_far, 26.0 * (now - _born + 1.0) / 60.0)
			_next = at
		else:
			at = _turned.move_toward(_hand(), 30.0 * (now - _turned_at) / 60.0)
			_next = at
		if own:
			_fly(at, coming, dt)
		else:
			_flying.global_position = _off_hand(at, _from) if not coming else at
			_spin.rotate_y(dt * TURNS)
			_body.home = at.distance_to(_hand()) / 30.0 if coming else 9.0
		_whirl += dt
		if _whirl > 0.035:
			_whirl = 0.0
			if not own or at.distance_to(_eye()) > 2.6: # not before his own eyes: there it is a blade, not a whirl
				Vfx.play("blade_whirl", _flying.global_position, {"side": _side, "from": _streak})
			_streak = _flying.global_position
	elif _shown & Blade.OUT:
		if alive and not gone:
			_flying.hide()
			Vfx.play("blade_catch", _hand(), {"side": _side, "own": own})
		elif not alive: # if they die it falls
			_falling = 1.5
			_fall = Vector3.ZERO
			_flying.basis = Basis.IDENTITY # it lands flat
		else:
			_flying.hide()
	if _falling > 0.0:
		_falling -= dt
		_fall.y -= 12.0 * dt
		var next := _flying.global_position + _fall * dt
		var floor_at := Gun.wall_point(player.get_world_3d().direct_space_state, _flying.global_position, Vector3.DOWN, _flying.global_position.y - next.y + 0.05)
		if floor_at.y > next.y:
			next.y = floor_at.y + 0.04
			_fall = Vector3.ZERO
		_flying.global_position = next
		if _falling <= 0.0:
			_flying.hide()


func hud(on: Control) -> void:
	if not player.kit.unseen():
		return
	var mid := Vector2(on.size.x / 2, on.size.y / 2)
	var left: int = ceili(player.kit.left[Kit.ULTIMATE] / 60.0)
	var showing: bool = player.kit.shown() & Blade.FLICKER != 0
	on.draw_rect(Rect2(Vector2.ZERO, on.size), Color(Blade.COLOR, 0.05))
	on.draw_set_transform(mid, 0.0, Vector2.ONE * on.settings.hud_size)
	Look.text(on, Vector2(0, 132), "SEEN" if showing else "UNSEEN %d" % left, 26, Look.pale(Look.foe) if showing else Blade.COLOR)
	on.draw_set_transform(Vector2.ZERO)
