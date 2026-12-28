extends Control
## The tutorial's part of the screen: one line with the real keys, a mark over where to go or whom to hit, a
## tick when a step is done, and at the end the two ways on. main/tutorial.gd says what; nothing here decides.

const Look := preload("res://ui/look.gd")
const Binds := preload("res://player/binds.gd")
const WallButton := preload("res://ui/wall_button.gd")
const Tutorial := preload("res://main/tutorial.gd")
const Player := preload("res://player/player.gd")

const SIZE := 40
const CHIP := 48.0
const RAISE := 250.0 ## The line's middle, up from the bottom: between the health and the abilities.

signal play_pressed
signal practice_pressed

var game: Node
var covered := false ## The pause menu or the page of abilities is up.
var shopping := false ## The shop is: the line goes to the free middle of its top bar.
var play_button: WallButton
var practice_button: WallButton

var _end := Control.new()
var _ring: MeshInstance3D
var _said := "" # the line on screen, to bring a new one in
var _new := 0.0 # seconds it has been there
var _time := 0.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_end.theme = Look.theme()
	_end.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_end.mouse_filter = MOUSE_FILTER_IGNORE
	_end.draw.connect(_draw_end)
	add_child(_end)
	play_button = WallButton.new("play", 64, "amber")
	play_button.size = Vector2(380, 130)
	play_button.pressed.connect(func() -> void: play_pressed.emit())
	_end.add_child(play_button)
	practice_button = WallButton.new("practice", 56, "word")
	practice_button.size = Vector2(380, 76)
	practice_button.pressed.connect(func() -> void: practice_pressed.emit())
	_end.add_child(practice_button)
	_end.hide()


func tutorial() -> Tutorial:
	return game.practice as Tutorial if game else null


## Whether the last screen is up: the mouse is the player's.
func ended() -> bool:
	var t := tutorial()
	return t != null and t.step_name() == "end"


func _process(dt: float) -> void:
	_time += dt
	_new += dt
	var t := tutorial()
	var say := t.words() if t else ""
	if shopping and t:
		say = "Pick one to buy it" if Binds.on_pad else "Click one to buy it"
	if say != _said:
		_said = say
		_new = 0.0
	_end.visible = ended()
	if _end.visible:
		var mid := (size / 2).floor()
		play_button.position = mid + Vector2(-190, -20)
		practice_button.position = mid + Vector2(-150, 140)
		_end.queue_redraw()
	_place_ring(t)
	queue_redraw()


## The words and keys of a line: ["text", false] or ["KEY", true].
static func parts(line: String, hero := Tutorial.HERO) -> Array:
	var out := []
	if Binds.on_pad: # one stick walks, the other looks, and nothing is clicked
		line = line.replace("{move_forward} {move_left} {move_back} {move_right}", "{walk}") \
				.replace("with the mouse", "with the right stick").replace("click one", "pick one")
	for piece: String in line.replace("{", "|{").replace("}", "}|").split("|", false):
		if piece == "{walk}":
			out.append(["L STICK", true])
		elif piece.begins_with("{"):
			var key := Binds.label(piece.substr(1, piece.length() - 2), hero)
			out.append([key if key else "?", true])
		elif piece.strip_edges():
			out.append([piece.strip_edges(), false])
	return out


func _draw() -> void:
	var t := tutorial()
	var me: Player = Session.local
	if not t or not me or covered or t.step_name() == "end":
		return
	if not shopping:
		_draw_goals(t, me)
	_draw_line(t)


func _draw_line(t: Tutorial) -> void:
	var line := parts(_said)
	if line.is_empty():
		return
	var widths := []
	var gaps := [] # before each
	var wide := 0.0
	for i in line.size():
		var w: float = maxf(CHIP, Look.width(line[i][0], 28, "black") + 22) if line[i][1] else Look.width(line[i][0], SIZE)
		widths.append(w)
		gaps.append(0.0 if i == 0 else 10.0 if line[i][1] and line[i - 1][1] else 3.0 if str(line[i][0]).left(1) in [",", ":"] else 16.0)
		wide += w + gaps[i]
	var shown := clampf(_new / 0.18, 0.0, 1.0)
	var mid := 64.0 if shopping else size.y - RAISE
	var box := Rect2(Vector2((size.x - wide) / 2.0 - 30, mid - 40 + (1.0 - shown) * 14.0), Vector2(wide + 60, 80))
	var done := t.due >= 0
	draw_rect(box, Color(Look.TEAL, 0.86 * shown))
	if done:
		draw_rect(Rect2(box.position.x, box.end.y - 6, box.size.x, 6), Look.BLUE)
		# the tick
		var c := Vector2(box.position.x - 46, box.get_center().y)
		draw_circle(c, 30.0, Look.BLUE, true, -1.0, true)
		draw_polyline(PackedVector2Array([c + Vector2(-13, 1), c + Vector2(-4, 11), c + Vector2(14, -9)]), Look.TEAL, 7.0, true)
	var x := box.position.x + 30
	var y := box.get_center().y
	for i in line.size():
		x += gaps[i]
		if line[i][1]:
			draw_rect(Rect2(x, y - CHIP / 2, widths[i], CHIP), Color(Look.BONE, shown))
			Look.plain(self, Vector2(x + widths[i] / 2.0, y + 10), line[i][0], 28, Color(Look.TEAL, shown), 0, "black")
		else:
			Look.plain(self, Vector2(x, y + SIZE * 0.34), line[i][0], SIZE, Color(Look.BONE, shown))
		x += widths[i]


## A diamond over each spot to go to, with the metres; a point down over each one to hit. Held to the edge
## of the screen when it is out of sight.
func _draw_goals(t: Tutorial, me: Player) -> void:
	var camera: Camera3D = me.camera
	if not camera or not camera.is_inside_tree():
		return
	var place := t.goal_is_place()
	var beat := 1.0 + (0.35 * absf(sin(_time * 5.0)) if t.stuck() else 0.0)
	var mid := size / 2
	for spot in t.goals():
		var world := spot + Vector3(0, 0.9 if place else 0.0, 0)
		var local := camera.global_transform.affine_inverse() * world
		var at := camera.unproject_position(world) if local.z < -0.1 else mid + Vector2(local.x, -local.y).normalized() * size.length()
		var out: bool = at.x < 60 or at.y < 140 or at.x > size.x - 60 or at.y > size.y - 340 or local.z >= -0.1
		if out:
			var d := at - mid
			var room := Vector2(mid.x - 70, mid.y - 340)
			at = mid + d * minf(room.x / maxf(absf(d.x), 0.001), room.y / maxf(absf(d.y), 0.001))
		var r := 17.0 * beat
		var shape := PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0)])
		if not place and not out: # a point down
			shape = PackedVector2Array([at + Vector2(-r, -r), at + Vector2(r, -r), at + Vector2(0, r * 0.5)])
		draw_colored_polygon(shape, Look.WHITE)
		shape.append(shape[0])
		draw_polyline(shape, Look.TEAL, 3.0, true)
		if place:
			Look.num(self, at + Vector2(0, r + 30), "%d m" % roundi(me.global_position.distance_to(spot)), 26, Look.WHITE, 0)


## The ring on the ground where one is to stand.
func _place_ring(t: Tutorial) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var spots: Array[Vector3] = []
	if t and t.goal_is_place():
		spots = t.goals()
	if spots.is_empty():
		if _ring:
			_ring.hide()
		return
	if not _ring:
		var mesh := TorusMesh.new()
		mesh.inner_radius = 0.92
		mesh.outer_radius = 1.12
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.albedo_color = Look.WHITE
		_ring = MeshInstance3D.new()
		_ring.mesh = mesh
		_ring.material_override = paint
		_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_ring)
	var beat := 1.0 + (0.25 * absf(sin(_time * 5.0)) if t.stuck() else 0.04 * sin(_time * 3.0))
	_ring.show()
	_ring.global_position = spots[0] + Vector3(0, 0.06, 0)
	_ring.scale = Vector3(beat, 0.25, beat)


func _draw_end() -> void:
	_end.draw_rect(Rect2(Vector2.ZERO, _end.size), Color(Look.TEAL, 0.72))
	Look.wall(_end, Vector2(_end.size.x / 2.0, _end.size.y / 2.0 - 180), "That's it", 90, Look.BONE, 0)
