extends "res://tests/motion/bali_own_play.gd"
## Bali's whole kit for one film, at its real speed and with the game's own sound: each move through his eyes, then by
## somebody who stands beside it, and at last all of it in one go.
##   tests/motion/window.sh 170 <log> --fixed-fps 60 --resolution 1280x720 --write-movie <file.avi> res://tests/motion/bali_show.tscn -- --out=<folder> [--parts=...]
## Each part's first and last picture in the file is printed, for cutting.

const SHOWN := ["own_thrust", "out_thrust", "own_leap", "out_leap", "own_vault", "out_vault", "own_ult", "out_ult", "own_cord", "out_cord", "own_all"]

const People := preload("res://vfx/people.gd")
const Target := preload("res://heroes/reva_body.gd")
const MUCH := 5000

var _victim: int = Heroes.find("reva") # upright and, for the film, with nothing in the hand: the blows can be seen
var _from := 0
var _found := false
var _room := 0.0 # metres beside him for the camera


func _ready() -> void:
	super._ready()
	if not "--parts=" in " ".join(OS.get_cmdline_user_args()):
		_parts = SHOWN
	AudioServer.set_bus_mute(0, false)
	screen.size = Vector2i(1280, 720)
	var shown := TextureRect.new()
	shown.texture = screen.get_texture()
	shown.set_anchors_preset(Control.PRESET_FULL_RECT)
	shown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(shown)


func _process(_dt: float) -> void: # the film keeps the pictures
	pass


func _foe(where: Vector3) -> Player:
	var he: Player = Session.players.values().filter(func(p: Player) -> bool: return p.id < 0 and p.crew != Session.local.crew)[0]
	return _stand(he, where)


func _stand(he: Player, where: Vector3) -> Player:
	_put(he, _victim, where, at(0, 0, 1.4))
	he.health = MUCH # so that nobody falls before the end
	Session.server._seats[he.id].hp = MUCH
	return he


## Level, dry ground under the open sky with room for him to go his way: as much as there is for a camera beside it, and sun.
func _find_ground() -> void:
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	var room := func(a: Vector3, b: Vector3) -> float:
		var hit := Ground.ray(space, a, b)
		return a.distance_to(hit.position if hit else b)
	var inside := MapData.BOUNDS.grow(-0.6)
	var suns := main.find_children("*", "DirectionalLight3D", true, false).filter(func(l: DirectionalLight3D) -> bool: return l.visible)
	var sun: Vector3 = (suns[0] as Node3D).global_basis.z if suns else Vector3.UP
	var best := 0.0
	for step in 1500:
		var spot := Vector3((step % 75) * 2.0 - 74.0, 0, (step / 75) * 2.5 - 24.0)
		var hit := Ground.ray(space, spot + Vector3(0, 9, 0), spot - Vector3(0, 1, 0))
		if not hit or absf(hit.position.y) > 0.05:
			continue
		for i in 16:
			var w := Vector3.FORWARD.rotated(Vector3.UP, i / 2 * TAU / 8.0)
			var s := w.cross(Vector3.UP) * (1 if i % 2 else -1)
			if not inside.has_point(spot + w * 13.0 + Vector3.UP) or room.call(spot + Vector3(0, 0.5, 0), spot + Vector3(0, 0.5, 0) + w * 13.0) < 12.9:
				continue
			var least := 8.5
			var lit := 0
			for d in range(-1, 13, 2):
				for up: float in [1.7, 4.0]:
					var mid := spot + w * d + Vector3(0, up, 0)
					var out: float = room.call(mid, mid + s * 8.5)
					while out > 0.0 and not inside.has_point(mid + s * out):
						out -= 0.5
					least = minf(least, out)
				var under := Ground.ray(space, spot + w * d + Vector3(0, 3, 0), spot + w * d - Vector3(0, 1, 0))
				var chest := spot + w * d + Vector3(0, 1.0, 0)
				if not under or absf(under.position.y) > 0.1 or People.in_water(spot + w * d) or room.call(chest, chest + Vector3(0, 9, 0)) < 8.9:
					least = 0.0
				if least < 3.8:
					break
				lit += int(room.call(chest, chest + sun * 40.0) > 39.0)
			if least >= 3.8 and least * (1.0 + lit) > best:
				best = least * (1.0 + lit)
				_room = least
				base = spot
				fwd = w
				side = s
	print("ground ", base, " ", fwd, " ", side, " with ", _room, " m beside it")


func _roll() -> void:
	for body: Node in get_tree().root.find_children("*", "", true, false):
		if body.get_script() == Target:
			for mesh: MeshInstance3D in body.held.find_children("*", "MeshInstance3D", true, false):
				mesh.layers = 0
	_from = Engine.get_frames_drawn()


func _play(part: String, me: Player) -> void:
	var what := part.get_slice("_", 1)
	if part.begins_with("own"):
		var target := _foe(at(14, 5))
		await _ticks(50)
		await _do(what, me, target)
	else:
		await _seen(what, me)
	print("part %s %d %d" % [part, _from, Engine.get_frames_drawn()])


## By a camera that goes with him. He is another of our crew then.
func _seen(what: String, me: Player) -> void:
	var bots: Array = Session.players.values().filter(func(p: Player) -> bool: return p.id < 0)
	var he: Player = bots.filter(func(p: Player) -> bool: return p.crew == me.crew)[0]
	var target: Player = bots.filter(func(p: Player) -> bool: return p.crew != me.crew)[0]
	if not _found:
		_found = true
		_find_ground()
	_put(me, 0, base - fwd * 30.0 - side * 4.0, base - fwd * 50.0)
	_put(he, K, at(0), at(40, 0, 1.6))
	_stand(target, at(14, 5))
	var eye := Camera3D.new()
	var near := what in ["thrust", "ult"] # his whole body is what these are about
	eye.fov = 50 if near or what == "vault" else 58
	main.add_child(eye)
	eye.current = true
	var far := minf(_room - 0.4, 7.6 if what == "vault" else (3.5 if near else 4.5))
	var ahead := 1.5 if near else 2.4
	var high := 1.5 if near else 2.0
	var spot := [he.view.global_position]
	var follow := func() -> void:
		spot[0] = (spot[0] as Vector3).lerp(he.view.global_position, 0.16)
		var to: Vector3 = spot[0]
		eye.look_at_from_position(to + side * far + fwd * ahead + Vector3(0, high, 0), to + fwd * (1.1 if near else 1.6) + Vector3(0, 1.0 if near else 1.1, 0))
	get_tree().process_frame.connect(follow)
	await _ticks(70)
	await _do(what, he, target)
	get_tree().process_frame.disconnect(follow)
	eye.queue_free()
	me.camera.current = true


func _do(what: String, he: Player, target: Player) -> void:
	he.kit.reset()
	match what:
		"thrust":
			_stand(target, at(5.8))
			aims[he.id] = at(5.8, 0, 1.25)
			await _ticks(30)
			_roll()
			await _ticks(12)
			walks[he.id] = fwd
			await _ticks(28)
			walks.clear()
			await _press(he, Command.FIRE, 112)
			await _ticks(40)
		"leap":
			_stand(target, at(8.0))
			aims[he.id] = at(8.0, 0, 1.25)
			await _ticks(30)
			_roll()
			await _ticks(20)
			await _press(he, Command.ALT, 3)
			await _ticks(58)
			await _press(he, Command.FIRE, 76)
			await _ticks(45)
		"vault":
			_stand(target, at(9.5, 1.3)) # beside where he lands
			aims[he.id] = at(9.5, 0, 0.0)
			await _ticks(30)
			_roll()
			await _ticks(20)
			he.kit.charge = 1000000
			await _press(he, Command.ULTIMATE, 3)
			await _ticks(84)
			await _look(he, he.view.global_position + fwd * 6.0 + Vector3(0, 1.2, 0), 26)
			await _ticks(30)
		"ult":
			_stand(target, at(8.0))
			aims[he.id] = at(8.0, 0, 1.2)
			await _ticks(30)
			_roll()
			await _ticks(20)
			await _press(he, Command.ABILITY_1, 3)
			await _ticks(52)
			await _press(he, Command.ALT, 3) # after it, foot first
			await _ticks(56)
			await _near(he, target, 1.9)
			await _press(he, Command.FIRE, 66)
			await _ticks(8)
			await _near(he, target, 2.4) # near enough to take it out by hand
			await _press(he, Command.ABILITY_1, 3)
			await _ticks(70)
		"cord":
			aims[he.id] = at(16, 0, 1.0)
			await _ticks(30)
			_roll()
			await _ticks(20)
			await _press(he, Command.ABILITY_1, 3)
			await _ticks(70)
			walks[he.id] = side if he == Session.local else fwd
			await _ticks(30)
			walks.clear()
			he.kit.left[Kit.ONE] = mini(he.kit.left[Kit.ONE], 30) # not all of its six seconds: nobody fetches it, and it comes home by itself
			await _ticks(80)
		"all":
			_stand(target, at(8.0))
			aims[he.id] = at(8.0, 0, 1.25)
			await _ticks(30)
			_roll()
			await _ticks(20)
			await _press(he, Command.ALT, 3)
			await _ticks(50)
			await _press(he, Command.FIRE, 84)
			_stand(target, he.view.global_position + fwd * 9.0)
			await _ticks(20)
			aims[he.id] = target.view.global_position + Vector3(0, 0.6, 0)
			he.kit.charge = 1000000
			await _press(he, Command.ULTIMATE, 3)
			await _ticks(88)
			var next := he.view.global_position - fwd * 8.0 # and round to one behind him
			_stand(target, next)
			target.place(next, atan2(-fwd.x, -fwd.z))
			aims[target.id] = he.view.global_position + Vector3(0, 1.4, 0)
			await _look(he, next + Vector3(0, 1.2, 0), 30)
			await _ticks(10)
			await _press(he, Command.ABILITY_1, 3)
			await _ticks(50)
			await _press(he, Command.ALT, 3)
			await _ticks(56)
			await _near(he, target, 1.9)
			Session.server._seats[target.id].hp = 140
			await _press(he, Command.FIRE, 62)
			await _ticks(70)


func _near(he: Player, target: Player, far: float) -> void:
	for i in 120:
		var to := target.view.global_position - he.view.global_position
		aims[he.id] = target.view.global_position + Vector3(0, 1.15, 0)
		if Vector2(to.x, to.z).length() < far:
			break
		walks[he.id] = Vector3(to.x, 0, to.z).normalized()
		await _ticks(1)
	walks.clear()


## Turns to look there, as a hand on a mouse would.
func _look(he: Player, to: Vector3, ticks: int) -> void:
	var eye := he.view.global_position + Vector3(0, 1.6, 0)
	var from: Vector3 = (aims[he.id] as Vector3) - eye
	var way := to - eye
	var turn := wrapf(atan2(way.x, way.z) - atan2(from.x, from.z), -PI, PI)
	for i in ticks:
		var k := smoothstep(0.0, 1.0, (i + 1.0) / ticks)
		var yaw := atan2(from.x, from.z) + turn * k
		var pitch := lerpf(atan2(from.y, Vector2(from.x, from.z).length()), atan2(way.y, Vector2(way.x, way.z).length()), k)
		aims[he.id] = eye + Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * way.length()
		await _ticks(1)
	aims[he.id] = to
