extends Node3D
## Draws Morra. She and the machine she shoots with are morra_body.gd; here is everything that stands on its
## own in the world: the kite that is always over her, its line and its peg.
##   Kite (where it is and which way it faces) > Cloth (its size and folding) > Sail (+ Tail); Kite > Rag
##   Peg > Stake; and Line, LineTie, KiteTie, PegTop, KiteBar and PegBar.
## The circle on the ground, the wind and every single moment: vfx/show_morra.gd and vfx/book_morra.gd.
## At size 1 the kite is 3 m from tip to tip and 1.4 m from nose to tail.

const Kit := preload("res://abilities/kit.gd")
const Ability := preload("res://abilities/ability.gd")
const Parts := preload("res://abilities/parts.gd")
const Things := preload("res://abilities/things.gd")
const Kite := preload("res://abilities/morra_kite.gd")
const Bolt := preload("res://abilities/morra_bolt.gd")
const Above := preload("res://abilities/morra_sky.gd")
const Look := preload("res://ui/look.gd")
const Ride := preload("res://abilities/morra_ride.gd")
const Worn := preload("res://ui/worn.gd")
const Binds := preload("res://player/binds.gd")
const Body := preload("res://heroes/morra_body.gd")
const Figure := preload("res://desiri_look/figure.gd")
const Desiri := preload("res://desiri_look/look.gd")

const CLOTH := Color("efe9d8")
const Vfx := preload("res://vfx/vfx.gd")
const Show := preload("res://vfx/show_morra.gd")
const SKY := Color("8ecbf2")
const TILT := 0.9 # nose up, so its face shows from the ground and from level
const SIZE_FULL := 1.0
const SIZE_ULT := 1.65
const SIZE_SMALL := 0.72
const SIZE_UNFURL := 0.2 # opening from this to full
const FURLED := Vector3(0.18, 1.0, 0.55) # folded: the wings drawn in, on top of the size
const HIT_SHOWN := 600 # ms the kite's owner sees that it was hit

var _lead := Vector3.ZERO # of the drawn kite before the server's
var player: Node

var _body := Body.new()
var _line_tie := Marker3D.new() # where the line leaves them
var _crew_light: StandardMaterial3D
var _color := Color.WHITE
var _since := 0.0
var _slot := -1
var _phase := 0
var _clock := 0.0

var _world := Node3D.new() # everything that does not move with her body
var _kite := Node3D.new()
var _cloth := Node3D.new()
var _sail: Node3D
var _tail := Node3D.new()
var _rag: Node3D # shot down
var _kite_tie := Marker3D.new()
var _line := MeshInstance3D.new()
var _line_mesh := ImmediateMesh.new()
var _line_paint: StandardMaterial3D
var _peg := Node3D.new()
var _stake: Node3D
var _peg_top := Marker3D.new()
var _peg_stood := false
var _peg_bars := Node3D.new()
var _peg_fill: MeshInstance3D
var _kite_bars := Node3D.new()
var _kite_fill: MeshInstance3D
var _show := Show.new() # the ground it heals and the air round it
var _casting := -1.0 # tick the wind-up was first seen, -1 none
var _cast_part := 0.0 # how far through it
var _size := SIZE_FULL
var _furl := 0.0 # 0 open, 1 folded
var _away := Vector3.FORWARD # from this screen's eyes to the kite, along the floor
var _seen_health := 0
var _seen_full := 0 # so that Full cloth running out does not read as a hit
var _hit_until := 0


func _ready() -> void:
	var own: bool = player.is_local
	_crew_light = Parts.light(_color)
	_body.player = player
	add_child(_body)
	_line_tie.name = "LineTie"
	add_child(_line_tie)
	_line_tie.position = Vector3(0.55, 0.8, -0.35) # through her own eyes: low at the right, out of the way of aiming

	player.add_child(_world)
	_world.top_level = true
	_world.global_transform = Transform3D.IDENTITY
	for pair: Array in [[_kite, "Kite"], [_line, "Line"], [_peg, "Peg"], [_kite_bars, "KiteBar"], [_peg_bars, "PegBar"]]:
		(pair[0] as Node3D).name = pair[1]
		_world.add_child(pair[0])
	_cloth.name = "Cloth"
	_kite.add_child(_cloth)
	_sail = _thing(_cloth, "res://art/morra_kite.glb", "Sail")
	_sail.rotation.x = -PI / 2 # modelled upright: here its top is the nose and its frame looks down at her
	_tail.name = "Tail"
	_cloth.add_child(_tail)
	_build_tail()
	_rag = _thing(_kite, "res://art/morra_kite.glb", "Rag")
	_rag.transform = Transform3D(Basis.from_euler(Vector3(-1.35, 0.5, 0.12)) * Basis.from_scale(Vector3(0.62, 0.8, 0.9)), Vector3(0, 0.12, 0))
	_kite_tie.name = "KiteTie"
	_kite.add_child(_kite_tie)
	_stake = _thing(_peg, "res://art/morra_peg.glb", "Stake")
	_stake.transform = Transform3D(Basis.from_euler(Vector3(0.05, 0.4, -0.04)) * Basis.from_scale(Vector3.ONE * 1.12), Vector3(0, -0.1, 0))
	Parts.torus(_peg, 0.34, 0.03, Vector3(0, 0.04, 0), _crew_light)
	_peg_top.name = "PegTop"
	_peg.add_child(_peg_top)
	_peg_top.position = Vector3(0.03, 0.74, 0.03)
	_line_paint = Parts.light(CLOTH)
	_line_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_line.mesh = _line_mesh
	_peg_fill = _bar(_peg_bars, 0.62)
	_kite_fill = _bar(_kite_bars, 1.2)
	_no_shadows(_world)
	for n: Node3D in [_kite, _line, _peg, _kite_bars, _peg_bars]:
		n.hide()


func _thing(on: Node3D, path: String, called: String) -> Node3D:
	var node := Figure.thing("morra", path, Desiri.FRIEND, false, player)
	node.name = called
	on.add_child(node)
	return node


## Streamers in the crew's colour from both tips and the tail, so it reads from far off whose kite it is.
func _build_tail() -> void:
	for x: float in [-1.0, 1.0]:
		var from := Vector3(1.40 * x, -0.32, -0.55)
		for i in 5:
			var at := from + Vector3(0.05 * x + 0.05 * sin(i * 1.9), -0.05, 0.26)
			_stick(_tail, from, at, 0.055 - 0.007 * i, _crew_light)
			from = at


static func _stick(on: Node3D, a: Vector3, b: Vector3, thick: float, paint: Material) -> MeshInstance3D:
	var m := Parts.box(on, Vector3(thick, thick, a.distance_to(b)), (a + b) / 2.0, paint)
	m.basis = Basis.looking_at(b - a, Vector3.UP)
	return m


static func _no_shadows(node: Node) -> void:
	for child in node.get_children():
		if child is GeometryInstance3D:
			child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_no_shadows(child)


## A health bar: a dark back and a fill that shrinks from the right.
func _bar(on: Node3D, wide: float) -> MeshInstance3D:
	Parts.box(on, Vector3(wide + 0.06, 0.13, 0.02), Vector3.ZERO, Parts.light(Look.INK))
	return Parts.box(on, Vector3(wide, 0.09, 0.04), Vector3.ZERO, _crew_light)


## `share` of the bar left, turned to the eyes.
func _set_bar(bar: Node3D, fill: MeshInstance3D, at: Vector3, share: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	bar.global_transform = Transform3D(Basis(Vector3.UP, camera.global_rotation.y), at)
	share = clampf(share, 0.001, 1.0)
	fill.scale.x = share
	fill.position = Vector3(-(fill.mesh as BoxMesh).size.x * (1.0 - share) / 2.0, 0, 0.01)
	bar.visible = true


func _exit_tree() -> void:
	_show.drop()
	if is_queued_for_deletion():
		_world.queue_free()


func set_crew(color: Color) -> void:
	_color = color
	if not is_node_ready():
		await ready
	_crew_light.albedo_color = color
	_show.side = color
	var rim := Desiri.rim(player.friendly)
	_body.set_rim(rim)
	for part: Node3D in [_sail, _rag, _stake]:
		Figure.rim_thing("morra", part, rim)


func show_act(act: int, now: float) -> void:
	if not is_node_ready():
		return
	var slot := (act & Kit.ACT_SLOT) - 1
	var phase := (act & Kit.ACT_PHASE) >> 3
	if slot == Kit.ULTIMATE and phase == Ability.Phase.WINDUP:
		if _casting < 0.0:
			_casting = now
		_cast_part = clampf((now - _casting) / 90.0, 0.0, 1.0)
	else:
		_casting = -1.0
	if slot != _slot or phase != _phase:
		_slot = slot
		_phase = phase
		_since = now
		if slot == Kit.TWO and phase in [Ability.Phase.WINDUP, Ability.Phase.ACTIVE]:
			Vfx.play("ride" if phase == Ability.Phase.WINDUP else "ride_go", player.view.global_position, {"side": _color, "own": player.is_local})
	var dt := clampf((now - _clock) / 60.0, 0.0, 0.1)
	_clock = now
	var t := Kite.kite(Session.things, player.slot, int(_seen_at()))
	var full := t != null and not (Kite.is_staked(t) and not Kite.is_reeling(t))
	_body.charge = clampf(Kite.count(t) / float(Kite.CHARGE_TICKS), 0.0, 1.0) if full else 0.0
	_body.show_act(slot, phase, (now - _since) / 60.0, dt)
	if slot == Kit.TWO and phase == Ability.Phase.ACTIVE:
		_show.ride(player.view.global_position, now - _since < 40.0, player.is_local, dt)


## The tick this screen draws what the server moves.
func _seen_at() -> float:
	if Session.client:
		return Session.client.view_tick
	return NetworkTime.tick - 1.0 + Engine.get_physics_interpolation_fraction()


func _process(dt: float) -> void:
	var at := _seen_at()
	var t := Kite.kite(Session.things, player.slot, int(at))
	for n: Node3D in [_kite, _line, _peg, _kite_bars, _peg_bars]:
		n.visible = false
	if t == null or t.track == null or not t.track.sample(at) or at < t.lands - Things.NOTICE:
		_show.drop()
		return
	var where: Vector3 = t.track.pos
	# her own machine is ahead of the server: there the kite that carries her is where she is
	if player.is_local and Ride.glides(player):
		_lead = _lead.lerp(player.view.global_position + Vector3(0, Ride.BELOW + player.hero.body_height, 0) - where, 1.0 - exp(-12.0 * dt))
	else:
		_lead *= exp(-6.0 * dt)
	where += _lead
	var how: int = t.track.act & 7
	var ult: bool = t.track.act & 8 != 0
	_draw_kite(t, where, how, ult, at, dt)
	var peg := _draw_peg(at)
	_body.staked = peg
	var below := Vector3(where.x, Above.floor_below(where.x, where.z, where.y - 1.7), where.z)
	var radius := 0.0
	if how == Kite.FULL:
		radius = Kite.ULT_CIRCLE if ult else Kite.CIRCLE
	elif how == Kite.SMALL:
		radius = Kite.SMALL_CIRCLE
	_show.kite(where, below, {"mode": how, "ult": ult, "radius": radius, "health": t.health, "own": player.is_local, "DOWN": Kite.DOWN, "FOLDED": Kite.FOLDED}, dt)
	_show.call_cloth(_cast_part if _casting >= 0.0 else -1.0, where, below, Kite.ULT_CIRCLE)
	if how == Kite.DOWN:
		return
	var tied := _peg_top.global_position if peg else (_body.line_end(_line_tie.global_position) if player.is_local else _body.spool())
	_draw_line(tied, _kite_tie.global_position)
	_show.line(tied, _kite_tie.global_position, 0.0 if peg else _body.charge, dt)
	var full: int = Kite.ULT_HEALTH if ult else Kite.whole(player)
	if t.health < full: # shown once it has been shot at, so both crews know how near it is to falling
		_set_bar(_kite_bars, _kite_fill, where + Vector3(0, 0.5 + 0.85 * _size, 0), float(t.health) / full)


func _draw_kite(t: Things.Thing, where: Vector3, how: int, ult: bool, at: float, dt: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera: # its face is turned to whoever looks, so it is a kite shape from every side
		var away := where - camera.global_position
		away.y = 0
		if away.length() > 1.5: # right under it, it keeps the way it was turned
			var turn := lerp_angle(atan2(_away.x, _away.z), atan2(away.x, away.z), minf(1.0, dt * 6.0))
			_away = Vector3(sin(turn), 0, cos(turn))
	var want := SIZE_FULL
	match how:
		Kite.SMALL:
			want = SIZE_SMALL
		Kite.UNFURL:
			want = lerpf(SIZE_UNFURL, SIZE_FULL, clampf((at - t.born) / Kite.UNFURL_TICKS, 0.0, 1.0))
		Kite.FULL:
			want = SIZE_ULT if ult else SIZE_FULL
	_size = lerpf(_size, want, minf(1.0, dt * 8.0))
	_furl = move_toward(_furl, 1.0 if how == Kite.FOLDED else 0.0, dt * 4.0)
	var down := how == Kite.DOWN
	var sway := sin(at * 0.05 + player.slot) * 0.07
	_kite.visible = true
	_kite.global_position = where
	_kite.basis = Basis.looking_at(_away, Vector3.UP)
	if not down: # nose up, tail hanging; folded too, or it would be a sliver seen from the ground
		_kite.basis = _kite.basis * Basis.from_euler(Vector3(TILT + sway, 0, sway * 1.4))
	_cloth.visible = not down
	_cloth.scale = Vector3.ONE.lerp(FURLED, _furl) * maxf(0.1, _size)
	_rag.visible = down
	_tail.visible = not (player.is_local and t.extra & 64) # riding, it would hang in their eyes


## A flat strip turned to the eyes, as wide on screen along all of it: never a pole up close and never
## thinned to nothing far off.
func _draw_line(from: Vector3, to: Vector3) -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera or from.distance_to(to) < 0.3:
		return
	var eye := camera.global_position
	_line_mesh.clear_surfaces()
	_line_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _line_paint)
	for i in 25:
		var p := from.lerp(to, i / 24.0)
		var side := (to - from).cross(eye - p).normalized() * clampf(p.distance_to(eye) * 0.0016, 0.002, 0.08)
		_line_mesh.surface_add_vertex(p - side)
		_line_mesh.surface_add_vertex(p + side)
	_line_mesh.surface_end()
	var tail := _body.line_tail()
	if tail > 0.0: # and the end of it out of her fist, in the wind
		var across := camera.global_basis.x
		_line_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _line_paint)
		for i in 9:
			var k := i / 8.0
			var p := from + Vector3(0, -tail * k, 0) + across * (0.030 * sin(_clock * 0.09 - k * 3.0) + 0.012) * k
			_line_mesh.surface_add_vertex(p - across * 0.0016)
			_line_mesh.surface_add_vertex(p + across * 0.0016)
		_line_mesh.surface_end()
	_line.visible = true


## True if the peg stands: the line is tied to it then.
func _draw_peg(at: float) -> bool:
	var peg := Session.things.of(player.slot, Kit.ONE, int(at))
	if not peg or at < peg.lands or peg.extra & 2 or peg.health <= 0:
		if peg and peg.health <= 0 and _peg_stood:
			Vfx.play("peg_break", _peg.global_position, {"side": _color})
		_peg_stood = false
		return false
	# on the cart it is drawn where the cart is, which is in this machine's own time
	var where: Vector3 = peg.ability.place(peg, (Session.local._tick if Session.local else int(at)) - 1.0 + Engine.get_physics_interpolation_fraction())
	_peg.global_position = where
	_peg.visible = true
	if not _peg_stood and at < peg.lands + 30:
		Vfx.play("stake", where, {"side": _color, "top": _kite_tie.global_position, "own": player.is_local})
	_peg_stood = true
	if peg.health < peg.ability.HEALTH:
		_set_bar(_peg_bars, _peg_fill, where + Vector3(0, 1.15, 0), float(peg.health) / peg.ability.HEALTH)
	return true


## What only Morra needs on screen: their kite's state and what a bolt does now. Drawn by the ability HUD.
func hud(on: Control) -> void:
	var by: Vector2 = Vector2.ONE * on.settings.hud_size
	if Ride.glides(player): # how to get down again
		var key := Binds.label("jump")
		var wide := maxf(30.0, Look.width(key, 20, "black") + 12.0)
		var mid := Vector2(0, 108)
		on.draw_set_transform(on.size / 2.0, 0.0, by)
		var whole := wide + 10.0 + Look.width("LET GO", 20)
		Worn.key(on, mid - Vector2(whole / 2, 0), key, 30.0)
		Look.text(on, mid + Vector2(whole / 2 - Look.width("LET GO", 20) / 2, 22), "LET GO", 20, Look.WHITE)
		on.draw_set_transform(Vector2.ZERO)
	var t := Kite.kite(Session.things, player.slot, player._tick)
	if not t:
		return
	on.draw_set_transform(Vector2(on.size.x / 2, on.size.y), 0.0, by)
	var at := Vector2(0, -150)
	var how := Kite.mode(t)
	var word := "KITE"
	var color := Look.WHITE
	match how:
		Kite.DOWN:
			word = "DOWN  %d" % ceili(Kite.count(t) / 60.0)
			color = Look.pale(Look.foe)
		Kite.FOLDED:
			word = "FOLDED"
			color = Look.DIM
		Kite.SMALL:
			word = "LOW ROOF"
			color = Look.DIM
	var full: int = Kite.ULT_HEALTH if Kite.is_ult(t) else Kite.whole(player)
	if how != Kite.DOWN and full == _seen_full and t.health < _seen_health: # shot at, maybe nowhere in view
		_hit_until = Time.get_ticks_msec() + HIT_SHOWN
	_seen_health = t.health
	_seen_full = full
	if how != Kite.DOWN and Time.get_ticks_msec() < _hit_until:
		word = "KITE HIT"
		color = Look.pale(Look.foe)
	Look.text(on, at, word, 18, color)
	if how == Kite.DOWN:
		on.draw_set_transform(Vector2.ZERO)
		return
	on.draw_rect(Rect2(at.x - 62, at.y + 8, 124, 10), Look.PANEL)
	on.draw_rect(Rect2(at.x - 60, at.y + 10, 120.0 * clampf(float(t.health) / full, 0, 1), 6), Look.BLUE)
	var charge := 0 if Kite.is_staked(t) and not Kite.is_reeling(t) else Kite.count(t)
	on.draw_rect(Rect2(at.x - 62, at.y + 20, 124, 7), Look.PANEL)
	on.draw_rect(Rect2(at.x - 60, at.y + 22, 120.0 * clampf(charge / float(Kite.CHARGE_TICKS), 0, 1), 3), SKY)
	Look.text(on, Vector2(at.x + 90, at.y + 24), str(Bolt.damage_at(charge)), 18, SKY)
	on.draw_set_transform(Vector2.ZERO)
