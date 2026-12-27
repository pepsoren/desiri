extends Node3D
## Everything of Ines's that is not her body or what she holds: hanging shots, the lines a Recall
## draws, the shots flying back, the line and the glow of a blast that charges, the ring round the shot a Reel would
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
const Bore := preload("res://abilities/ines_bore.gd")
const Ground := preload("res://abilities/ground.gd")
const Shape := preload("res://abilities/shape.gd")
const Things := preload("res://abilities/things.gd")

const HEARD_RECALL := 25.0
const BIG_FROM := 9.0 # metres: beyond this a shot is drawn larger, so it stays a dot you can find

var player: Node

var _crew := Color.WHITE
var _hung := {} # born -> true, of shots whose stopping has been shown
var _flying := {} # key -> [where it was last drawn, its way] of shots on their way back
var _slot := -1
var _phase := 0
var _since := 0.0
var _wound := 0.0 # how far the light round her has turned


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
	_slot = slot
	_phase = phase
	_since = at
	var from: Vector3 = player.view.global_position + Vector3(0, 1.2, 0)
	var more := {"side": _crew, "own": player.is_local}
	if slot == Kit.TWO and phase == Ability.Phase.ACTIVE:
		Vfx.play("reel_go", from, more)
	if phase != Ability.Phase.WINDUP:
		return
	if slot in [Kit.ONE, Kit.TWO]:
		Vfx.play("recall" if slot == Kit.ONE else "reel", from, more)
	elif slot == Kit.ULTIMATE:
		Vfx.play("bore_plant", player.view.global_position, more)
	if slot == Kit.ONE:
		_hear("ines_recall", from, HEARD_RECALL)
		for s: Dictionary in _shots(at):
			if s.hanging:
				_hear("ines_recall", s.at, HEARD_RECALL)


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
		_draw_charge(at, dt)
		_draw_reel(dt)


## A little nearer the eye, so that one shape lies on another.
func _near(at: Vector3, by := 0.04) -> Vector3:
	return at.move_toward(Vfx.stage.eye(), by)


func _draw_marks(at: float, dt: float) -> void:
	var stage: Draw = Vfx.stage
	var eye: Vector3 = Vfx.stage.eye()
	var own: bool = player.is_local
	var winding := _phase == Ability.Phase.WINDUP
	var recalling := winding and _slot == Kit.ONE
	var called := clampf((at - _since) / 30.0, 0.0, 1.0) if recalling else 0.0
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
		var pulled: bool = flagged.has(s.born)
		if s.hanging or pulled:
			var big := maxf(1.0, far / BIG_FROM) * (1.0 + 0.10 * sin(at * 0.18 + s.born)) * (1.0 + 0.45 * called * float(pulled))
			var turn := fmod(stage.clock * 0.10 + s.born * 0.137, 1.0)
			var shaken: Vector3 = s.at + (Vector3(sin(at * 2.9), sin(at * 3.7 + 1.0), sin(at * 2.3)) * 0.03 * called if pulled else Vector3.ZERO)
			stage.still(Draw.RING, shaken, 0.74 * big, _crew, 0.15, turn, 0.32 + 0.10 * sin(at * 0.11 + s.born))
			stage.still(Draw.STAR, _near(shaken), 0.86 * big, Ink.INES, 0.72, fmod(1.0 - turn * 0.5, 1.0) if not pulled else fmod(stage.clock * 1.4, 1.0))
			if far < 30.0 and randf() < dt * (3.0 if not pulled else 14.0): # it drips light
				var off := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.2
				stage.bit(Draw.SHARD, s.at + off, off + Vector3(0, 0.35, 0) if not pulled else (chest - s.at).normalized() * 3.0, Vector2(0.07, 0.02), 0.6, Ink.INES, 0.7, {"spin": 2.0, "drag": 0.6})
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


## A blast that charges: the line it will go along, so that anyone can step off it, and the light that runs
## together at the muzzle.
func _draw_charge(at: float, dt: float) -> void:
	if _slot != Kit.ULTIMATE or not _phase in [Ability.Phase.WINDUP, Ability.Phase.ACTIVE]:
		return
	var f := Bore.charged(_phase, at - _since)
	if f <= 0.0:
		return
	var stage: Draw = Vfx.stage
	var own: bool = player.is_local and not player.outside
	if not own:
		_wind_up(f, dt)
	# the line comes with the rifle's coming down for the first, and once the last one has left the air for the others
	var on := smoothstep(0.52, 0.64, f) if _phase == Ability.Phase.WINDUP else smoothstep(0.12, 0.35, f)
	if on <= 0.0:
		return
	var eye: Vector3 = player.head.global_position
	var way: Vector3 = -player.head.global_basis.z
	var to := eye + way * 120.0
	var hit := Ground.ray(get_world_3d().direct_space_state, eye, to)
	if hit:
		to = hit.position
	var cart: float = Session.cart.blocks(eye, to, at)
	if cart > 0.0:
		to = eye + way * cart
	var from: Vector3 = Vfx.stage.muzzle(player, eye, to)
	var along := (to - from).normalized()
	var wide := (lerpf(0.02, 0.07, f) if own else lerpf(0.05, 0.16, f)) * on
	stage.cord(from + along * 0.3, to, Vector2(wide * (0.3 if own else 1.0), wide), Ink.INES, 0.3 + 0.6 * f, Draw.DASHES, 5.0 + 14.0 * f)
	if not own:
		stage.cord(from + along * 0.3, to, Vector2(0.03, 0.03), _crew, 0.1, Draw.SOLID)
	stage.still(Draw.RING, to - along * 0.1, lerpf(1.5, 0.7, f), _crew, 0.2, fmod(stage.clock * 0.8, 1.0), 0.35)
	var size := 0.13 if own else 0.62
	stage.still(Draw.STAR, _near(from), size * (0.5 + 1.1 * f * f) * (1.0 + 0.12 * sin(at * 1.7)), Ink.INES, 1.0, fmod(stage.clock * (0.6 + 1.6 * f), 1.0))
	stage.still(Draw.RING, from, size * lerpf(3.4, 0.9, f) * on, Ink.INES, 0.4, fmod(-stage.clock * 1.1, 1.0) + 1.0, 0.25)
	if randf() < dt * (18.0 + 50.0 * f): # drawn in from all round
		var off := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized() * size * 2.4
		stage.bit(Draw.NEEDLE, from + off, -off * 4.0, Vector2(size * 0.16, size * 0.05), 0.22, Ink.INES, 0.8, {"lie": Draw.ALONG, "long": 3.0})


## Light that winds up round her while a blast charges, tighter and quicker towards the end, and runs up the barrel
## while it stands on end.
func _wind_up(f: float, dt: float) -> void:
	var stage: Draw = Vfx.stage
	var foot: Vector3 = player.view.global_position
	_wound += dt * lerpf(5.0, 13.0, f)
	const LINKS := 9 # of each ribbon: straight pieces, thinner towards its tail
	for i in 2:
		var high := fposmod(_wound * 0.13 + 0.5 * i, 1.0)
		var last := Vector3.INF
		var thin := 0.0
		for k in LINKS + 1:
			var back := k * 0.20
			var h := high - back * 0.13
			if h < 0.0: # it came out of the ground here
				break
			var turn := _wound + PI * i - back
			var wide := lerpf(1.05, 0.55, h) * lerpf(1.0, 0.8, f)
			var here := foot + Vector3(cos(turn) * wide, 0.1 + 1.5 * h, sin(turn) * wide)
			var thick: float = 0.12 * [0.1, 0.75, 1.0][mini(k, 2)] * (1.0 - float(k) / (LINKS + 1)) * smoothstep(1.0, 0.85, high)
			if last != Vector3.INF:
				stage.cord(last, here, Vector2(thin, thick), Ink.INES, 0.55 + 0.4 * f, Draw.SOLID)
			last = here
			thin = thick
	if randf() < dt * 26.0:
		var way := randf() * TAU
		var out := Vector3(cos(way), 0, sin(way))
		stage.bit(Draw.SHARD, foot + out * 1.1 + Vector3(0, randf_range(0.0, 0.5), 0), -out * 0.8 + Vector3(0, 2.2, 0), Vector2(0.10, 0.03), 0.5, Ink.INES, 0.8, {"spin": 2.0, "drag": 0.8})
	var up := Bore.upright(_phase, f)
	if up > 0.15:
		var tip: Vector3 = Vfx.stage.muzzle(player, player.head.global_position, player.head.global_position)
		var low := foot + (tip - foot) * Vector3(1, 0, 1) + Vector3(0, 1.1, 0)
		var run := smoothstep(0.08, 0.36, f)
		stage.cord(low, low.lerp(tip, run), Vector2(0.03, 0.12) * up, Ink.INES, 0.9, Draw.SOLID)
		stage.still(Draw.STAR, _near(low.lerp(tip, run)), (0.35 + 0.75 * run) * up, Ink.INES, 1.0, fmod(stage.clock * 1.5, 1.0))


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
