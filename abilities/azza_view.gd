## How Azza's frost, the stolen life on its way home and the black flames are drawn, see
## abilities/things_view.gd. Her balls in flight are vfx/azza_orb.gd.

const Things := preload("res://abilities/things.gd")
const Parts := preload("res://abilities/parts.gd")
const Vfx := preload("res://vfx/vfx.gd")
const Ground := preload("res://abilities/ground.gd")
const Ink := preload("res://abilities/azza_ink.gd")
const Frost := preload("res://abilities/azza_frost.gd")
const Drain := preload("res://abilities/azza_drain.gd")
const Blackfire := preload("res://abilities/azza_blackfire.gd")

const AREA := 0 ## vfx/kit.gd mark forms
const SPLASH := 2
const CRYSTALS := 46
const TONGUES := 40
const LATE := 30.0 # ticks after which a burst is old news


static func thing_make(view: Node3D, node: Node3D, t: Things.Thing, parts: Dictionary) -> void:
	parts.stage = view.stage
	if t.ability is Frost:
		_make_frost(view, node, t, parts)
	elif t.ability is Drain:
		_make_light(node, parts)
	else:
		_make_flames(view, node, t, parts)


static func thing_draw(view: Node3D, drawn: Array, t: Things.Thing, at: float) -> void:
	if t.ability is Frost:
		_draw_frost(view, drawn, t, at)
	elif t.ability is Drain:
		_draw_light(drawn, t, at)
	else:
		_draw_flames(view, drawn, t, at)


static func thing_drop(parts: Dictionary) -> void:
	_let_go(parts, "marker")
	_let_go(parts, "edge")


static func _let_go(parts: Dictionary, name: String) -> void:
	if parts.get(name):
		parts[name].let_go(parts.stage.clock)
		parts[name] = null


static func _quiet(node: Node3D) -> void:
	for m: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A spot on the floor near `middle` that nothing solid parts from it, or INF. Somewhere within `wide`.
static func _spot(view: Node3D, rng: RandomNumberGenerator, middle: Vector3, wide: float) -> Vector3:
	var a := rng.randf() * TAU
	var far := sqrt(rng.randf()) * wide
	var over := middle + Vector3(cos(a) * far, 1.0, sin(a) * far)
	var at: Vector3 = view.stage.floor_at(over, 2.8)
	if at == over or absf(at.y - middle.y) > 1.2 + far * 0.35:
		return Vector3.INF
	if Ground.ray(view.get_world_3d().direct_space_state, middle + Vector3(0, 1.0, 0), at + Vector3(0, 1.0, 0)):
		return Vector3.INF
	return at


static func _rng_for(t: Things.Thing) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = t.id * 7919 + t.born
	return rng


# ---- the cold field: the marker as for the bell, then frost creeping out from the middle

static func _make_frost(view: Node3D, node: Node3D, t: Things.Thing, parts: Dictionary) -> void:
	var wide := Frost.radius_of(t)
	parts.marker = view.stage.mark(AREA, t.pos, wide, 0.0, {"tint": Ink.FROST, "crew": view._color(t.crew)})
	var rng := _rng_for(t)
	var ice := Parts.light(Ink.FROST)
	var deep := Parts.light(Ink.FROST_DEEP)
	parts.crystals = []
	for i in CRYSTALS:
		var at := _spot(view, rng, t.pos, wide - 0.15)
		if at == Vector3.INF:
			continue
		var shard := PrismMesh.new()
		var tall := rng.randf_range(0.08, 0.3)
		shard.size = Vector3(tall * 0.45, tall, tall * 0.2)
		var m := Parts.add(node, shard, Vector3.ZERO, ice if i % 3 else deep)
		m.position = at - t.pos + Vector3(0, tall * 0.35, 0)
		m.rotation = Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.5, 0.5))
		m.hide()
		parts.crystals.append([m, Vector2(at.x - t.pos.x, at.z - t.pos.z).length() / wide])
	_quiet(node)


static func _draw_frost(view: Node3D, drawn: Array, t: Things.Thing, at: float) -> void:
	var node: Node3D = drawn[0]
	var parts: Dictionary = drawn[1]
	if t.gone <= t.lands or at >= t.gone: # called off, or thawed
		node.hide()
		_let_go(parts, "marker")
		return
	node.show()
	var creeping := t.lands - Frost.CREEP
	var spread := clampf((at - creeping) / Frost.CREEP, 0.0, 1.0)
	if parts.get("marker"):
		parts.marker.put("fill", spread if at >= creeping else 0.0)
	var thaw := clampf((t.gone - at) / 18.0, 0.0, 1.0)
	for c: Array in parts.crystals:
		var grown := clampf((spread - c[1]) * 4.0, 0.0, 1.0) * thaw
		c[0].visible = grown > 0.0
		c[0].scale = Vector3.ONE * maxf(0.01, grown)
	if at >= creeping and int(at / 14.0) != parts.get("mist", -1):
		parts.mist = int(at / 14.0)
		Vfx.play("azza_frost_mist", t.pos, {"radius": Frost.radius_of(t) * spread, "side": view._color(t.crew)})


# ---- the stolen life, a light on its way to her

static func _make_light(node: Node3D, parts: Dictionary) -> void:
	var light := Node3D.new()
	light.top_level = true
	node.add_child(light)
	parts.light = light
	Parts.ball(light, 0.13, Vector3.ZERO, Parts.light(Ink.EDGE))
	Parts.ball(light, 0.2, Vector3.ZERO, Ink.burning(0.5, 0.05))
	Parts.ball(light, 0.34, Vector3.ZERO, Parts.clear(Ink.EDGE, 0.22))
	var glow := OmniLight3D.new()
	glow.light_color = Ink.EDGE
	glow.light_energy = 1.4
	glow.omni_range = 3.5
	light.add_child(glow)
	_quiet(light)
	light.hide()


static func _draw_light(drawn: Array, t: Things.Thing, at: float) -> void:
	var parts: Dictionary = drawn[1]
	var light: Node3D = parts.light
	var owner: Node = Session.by_slot(t.owner)
	if not owner or not owner.alive or at >= t.gone or at < t.born:
		light.hide()
		return
	var home: Vector3 = owner.view.global_position + Vector3(0, Drain.HOME - (0.35 if owner.is_local else 0.0), 0)
	var now: Vector3 = t.pos.move_toward(home, Drain.BACK * (at - t.born) / 60.0)
	var there := now.distance_to(home) < Drain.THERE
	light.visible = not there
	light.global_position = now
	if not there and parts.has("was") and parts.was.distance_to(now) > 0.12:
		Vfx.play("azza_light_trail", now, {"from": parts.was})
		parts.was = now
	elif not parts.has("was"):
		parts.was = now


# ---- the burst and the black flames it leaves

static func _make_flames(view: Node3D, node: Node3D, t: Things.Thing, parts: Dictionary) -> void:
	var space: PhysicsDirectSpaceState3D = view.get_world_3d().direct_space_state
	parts.tongues = []
	parts.burst = false
	if t.extra & Blackfire.NO_FLOOR:
		return
	parts.marker = view.stage.mark(SPLASH, t.pos, Blackfire.FLAMES, 0.0, {"tint": Ink.BLACK})
	parts.edge = view.stage.mark(AREA, t.pos, Blackfire.FLAMES, 0.0, {"tint": Ink.EDGE, "crew": view._color(t.crew), "fill": -1.0})
	var rng := _rng_for(t)
	var fire := Ink.burning(0.36, 0.09)
	for i in TONGUES:
		var at := _spot(view, rng, t.pos, Blackfire.FLAMES - 0.2)
		if at == Vector3.INF or not Blackfire.burns(Session, space, t.crew, t.pos, at, view.now()):
			continue
		var cone := CylinderMesh.new()
		var tall := rng.randf_range(0.35, 1.0)
		cone.top_radius = 0.0
		cone.bottom_radius = tall * rng.randf_range(0.2, 0.3)
		cone.height = tall
		cone.radial_segments = 10
		cone.rings = 5
		cone.cap_bottom = false
		var m := Parts.add(node, cone, Vector3.ZERO, fire)
		m.set_instance_shader_parameter("seed", rng.randf())
		m.rotation = Vector3(rng.randf_range(-0.16, 0.16), rng.randf() * TAU, rng.randf_range(-0.16, 0.16))
		parts.tongues.append([m, at - t.pos, tall, rng.randf() * TAU])
	_quiet(node)


static func _draw_flames(view: Node3D, drawn: Array, t: Things.Thing, at: float) -> void:
	var node: Node3D = drawn[0]
	var parts: Dictionary = drawn[1]
	if not parts.burst:
		parts.burst = true
		Session.drawn_flights.take(t.owner, t.slot)
		if at - t.born < LATE:
			var middle: Vector3 = t.pos + Vector3(0, (t.extra & ~Blackfire.NO_FLOOR) * Blackfire.HEIGHT_STEP, 0)
			Vfx.play("azza_black_burst", middle, {"side": view._color(t.crew), "radius": Blackfire.BURST, "floor": t.pos.y})
	if at >= t.gone:
		node.hide()
		thing_drop(parts)
		return
	var grown := clampf((at - t.born) / 14.0, 0.05, 1.0)
	var left := clampf((t.gone - at) / 36.0, 0.0, 1.0)
	for c: Array in parts.tongues:
		var m: MeshInstance3D = c[0]
		var high := grown * (0.55 + 0.45 * left) * (0.8 + 0.25 * sin(at * 0.19 + c[3]) + 0.12 * sin(at * 0.53 + c[3] * 2.0))
		m.scale = Vector3(1.0, high, 1.0)
		m.position = c[1] + Vector3(0, c[2] * high * 0.5, 0)
		m.set_instance_shader_parameter("age", 1.0 - left)
	if int(at / 6.0) != parts.get("spark", -1) and left > 0.3 and not (t.extra & Blackfire.NO_FLOOR):
		parts.spark = int(at / 6.0)
		Vfx.play("azza_ember", t.pos, {"radius": Blackfire.FLAMES})
