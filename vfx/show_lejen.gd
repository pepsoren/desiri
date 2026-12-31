extends Node3D
## What lasts of Lejen, for everybody on this screen: The walk (a dark that clings to him and trails behind, two pale lines from his eyes, dust at his feet, every step felt;
## for himself the brim of his hat along the top of the picture), All hands (three glints as the guns come out, and
## over his head one stroke for each click left) and the gun a kill has filled. Reads only what this screen knows
## (abilities/lejen_state.gd) and plays the moments of vfx/book_lejen.gd. Made by vfx/people.gd.

const State := preload("res://abilities/lejen_state.gd")
const Walk := preload("res://abilities/lejen_walk.gd")
const Hands := preload("res://abilities/lejen_hands.gd")
const Act := preload("res://abilities/kit.gd")
const Phase := preload("res://abilities/ability.gd").Phase
const Vfx := preload("res://vfx/vfx.gd")
const Kit := preload("res://vfx/kit.gd")
const Ink := preload("res://vfx/ink.gd")
const Stage := preload("res://vfx/stage.gd")
const Body := preload("res://heroes/lejen_body.gd")
const Player := preload("res://player/player.gd")

const STEP := 1.15 # metres from one tread to the next
const GLINTS: Array[float] = [0.06, 0.25, 0.44] # seconds into the draw
const FULL := 0.42 # seconds the filled drum is shown
const GAP := 0.115 # metres between two strokes of the count
const GAZE := 0.46 # seconds what his eyes leave behind stays; before himself less, it comes towards his view
const GAZE_OWN := 0.21
const GAZE_PARTS := 12
const DARK := Color("1b1713") # round the count
const NO_NEWS := 8 # ticks before the end of a reload at which a filled gun says nothing new

var _of := {} # slot -> One
var _brim := Brim.new()


class One:
	var by: Player
	var walks := false
	var there := 0.0 # of the dark on him
	var foot := Vector3.INF
	var last := Vector3.ZERO
	var side := 1.0 # which foot
	var way := Vector3.FORWARD
	var dust := 0.0
	var trail := Vector3.INF # where the last piece of the dark he drags ended
	var gaze := [[], []] # for each eye where it was: [where, when, the way out from his head]
	var shade: ShaderMaterial
	var paint: ShaderMaterial
	var body: Node3D
	var on_him := [] # the meshes that wear it
	var drawn := -1.0 # seconds into drawing the guns, below 0: he does not
	var glints := 0
	var hands := false
	var left := 0
	var shine := 0.0
	var ammo := 6
	var load_left := 0 # ticks a reload still had, 0: none
	var alive := true
	var full := 0.0


func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 0 # under the interface
	add_child(layer)
	layer.add_child(_brim)


func _process(dt: float) -> void:
	if Stage.off or not is_instance_valid(Vfx.stage):
		return
	for slot: int in _of.keys():
		var o: One = _of[slot]
		if not is_instance_valid(o.by) or Session.by_slot(slot) != o.by or o.by.hero.key != "lejen":
			_undress(o)
			_of.erase(slot)
	var lowered := false
	for p: Player in Session.players.values():
		if p.hero.key != "lejen" or not p.is_node_ready():
			continue
		if not _of.has(p.slot):
			var o := One.new()
			o.by = p
			o.last = p.view.global_position
			o.ammo = p.ammo
			_of[p.slot] = o
		_one(_of[p.slot], dt)
		lowered = lowered or p.is_local and not p.outside and _of[p.slot].walks
	_brim.follow(lowered, dt)


func _one(o: One, dt: float) -> void:
	var p := o.by
	var alive: bool = p.alive if p.is_local else p.track.alive
	var seen: bool = alive and p.view.visible
	var bits := State.bits_of(p) if seen else 0
	var own := p.is_local and not p.outside
	var more := {"side": Ink.of(p), "own": own}
	var sets_out: bool = bits & State.WALKS and not o.walks # which fills the gun too
	_walk(o, bits & State.WALKS != 0, alive, own, more, dt)
	_hands(o, bits, seen, own, more, dt)
	if p.is_local:
		_filled(o, own, alive and not sets_out and not bits & State.HANDS, dt)
	o.alive = alive


# ---- the walk

func _walk(o: One, walks: bool, alive: bool, own: bool, more: Dictionary, dt: float) -> void:
	var p := o.by
	var at := p.view.global_position
	if walks and not o.walks:
		Vfx.play("lejen_walk", Vfx.stage.floor_at(at), more)
		o.foot = at
		o.way = -p.view.global_basis.z
	elif o.walks and not walks and alive:
		Vfx.play("lejen_walk_end", Vfx.stage.floor_at(at), more)
	o.walks = walks
	var moved := (at - o.last) * Vector3(1, 0, 1)
	o.last = at
	if walks:
		if moved.length() > 0.002 and moved.length() < 1.5:
			o.way = o.way.slerp(moved.normalized(), minf(1.0, dt * 12.0)).normalized() if o.way.dot(moved.normalized()) > -0.95 else moved.normalized()
		if ((at - o.foot) * Vector3(1, 0, 1)).length() > STEP:
			o.foot = at
			o.side = -o.side
			Vfx.play("lejen_tread", Vfx.stage.floor_at(at + o.way.cross(Vector3.UP) * 0.14 * o.side), more.merged({"way": o.way}))
			if own:
				_brim.nod()
		o.dust -= dt
		if o.dust <= 0.0 and not p.is_local: # from behind himself it would hang before his eyes
			o.dust = 0.07
			Vfx.play("lejen_dust", at, {"way": o.way if moved.length() > 0.002 else Vector3.ZERO})
		if o.trail == Vector3.INF:
			o.trail = at
		if at.distance_to(o.trail) > 0.22 and not own:
			Vfx.play("lejen_shade", at, {"way": o.way, "from": o.trail, "own": p.is_local})
			o.trail = at
	else:
		o.trail = Vector3.INF
	o.there = move_toward(o.there, 1.0 if walks else 0.0, dt * (6.0 if walks else 3.0))
	if o.there <= 0.0 or own:
		_undress(o)
	else:
		_dress(o, at)
		_eyes(o)


## The dark lies over his whole figure, unless a blow or what Koshen hears lies there just now.
func _dress(o: One, at: Vector3) -> void:
	if not is_instance_valid(o.body) or not o.body.is_inside_tree():
		_undress(o)
		if not o.by.look_node() or o.by.is_local and not o.by.look_node().has_method("whole"):
			return
		o.body = o.by.look_node().whole() if o.by.is_local else get_parent().figure(o.by)
		if not o.body:
			return
		o.on_him = o.body.find_children("*", "MeshInstance3D", true, false)
	if not o.paint:
		o.paint = Vfx.stage.material("lejen_edge")
		o.paint.set_shader_parameter("tint", Ink.LEJEN_SHADE)
		o.paint.set_shader_parameter("dusty", 0.26 if o.by.is_local else 0.40)
		o.paint.set_shader_parameter("dirt", Ink.LEJEN_DUST)
		o.shade = Vfx.stage.material("lejen_shade")
		o.shade.set_shader_parameter("tint", Ink.LEJEN_SHADE)
		o.paint.next_pass = o.shade
	o.paint.set_shader_parameter("there", o.there)
	o.paint.set_shader_parameter("foot", at.y)
	if not o.paint.next_pass: # what Koshen hears has lain there in its place
		o.paint.next_pass = o.shade
	o.shade.set_shader_parameter("there", o.there)
	o.shade.set_shader_parameter("at", at)
	o.shade.set_shader_parameter("wide", clampf(at.distance_to(Vfx.stage.eye()) / 7.0, 1.0, 2.6))
	o.paint.set_shader_parameter("wide", clampf(at.distance_to(Vfx.stage.eye()) / 14.0, 0.0, 1.4))
	for m: Variant in o.on_him:
		if is_instance_valid(m) and not m.material_overlay:
			m.material_overlay = o.paint


## Two pale lines his eyes leave behind: along his temples, then free, wandering and thinner. When he stands they still
## run back from him a little.
func _eyes(o: One) -> void:
	var stage: Stage = Vfx.stage
	if not is_instance_valid(o.body) or not o.body.is_node_ready() or not o.body.is_visible_in_tree():
		o.gaze = [[], []]
		return
	var now := stage.clock
	var stays := GAZE_OWN if o.by.is_local else GAZE
	var e := Body.eyes_of(o.body)
	var ahead: Vector3 = (e[2] * Vector3(1, 0, 1)).normalized()
	var right := ahead.cross(Vector3.UP)
	var own := o.by.is_local
	var far := stage.far_big(e[0])
	var wide := (0.030 if own else 0.062 * far) * o.there
	for i in 2:
		var was: Array = o.gaze[i]
		if was and (was[-1][0] as Vector3).distance_to(e[i]) > 1.5: # put somewhere else
			was.clear()
		was.append([e[i], now, right * (1.0 - 2.0 * i)])
		while now - was[0][1] > stays:
			was.pop_front()
		var from: Vector3 = e[i]
		var k := 0
		for j in range(1, GAZE_PARTS + 1): # even pieces, whatever the frame rate
			var f := j / float(GAZE_PARTS)
			var t := now - f * stays * o.there
			k = was.size() - 1
			while k > 0 and was[k][1] > t:
				k -= 1
			var a: Array = was[k]
			var b: Array = was[mini(k + 1, was.size() - 1)]
			var on := clampf((t - a[1]) / maxf(0.0001, b[1] - a[1]), 0.0, 1.0)
			var age := now - t
			var to: Vector3 = (a[0] as Vector3).lerp(b[0], on) - ahead * 1.1 * age
			# round his temple, for others well out from it: from the front they pass under the brim and are seen on both sides
			to += (a[2] as Vector3) * ((0.10 if own else 0.20) * smoothstep(0.0, 0.07, age) + (0.10 if own else 0.24) * f)
			to.y += 0.03 * f if own else 0.10 * f - 0.045 * smoothstep(0.0, 0.05, age)
			to += (right * sin(now * 6.0 - f * 3.6 + i * 2.0) + Vector3.UP * cos(now * 5.0 - f * 4.2 + i * 1.7)) * 0.05 * f
			var w := Vector2(_thick((j - 1) / float(GAZE_PARTS)), _thick(f)) * wide
			var back := (from - stage.eye()).normalized() * 0.03
			stage.cord(from + back, to + back, w * 1.7 + Vector2.ONE * 0.2 * wide, Ink.LEJEN_SHADE, 0.0)
			stage.cord(from, to, w, Ink.LEJEN_EYE, 0.9)
			from = to
		if (stage.eye() - e[i]).dot(e[2]) > 0.0: # and the eye itself, for whoever he looks at
			var spot: Vector3 = e[i] + e[2] * 0.05 - Vector3(0, 0.020, 0)
			var out := (right * (1.0 - 2.0 * i) + Vector3(0, 0.12, 0)) * 0.034 * far * o.there
			stage.cord(spot - out, spot + out * 0.3, Vector2(0.006, 0.030) * far * o.there, Ink.LEJEN_EYE, 1.0)
			stage.cord(spot + out * 0.3, spot + out * 1.6, Vector2(0.030, 0.012) * far * o.there, Ink.LEJEN_EYE, 1.0)


## A lick of cold fire: thin at the eye, full just behind it, drawn out to nothing.
static func _thick(f: float) -> float:
	return lerpf(0.45, 1.0, smoothstep(0.0, 0.18, f)) * (1.0 - f) ** 0.8


func _undress(o: One) -> void:
	for m: Variant in o.on_him:
		if is_instance_valid(m) and m.material_overlay and m.material_overlay == o.paint:
			m.material_overlay = null
	o.on_him = []
	o.body = null
	o.gaze = [[], []]


# ---- all hands

func _hands(o: One, bits: int, seen: bool, own: bool, more: Dictionary, dt: float) -> void:
	var p := o.by
	var act: int = p.kit.act() if p.is_local else p.track.act
	var draws: bool = seen and (act & Act.ACT_SLOT) - 1 == Act.ULTIMATE and (act & Act.ACT_PHASE) >> 3 == Phase.WINDUP
	if draws or bits & State.HANDS and o.drawn >= 0.0:
		o.drawn = maxf(o.drawn, 0.0) + dt
		while o.glints < GLINTS.size() and o.drawn >= GLINTS[o.glints]:
			Vfx.play("lejen_draw", _guns(p, own)[o.glints], more)
			o.glints += 1
	if not draws and o.glints >= GLINTS.size() or not draws and not bits & State.HANDS:
		o.drawn = -1.0
		o.glints = 0
	var has: bool = bits & State.HANDS != 0
	if o.hands and not has and seen:
		var from := _guns(p, own)
		Vfx.play("lejen_hands_end", from[1], more.merged({"from": from}))
	var left := State.left_shown(bits) if has else 0
	if has and not p.is_local: # he has the number on his screen, also when he sees himself
		_count(o, left, more.side)
		o.shine -= dt
		if o.shine <= 0.0:
			o.shine = 0.28
			Vfx.play("lejen_glint", _guns(p, own)[randi() % 3], more)
	o.hands = has
	o.left = left


func _guns(p: Player, own: bool) -> Array[Vector3]:
	return Vfx.stage.muzzles(p, Vfx.stage.muzzle(p, p.head.global_position, p.head.global_position - p.head.global_basis.z), 3, own)


## One upright stroke for each click he still has, over his hat, as somebody keeps count on a wall.
func _count(o: One, left: int, side: Color) -> void:
	var stage: Stage = Vfx.stage
	var c := get_viewport().get_camera_3d()
	if not c:
		return
	var at := o.by.view.global_position + Vector3(0, o.by.hero.body_height, 0)
	var size := clampf(at.distance_to(stage.eye()) / 8.0, 1.0, 3.2)
	at.y += 0.42 + 0.14 * size
	var right := c.global_basis.x
	var near := (stage.eye() - at).normalized()
	if o.hands and left < o.left:
		for i in range(left, o.left):
			Vfx.play("lejen_click", at + right * GAP * size * (i - (Hands.CLICKS - 1) / 2.0), {"size": size})
	for i in left:
		var spot := at + right * GAP * size * (i - (Hands.CLICKS - 1) / 2.0)
		var up := (Vector3(0, 1, 0) + right * (0.10 * sin(i * 2.4 + 0.6))) * size * (0.19 + 0.02 * sin(i * 4.1)) # drawn by hand
		stage.cord(spot - up * 1.18, spot + up * 1.18, Vector2(0.074, 0.074) * size, DARK, 0.0)
		stage.cord(spot - up * 1.05 + near * 0.04, spot + up * 1.05 + near * 0.04, Vector2(0.054, 0.050) * size, side, 0.0)
		stage.cord(spot - up + near * 0.08, spot + up + near * 0.08, Vector2(0.036, 0.030) * size, Ink.LEJEN, 0.4)


# ---- a kill has filled the gun: for himself alone

func _filled(o: One, own: bool, may: bool, dt: float) -> void:
	var p := o.by
	var mag: int = p.hero.gun.mag
	var by_itself: bool = o.load_left > 0 and o.load_left <= NO_NEWS or not o.alive
	if own and may and p.ammo == mag and o.ammo < mag and not by_itself:
		o.full = FULL
		Vfx.play("lejen_full", p.view.global_position, {"own": true})
	o.ammo = p.ammo
	o.load_left = maxi(0, p.reload_end - p._tick) if p.reload_end >= 0 else 0
	if o.full <= 0.0:
		return
	o.full -= dt
	var f := 1.0 - o.full / FULL
	var stage: Stage = Vfx.stage
	var c := p.camera.global_basis
	var drum: Vector3 = stage.muzzle(p, p.head.global_position, p.head.global_position - c.z) + c.z * 0.22 + c.y * 0.075
	for i in mag: # six go home, one after the other
		var in_ := clampf(f * 3.2 - i * 0.22, 0.0, 1.0)
		if in_ <= 0.0:
			continue
		var a := i * TAU / mag + 0.5
		var spot := drum + (c.x * cos(a) + c.y * sin(a)) * lerpf(0.085, 0.026, 1.0 - (1.0 - in_) ** 3)
		stage.still(Kit.CHIP, spot, 0.022, Ink.LEJEN, 0.9 if f < 0.7 else 0.2, i / float(mag), clampf((f - 0.75) * 3.0, 0.0, 0.9))


# ---- the brim of his own hat

## In The walk he lowers his head: a frayed edge of straw comes down along the top of the picture, a finger wide in the
## middle and a little more in the corners. It is under everything the interface writes there.
class Brim extends Control:
	const HIGH := 1080.0 # what the sizes below are measured in
	const MIDDLE := 7.0
	const CORNER := 46.0

	var _down := 0.0
	var _nod := 0.0

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		set_anchors_preset(PRESET_FULL_RECT)
		hide()

	func nod() -> void:
		_nod = 1.0

	func follow(lowered: bool, dt: float) -> void:
		_down = move_toward(_down, 1.0 if lowered else 0.0, dt / (0.22 if lowered else 0.30))
		_nod = move_toward(_nod, 0.0, dt * 4.0)
		visible = _down > 0.0
		if visible:
			position.y = (-(1.0 - _down) ** 2 * (CORNER + 26.0) + 4.0 * sin(_nod * PI)) * size.y / HIGH - 4.0

	func _low(u: float) -> float:
		return MIDDLE + (CORNER - MIDDLE) * absf(u) ** 2.6

	func _draw() -> void:
		var scale_ := size.y / HIGH
		var random := RandomNumberGenerator.new()
		random.seed = 6
		var under := PackedVector2Array([Vector2(0, -30)])
		var band := PackedVector2Array([Vector2(0, -30)])
		const PARTS := 60
		for i in PARTS + 1:
			var u := i / float(PARTS) * 2.0 - 1.0
			under.append(Vector2((u + 1.0) * 0.5 * size.x, (_low(u) + 4.0) * scale_))
			band.append(Vector2((u + 1.0) * 0.5 * size.x, _low(u) * 0.55 * scale_))
		under.append(Vector2(size.x, -30))
		band.append(Vector2(size.x, -30))
		var many := roundi(size.x / (9.0 * scale_))
		for i in many: # straws that have come loose
			var u := (i + random.randf()) / many * 2.0 - 1.0
			var long := random.randf_range(3.0, 9.0) + 9.0 * absf(u) * random.randf()
			var from := Vector2((u + 1.0) * 0.5 * size.x, _low(u) * scale_)
			var to := from + Vector2(random.randf_range(-3.0, 3.0) + u * 7.0, long + 3.0) * scale_
			var across := Vector2(random.randf_range(2.0, 3.6) * scale_, 0)
			draw_colored_polygon(PackedVector2Array([from - across, from + across, to]), Color(Ink.LEJEN.darkened(0.12 if i % 3 else 0.42)))
		draw_colored_polygon(under, Ink.LEJEN.darkened(0.30))
		draw_colored_polygon(band, Color("4d442f"))
