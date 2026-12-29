extends SceneTree
## What ten moving heroes cost a frame: milliseconds of the whole frame with them less without.
##   tools/gate.sh timeout 60 godot --headless --path . --script res://tests/motion/cost.gd [-- away|behind] [hero]
## away: 35 to 50 m from the eyes; behind: out of sight.

const Film := preload("res://tests/motion/film.gd")
const KEYS := ["sunday", "ines", "koshen", "merjensy", "morra", "moda", "reva", "azza", "sella", "korda", "anka", "bali"]

var crowd: Array = []
var clock := 1000.0
var spent := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	Engine.max_fps = 0
	var args := OS.get_cmdline_user_args()
	var world := Node3D.new()
	root.add_child(world)
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.position = Vector3(0, 1.6, 9)
	camera.current = true
	var floor_ := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	floor_.add_child(shape)
	world.add_child(floor_)
	var empty := await _measure()
	var only: Array = KEYS.filter(func(k: String) -> bool: return k in args) # a name: ten of him
	for i in 10:
		var key: String = (only if only else KEYS)[i % (only.size() if only else KEYS.size())]
		var hero: RefCounted = load("res://heroes/%s.gd" % key).make()
		hero.ready(0)
		var p := Film.Stub.new()
		p.hero = hero
		p.view = Node3D.new()
		p.add_child(p.view)
		p.view.add_child(p.head)
		p.head.position.y = hero.eye
		p.slot = i
		world.add_child(p)
		p.position = Vector3(-6.75 + i * 1.5, 0, 0)
		if "away" in args:
			p.position.z -= 30 + i
		if "behind" in args:
			p.position.z += 20
		var path := "res://heroes/%s_body.gd" % key
		var whole := not FileAccess.file_exists(path)
		var body: Node3D = load("res://heroes/%s_look.gd" % key if whole else path).new()
		body.player = p
		p.view.add_child(body)
		if whole:
			body.set_crew(Color("3d8bfd"))
		crowd.append([p, body, whole, key, p.position])
	var full := await _measure()
	if "parts" in args:
		_parts()
	print("COST %s ten heroes: %.2f ms a frame, of it scripts %.2f ms (frame %.2f, empty %.2f)" % [" ".join(args), full[0] - empty[0], full[1], full[0], empty[0]])
	quit()


## Where the time of one hero goes, in thousandths of a millisecond.
func _parts() -> void:
	for c: Array in crowd.slice(0, 5):
		var m: RefCounted = c[1].figure.mover
		var here: Transform3D = m.world
		var parts := {
			"stand": func() -> void: m._stand_or_fly(here.origin, 0.0, Vector3(0, 0, 7), 0.007),
			"body": func() -> void: m._pose_body(0.0, 0.0, Vector3.ZERO, 0.007),
			"legs": func() -> void: m._pose_legs(here),
			"arms": func() -> void: m._pose_arms(0.0, 0.007),
			"links": func() -> void: m.links.step(m.rig, here, 0.007),
			"run": func() -> void: m.rig.run(),
			"finish": func() -> void: m.rig.finish(),
			"all": func() -> void: c[1].show_act(-1, 0, 0.0, 0.007),
		}
		var line := ""
		for part: String in parts:
			var from := Time.get_ticks_usec()
			for i in 500:
				parts[part].call()
			line += "  %s %.1f" % [part, (Time.get_ticks_usec() - from) / 500.0]
		print("PARTS %s bones %d:%s" % [c[3], m.rig.count, line])


func _measure() -> Array:
	for i in 60:
		await _frame()
	var times: Array[float] = []
	var scripts: Array[float] = []
	for i in 400:
		var t := Time.get_ticks_usec()
		spent = 0
		await _frame()
		times.append((Time.get_ticks_usec() - t) / 1000.0)
		scripts.append(spent / 1000.0)
	times.sort()
	scripts.sort()
	return [times[200], scripts[200]]


## Everyone runs up and down and swings now and then, as at 144 pictures a second.
func _frame() -> void:
	Engine.max_fps = 0 # the settings put it back
	OS.low_processor_usage_mode_sleep_usec = 1 # without a window it naps every frame
	const DT := 1.0 / 144.0
	clock += DT * 60.0
	var t := clock / 60.0
	var from := Time.get_ticks_usec()
	for i in crowd.size():
		var c: Array = crowd[i]
		var p: Node3D = c[0]
		var ph := t * 1.6 + i
		p.velocity = Vector3(0, 0, cos(ph)) * 7.0
		p.position = c[4] + Vector3(0, 0, sin(ph) * 4.3)
		p.view.rotation.y = sin(ph * 0.5) * 1.2
		var s := fmod(t + i * 0.3, 3.0)
		var act := 0
		if s < 0.25:
			act = 1 | 1 << 3
		elif s < 0.7:
			act = 1 | 3 << 3
		p.track.act = act
		if c[2]:
			c[1].show_act(act, clock)
		elif c[3] == "koshen":
			c[1].show_act((act & 7) - 1, (act >> 3) & 3, s, DT, false)
		elif c[3] == "moda":
			c[1].show_act((act & 7) - 1, (act >> 3) & 3, s, DT, 3)
		else:
			c[1].show_act((act & 7) - 1, (act >> 3) & 3, s, DT)
	spent = Time.get_ticks_usec() - from
	await process_frame
