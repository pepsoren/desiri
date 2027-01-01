## How the things of Korda's are drawn, see abilities/things_view.gd: the Loop's machine and its circle, the
## echo, the dome of Last reel, and what they leave on people (a tie, a tear, extra health, a catch). Lines of
## magenta and strips of dark tape only; the dome is bare lines, so the fight inside it stays in plain sight.

const Things := preload("res://abilities/things.gd")
const Parts := preload("res://abilities/parts.gd")
const Vfx := preload("res://vfx/vfx.gd")
const Stage := preload("res://vfx/stage.gd")
const Ink := preload("res://vfx/ink.gd")
const Look := preload("res://ui/look.gd")
const Figure := preload("res://desiri_look/figure.gd")
const Shapes := preload("res://abilities/korda_shapes.gd")
const Marks := preload("res://abilities/korda_marks.gd")
const Loop := preload("res://abilities/korda_loop.gd")
const Playback := preload("res://abilities/korda_playback.gd")
const Reel := preload("res://abilities/korda_reel.gd")

const ECHO := preload("res://vfx/shaders/korda_echo.gdshader")

const IN_HAND := 0.42 # how much of its way the Loop still lies in their hand

static var _dome: ArrayMesh


static func thing_make(view: Node3D, node: Node3D, t: Things.Thing, parts: Dictionary) -> void:
	parts.stage = view.stage
	parts.friend = Session.local != null and Session.local.crew == t.crew
	if t.ability is Loop:
		parts.merge(Shapes.machine(node))
		parts.merge(_bar(node, view._color(t.crew), 0.86))
		parts.health = t.health
	elif t.ability is Playback:
		parts.merge(_bar(node, view._color(t.crew), 2.35))
		_echo(node, t, parts)
	elif t.ability is Reel:
		var dome := MeshInstance3D.new()
		dome.mesh = _dome_mesh()
		dome.material_override = Shapes.line()
		dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(dome)
		parts.dome = dome
		dome.hide()
	for m: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func thing_draw(view: Node3D, drawn: Array, t: Things.Thing, at: float) -> void:
	if t.ability is Loop:
		_draw_loop(view, drawn, t, at)
	elif t.ability is Playback:
		_draw_echo(view, drawn, t, at)
	elif t.ability is Reel:
		_draw_reel(view, drawn, t, at)
	else:
		_draw_mark(view, drawn, t, at)
	for heard: Array in t.ability.thing_sounds(t, at):
		if not drawn[2].has(heard[1]):
			drawn[2][heard[1]] = true
			view._sound(heard[0], t.pos + Vector3(0, 0.6, 0), 0.0, heard[2])


static func thing_drop(parts: Dictionary) -> void:
	if parts.get("marker"):
		parts.marker.let_go(parts.stage.clock)
		parts.marker = null


## Once for this Thing: true the first time `name` is asked for.
static func _first(drawn: Array, name: String) -> bool:
	if drawn[2].has(name):
		return false
	drawn[2][name] = true
	return true


static func _bar(node: Node3D, color: Color, high: float) -> Dictionary:
	var back := Parts.box(node, Vector3(0.84, 0.10, 0.02), Vector3(0, high, 0), Parts.light(Look.INK))
	var bar := Parts.box(node, Vector3(0.80, 0.06, 0.04), Vector3(0, high, 0), Parts.light(color))
	back.hide()
	bar.hide()
	return {"back": back, "bar": bar}


static func _show_bar(view: Node3D, parts: Dictionary, share: float, on: bool) -> void:
	var camera := view.get_viewport().get_camera_3d()
	for bar: MeshInstance3D in [parts.back, parts.bar]:
		bar.visible = on and camera != null
		if bar.visible:
			bar.global_rotation = Vector3(0, camera.global_rotation.y, 0)
	parts.bar.scale.x = maxf(0.001, share)


## A ring of loose tape about `middle`, turning: `pieces` short strips with gaps.
static func _ring(stage: Stage, middle: Vector3, radius: float, turn: float, pieces: int, wide: float, color: Color, lift := 0.0) -> void:
	for i in pieces:
		var a := turn + i * TAU / pieces
		var b := a + TAU / pieces * 0.66
		stage.cord(middle + Vector3(cos(a) * radius, sin(a * 2.0) * lift, sin(a) * radius),
				middle + Vector3(cos(b) * radius, sin(b * 2.0) * lift, sin(b) * radius), Vector2(wide, wide), color, 0.35 if i % 2 and color == Ink.KORDA else 0.0, Stage.bent(Stage.SOLID, b - a))


# ---- the Loop

static func _draw_loop(view: Node3D, drawn: Array, t: Things.Thing, at: float) -> void:
	var node: Node3D = drawn[0]
	var parts: Dictionary = drawn[1]
	var stage: Stage = parts.stage
	var side: Color = view._color(t.crew)
	var case_: Node3D = parts.case
	var called_off: bool = t.gone <= t.lands
	var playing: bool = Loop.playing(t, at) and t.health > 0
	node.visible = not called_off and at < t.gone
	_show_bar(view, parts, clampf(float(t.health) / maxi(1, _whole(t)), 0, 1), node.visible and at >= t.lands)
	if at < t.lands and not called_off: # on its way from their hand, over and down
		var owner: Node = Session.by_slot(t.owner)
		var from: Vector3 = owner.view.global_position + Vector3(0, 1.3, 0) if owner else t.pos + Vector3(0, 2, 0)
		var f := clampf(1.0 - (t.lands - at) / float(Loop.WINDUP_TICKS), 0.0, 1.0)
		var show: Node = owner.view.find_child("ShowKorda", true, false) if owner else null
		if show: # it lies in their palm, small, until the hand comes forward
			from = show._body.hand()
			f = clampf((f - IN_HAND) / (1.0 - IN_HAND), 0.0, 1.0)
		case_.scale = Vector3.ONE * lerpf(0.13, 1.0, smoothstep(0.0, 0.7, f))
		var here: Vector3 = from.lerp(t.pos, f) + Vector3(0, sin(f * PI) * 1.2, 0)
		case_.global_position = here
		case_.rotation = Vector3(f * TAU, f * 2.0, 0)
		stage.cord(from, here, Vector2(0.01, 0.04), Ink.KORDA, 0.2, Stage.TORN, 6.0, 0.06)
	elif not called_off:
		case_.position = Vector3.ZERO
		case_.scale = Vector3.ONE
		case_.rotation = Vector3.ZERO
		if _first(drawn, "land"):
			Vfx.play("korda_loop_land", t.pos, {"side": side})
	var winding: bool = at >= t.lands and at < t.lands + Loop.WINDING
	var turn := -at * 0.45 if winding else at * 0.10 if playing else 0.0
	for r: Node3D in parts.reels:
		r.rotation.z = turn
	if winding and node.visible:
		var f := (at - t.lands) / float(Loop.WINDING)
		_ring(stage, t.pos + Vector3(0, 0.08, 0), lerpf(0.5, Loop.RADIUS, f * f), -at * 0.09, 14, 0.035, Ink.KORDA)
	if playing:
		if not parts.get("marker"):
			parts.marker = stage.mark(Stage.AREA, t.pos, Loop.RADIUS, 0.0, {"tint": Ink.KORDA, "crew": side})
			parts.marker.put("fill", -1.0)
			Vfx.play("korda_loop_start", t.pos, {"side": side})
		_ring(stage, t.pos + Vector3(0, 0.10, 0), Loop.RADIUS, at * 0.012, 22, 0.05, Ink.KORDA, 0.05)
		_ring(stage, t.pos + Vector3(0, 0.55, 0), Loop.RADIUS, -at * 0.017, 9, 0.035, Ink.KORDA_TAPE, 0.22)
		# what it plays goes up from the reels
		for i in 3:
			var up := fmod(at * 0.02 + i / 3.0, 1.0)
			var a := at * 0.05 + i * TAU / 3.0
			var here: Vector3 = t.pos + Vector3(cos(a) * 0.3, 0.6 + up * 1.4, sin(a) * 0.3)
			stage.cord(here, here + Vector3(cos(a + 1.4), 0.25, sin(a + 1.4)) * 0.22 * (1.0 - up), Vector2(0.03, 0.005), Ink.KORDA, 0.5 * (1.0 - up))
	else:
		thing_drop(parts)
	if t.health < parts.health and t.health > 0:
		Vfx.play("korda_loop_hit", t.pos + Vector3(0, 0.3, 0), {"side": side})
		view._heard("korda_loop_hit", t.pos + Vector3(0, 0.4, 0), t.owner)
	parts.health = t.health
	if t.health == 0 and _first(drawn, "broke"):
		Vfx.play("korda_loop_break", t.pos, {"side": side})
	if at >= t.gone and not called_off and t.health > 0 and t.gone - t.lands >= Loop.WINDING and _first(drawn, "over"):
		Vfx.play("korda_loop_end", t.pos, {"side": side})


static func _whole(t: Things.Thing) -> int:
	var owner: Node = Session.by_slot(t.owner)
	return Loop.full_health(owner.kit) if owner else Loop.HEALTH


# ---- the echo

static func _echo(node: Node3D, t: Things.Thing, parts: Dictionary) -> void:
	var p: Node = Session.by_slot(t.extra & 255)
	if not p:
		return
	var key: String = p.hero.key
	if key == "korda" and (p.kit.shown() if p.is_local else p.track.shown) & 1:
		key = "korda_far"
	var body: Node3D
	if Figure.BODY.has(key):
		body = load(Figure.worn(Figure.BODY[key], p, Figure.Skins.OUTFIT)).instantiate()
		node.add_child(body)
	else: # the plain one has no figure: its own shape
		body = Node3D.new()
		node.add_child(body)
		var shape := CapsuleMesh.new()
		shape.radius = p.hero.body_radius
		shape.height = p.hero.body_height
		var m := MeshInstance3D.new()
		m.mesh = shape
		m.position.y = shape.height / 2.0
		body.add_child(m)
	body.rotation.y = Playback.yaw_of(t)
	var paint := ShaderMaterial.new()
	paint.shader = ECHO
	paint.set_shader_parameter("foot", t.pos.y)
	for m: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		m.material_override = paint
	var clips: Array = body.find_children("*", "AnimationPlayer", true, false)
	if clips: # their own stance, held still
		var player: AnimationPlayer = clips[0]
		player.play("idle")
		player.seek(0.0, true)
		player.pause()
	parts.body = body
	parts.paint = paint
	body.hide()


static func _draw_echo(view: Node3D, drawn: Array, t: Things.Thing, at: float) -> void:
	var parts: Dictionary = drawn[1]
	var stage: Stage = parts.stage
	var side: Color = view._color(t.crew)
	if not parts.has("body"):
		return
	var there: bool = at >= t.lands and at < t.gone and t.health > 0
	parts.body.visible = there
	_show_bar(view, parts, clampf(t.health / float(Playback.BUDGET), 0, 1), there and parts.friend)
	var on: Node = Session.by_slot(t.extra & 255)
	if there:
		if _first(drawn, "on"):
			Vfx.play("korda_echo_on", t.pos, {"side": side})
		parts.paint.set_shader_parameter("fade", clampf(1.0 - (at - t.lands) / 14.0, 0.0, 1.0))
		var high: float = on.hero.body_height if on else 1.8
		_ring(stage, t.pos + Vector3(0, high * 0.55, 0), 0.55, at * 0.06, 5, 0.03, Ink.KORDA, 0.35)
		_ring(stage, t.pos + Vector3(0, 0.06, 0), 0.6, -at * 0.03, 6, 0.04, Ink.KORDA_TAPE)
		# on the one it echoes: a band round their head, only where they are in plain sight
		if on and on.alive and not on.is_local and on.view.visible:
			_ring(stage, on.view.global_position + Vector3(0, on.hero.body_height + 0.16, 0), 0.24, at * 0.14, 3, 0.035, Ink.KORDA, 0.04)
		elif on and on.is_local and _first(drawn, "marked"):
			Vfx.play("korda_marked", on.global_position + Vector3(0, 1.0, 0), {"side": side, "own": true})
			view._heard("korda_marked", view.stage.eye(), t.owner)
	elif at >= t.gone and t.gone > t.lands and _first(drawn, "off"):
		Vfx.play("korda_echo_off", t.pos, {"side": side, "spent": t.health <= 0})


# ---- Last reel

## The dome as bare lines: ten ribs and three hoops, thin ribbons standing out from the middle.
static func _dome_mesh() -> ArrayMesh:
	if _dome:
		return _dome
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var line := func(points: PackedVector3Array, wide: float) -> void:
		for i in points.size() - 1:
			var a := points[i]
			var b := points[i + 1]
			var across := (b - a).cross(a).normalized() * wide
			for v: Vector3 in [a - across, a + across, b + across, a - across, b + across, b - across]:
				st.add_vertex(v)
	for i in 10:
		var turn := Basis(Vector3.UP, i * TAU / 10.0)
		var rib := PackedVector3Array()
		for k in 13:
			var up := k / 12.0 * PI / 2.0
			rib.append(turn * Vector3(cos(up), sin(up), 0) * Reel.RADIUS)
		line.call(rib, 0.045)
	for up: float in [0.012, 0.45, 0.95]:
		var hoop := PackedVector3Array()
		for k in 73:
			var a := k / 72.0 * TAU
			hoop.append(Vector3(cos(up) * cos(a), sin(up), cos(up) * sin(a)) * Reel.RADIUS)
		line.call(hoop, 0.11 if up < 0.1 else 0.05)
	_dome = st.commit()
	return _dome


static func _draw_reel(view: Node3D, drawn: Array, t: Things.Thing, at: float) -> void:
	var node: Node3D = drawn[0]
	var parts: Dictionary = drawn[1]
	var stage: Stage = parts.stage
	var side: Color = view._color(t.crew)
	var dome: MeshInstance3D = parts.dome
	var called_off: bool = t.gone <= t.lands
	node.visible = not called_off or at < t.gone
	if at < t.lands and at < t.gone: # winding: the ground is marked out as far as it will reach
		var f := clampf(1.0 - (t.lands - at) / float(Reel.WINDUP_TICKS), 0.0, 1.0)
		if not parts.get("marker"):
			parts.marker = stage.mark(Stage.AREA, t.pos, Reel.RADIUS, 0.0, {"tint": Ink.KORDA, "crew": side})
		parts.marker.put("fill", -1.0) # the rim says how far; a ring of tape runs out to meet it
		_ring(stage, t.pos + Vector3(0, 0.08, 0), Reel.RADIUS * f, at * 0.02, 40, 0.09, Ink.KORDA)
		_ring(stage, t.pos + Vector3(0, 0.12, 0), Reel.RADIUS * f * 0.93, -at * 0.02, 28, 0.07, Ink.KORDA_TAPE)
		for i in 3:
			var up := fmod(f * 2.0 + i / 3.0, 1.0)
			_ring(stage, t.pos + Vector3(0, up * 2.6, 0), 1.3 - up * 0.7, -at * 0.2, 6, 0.04, Ink.KORDA)
		dome.hide()
		return
	var there: bool = at >= t.lands and at < t.gone
	dome.visible = there
	if not there:
		thing_drop(parts)
		if at >= t.gone and not called_off and _first(drawn, "over"):
			Vfx.play("korda_reel_end", t.pos, {"side": side})
		return
	if _first(drawn, "open"):
		Vfx.play("korda_reel_open", t.pos, {"side": side, "size": Reel.RADIUS})
	if parts.get("marker"):
		parts.marker.put("fill", -1.0)
	else:
		parts.marker = stage.mark(Stage.AREA, t.pos, Reel.RADIUS, 0.0, {"tint": Ink.KORDA, "crew": side})
		parts.marker.put("fill", -1.0)
	var open := clampf((at - t.lands) / 10.0, 0.0, 1.0)
	var close := clampf((t.gone - at) / 30.0, 0.0, 1.0)
	dome.scale = Vector3(1.0, maxf(0.02, (1.0 - (1.0 - open) ** 3.0) * close), 1.0)
	dome.rotation.y = at * 0.0025
	# the day going round in it, high up where nobody is aiming
	for i in 4:
		var a := at * 0.014 + i * TAU / 4.0
		var up := 0.55 + 0.25 * sin(at * 0.02 + i * 1.7)
		var from := Vector3(cos(up) * cos(a), sin(up) * close, cos(up) * sin(a)) * Reel.RADIUS * 0.985
		var to := Vector3(cos(up) * cos(a + 0.45), sin(up) * close, cos(up) * sin(a + 0.45)) * Reel.RADIUS * 0.985
		stage.cord(t.pos + from, t.pos + to, Vector2(0.02, 0.16), Ink.KORDA_TAPE if i % 2 else Ink.KORDA, 0.0, Stage.bent(Stage.SOLID, 0.45))


# ---- on people

static func _draw_mark(view: Node3D, drawn: Array, t: Things.Thing, at: float) -> void:
	var parts: Dictionary = drawn[1]
	var stage: Stage = parts.stage
	var side: Color = view._color(t.crew)
	var what := Marks.kind(t)
	var p: Node = Session.by_slot(t.extra & 255)
	if not p or (p.slot | p.life << 8) != t.extra & 0xFFF:
		return
	var own: bool = p.is_local
	var ear: Vector3 = view.stage.eye() if own else p.view.global_position + Vector3(0, 1.0, 0) # what is on you is at your ear
	var there: bool = at >= t.lands and at < t.gone and p.alive and (own or p.view.visible)
	if not there:
		if at >= t.gone and t.gone > t.lands and p.alive and (own or p.view.visible):
			if what == Marks.TIE and _first(drawn, "untied"):
				view._heard("korda_tie_off", ear, t.owner)
				Vfx.play("korda_untie", p.view.global_position + Vector3(0, 1.0, 0), {"own": own})
			elif what == Marks.GUARD and _first(drawn, "unguard"):
				view._heard("korda_guard_off", ear, t.owner)
		return
	var feet: Vector3 = p.global_position if own else p.view.global_position
	var high: float = p.hero.body_height
	var round_: float = p.hero.body_radius
	if what == Marks.TIE:
		if _first(drawn, "tied"):
			Vfx.play("korda_tie", feet + Vector3(0, high * 0.6, 0), {"own": own, "side": side})
			view._heard("korda_tied" if own else "korda_tie", ear, t.owner)
		if not own:
			_ring(stage, feet + Vector3(0, high * 0.62, 0), round_ + 0.14, at * 0.05, 7, 0.07, Ink.KORDA, 0.10)
			_ring(stage, feet + Vector3(0, high * 0.34, 0), round_ + 0.10, -at * 0.04, 5, 0.06, Ink.KORDA_TAPE, 0.08)
		else: # two threads drawn low across their own sight
			var eyes: Transform3D = p.camera.global_transform
			for i in 2:
				var x := -1.0 if i == 0 else 1.0
				stage.cord(eyes * Vector3(x * 0.55, -0.30, -0.6), eyes * Vector3(x * 0.12, -0.36, -0.7), Vector2(0.008, 0.004), Ink.KORDA, 0.3, Stage.SOLID, 2.0, 0.02, i * 0.5)
	elif what == Marks.TEAR:
		var beat := int(at / 14.0)
		if parts.get("beat") != beat:
			parts.beat = beat
			var where: Vector3 = p.camera.global_transform * Vector3(0, -0.35, -0.8) if own else feet + Vector3(0, high * 0.6, 0)
			Vfx.play("korda_torn", where, {"own": own})
		if _first(drawn, "torn"):
			view._heard("korda_tear", ear, t.owner)
	elif what == Marks.GUARD:
		if t.health <= 0:
			return
		if _first(drawn, "guard"):
			Vfx.play("korda_guard", feet, {"own": own})
			view._heard("korda_guard", ear, t.owner)
		if t.health < parts.get("health", t.health):
			Vfx.play("korda_guard_hit", feet + Vector3(0, high * 0.6, 0), {"own": own})
			view._heard("korda_guard_hit", ear, t.owner)
		parts.health = t.health
		if not own:
			for i in 4:
				var a := at * 0.07 + i * TAU / 4.0
				var out := Vector3(cos(a), 0, sin(a)) * (round_ + 0.18)
				stage.cord(feet + out + Vector3(0, high * 0.25, 0), feet + out + Vector3(0, high * 0.75, 0), Vector2(0.06, 0.02), Ink.KORDA_TAPE, 0.0, Stage.TORN, 3.0, 0.04, i * 0.25)
				stage.cord(feet + out * 1.04 + Vector3(0, high * 0.3, 0), feet + out * 1.04 + Vector3(0, high * 0.7, 0), Vector2(0.015, 0.004), Ink.KORDA, 0.5)
	elif what == Marks.CATCH:
		if _first(drawn, "caught"):
			Vfx.play("korda_catch", feet + Vector3(0, 0.5, 0), {"own": own, "side": side})
			view._heard("korda_caught", ear, t.owner)
		var pull := clampf((at - t.lands) / 6.0, 0.0, 1.0)
		for i in 2:
			_ring(stage, feet + Vector3(0, 0.22 + i * 0.3, 0), lerpf(1.1, round_ + 0.08, pull), at * (0.02 if i else -0.02), 6, 0.05, Ink.KORDA_TAPE)
			_ring(stage, feet + Vector3(0, 0.27 + i * 0.3, 0), lerpf(1.1, round_ + 0.09, pull), at * (0.02 if i else -0.02), 6, 0.018, Ink.KORDA)
		for loop: Things.Thing in Session.things.all: # back to the machine that has hold of them
			if loop.ability is Loop and loop.owner == t.owner and at < loop.gone and loop.health > 0:
				stage.cord(loop.pos + Vector3(0, 0.45, 0), feet + Vector3(0, 0.3, 0), Vector2(0.03, 0.05), Ink.KORDA_TAPE, 0.0, Stage.SOLID, 0.0, 0.05)
				stage.cord(loop.pos + Vector3(0, 0.47, 0), feet + Vector3(0, 0.33, 0), Vector2(0.008, 0.012), Ink.KORDA, 0.4, Stage.SOLID, 0.0, 0.05)
