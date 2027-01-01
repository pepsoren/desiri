extends TextureRect
## A hero standing by themselves, as they are in the game: on the heroes page and where a match's heroes are
## chosen. Their models are read in the background and a figure once built is kept while the page is up, so that
## looking from one to the next holds nothing up. The stage and the figure themselves are also there for whoever
## wants a picture of one (ui/line_up.gd).

const Finish := preload("res://ui/finish.gd")

const STAGE := Vector3(0, 500, 0) # far from any place on the map, which a body would take for the cart
const AT_ONCE := 2 # files read at a time

var lens := 30.0
var from := Vector3(0, 1.15, 4.9) ## Where it is seen from, off the spot the feet are on.
var samples := Viewport.MSAA_2X
var yaw := PI ## Which way they stand.
var back := 1.0 ## Seen from this much further off, the feet staying where they were.

var _stage: SubViewport
var _camera: Camera3D
var _made := {} # [key, outfit, weapon] -> [mate, body]
var _want: Array = []
var _on: Array = []
var _queue: Array = [] # files still to read
var _reading: Array = []

static var _read := {} # path -> what was in it, kept for the run
static var _files := {} # hero -> theirs: looking through the folder takes milliseconds


func _init() -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mouse_filter = MOUSE_FILTER_IGNORE


## The one to stand there, in these skins of main/skins.gd.
func want(key: String, outfit := "", weapon := "") -> void:
	_want = [key, outfit, weapon]
	var first := files(key).filter(func(path: String) -> bool: return not _read.has(path) and not path in _reading)
	for path: String in first:
		_queue.erase(path)
	_queue = first + _queue


## Read these heroes in, whenever there is time.
func read_ahead(keys: Array) -> void:
	for key: String in keys:
		for path: String in files(key):
			if not _read.has(path) and not path in _queue and not path in _reading:
				_queue.append(path)


## Whether the one wanted is there to be seen.
func there() -> bool:
	return not _want.is_empty() and _on == _want


## Every frame it is to be seen.
func step(dt: float) -> void:
	if DisplayServer.get_name() == "headless" or _want.is_empty():
		return
	_load()
	if not _stage:
		_stage = stage(Vector2i(size), lens, from, samples)
		_camera = _stage.get_meta("camera")
		add_child(_stage)
		texture = _stage.get_texture()
	# drawn at the size it has on the glass
	var pixels := Vector2i((size * (get_viewport().get_final_transform() * get_global_transform_with_canvas()).get_scale()).round())
	if pixels.x > 1 and pixels.y > 1 and _stage.size != pixels.mini(2048):
		_stage.size = pixels.mini(2048)
	_stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_camera.position = STAGE + from * back
	if _on != _want:
		_show()
	var one: Array = _made.get(_on, [])
	if one:
		one[1].show_act(-1, 0, 0.0, dt)
		one[0].view.rotation.y = yaw


func _show() -> void:
	if _made.has(_on):
		_made[_on][0].hide()
		_made[_on][0].process_mode = PROCESS_MODE_DISABLED
	_on = []
	if not _made.has(_want):
		if not files(_want[0]).all(func(path: String) -> bool: return _read.has(path)):
			return
		var one := figure(_want[0], {"outfit": _want[1], "weapon": _want[2]}, (load("res://desiri_look/look.gd") as GDScript).FRIEND, _stage)
		if one.is_empty():
			return
		_made[_want] = one
	_made[_want][0].show()
	_made[_want][0].process_mode = PROCESS_MODE_INHERIT
	_on = _want


func _load() -> void:
	for i in range(_reading.size() - 1, -1, -1):
		var path: String = _reading[i]
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		_read[path] = ResourceLoader.load_threaded_get(path) if status == ResourceLoader.THREAD_LOAD_LOADED else null
		_reading.remove_at(i)
	while _reading.size() < AT_ONCE and not _queue.is_empty():
		var path: String = _queue.pop_front()
		if ResourceLoader.load_threaded_request(path) == OK:
			_reading.append(path)
		else:
			_read[path] = null


## Nobody stands there any more, and nothing is drawn.
func drop() -> void:
	_want = []
	_on = []
	for one: Array in _made.values():
		one[0].queue_free()
	_made = {}
	if _stage:
		_stage.render_target_update_mode = SubViewport.UPDATE_DISABLED


## What `key`'s figure is made of, as far as it is worth reading early.
static func files(key: String) -> Array:
	if _files.has(key):
		return _files[key]
	var body := "res://heroes/%s_body.gd" % key
	if not ResourceLoader.exists(body):
		return []
	var out := [body]
	for file: String in ResourceLoader.list_directory("res://art"):
		if file.begins_with(key + "_") and file.ends_with(".glb") and not file.ends_with("_arms.glb"):
			out.append("res://art/" + file)
	_files[key] = out
	return out


## A place of its own with a light and an eye on it. The eye is its meta "camera".
static func stage(pixels: Vector2i, lens_of: float, seen_from: Vector3, msaa: Viewport.MSAA) -> SubViewport:
	var made := SubViewport.new()
	made.size = pixels
	made.own_world_3d = true
	made.transparent_bg = true
	made.msaa_3d = msaa
	var Desiri: GDScript = load("res://desiri_look/look.gd")
	Desiri.setup()
	var sun: DirectionalLight3D = Desiri.sun()
	sun.rotation_degrees = Vector3(-38, -34, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = false
	made.add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var camera := Camera3D.new()
	camera.environment = env
	camera.fov = lens_of
	camera.position = STAGE + seen_from
	camera.current = true
	made.add_child(camera)
	made.set_meta("camera", camera)
	var ground := StaticBody3D.new() # the feet look for it
	ground.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6, 1, 6)
	shape.shape = box
	ground.add_child(shape)
	ground.position = STAGE + Vector3(0, -0.5, 0)
	made.add_child(ground)
	return made


## The hero `key` standing on `on`: [who the body thinks they are, the body], empty for one without a body.
static func figure(key: String, skins: Dictionary, rim: Color, on: Node) -> Array:
	var path := "res://heroes/%s_body.gd" % key
	if not ResourceLoader.exists(path):
		return []
	var mate := Finish.Mate.new()
	mate.slot = 100
	mate.hero = load("res://heroes/%s.gd" % key).make()
	mate.skins = skins
	mate.add_child(mate.view)
	mate.view.add_child(mate.head)
	mate.head.position.y = mate.hero.eye
	mate.position = STAGE
	mate.view.rotation.y = PI
	on.add_child(mate)
	var body: Node3D = load(path).new()
	body.player = mate
	mate.view.add_child(body)
	body.set_rim(rim)
	return [mate, body]
