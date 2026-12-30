extends CharacterBody3D
## Alone on a map, to walk round and mark what looks wrong. Started by walk.sh, which stands beside play.sh.
## A mark keeps where you stand, where you look, every surface under the crosshair with its distance, a picture, and
## what you write about it. They go to <out>/<map>.json, <out>/<map>.md (to read) and <out>/<map>/<number>.jpg, and
## stand in the world as a number; under the crosshair it shows its comment. P copies all of it as one message.
##   -- --map=hill|ring|valla|city --out=FOLDER
##      --test=x,y,z,yaw,pitch;...   marks from those places by itself and quits
##      --test=keys                  presses every key once and says whether it did its work

const Look := preload("res://ui/look.gd")
const Settings := preload("res://ui/settings.gd")
const Apply := preload("res://ui/apply.gd")
const Binds := preload("res://player/binds.gd")
const Tuning := preload("res://sim/tuning.gd")
const CITY := preload("res://map/map.tscn")
const CART := preload("res://map/cart.tscn")
const TerrainMap := preload("res://map/terrain_map.gd")

const FAST := 3.0
const FLY := 12.0
const LAYERS := 6 # surfaces kept, one behind the other
const DEEP := 60.0 # metres
const ON_PIN := 2.2 # degrees off a number at which it is the one meant

static var _next := "" # the map to open after a change

var out := ""
var settings := Settings.new()
var apply := Apply.new()
var map: Node3D
var camera := Camera3D.new()
var hud := CanvasLayer.new()
var paper := Control.new()
var pins := Node3D.new()

var marks: Array = []
var flying := false
var look := Vector2.ZERO
var eye := 0.0 # drawn height of the feet, smoothed over steps
var said := ""
var said_for := 0.0
var box := TextEdit.new() # what is written about a mark
var typing := {} # the mark it is for
var aimed := {} # the mark under the crosshair
var _new := false # that mark was only just made
var _busy := false
var _shapes := {} # mesh -> [TriangleMesh, faces]


func _ready() -> void:
	var options := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		options[kv[0]] = kv[1] if kv.size() > 1 else "1"
	settings.keep = not options.has("test")
	settings.load_file()
	var key: String = _next if _next else str(options.get("map", settings.map))
	MapData.use(key if key in MapData.MAPS else MapData.MAPS[0])
	out = str(options.get("out", ProjectSettings.globalize_path("res://marks")))
	DirAccess.make_dir_recursive_absolute(out.path_join(MapData.key))
	get_window().title = "Desiri: walk"

	apply.settings = settings
	add_child(apply)
	if MapData.key == "city":
		map = CITY.instantiate()
	else:
		map = TerrainMap.new()
		map.terrain = MapData.ground(MapData.key)
	map.name = "Map"
	map.doors_open = true
	map.top_level = true
	add_child(map)
	var cart: Node3D = CART.instantiate()
	cart.top_level = true
	add_child(cart)
	cart.global_transform = Transform3D(Basis.looking_at(Vector3.LEFT), Vector3(0, MapData.point_y(), 0))
	pins.top_level = true
	add_child(pins)
	apply.all()
	settings.use_binds()
	Binds.apply()

	var shape := CollisionShape3D.new()
	var body := CapsuleShape3D.new()
	body.radius = Tuning.PLAYER_RADIUS
	body.height = Tuning.PLAYER_HEIGHT
	shape.shape = body
	shape.position.y = Tuning.PLAYER_HEIGHT / 2.0
	add_child(shape)
	collision_layer = 2
	collision_mask = 1 | MapData.FENCE
	floor_max_angle = 0.8
	floor_snap_length = 0.3
	camera.top_level = true
	camera.fov = Apply.vertical(settings.view)
	add_child(camera)
	camera.make_current()
	add_child(hud)
	paper.set_anchors_preset(Control.PRESET_FULL_RECT)
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.draw.connect(_draw_hud)
	hud.add_child(paper)
	_make_box()
	tree_exiting.connect(func() -> void: if typing: _written(true))

	var spawn := MapData.base_spawns(0)[0]
	global_position = spawn + Vector3(0, 0.1, 0)
	eye = global_position.y
	look.x = atan2(spawn.x, spawn.z)
	_load()
	await get_tree().physics_frame
	look.x = _open_way(look.x)
	if str(options.get("test", "")) == "keys":
		_test_keys()
	elif options.has("test"):
		_test(str(options.test))
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## The way one can see furthest from here, the given one if it is as good.
func _open_way(yaw: float) -> float:
	var best := yaw
	var far := 0.0
	var from := global_position + Vector3(0, 1.2, 0)
	for i in 24:
		var way := yaw + i * TAU / 24.0
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Basis(Vector3.UP, way) * Vector3.FORWARD * 40.0, 1))
		var free := from.distance_to(hit.position) if hit else 40.0
		if free > far + 2.0:
			far = free
			best = wrapf(way, -PI, PI)
	return best


func _unhandled_input(event: InputEvent) -> void:
	if typing:
		if event is InputEventMouseButton and event.pressed: # a click beside the box
			box.grab_focus()
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var by: Vector2 = event.screen_relative * Settings.BASE_SENSITIVITY * settings.sensitivity
		look.x = wrapf(look.x - by.x * (-1 if settings.invert_x else 1), -PI, PI)
		look.y = clampf(look.y - by.y * (-1 if settings.invert_y else 1), -PI / 2, PI / 2)
	elif event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif event.button_index == MOUSE_BUTTON_LEFT:
			mark()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_F: mark()
			KEY_Z: undo()
			KEY_C:
				if not _busy and marks:
					write(aimed if aimed else marks[-1])
			KEY_X:
				if aimed:
					undo(aimed)
			KEY_P: copy()
			KEY_V:
				flying = not flying
				velocity = Vector3.ZERO
				say("FLY" if flying else "WALK")
			KEY_M:
				if not _busy:
					_next = MapData.MAPS[(MapData.MAPS.find(MapData.key) + 1) % MapData.MAPS.size()]
					get_tree().reload_current_scene()
			KEY_ESCAPE:
				if not _busy:
					get_tree().quit()


func _physics_process(dt: float) -> void:
	if typing: # he stays where he is
		velocity = Vector3.ZERO
		return
	var d := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var turn := Basis(Vector3.UP, look.x)
	var quick := FAST if Input.is_physical_key_pressed(KEY_SHIFT) else 1.0
	if flying: # through walls
		velocity = Vector3.ZERO
		var up := Input.get_action_strength("jump") - float(Input.is_physical_key_pressed(KEY_CTRL))
		global_position += (turn * Basis(Vector3.RIGHT, look.y) * Vector3(d.x, 0, d.y) + Vector3(0, up, 0)) * FLY * quick * dt
		return
	var wish := turn * Vector3(d.x, 0, d.y) * Tuning.RUN_SPEED * quick
	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(wish, (70.0 * quick if is_on_floor() else 20.0) * dt)
	velocity = Vector3(flat.x, velocity.y - Tuning.GRAVITY * dt, flat.z)
	if is_on_floor() and Input.is_action_pressed("jump"):
		velocity.y = Tuning.JUMP_SPEED
	move_and_slide()
	if global_position.y < MapData.low() - 5.0:
		global_position = MapData.base_spawns(0)[0] + Vector3(0, 0.1, 0)
		velocity = Vector3.ZERO


func _process(dt: float) -> void:
	var feet := global_position
	eye = lerpf(eye, feet.y, 1.0 - exp(-dt * 40.0)) if absf(eye - feet.y) < 1.0 else feet.y
	var at := camera.global_position.lerp(Vector3(feet.x, eye + Tuning.PLAYER_EYE, feet.z), 1.0 - exp(-dt * 60.0))
	if at.distance_to(feet) > 3.0:
		at = Vector3(feet.x, eye + Tuning.PLAYER_EYE, feet.z)
	camera.global_transform = Transform3D(Basis.from_euler(Vector3(look.y, look.x, 0)), at)
	said_for -= dt
	aimed = typing if typing else _under_crosshair()
	paper.queue_redraw()


# ---- marks

func mark() -> void:
	if _busy:
		return
	_busy = true
	var number := 1
	for m: Dictionary in marks:
		number = maxi(number, int(m.number) + 1)
	var view := camera.global_transform
	hud.hide()
	pins.hide()
	await RenderingServer.frame_post_draw
	var shot := get_viewport().get_texture().get_image()
	hud.show()
	pins.show()
	var picture := out.path_join("%s/%d.jpg" % [MapData.key, number])
	var saved := shot.save_jpg(picture, 0.92)
	var seen := surfaces(view.origin, -view.basis.z)
	marks.append({
		"number": number, "map": MapData.key, "time": Time.get_datetime_string_from_system(),
		"feet": _list(global_position), "eye": _list(view.origin), "yaw": snappedf(rad_to_deg(look.x), 0.01), "pitch": snappedf(rad_to_deg(look.y), 0.01),
		"fov": snappedf(camera.fov, 0.01), "flying": flying, "seen": seen, "picture": picture, "comment": "",
	})
	if _save() and saved == OK:
		_pin(marks[-1])
		_busy = false
		write(marks[-1], true)
	else:
		marks.pop_back()
		say("NOT SAVED")
	_busy = false


## Takes a mark back, the last one if none is given.
func undo(which := {}) -> void:
	if _busy or marks.is_empty():
		return
	var at := marks.find(which) if which else marks.size() - 1
	if at < 0:
		return
	var gone: Dictionary = marks.pop_at(at)
	if not _save():
		marks.insert(at, gone)
		say("NOT SAVED")
		return
	DirAccess.remove_absolute(str(gone.picture))
	pins.get_child(at).free()
	aimed = {}
	say("SPOT %d GONE" % int(gone.number))


## Everything marked on this map as one message, to paste to whoever builds it.
func copy() -> void:
	if marks.is_empty():
		say("NO SPOTS YET")
		return
	if settings.keep: # not in a test: somebody may have something else on it
		DisplayServer.clipboard_set(message())
	say("COPIED")


func message() -> String:
	var lines: PackedStringArray = ["I walked %s and marked %d %s. The places and pictures are in %s" % [_title(), marks.size(), "spot" if marks.size() == 1 else "spots", _file().get_basename() + ".md"], ""]
	for m: Dictionary in marks:
		lines.append("%d. %s" % [int(m.number), _comment(m) if _comment(m) else "(no comment)"])
	return "\n".join(lines)


## The same with where each one is, for reading beside the pictures.
func _page() -> String:
	var lines: PackedStringArray = ["# %s: %d %s" % [_title(), marks.size(), "spot" if marks.size() == 1 else "spots"]]
	for m: Dictionary in marks:
		lines.append_array(["", "## %d" % int(m.number), "", _comment(m) if _comment(m) else "(no comment)", ""])
		var first: Dictionary = m.seen[0] if m.seen else {}
		if first:
			lines.append("- Looks at: %s, %.1f m away%s" % [first.get("at", first.get("solid")), first.far, ", `%s` (%s)" % [first.node, first.paint] if first.has("node") else ""])
		lines.append("- Stands at: %s, yaw %s, pitch %s%s" % [m.feet, m.yaw, m.pitch, ", flying" if m.flying else ""])
		lines.append("- Picture: %s" % m.picture)
	return "\n".join(lines) + "\n"


static func _title() -> String:
	return MapData.TITLES.get(MapData.key, MapData.key)


static func _comment(m: Dictionary) -> String:
	return str(m.get("comment", ""))


# ---- what is written about them

func _make_box() -> void:
	box.theme = Look.theme()
	box.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	box.scroll_fit_content_height = false
	box.context_menu_enabled = false
	var back := Look.box(Look.PANEL, 18)
	for state: String in ["normal", "focus"]:
		box.add_theme_stylebox_override(state, back)
	box.add_theme_font_override("font", Look.font())
	box.add_theme_font_size_override("font_size", 24)
	box.add_theme_color_override("font_color", Look.BONE)
	box.add_theme_color_override("font_placeholder_color", Look.FAINT)
	box.add_theme_color_override("caret_color", Look.AMBER)
	box.placeholder_text = "What about it?"
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	box.offset_left = -400
	box.offset_right = 400
	box.offset_top = -276
	box.offset_bottom = -132
	box.gui_input.connect(_box_input)
	box.hide()
	hud.add_child(box)


## Opens the box for a mark. The view stays where it is meanwhile.
func write(m: Dictionary, fresh_one := false) -> void:
	typing = m
	_new = fresh_one
	box.text = _comment(m)
	box.show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	while Input.is_physical_key_pressed(KEY_F) or Input.is_physical_key_pressed(KEY_C): # or it would write itself
		await get_tree().process_frame
	if typing:
		box.grab_focus()
		box.set_caret_line(box.get_line_count() - 1)
		box.set_caret_column(box.get_line(box.get_line_count() - 1).length())


func _box_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed):
		return
	if event.keycode in [KEY_ENTER, KEY_KP_ENTER] and not event.shift_pressed:
		box.accept_event()
		_written(true)
	elif event.keycode == KEY_ESCAPE:
		box.accept_event()
		_written(false)


func _written(keep: bool) -> void:
	var m := typing
	var was := _comment(m)
	if keep:
		m["comment"] = box.text.strip_edges()
	var saved := not keep or _save()
	if not saved:
		m["comment"] = was
		say("NOT SAVED") # and the box stays, so that nothing written is lost
		return
	typing = {}
	box.release_focus()
	box.hide()
	_colour(marks.find(m))
	if is_inside_tree() and not is_queued_for_deletion():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	say("SPOT %d" % int(m.number) if _new or keep else "")


## The mark whose number is nearest to the crosshair, if one is near enough.
func _under_crosshair() -> Dictionary:
	var best := deg_to_rad(ON_PIN)
	var found := {}
	for i in mini(marks.size(), pins.get_child_count()):
		var to: Vector3 = (pins.get_child(i) as Node3D).global_position - camera.global_position
		var off := to.angle_to(-camera.global_basis.z)
		if off < best:
			best = off
			found = marks[i]
	return found


## Every drawn surface along a line, nearest first, with what the floor plan has to say of it: `behind` is how
## far it lies behind the one before (next to nothing: the two fight over the same place), `back` a face seen from
## its wrong side. "solid": the first thing one would walk into, which need not be where anything is drawn.
func surfaces(from: Vector3, way: Vector3) -> Array:
	var found := []
	for mi: MeshInstance3D in map.find_children("*", "MeshInstance3D", true, false):
		if not mi.is_visible_in_tree() or not mi.mesh or mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		var into := mi.global_transform.affine_inverse()
		var a := into * from
		var b := into * (from + way * DEEP)
		if not mi.get_aabb().grow(0.01).intersects_segment(a, b):
			continue
		if not _shapes.has(mi.mesh):
			var tris := mi.mesh.generate_triangle_mesh()
			_shapes[mi.mesh] = [tris, tris.get_faces() if tris else PackedVector3Array()]
		var tris: TriangleMesh = _shapes[mi.mesh][0]
		var faces: PackedVector3Array = _shapes[mi.mesh][1]
		var paint := mi.get_active_material(0)
		var step := (b - a).normalized()
		for i in LAYERS:
			var hit := tris.intersect_segment(a, b) if tris else {}
			if hit.is_empty():
				break
			var f: int = hit.face_index * 3
			var facing := Plane(faces[f], faces[f + 1], faces[f + 2]).normal
			var at := mi.global_transform * (hit.position as Vector3)
			found.append({"at": _list(at), "far": from.distance_to(at), "node": str(map.get_path_to(mi)),
					"paint": _paint(mi, paint), "normal": _list((mi.global_basis * facing).normalized()), "back": facing.dot(step) > 0.0})
			a = hit.position + step * 0.001
	found.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.far < y.far)
	found.resize(mini(found.size(), LAYERS))
	for i in found.size():
		found[i].behind = snappedf(found[i].far - found[i - 1].far, 0.0001) if i else 0.0
	for x: Dictionary in found:
		x.far = snappedf(x.far, 0.0001)
	var solid := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * DEEP, 1))
	if solid:
		found.append({"solid": _list(solid.position), "far": snappedf(from.distance_to(solid.position), 0.0001), "normal": _list(solid.normal)})
	return found


static func _paint(mi: MeshInstance3D, paint: Material) -> String:
	var own := mi.mesh.surface_get_material(0) if mi.mesh.get_surface_count() else null
	return own.resource_name if own and own.resource_name else paint.resource_name if paint else ""


func _pin(m: Dictionary) -> void:
	var first: Dictionary = m.seen[0] if m.seen else {}
	var at := _point(first.get("at", first.get("solid", m.eye)))
	var towards := (_point(m.eye) - at).normalized()
	var l := Label3D.new()
	l.text = str(int(m.number))
	l.font = Look.font("black")
	l.font_size = 64
	l.outline_size = 20
	l.outline_modulate = Look.TEAL
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.fixed_size = true
	l.pixel_size = 0.0007
	l.no_depth_test = true
	l.position = at + towards * 0.05
	pins.add_child(l)
	_colour(pins.get_child_count() - 1)


## Bright once something is written about it.
func _colour(i: int) -> void:
	if i >= 0 and i < pins.get_child_count():
		(pins.get_child(i) as Label3D).modulate = Look.AMBER if _comment(marks[i]) else Look.BONE


func _file() -> String:
	return out.path_join(MapData.key + ".json")


func _load() -> void:
	if not FileAccess.file_exists(_file()):
		return
	var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(_file()))
	if read is Array:
		marks = read
		for m: Dictionary in marks:
			_pin(m)
	else: # kept: somebody may want to mend it
		DirAccess.rename_absolute(_file(), _file() + ".broken")


func _save() -> bool:
	var f := FileAccess.open(_file() + ".new", FileAccess.WRITE)
	if not f:
		return false
	f.store_string(JSON.stringify(marks, "  ", false))
	f.close()
	var page := FileAccess.open(_file().get_basename() + ".md", FileAccess.WRITE)
	if page:
		page.store_string(_page())
	return DirAccess.rename_absolute(_file() + ".new", _file()) == OK


static func _list(p: Vector3) -> Array:
	return [snappedf(p.x, 0.001), snappedf(p.y, 0.001), snappedf(p.z, 0.001)]


static func _point(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


# ---- on the screen

func say(what: String) -> void:
	said = what
	said_for = 1.6


func _draw_hud() -> void:
	var size := paper.size
	var mid := size / 2.0
	paper.draw_circle(mid, 4.5, Look.TEAL)
	paper.draw_circle(mid, 2.5, Look.BONE)
	Look.wall(paper, Vector2(48, 44), _title().to_upper(), 34, Look.BONE, -1, true)
	Look.text(paper, Vector2(48, 112), "%d %s" % [marks.size(), "spot" if marks.size() == 1 else "spots"], 24, Look.BONE, -1)
	if typing:
		Look.wall(paper, Vector2(mid.x - 400, size.y - 326), "SPOT %d" % int(typing.number), 30, Look.BONE, -1, true)
		_keys(mid.x - 400, size.y - 96, [["ENTER", "save"], ["ESC", "no comment" if _new else "leave it"], ["SHIFT ENTER", "new line"]])
		return
	if said_for > 0.0 and said:
		Look.wall(paper, Vector2(mid.x, mid.y + 70), said, 30, Color(Look.BONE, clampf(said_for / 0.3, 0.0, 1.0)), 0, true)
	if aimed:
		_card(mid.x, size.y - 132)
	var keys := [["F", "mark"], ["C", "comment"]]
	if aimed:
		keys.append(["X", "delete"])
	keys.append_array([["Z", "undo"], ["P", "copy all"], ["V", "walk" if flying else "fly"], ["SHIFT", "fast"], ["M", "other map"], ["ESC", "quit"]])
	_keys(48.0, size.y - 44, keys)


func _keys(x: float, y: float, keys: Array) -> void:
	for pair: Array in keys:
		x += Look.text(paper, Vector2(x, y), pair[0], 24, Look.BONE, -1, "black") + 10
		x += Look.text(paper, Vector2(x, y), pair[1], 24, Look.DIM, -1) + 34


## The one under the crosshair, and what was written about it. `y`: its lower edge.
func _card(x: float, y: float) -> void:
	var what := _comment(aimed) if _comment(aimed) else "No comment"
	var font := Look.font()
	var tall := font.get_multiline_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, 640, 24, 6).y
	var card := Rect2(x - 400, y - tall - 36, 800, tall + 36)
	paper.draw_style_box(Look.box(Look.PANEL, 0), card)
	Look.wall(paper, card.position + Vector2(24, 18), str(int(aimed.number)), 30, Look.AMBER if _comment(aimed) else Look.BONE)
	paper.draw_multiline_string(font, card.position + Vector2(120, 18 + font.get_ascent(24)), what, HORIZONTAL_ALIGNMENT_LEFT, 640, 24, 6, Look.BONE if _comment(aimed) else Look.FAINT)


# ---- by itself

func _test(places: String) -> void:
	flying = true
	for place in places.split(";", false):
		var v := place.split_floats(",")
		global_position = Vector3(v[0], v[1], v[2])
		look = Vector2(deg_to_rad(v[3]), deg_to_rad(v[4]))
		for i in 20:
			await get_tree().process_frame
		var from := Time.get_ticks_msec()
		await mark()
		box.text = "This side feels empty. Maybe a stall with an awning here, and more ivy going up the wall."
		await get_tree().create_timer(0.2).timeout
		get_viewport().get_texture().get_image().save_jpg(out.path_join("box.jpg"))
		_written(true)
		print("marked in %d ms: %s" % [Time.get_ticks_msec() - from, JSON.stringify(marks[-1])])
	await get_tree().create_timer(0.3).timeout
	get_viewport().get_texture().get_image().save_jpg(out.path_join("screen.jpg"))
	get_tree().quit()


func _press(key: Key, down := true) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = key
	e.keycode = key
	e.pressed = down
	Input.parse_input_event(e)


func _hold(keys: Array, seconds: float) -> void:
	for key: Key in keys:
		_press(key)
	await get_tree().create_timer(seconds).timeout
	for key: Key in keys:
		_press(key, false)
	await get_tree().create_timer(0.1).timeout


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + MapData.key + ": " + what)


func _test_keys() -> void:
	await get_tree().create_timer(0.8).timeout
	_check(is_on_floor(), "stands on the ground at %s" % [_list(global_position)])
	var had := marks.size()
	_check(pins.get_child_count() == had, "the %d spots of before are there" % had)
	var from := global_position
	await _hold([KEY_W], 0.6)
	var walked := from.distance_to(global_position)
	_check(walked > 1.5 and walked < 6.0, "W walks: %.1f m" % walked)
	from = global_position
	await _hold([KEY_S, KEY_SHIFT], 0.4)
	_check(from.distance_to(global_position) > 3.5, "SHIFT is faster: %.1f m" % from.distance_to(global_position))
	from = global_position
	_press(KEY_SPACE)
	await get_tree().create_timer(0.3).timeout
	_check(global_position.y > from.y + 0.7, "SPACE jumps: %.2f m" % (global_position.y - from.y))
	_press(KEY_SPACE, false)
	await get_tree().create_timer(0.8).timeout
	await _hold([KEY_F], 0.5)
	_check(typing == marks[-1] and box.has_focus() and box.text == "", "F marks and opens the box, empty")
	from = global_position
	for letter: Key in [KEY_W, KEY_A, KEY_X, KEY_M]:
		_press(letter)
		await get_tree().process_frame
		_press(letter, false)
	await get_tree().create_timer(0.2).timeout
	_check(global_position.distance_to(from) < 0.05 and typing and marks.size() == had + 1, "typing does not walk, delete or change the map")
	box.text = "This wall\nis too bare"
	await _hold([KEY_ENTER], 0.2)
	_check(not typing and not box.visible and _comment(marks[-1]) == "This wall\nis too bare", "ENTER keeps the comment")
	_check(FileAccess.get_file_as_string(out.path_join(MapData.key + ".md")).contains("is too bare"), "and it is in the page")
	await _hold([KEY_C], 0.3)
	_check(typing == marks[-1] and box.text == "This wall\nis too bare", "C opens it again")
	box.text = "Something else"
	await _hold([KEY_ESCAPE], 0.2)
	_check(not typing and _comment(marks[-1]) == "This wall\nis too bare", "ESC leaves it as it was")
	await _hold([KEY_P], 0.2)
	_check(message().contains("%d. This wall" % int(marks[-1].number)), "P: one message with every comment")
	await _hold([KEY_F], 0.5)
	await _hold([KEY_ESCAPE], 0.2)
	_check(marks.size() == had + 2 and _comment(marks[-1]) == "" and FileAccess.file_exists(marks[-1].picture) and pins.get_child_count() == had + 2, "F and ESC: a spot without a comment")
	var gone: String = marks[-1].picture if marks else ""
	await _hold([KEY_Z], 0.2)
	var kept: Array = JSON.parse_string(FileAccess.get_file_as_string(_file()))
	_check(marks.size() == had + 1 and kept.size() == had + 1 and not FileAccess.file_exists(gone) and pins.get_child_count() == had + 1, "Z takes the last one back")
	await _hold([KEY_V], 0.1)
	from = global_position
	look.y = PI / 4
	await _hold([KEY_W], 0.5)
	_check(flying and global_position.y > from.y + 2.0, "V flies: %.1f m up" % (global_position.y - from.y))
	await _hold([KEY_V], 0.1)
	_check(not flying, "and walks again")
	if OS.has_environment("WALK_SECOND"):
		_press(KEY_ESCAPE)
		await get_tree().create_timer(1.0).timeout
		_check(false, "ESC quits")
		get_tree().quit(1)
	else:
		OS.set_environment("WALK_SECOND", "1")
		_press(KEY_M)
