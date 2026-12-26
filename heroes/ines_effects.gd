extends Node3D
## Everything of Ines's that is not her body or what she holds: hanging shots, embers, the lines a Recall
## draws, the shots flying back, the hoop that warns of the ultimate, the ring round the shot a Reel would
## go to, and their sounds. Hers glow pink-white, with her crew's colour around them.
##
## Stands on its own: it reads what she is doing from the player, so the body can be swapped without
## touching it. heroes/ines_look.gd adds one as a child of the player.

const Kit := preload("res://abilities/kit.gd")
const Ability := preload("res://abilities/ability.gd")
const Vfx := preload("res://vfx/vfx.gd")
const Ink := preload("res://vfx/ink.gd")
const Draw := preload("res://vfx/kit.gd")
const Shots := preload("res://abilities/ines_shots.gd")
const Reel := preload("res://abilities/ines_reel.gd")
const Shape := preload("res://abilities/shape.gd")
const Things := preload("res://abilities/things.gd")

const EMBER := Color("c2478f")

const EMBERS_SEEN := 15.0 # metres an ember can be made out from
const HEARD_RECALL := 25.0
const HEARD_ULT := 40.0
const BIG_FROM := 9.0 # metres: beyond this a shot is drawn larger, so it stays a dot you can find

var player: Node

var _crew := Color.WHITE
var _hung := {} # born -> true, of shots whose stopping has been shown
var _flying := {} # key -> [where it was last drawn, its way] of shots on their way back
var _slot := -1
var _phase := 0
var _since := 0.0
var _beats := 0


func _ready() -> void:
	top_level = true # it stands in the world, not turning with her


func set_crew(color: Color) -> void:
	_crew = color


## Notes a wind-up starting. Recall rings from her and from every shot.
func _follow(at: float) -> void:
	var act: int = (player.kit.act() if player.alive else 0) if player.is_local else player.track.act
	var slot := (act & Kit.ACT_SLOT) - 1
	var phase := (act & Kit.ACT_PHASE) >> 3
	if slot == _slot and phase == _phase:
		return
	var loosed: bool = _slot == Kit.ULTIMATE and _phase == Ability.Phase.WINDUP and player.alive and at - _since > 80.0
	_slot = slot
	_phase = phase
	_since = at
	_beats = 0
	var from: Vector3 = player.view.global_position + Vector3(0, 1.2, 0)
	var more := {"side": _crew, "own": player.is_local}
	if loosed:
		Vfx.play("finale_loose", player.view.global_position, more)
	if slot == Kit.TWO and phase == Ability.Phase.ACTIVE:
		Vfx.play("reel_go", from, more)
	if phase != Ability.Phase.WINDUP:
		return
	if slot in [Kit.ONE, Kit.TWO]:
		Vfx.play("recall" if slot == Kit.ONE else "reel", from, more)
	elif slot == Kit.ULTIMATE:
		Vfx.play("finale", player.view.global_position, more)
	if slot == Kit.ONE:
		_hear("ines_recall", from, HEARD_RECALL)
		for s: Dictionary in _shots(at):
			if s.hanging:
				_hear("ines_recall", s.at, HEARD_RECALL)
	elif slot == Kit.ULTIMATE:
		_hear("ines_ult", from, HEARD_ULT)


func _hear(sound: String, at: Vector3, reach: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var view := get_tree().get_first_node_in_group("things_view")
	if view and camera and camera.global_position.distance_to(at) <= reach:
		view._sound(sound, at)


## The time the world is shown at on this machine.
func _now() -> float:
	var me: Node = Session.local
	return (me._tick if me else NetworkTime.tick) - 1.0 + Engine.get_physics_interpolation_fraction()


## Her misses: [{at, born, hanging}]. Her own machine adds what the server has not answered yet.
func _shots(at: float) -> Array:
	if player.is_local:
		return Shots.marks(player, player._tick)
	return Shots.live(player, int(at)).map(func(t: Things.Thing) -> Dictionary:
		return {"at": t.pos, "born": t.lands, "hanging": t.extra & Shots.HANGING != 0 and at - t.lands < Shots.life(t)})


func _process(dt: float) -> void:
	if not player or not player.is_node_ready() or not is_instance_valid(Vfx.stage):
		return
	var at := _now()
	_follow(at)
	_draw_marks(at, dt)
	_draw_flights(at)
	if player.alive and player.view.visible:
		_draw_call(at)
		_draw_reel(dt)


## A little nearer the eye, so that one shape lies on another.
func _near(at: Vector3, by := 0.04) -> Vector3:
	return at.move_toward(Vfx.stage.eye(), by)


func _draw_marks(at: float, dt: float) -> void:
	var stage: Draw = Vfx.stage
	var eye: Vector3 = Vfx.stage.eye()
	var own: bool = player.is_local
	var winding := _phase == Ability.Phase.WINDUP
	var calling := winding and _slot == Kit.ULTIMATE
	var recalling := winding and _slot == Kit.ONE
	var called := clampf((at - _since) / (90.0 if calling else 30.0), 0.0, 1.0) if calling or recalling else 0.0
	var chest: Vector3 = player.view.global_position + Vector3(0, Shots.CHEST, 0)
	var flagged := {}
	if recalling:
		if own:
			for born: int in Shots.memo(player).recall:
				flagged[born] = true
		else:
			for t: Things.Thing in Shots.live(player, int(at)):
				if t.extra & Shots.RECALL:
					flagged[t.lands] = true
	var there := {}
	for s: Dictionary in _shots(at):
		there[s.born] = true
		if not _hung.has(s.born):
			_hung[s.born] = true
			if s.hanging and at - s.born < 30:
				_hear("ines_miss", s.at, 40.0)
				Vfx.play("shot_hang", s.at, {"side": _crew})
		var far := eye.distance_to(s.at)
		var pulled: bool = calling or flagged.has(s.born)
		if s.hanging or calling:
			var big := maxf(1.0, far / BIG_FROM) * (1.0 + 0.10 * sin(at * 0.18 + s.born)) * (1.0 + 0.45 * called * float(pulled))
			var turn := fmod(stage.clock * 0.10 + s.born * 0.137, 1.0)
			var shaken: Vector3 = s.at + (Vector3(sin(at * 2.9), sin(at * 3.7 + 1.0), sin(at * 2.3)) * 0.03 * called if pulled else Vector3.ZERO)
			stage.still(Draw.RING, shaken, 0.74 * big, _crew, 0.15, turn, 0.32 + 0.10 * sin(at * 0.11 + s.born))
			stage.still(Draw.STAR, _near(shaken), 0.86 * big, Ink.INES, 0.72, fmod(1.0 - turn * 0.5, 1.0) if not pulled else fmod(stage.clock * 1.4, 1.0))
			if far < 30.0 and randf() < dt * (3.0 if not pulled else 14.0): # it drips light
				var off := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.2
				stage.bit(Draw.SHARD, s.at + off, off + Vector3(0, 0.35, 0) if not pulled else (chest - s.at).normalized() * 3.0, Vector2(0.07, 0.02), 0.6, Ink.INES, 0.7, {"spin": 2.0, "drag": 0.6})
		elif far < EMBERS_SEEN:
			stage.still(Draw.SPLAT, s.at, 0.20, EMBER, 0.45, fmod(s.born * 0.137, 1.0), 0.30 + 0.12 * sin(at * 0.09 + s.born))
		if pulled: # a line you can step off: strokes run along it to her, faster as it nears
			var to := chest
			if own: # not into her own eyes
				to = chest.move_toward(s.at, minf(1.6, chest.distance_to(s.at) * 0.5))
			var wide := (0.05 if own else 0.10) * (0.6 + 0.6 * called)
			stage.cord(s.at, to, Vector2(wide, wide), Ink.INES, 0.4 + 0.5 * called, Draw.DASHES, 3.0 + 7.0 * called)
			if not own:
				stage.cord(s.at, to, Vector2(0.025, 0.025), _crew, 0.0, Draw.SOLID)
	for born: int in _hung.keys():
		if not there.has(born):
			_hung.erase(born)
	if own and player.alive and player.kit.can_use(Kit.TWO):
		var direction := Basis.from_euler(Vector3(player.look.y, player.look.x, 0)) * Vector3.FORWARD
		var s := Reel.pick(player, player._tick, direction)
		if s: # shown whole: only she sees it, and only round a shot she can see
			var big := maxf(1.0, eye.distance_to(s.at) / BIG_FROM)
			stage.still(Draw.RING, s.at, 1.15 * big, _crew, 0.0, fmod(stage.clock * 0.5, 1.0), 0.52, true)


## Ribbons wind up round her while she calls them all.
func _draw_call(at: float) -> void:
	if _slot != Kit.ULTIMATE or _phase != Ability.Phase.WINDUP:
		return
	var stage: Draw = Vfx.stage
	var feet: Vector3 = player.view.global_position
	var f := clampf((at - _since) / 90.0, 0.0, 1.0)
	if int(f * 5.0) >= _beats:
		_beats += 1
		Vfx.play("finale_beat", feet, {"side": _crew, "own": player.is_local, "share": f})
	if player.is_local: # in her own eyes it would cut across everything
		return
	for k in 3:
		var last := Vector3.INF
		for i in 9:
			var u := i / 8.0
			var a := k * TAU / 3.0 + u * 3.4 - stage.clock * (5.0 + 6.0 * f)
			var p := feet + Vector3(cos(a) * lerpf(1.15, 0.65, f * u), 0.1 + 2.1 * u * minf(1.0, f * 2.0), sin(a) * lerpf(1.15, 0.65, f * u))
			if last != Vector3.INF:
				stage.cord(last, p, Vector2(0.13 * (1.0 - u) + 0.02, 0.13 * (1.0 - u)), _crew if k == 0 else Ink.INES, 0.5, Draw.SOLID)
			last = p


## The line she goes along, and what streams past her.
func _draw_reel(dt: float) -> void:
	if _slot != Kit.TWO or not _phase in [Ability.Phase.WINDUP, Ability.Phase.ACTIVE]:
		return
	var stage: Draw = Vfx.stage
	var at: Vector3 = player.view.global_position + Vector3(0, 1.0, 0)
	if player.is_local and player.pull_to != Vector3.INF:
		var to: Vector3 = player.pull_to + Vector3(0, 0.9, 0)
		var hand: Vector3 = player.camera.global_transform * Vector3(-0.22, -0.30, -0.7)
		stage.cord(hand, to, Vector2(0.02, 0.09), Ink.INES, 0.8, Draw.DASHES, -9.0)
	if _phase == Ability.Phase.ACTIVE and randf() < dt * 40.0:
		var off := Vector3(randf_range(-1, 1), randf_range(-0.8, 0.9), randf_range(-1, 1))
		var v: Vector3 = player.velocity if player.is_local else (at - _last_at) / maxf(dt, 0.001)
		if v.length() > 4.0:
			v = v.normalized()
			off = (off - v * off.dot(v)).normalized() * (1.7 if player.is_local else randf_range(0.2, 0.6))
			stage.strip(at + off + v * (5.0 if player.is_local else 0.0), at + off - v * 1.6, Vector2(0.02, 0.08), 0.28, Ink.INES if randf() < 0.7 else _crew, 0.5)
	_last_at = at

var _last_at := Vector3.ZERO


## A shot on its way, and what is left of the line it keeps to. False once it has arrived.
func _draw_flight(key: Variant, from: Vector3, to: Vector3, gone: float, speed: float, stop: float) -> bool:
	var length := minf(from.distance_to(to), stop)
	var done := gone * speed / 60.0
	if gone < 0.0 or done >= length or from.distance_to(to) < 0.05:
		return false
	var stage: Draw = Vfx.stage
	var way := (to - from).normalized()
	var head := from + way * done
	if not _flying.has(key):
		Vfx.play("recall_loose", from, {"side": _crew, "way": way})
	_flying[key] = [head, way]
	stage.cord(head, from + way * length, Vector2(0.03, 0.03), Ink.INES, 0.1, Draw.DASHES, 6.0)
	stage.cord(from + way * maxf(0.0, done - 4.5), head, Vector2(0.02, 0.24), _crew, 0.2, Draw.TORN, 0.0, 0.0, 0.3)
	stage.cord(_near(from + way * maxf(0.0, done - 1.7)), _near(head), Vector2(0.02, 0.17), Ink.INES, 1.0, Draw.SOLID)
	stage.still(Draw.STAR, _near(head, 0.1), 0.62, Ink.INES, 1.0, fmod(stage.clock * 3.0, 1.0))
	return true


func _draw_flights(at: float) -> void:
	var here := {}
	if player.is_local and Session.client: # its own: shown from the command that sent them off
		var m := Shots.memo(player)
		if not player.alive: # they go when she does
			m.flights.clear()
		for f: Dictionary in m.flights:
			var age: float = player._tick - 1.0 + Engine.get_physics_interpolation_fraction() - f.start
			if _cut(f, age, at):
				continue
			if _draw_flight(f.from, f.from, f.to, age, f.speed, f.stop):
				here[f.from] = true
	else:
		var aims := {} # lands -> where they fly to
		var flights: Array[Things.Thing] = []
		for t: Things.Thing in Session.things.all:
			if t.owner != player.slot or t.hero != player.hero.index:
				continue
			if t.extra & Shots.KIND == Shots.CAST:
				aims[t.lands] = t.pos
			elif t.extra & Shots.KIND == Shots.FLIGHT and at < t.gone:
				flights.append(t)
		for t in flights:
			if aims.has(t.lands) and _draw_flight(t.pos, t.pos, aims[t.lands], at - t.lands, t.ability.speed, INF):
				here[t.pos] = true
	for key: Variant in _flying.keys():
		if not here.has(key):
			Vfx.play("bolt_home", _flying[key][0], {"way": _flying[key][1], "own": player.is_local})
			_flying.erase(key)


## Whether something that was not a wall has stopped one of its own shots: a bell, an enemy's ring, or
## the server saying so.
func _cut(f: Dictionary, age: float, at: float) -> bool:
	if f.has("cut"):
		return true
	var way: Vector3 = (f.to - f.from).normalized()
	var a: Vector3 = f.from + way * maxf(0.0, (age - 6.0) * f.speed / 60.0)
	var b: Vector3 = f.from + way * minf(f.stop, maxf(0.0, age) * f.speed / 60.0)
	var cart: float = Session.cart.blocks(a, b, at)
	f.inside = f.get("inside", true) and (age <= 0.0 or cart == 0.0)
	if cart >= 0.0 and not f.inside:
		f.cut = true
	for t in Session.things.walls(int(at)):
		if Shape.cross_bell(a, b, t.pos, t.ability.thing_radius, t.ability.thing_height) >= 0.0:
			f.cut = true
	if Session.things.screen(player.crew, a, b, int(at), at)[1]:
		f.cut = true
	for q: Node in Session.players.values():
		if q.crew != player.crew and q.hero.shield > 0.0 and q.track.act & Kit.ACT_SHIELD:
			if Shape.enter_ball(a, b, q.view.global_position + Vector3(0, 1.0, 0), q.hero.shield) >= 0.0:
				f.cut = true
	return f.has("cut")
