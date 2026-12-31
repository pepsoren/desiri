extends SceneTree
## Films a hero's moves into strips of pictures, from the side and the front or through their own eyes,
## and measures how far planted feet slide. Needs a window:
##   tools/window_m.sh 90 <log> --script res://tests/motion/film.gd -- <folder> <hero> [own|seen] [move,move] [every=5] [cols=8] [size=240x300] [frames]
## `frames` saves single 1920x1080 pictures (one camera) instead of a strip, for a clip.
## Without a window (--headless) it measures, and with dump=<file> writes what see.py draws, see sheet.sh.

const W := 1 # Ability.Phase
const A := 2
const R := 3
const DT := 1.0 / 60.0
const Dump := preload("res://tests/motion/dump.gd")
var dump: Dump
var Kit: GDScript # loaded once the game's own singletons are there, or it would not compile

class Kits extends RefCounted:
	var hero: RefCounted = null # no kit to ask: figures go by what they are told
	func pace_shown(_slot := 0) -> float: return 1.0
	var now := 0
	var what := 0
	func act() -> int: return now
	func shown() -> int: return what
class Tracks extends RefCounted:
	var act := 0
	var alive := true
	var shown := 0
class Stub extends Node3D:
	signal shot(from: Vector3, to: Vector3)
	signal hurt(damage: int)
	signal died(killer: int)
	signal respawned
	signal did(slot: int, moment: int, met: bool)
	var id := 0
	var is_local := false
	var friendly := true
	var alive := true
	var grounded := true
	var slot := 0
	var crew := 0
	var velocity := Vector3.ZERO
	var reloading := false
	var hero: RefCounted
	var kit := Kits.new()
	var track := Tracks.new()
	var head := Node3D.new()
	var view: Node3D
	func is_reloading() -> bool: return reloading
	func shoots() -> String: return "bore" if kit.now == (load("res://abilities/kit.gd") as GDScript).ULTIMATE and hero.key == "ines" else ""

## A move is a list of [seconds, {what holds during it}]. move: x right, y ahead, 1 is full speed.
var moves := {}


func _plain() -> Dictionary:
	Kit = load("res://abilities/kit.gd")
	assert(load("res://abilities/ability.gd").Phase.RECOVER == R)
	return {
	"idle": [[7.0, {}]],
	"run": [[2.4, {"move": Vector2(0, 1)}]],
	"back": [[2.0, {"move": Vector2(0, -1)}]],
	"left": [[2.0, {"move": Vector2(-1, 0)}]],
	"right": [[2.0, {"move": Vector2(1, 0)}]],
	"diag": [[1.6, {"move": Vector2(0.7, 0.7)}]],
	"diagback": [[1.6, {"move": Vector2(-0.7, -0.7)}]],
	"start": [[0.5, {}], [0.7, {"move": Vector2(0, 1)}], [1.2, {}]],
	"zigzag": [[0.6, {"move": Vector2(1, 0)}], [0.6, {"move": Vector2(-1, 0)}], [0.6, {"move": Vector2(1, 0)}]],
	"turn": [[0.4, {}], [1.0, {"spin": 3.0}], [0.6, {}], [0.7, {"spin": -5.0}], [0.5, {}]],
	"jump": [[0.4, {}], [0.05, {"jump": true}], [1.5, {}]],
	"runjump": [[0.5, {"move": Vector2(0, 1)}], [0.05, {"move": Vector2(0, 1), "jump": true}], [1.4, {"move": Vector2(0, 1)}]],
	"fall": [[0.2, {"lift": 5.0}], [1.6, {}]],
	"aim": [[0.4, {}], [0.6, {"pitch": 1.2}], [0.3, {}], [0.9, {"pitch": -1.2}], [0.3, {}], [0.5, {"pitch": 1.2}], [0.3, {}]],
	"slowed": [[1.8, {"move": Vector2(0, 0.4), "flags": Kit.ACT_SLOW}]],
	"hit": [[0.3, {}], [0.4, {"hurt": 55}], [0.4, {"hurt": 70}], [0.4, {}]],
	"staggered": [[0.3, {}], [1.5, {"flags": Kit.ACT_SILENCE | Kit.ACT_SLOW}], [0.6, {}]],
	"held": [[0.3, {}], [1.8, {"slot": 6, "phase": 0}], [0.4, {}]],
	"death": [[0.4, {"move": Vector2(0, 1)}], [2.6, {"die": true}]],
	"deathstill": [[0.3, {}], [2.6, {"die": true}]],
	"shoot": [[0.3, {}], [0.8, {"shoot": true}], [0.8, {"shoot": true}]],
	"runshoot": [[0.6, {"move": Vector2(0, 1)}], [0.8, {"shoot": true, "move": Vector2(0, 1)}], [0.8, {"shoot": true, "move": Vector2(1, 0)}]],
	"reload": [[0.2, {}], [1.8, {"reload": true}], [0.4, {}]],
	"throw": [[0.3, {}], [1.1, {"racked": 2}], [0.9, {"racked": 1}]],
	"won": [[3.0, {"end": 1}]],
	"lost": [[3.0, {"end": -1}]],
}


func _initialize() -> void:
	_run()


func _abilities(hero: RefCounted) -> void:
	moves = _plain()
	var names := {Kit.WEAPON: "weapon", Kit.ALT: "alt", Kit.ONE: "one", Kit.TWO: "two", Kit.ULTIMATE: "ult"}
	for slot: int in names:
		var a: RefCounted = hero.abilities[slot]
		if not a or a.passive:
			continue
		var list := [[0.3, {}]]
		var part := []
		for p: Array in [[W, a.windup], [A, a.active], [R, a.recover]]:
			if p[1] > 0 and not (p[0] == A and a.free_hands):
				part.append([minf(p[1] / 60.0, 3.0), {"slot": slot, "phase": p[0]}])
		if slot == Kit.WEAPON:
			for i in (12 if a.active == 1 else 2): # and again, for the other hand
				list.append_array(part)
		else:
			list.append_array(part)
		if slot == Kit.TWO and hero.key == "ines": # after her bullet
			list.append([0.7, {"fly": Vector3(0, 4, -17)}])
		if slot == Kit.TWO and hero.key == "morra": # up to the kite, and hangs there
			list.append_array([[0.5, {"fly": Vector3(0, 11, -4)}], [1.4, {"fly": Vector3.ZERO}]])
		list.append([0.9, {}])
		moves[names[slot]] = list
		if slot == Kit.WEAPON:
			var run := list.duplicate(true)
			for p: Array in run:
				p[1]["move"] = Vector2(0, 1)
			moves["runweapon"] = run
	if hero.key == "lejen": # emptying it, the walk, and three pistols: what others are told of the last two is in `shown`
		var shot := [[0.0 + 10.0 / 60.0, {"slot": Kit.ALT, "phase": A, "shoot": true}]]
		moves["reload"] = [[0.2, {}], [1.4, {"reload": true}], [0.8, {}]]
		moves["alt"] = [[0.3, {}], [8.0 / 60.0, {"slot": Kit.ALT, "phase": W}]] + shot + shot + shot + shot + shot + shot + [[0.9, {}]]
		moves["one"] = [[0.4, {}], [2.4, {"shown": 1, "move": Vector2(0, 0.55)}], [0.8, {"move": Vector2(0, 1)}]]
		moves["walkalt"] = moves.alt.map(func(q: Array) -> Array: return [q[0], q[1].merged({"shown": 1, "move": Vector2(0, 0.55)})])
		var three := [[0.55, {"shown": 2, "shoot": true}]]
		moves["ult"] = [[0.3, {}], [0.6, {"slot": Kit.ULTIMATE, "phase": W}]] + three + three + three + [[1.0, {}]]
		moves["walkult"] = moves.ult.map(func(q: Array) -> Array: return [q[0], q[1].merged({"move": Vector2(0, 0.55), "shown": q[1].get("shown", 0) | 1}, true)])
		moves["idle"] = [[9.5, {}]]
	if hero.key == "ines": # three blasts while she stands braced
		moves.ult = [[0.3, {}], [1.0, {"slot": Kit.ULTIMATE, "phase": W}], [0.7, {"slot": Kit.ULTIMATE, "phase": A, "shoot": true}], [0.7, {"slot": Kit.ULTIMATE, "phase": A, "shoot": true}], [0.05, {"shoot": true, "slot": Kit.ULTIMATE, "phase": A}], [1.0, {}]]
	if hero.key == "moda": # the minigun is no ability: what is seen of it, see abilities/moda_minigun.gd
		var fire := [[0.3, {}], [0.6, {"shown": 1}], [1.2, {"shown": 3, "shoot": true}], [0.8, {}]]
		moves["fire"] = fire
		moves["runfire"] = fire.map(func(q: Array) -> Array: return [q[0], q[1].merged({"move": Vector2(0, 1)})])
		moves["aimfire"] = [[0.3, {"shown": 3}], [0.7, {"shown": 3, "pitch": 1.3}], [0.7, {"shown": 3, "pitch": -1.3}], [0.4, {"shown": 3}]]
		moves["steam"] = [[0.4, {"shown": 3}], [1.4, {"shown": 4}], [0.6, {}]]
	if hero.key == "sella": # hangs under the seed head after her ultimate, and fills her bag
		var under := {"floating": true}
		for k in range(2, moves.ult.size()):
			moves.ult[k][1].merge(under)
		moves.ult += [[0.5, {"floating": true, "move": Vector2(1, 0)}], [0.7, {"floating": true, "move": Vector2(-1, 0)}], [0.8, {}]]
		moves["fill"] = [[0.3, {}], [1.3, {"filling": true}], [0.7, {}]]
		moves["runfill"] = [[0.5, {"move": Vector2(0, 1)}], [1.2, {"filling": true, "move": Vector2(0, 1)}], [0.7, {"move": Vector2(0, 1)}]]
		var toss: Array = moves.weapon.slice(1)
		moves["fillweapon"] = [[0.3, {}], [0.8, {"filling": true}]] + toss
		moves["altweapon"] = moves.alt.slice(0, 2) + toss
	if hero.key == "korda": # needles leave without an ability's phase; the other side of the tape; winding it back
		var there := {"far": true}
		var over := func(list: Array, more: Dictionary) -> Array: return list.map(func(q: Array) -> Array: return [q[0], q[1].merged(more)])
		moves["needles"] = [[0.3, {}], [1.3, {"needle": true}], [0.9, {}]]
		moves["runneedles"] = over.call(moves.needles, {"move": Vector2(0, 1)})
		moves["wind"] = [[0.3, {}], [1.4, {"winding": true}], [0.6, {}]]
		moves["farwind"] = over.call(moves.wind, there)
		moves["loop"] = [[0.3, {}], [0.3, {"slot": Kit.ONE, "phase": W}], [1.2, {}]]
		moves["lash"] = over.call([[0.3, {}], [0.117, {"slot": Kit.WEAPON, "phase": W}], [0.633, {"slot": Kit.WEAPON, "phase": R}], [0.117, {"slot": Kit.WEAPON, "phase": W}], [0.633, {"slot": Kit.WEAPON, "phase": R}], [0.6, {}]], there)
		moves["runlash"] = over.call(moves.lash, {"move": Vector2(0, 1)})
		moves["playback"] = over.call([[0.3, {}], [0.3, {"slot": Kit.TWO, "phase": W}], [1.2, {}]], there)
		moves["flipfar"] = [[0.3, {}], [0.2, {"slot": Kit.ALT, "phase": W}], [1.2, there]]
		moves["flipfirst"] = [[0.3, there], [0.2, {"slot": Kit.ALT, "phase": W, "far": true}], [1.2, {}]]
		moves["ult"] = [[0.3, {}], [1.5, {"slot": Kit.ULTIMATE, "phase": W}], [1.6, there]]
		for m: String in ["idle", "run", "back", "left", "right", "jump", "runjump", "fall", "hit", "staggered", "held", "slowed", "death", "won", "lost", "turn", "start", "aim"]:
			moves["far" + m] = over.call(moves[m], there)
		for m: String in ["weapon", "runweapon", "alt", "one", "two"]:
			moves.erase(m)
	if hero.key == "anka": # blow after blow, the magnet held and let go, the ram, and her heart turned over
		var blow := [[0.3833, {"slot": Kit.WEAPON, "phase": W}], [0.6167, {"slot": Kit.WEAPON, "phase": R}]]
		moves["weapon"] = [[0.2, {}]] + blow + blow + blow + [[0.9, {}]]
		moves["blow"] = [[0.2, {}]] + blow + [[0.9, {}]]
		moves["blows"] = [[0.2, {}]] + blow + blow + [[0.8, {}]]
		moves["runweapon"] = moves.weapon.map(func(q: Array) -> Array: return [q[0], q[1].merged({"move": Vector2(0, 1)})])
		moves["alt"] = [[0.2, {}], [0.2, {"slot": Kit.ALT, "phase": W}], [0.6, {"slot": Kit.ALT, "phase": A}], [0.5, {"slot": Kit.ALT, "phase": A, "caught": 0.6, "load": 0.6}], [0.5, {"slot": Kit.ALT, "phase": A, "caught": 1.0, "load": 1.0}], [1.2, {}]]
		moves["charge"] = [[0.2, {}], [0.3, {"slot": Kit.ONE, "phase": W}], [0.6, {"slot": Kit.ONE, "phase": A, "move": Vector2(0, 2)}], [0.8, {}]]
		moves["restart"] = [[0.2, {}], [1.6, {"die": true}], [2.0, {"die": true, "restart": true}], [1.6, {"back": true}]]
		moves.erase("one"); moves.erase("two"); moves.erase("ult")
	if hero.key == "mender": # over onto Pinto's feet and thrown on; sending him off, and having him back
		var hop := [[0.4, {"slot": Kit.ONE, "phase": A, "thrown": Vector3(0, 4.4, -8.0)}]]
		var on := [[0.78, {"jumped": true, "thrown": Vector3(0, 8.6, -12.0)}]]
		moves["one"] = [[0.3, {}]] + hop + on + [[0.7, {}]]
		moves["runone"] = moves.one.map(func(q: Array) -> Array: return [q[0], q[1].merged({"move": Vector2(0, 1)})])
		moves["ult"] = [[0.3, {}], [0.5, {"slot": Kit.ULTIMATE, "phase": W}], [1.6, {"away": true}], [1.4, {}]]
		moves["awayrun"] = [[0.6, {"away": true, "move": Vector2(0, 1)}], [0.6, {"move": Vector2(0, 1)}]]
		moves["idle"] = [[6.4, {}], [3.6, {}]]
	if hero.key == "reva": # his hand waits while the blade is away, and takes it back; dashing and Rush
		moves.weapon = [[0.3, {}], [0.12, {"slot": Kit.WEAPON, "phase": W}], [0.8, {"out": true}], [0.8, {}]]
		moves.runweapon = moves.weapon.duplicate(true)
		for p: Array in moves.runweapon:
			p[1]["move"] = Vector2(0, 1)
		var on := Vector2(0, 1)
		moves["dash"] = [[0.5, {"move": on}], [0.22, {"move": on, "dashing": true}], [0.6, {"move": on}]]
		moves["bump"] = [[0.5, {"move": on}], [0.10, {"move": on, "dashing": true}], [0.7, {"bumped": true}]]
		moves["rush"] = [[0.4, {"move": on}], [1.0, {"move": on, "rushing": true}], [0.5, {"move": on}]]


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	await process_frame
	Engine.max_fps = 0
	var headless := DisplayServer.get_name() == "headless"
	var folder := args[0]
	var key := args[1]
	var own := "own" in args
	var opts := {"every": "5", "cols": "8", "size": "240x300", "from": "side,front"}
	var wanted: PackedStringArray = []
	for a in args.slice(2):
		if "=" in a:
			opts[a.get_slice("=", 0)] = a.get_slice("=", 1)
		elif not a in ["own", "seen", "frames"]:
			wanted.append_array(a.split(","))
	var single := "frames" in args
	DirAccess.make_dir_recursive_absolute(folder)
	var hero: RefCounted = load("res://heroes/%s.gd" % key).make()
	hero.ready(0)
	_abilities(hero)
	if wanted.is_empty():
		wanted = PackedStringArray(moves.keys())
	var size := Vector2i(int(opts.size.get_slice("x", 0)), int(opts.size.get_slice("x", 1)))
	if own and opts.size == "240x300":
		size = Vector2i(480, 270)
	if single:
		size = Vector2i(1920, 1080)
	var world := Node3D.new()
	var views: Array[SubViewport] = []
	var cameras: Array[Camera3D] = []
	var wide := float(opts.get("fov", "75"))
	var angles: PackedStringArray = ["own"] if own and opts.from == "side,front" else PackedStringArray(opts.from.split(","))
	for i in angles.size():
		var v := SubViewport.new()
		v.size = size
		v.msaa_3d = Viewport.MSAA_4X
		v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(v)
		if i == 0:
			v.own_world_3d = true
			v.add_child(world)
		else:
			v.world_3d = views[0].find_world_3d()
		var c := Camera3D.new()
		c.fov = wide if own and angles[i] == "own" else 30
		v.add_child(c)
		c.current = true
		views.append(v)
		cameras.append(c)
	_room(world, "map" in args)
	if opts.has("dump"):
		dump = Dump.new(opts.dump)
	for m in wanted:
		if not moves.has(m):
			continue
		await _film(m, hero, key, own, folder, views, cameras, angles, world, opts, single, headless)
	if dump:
		dump.close()
	quit()


## Korda: which side of the tape plays, and a needle six times a second.
static func side_of_tape(body: Node3D, how: Dictionary, f: int) -> void:
	if body.far != how.get("far", false):
		body.turn_to(how.get("far", false))
	if how.has("needle") and f % 10 == 0:
		body.muzzle()


static func _spot(of: String) -> Vector3:
	var n := of.split_floats("_")
	return Vector3(n[0], n[1], n[2])


## A floor with squares half a metre wide, so a sliding foot shows.
func _room(world: Node3D, _map: bool) -> void:
	var Look: GDScript = load("res://desiri_look/look.gd")
	var we := WorldEnvironment.new()
	we.environment = Look.environment()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color("234a4c")
	world.add_child(we)
	var sun: DirectionalLight3D = Look.sun()
	world.add_child(sun)
	sun.rotation_degrees = Vector3(-46, -40, 0)
	sun.directional_shadow_max_distance = 30
	var floor_ := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(80, 80)
	floor_.mesh = plane
	var sh := Shader.new()
	sh.code = "shader_type spatial; varying vec3 w; void vertex(){ w = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz; } void fragment(){ vec2 g = abs(fract(w.xz * 2.0) - 0.5); float l = step(0.47, max(g.x, g.y)); ALBEDO = mix(vec3(0.16,0.24,0.24), vec3(0.30,0.42,0.42), l); ROUGHNESS = 1.0; SPECULAR = 0.0; }"
	var sm := ShaderMaterial.new()
	sm.shader = sh
	floor_.material_override = sm
	world.add_child(floor_)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	shape.shape = box
	shape.position.y = -0.5
	body.add_child(shape)
	world.add_child(body)


func _film(m: String, hero: RefCounted, key: String, own: bool, folder: String, views: Array[SubViewport], cameras: Array[Camera3D], angles: PackedStringArray, world: Node3D, opts: Dictionary, single: bool, headless: bool) -> void:
	seed(4)
	var p := Stub.new()
	p.is_local = own
	p.hero = hero
	p.view = Node3D.new()
	p.add_child(p.view)
	p.view.add_child(p.head)
	p.head.position.y = hero.eye
	world.add_child(p)
	var path := "res://heroes/%s_body.gd" % key
	var whole := not FileAccess.file_exists(path)
	var body: Node3D = load("res://heroes/%s_look.gd" % key if whole else path).new()
	body.player = p
	p.view.add_child(body)
	if whole:
		body.set_crew(Color("3d8bfd"))
	else:
		body.set_rim(load("res://desiri_look/look.gd").rim(true))
	if key == "korda" and not own and moves[m][0][1].get("far", false): # their other figure is the one to watch
		body.turn_to(true)
	var figure: Node3D = body.get("_figure") if whole else body.figure
	var clock := 1000.0
	var y := 0.0
	var vy := 0.0
	var frame := 0
	var shots: Array = []
	for v in views:
		shots.append([])
	var feet := {}
	for s: String in ["R", "L"]:
		var at: BoneAttachment3D = null
		var rest: Transform3D = figure.skeleton.get_bone_global_rest(figure.skeleton.find_bone("foot" + s))
		var toe: Vector3 = rest.affine_inverse() * Vector3(rest.origin.x * 1.1, 0.0, rest.origin.z - 0.13)
		var heel: Vector3 = rest.affine_inverse() * Vector3(rest.origin.x, 0.0, rest.origin.z + 0.02)
		feet[s] = {"f_rest": rest, "at": figure.mark("foot" + s), "toe": toe, "heel": heel, "was": Vector3.INF, "slid": 0.0, "steps": 0, "down": false, "worst": 0.0, "this": 0.0, "drift": 0.0, "downs": 0, "stood": false, "ball": Vector3.INF, "ball_at": Vector3.INF, "f": body.figure.mover.gait.feet[0 if s == "R" else 1] if not whole and not own else null}
	var every := int(opts.every)
	var lead := 30
	var hands := [] # how evenly each goes, in the body's own axes: [where, where, worst change of speed, when]
	for s: String in ["R", "L"]:
		hands.append([figure.skeleton.find_bone("hand" + s), Vector3.INF, Vector3.INF, 0.0, 0.0])
	var segments: Array = [[lead / 60.0, moves[m][0][1] if m in ["run", "back", "left", "right", "diag", "diagback", "slowed"] or m.begins_with("far") else {"far": moves[m][0][1].get("far", false)}]] + moves[m]
	var died := false
	for si in segments.size():
		var how: Dictionary = segments[si][1]
		var ticks := roundi(segments[si][0] * 60.0)
		for f in ticks:
			var want: Vector2 = how.get("move", Vector2.ZERO)
			p.view.rotation.y += how.get("spin", 0.0) * DT
			p.head.rotation.x = move_toward(p.head.rotation.x, how.get("pitch", 0.0), DT * 5.0)
			var wish := Basis(Vector3.UP, p.view.rotation.y) * Vector3(want.x, 0, -want.y) * 7.0
			var flat := Vector3(p.velocity.x, 0, p.velocity.z).move_toward(wish, (70.0 if y <= 0.0 else 20.0) * DT)
			if how.has("die"):
				flat = Vector3.ZERO
				if not died:
					died = true
					p.alive = false
					p.track.alive = false
					p.died.emit(0)
			if how.has("back") and f == 0:
				p.alive = true
				p.track.alive = true
				body.restarting = -1.0
			if how.has("restart") and f == 0:
				body.restarting = 0.0
			if "load" in body and how.has("load"):
				body.load = how.load
				if f == 0:
					body.caught(how.caught)
			elif "load" in body:
				body.load = 0.0
			if how.has("lift") and f == 0:
				y = how.lift
			if how.has("jump") and f == 0:
				vy = 7.0
			vy -= (22.0 if how.has("thrown") else 15.0) * DT
			if how.has("thrown"):
				flat = Basis(Vector3.UP, p.view.rotation.y) * Vector3(how.thrown.x, 0, how.thrown.z)
				if f == 0:
					vy = how.thrown.y
			if how.has("fly"):
				flat = Basis(Vector3.UP, p.view.rotation.y) * Vector3(how.fly.x, 0, how.fly.z)
				vy = how.fly.y
			for state: String in ["out", "dashing", "rushing", "floating", "filling", "winding", "jumped", "away"]:
				if state in body:
					body.set(state, how.get(state, false))
			if "home" in body: # the blade is back in his hand as this part ends
				body.home = (ticks - f) * DT if how.get("out", false) else 9.0
			if key == "korda":
				side_of_tape(body, how, f)
			if how.has("bumped") and f == 0:
				body.bump()
			if how.has("racked") and "racked" in body:
				body.racked = how.racked
			y += vy * DT
			if y <= 0.0:
				y = 0.0
				vy = 0.0
			p.grounded = y <= 0.0 and not how.has("fly") and not how.has("thrown")
			p.velocity = Vector3(flat.x, vy, flat.z)
			p.position += flat * DT
			p.position.y = y
			var slot: int = how.get("slot", -1)
			var phase: int = how.get("phase", 0)
			var act: int = ((slot + 1) | phase << 3 if slot >= 0 else 0) | how.get("flags", 0)
			p.kit.now = act
			if key == "lejen":
				p.kit.what = how.get("shown", 0)
				p.track.shown = p.kit.what
			p.track.act = act
			if how.has("hurt") and f == 0:
				p.hurt.emit(how.hurt)
			if how.has("shoot") and f == 0:
				p.shot.emit(p.head.global_position, p.head.global_position - p.head.global_basis.z * 20.0)
			p.reloading = how.has("reload")
			if how.has("end") and "ending" in body:
				body.won = p.crew if how.end > 0 else p.crew + 1
			var t := f * DT
			if slot >= 0 and hero.abilities.size() > slot and phase == R and false:
				pass
			if whole:
				body.show_act(act if p.alive else 0, clock)
			elif key == "koshen":
				body.show_act(slot, phase, t, DT, false)
			elif key == "moda":
				body.show_act(slot, phase, t, DT, how.get("shown", 0))
			else:
				body.show_act(slot, phase, t, DT)
			clock += 1.0
			var focus := p.position + Vector3(0, hero.body_height * 0.5 + (0.0 if y < 2.0 else 0.0), 0)
			for i in cameras.size():
				var c := cameras[i]
				var b := p.view.global_basis if single and not m in ["turn"] else Basis.IDENTITY
				match angles[i]:
					"own": c.global_transform = p.head.global_transform
					"zoom", "over", "under", "atleft", "atright": # what they hold themselves, from near by: at=right,up,back from the eyes, away=times as far
						var spot := p.head.global_transform * _spot(opts.get("at", "0.12_-0.25_-0.55"))
						var off: Vector3 = {"zoom": Vector3(-0.12, 0.25, 0.55), "over": Vector3(0, 0.8, 0.02), "under": Vector3(0, -0.8, 0.02), "atleft": Vector3(-0.8, 0.0, 0.0), "atright": Vector3(0.8, 0.0, 0.0)}[angles[i]]
						c.look_at_from_position(spot + p.head.global_basis * off * float(opts.get("away", "1")), spot)
					"side": c.look_at_from_position(focus + b * Vector3(5.0, 0.35, 0), focus)
					"front": c.look_at_from_position(focus + b * Vector3(-1.6, 0.35, -4.7), focus)
					"rear": c.look_at_from_position(focus + b * Vector3(2.6, 0.7, 4.3), focus)
					"close": c.look_at_from_position(focus + b * Vector3(-1.3, 0.75, -2.0), focus + Vector3(0, hero.body_height * 0.32, 0))
			await process_frame
			if not own:
				_feet(feet, p, frame >= lead)
				for h: Array in hands:
					var at: Vector3 = p.view.global_transform.affine_inverse() * (figure.skeleton.global_transform * figure.skeleton.get_bone_global_pose(h[0]).origin)
					var v: Vector3 = (at - h[1]) / DT if h[1] != Vector3.INF else Vector3.INF
					if h[2] != Vector3.INF and frame > lead and (v - h[2]).length() > h[3]:
						h[3] = (v - h[2]).length()
						h[4] = (frame - lead) * DT
					h[1] = at
					h[2] = v
			if dump and frame >= lead and (frame - lead) % every == 0:
				var eyes := {}
				for i in cameras.size():
					eyes[angles[i]] = [cameras[i].global_transform, cameras[i].fov]
				dump.picture(p, ("own-" if own else "") + m, eyes, "%.2f" % ((frame - lead) * DT))
			if frame >= lead and (frame - lead) % (every if not single else 2) == 0 and not headless:
				await RenderingServer.frame_post_draw
				for i in views.size():
					var img := views[i].get_texture().get_image()
					if single:
						img.save_jpg(folder.path_join("%s-%s-%04d.jpg" % [key, m, (frame - lead) / 2]), 0.9)
					else:
						shots[i].append(img)
			frame += 1
	var line := "%s %s %s" % ["FEET", key, m]
	var total := 0.0
	var steps := 0
	var worst := 0.0
	for s: String in feet:
		total += feet[s].slid
		steps += feet[s].steps
		worst = maxf(worst, feet[s].worst)
	if not own:
		print("HANDS %s %s  change of speed in one picture at most: right %.1f m/s at %.2f, left %.1f at %.2f" % [key, m, hands[0][3], hands[0][4], hands[1][3], hands[1][4]])
		print("%s  slide per step %.1f cm, worst %.1f cm, steps %d%s" % [line, total * 100.0 / maxf(1, steps), worst * 100.0, steps, _planted(feet)])
	if not single and not headless and shots[0]:
		var cols := int(opts.cols)
		var size: Vector2i = shots[0][0].get_size()
		var rows := ceili(shots[0].size() / float(cols))
		var sheet := Image.create(size.x * cols, size.y * rows * shots.size(), false, shots[0][0].get_format())
		for i in shots.size():
			for k in shots[i].size():
				sheet.blit_rect(shots[i][k], Rect2i(Vector2i.ZERO, size), Vector2i(k % cols * size.x, (k / cols * shots.size() + i) * size.y))
		sheet.save_jpg(folder.path_join("%s-%s%s.jpg" % [key, "own-" if own else "", m]), 0.9)
	if "won" in body:
		body.won = -1
	p.queue_free()
	await process_frame


## How far a foot moves from where it was put down until it is lifted again.
func _planted(feet: Dictionary) -> String:
	if feet.R.f == null:
		return ""
	return ", while planted %.1f cm in %d" % [(feet.R.drift + feet.L.drift) * 100.0 / maxf(1, feet.R.downs + feet.L.downs), feet.R.downs + feet.L.downs]


## The ball of a foot, counted from its bone.
func _ball(f: Dictionary) -> Vector3:
	var flat: Transform3D = f.f_rest
	return flat.affine_inverse() * (flat.origin - (f.f.ankle as Vector3))


func _feet(feet: Dictionary, p: Node3D, count: bool) -> void:
	for s: String in feet:
		var f: Dictionary = feet[s]
		var pose: Transform3D = f.at.global_transform
		if f.f != null:
			if f.ball_at == Vector3.INF: # the ball of the foot, on the foot
				f.ball_at = _ball(f)
			var ball: Vector3 = pose * (f.ball_at as Vector3)
			if f.f.down and f.stood and count:
				f.drift += Vector2(ball.x - f.ball.x, ball.z - f.ball.z).length()
			if f.f.down and not f.stood:
				f.downs += int(count)
			f.stood = f.f.down
			f.ball = ball
		var toe: Vector3 = pose * f.toe
		var heel: Vector3 = pose * f.heel
		var low := toe if toe.y < heel.y else heel
		var down := low.y < 0.03 and p.position.y < 0.01
		if down and f.down and count:
			# the part that is on the floor: whichever of the two moved least while both are near it
			var by := Vector2(low.x - (f.toe_was if toe.y < heel.y else f.heel_was).x, low.z - (f.toe_was if toe.y < heel.y else f.heel_was).z).length()
			f.slid += by
			f.this += by
			f.worst = maxf(f.worst, f.this)
		if down and not f.down:
			f.steps += int(count)
			f.this = 0.0
		f.down = down
		f.toe_was = toe
		f.heel_was = heel
