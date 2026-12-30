extends "res://tests/abilities/rules_test.gd"
## The slide check of PLACEMENT.md: a body pushed along every wall never stops or hops, and one that runs over the
## open ground is not held up by something it should walk over. Ten players at a time, nothing but the keys.
##   tests/hill/slide.sh               all of it
##   godot ... -- --part=0/4           a quarter of the places
##   godot ... -- --loose              with floor_block_on_wall off. As it is (on), the engine stops a body dead when one
##                                     step meets two walls, or a wall and ground that leans into it: that is the
##                                     player's own setting and no map can avoid it. What still stops then is the map's.

const REACH := 1.1 ## a wall this near to a place is pushed along
const PUSH := 54 ## ticks along each wall
const SPAN := 9 ## ticks looked at together
const HOP := 0.10 ## metres up in one tick with no key for it: a slope gives 0.08 at most

var ground: Terrain
var finds: Array[Dictionary] = []


func _init() -> void:
	where = OS.get_environment("MAP") if OS.get_environment("MAP") else "hill"
	parts = ["walls", "open"]


func fresh() -> void:
	super()
	ground = MapData.terrain
	ground.rooms_dug = true


## One body on its way: where from, the way it is pushed, the way it ought to get on.
class Try:
	var at: Vector3
	var wish: Vector3
	var along: Vector3
	var fair: float ## share of the run speed to be had along the way
	var p: Player
	var last: Vector3
	var mark: Vector3
	var done := false


func _places() -> PackedVector3Array:
	var all := PackedVector3Array() # every second cell a body can be on, right up to the walls
	for iz in range(0, ground._nz, 2):
		for ix in range(0, ground._nx, 2):
			var c := iz * ground._nx + ix
			for i in range(ground._starts[c], ground._starts[c + 1]):
				if ground._marks[i] == Terrain.OUT:
					all.append(Vector3((ground._x0 + ix + 0.5) * Terrain.CELL, ground._ys[i], (ground._z0 + iz + 0.5) * Terrain.CELL))
	var out := PackedVector3Array()
	var part := 0
	var of := 1
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--part="):
			part = a.trim_prefix("--part=").get_slice("/", 0).to_int()
			of = a.get_slice("/", 1).to_int()
	for i in all.size():
		if all[i].x < 1.0 and i % of == part: # the other half is the same turned round
			out.append(all[i])
	return out


func _ray(from: Vector3, by: Vector3) -> Dictionary:
	return ground.space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + by, 1))


func _walls() -> void:
	var tries: Array[Try] = []
	for at in _places():
		var best := {}
		var far := REACH
		for h: float in [0.35, 0.9, 1.5]:
			for k in 16:
				var hit := _ray(at + Vector3(0, h, 0), Vector3.RIGHT.rotated(Vector3.UP, k * TAU / 16) * REACH)
				if hit and absf(hit.normal.y) < 0.3 and hit.position.distance_to(at + Vector3(0, h, 0)) < far:
					far = hit.position.distance_to(at + Vector3(0, h, 0))
					best = hit
		if best.is_empty():
			continue
		var n := Vector3(best.normal.x, 0, best.normal.z).normalized()
		for side: float in [-1.0, 1.0]:
			var t := Try.new()
			t.at = at
			t.along = n.cross(Vector3.UP) * side
			t.wish = (t.along - n * 0.8).normalized()
			t.fair = t.wish.dot(t.along)
			tries.append(t)
	_go(tries, true)
	_tell("walls", tries.size())


func _open() -> void:
	var tries: Array[Try] = []
	var i := 0
	for at in _places():
		i += 1
		var t := Try.new()
		t.at = at
		t.along = Vector3.RIGHT.rotated(Vector3.UP, i * 2.39996)
		t.wish = t.along
		t.fair = 1.0
		tries.append(t)
	_go(tries, false)
	_tell("open", tries.size())


func _go(tries: Array[Try], pushed: bool) -> void:
	var bodies: Array[Player] = []
	for i in Session.MAX_PLAYERS:
		bodies.append(someone(i % 2, tries[0].at))
		if "--loose" in OS.get_cmdline_user_args():
			bodies[i].floor_block_on_wall = false
	var rows := ceili(tries.size() / float(bodies.size()))
	for r in rows:
		var now: Array[Try] = []
		for b in bodies.size():
			if r + b * rows < tries.size():
				var t := tries[r + b * rows]
				t.p = bodies[b]
				t.p.velocity = Vector3.ZERO
				t.p.place(t.at + Vector3(0, 0.03, 0), 0)
				now.append(t)
		for k in PUSH:
			for t in now:
				t.last = t.p.global_position
				if k % SPAN == 0:
					t.mark = t.last
				aims[t.p.id] = t.p.eye() + t.wish * 30.0
				keys[t.p.id] = 0 if t.done else Command.FORWARD
			run(1)
			for t in now:
				if t.done:
					continue
				var here := t.p.global_position
				if k > 3 and here.y - t.last.y > HOP:
					t.done = true
					_found("hop", t, here, here.y - t.last.y)
				elif k >= SPAN * 2 and k % SPAN == SPAN - 1 and (here - t.mark).dot(t.along) < 0.25 * t.fair * Tuning.RUN_SPEED * SPAN / 60.0:
					t.done = true
					if _held(t, here, pushed):
						_found("stop", t, here, 0.0)
	for p in bodies:
		Session._drop(p.id)


## It stands still. Is it held by something a body beside it would not be held by? Then it is caught on something.
func _held(t: Try, here: Vector3, pushed: bool) -> bool:
	for i in t.p.get_slide_collision_count(): # a closed gate or the door of a spawn room is there to stop it
		if t.p.get_slide_collision(i).get_collider().name.begins_with("Barriers"):
			return false
	if pushed and _head_on(t):
		return false
	var body := CapsuleShape3D.new()
	body.radius = Tuning.PLAYER_RADIUS - 0.02
	body.height = Tuning.PLAYER_HEIGHT - 0.4
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = body
	q.collision_mask = 1 | MapData.FENCE
	# the same way, a hand's breadth further from the wall or from the floor: open for a metre?
	var offs: Array[Vector3] = [Vector3.UP * 0.32]
	if pushed:
		offs.append((t.along * t.fair - t.wish).normalized() * 0.12)
	for off in offs:
		q.transform = Transform3D(Basis.IDENTITY, here + off + Vector3(0, 0.12 + Tuning.PLAYER_HEIGHT / 2, 0))
		q.motion = t.along * 1.0
		if ground.space.intersect_shape(q, 1).is_empty() and ground.space.cast_motion(q)[0] > 0.98:
			return true
	return false


## It has left its wall and runs straight at the end of another one: that stops anybody.
func _head_on(t: Try) -> bool:
	var wall := (t.along * t.fair - t.wish).normalized()
	if t.p.test_move(t.p.global_transform, -wall * 0.06):
		var hit := t.p.move_and_collide(-wall * 0.06, true)
		if hit and hit.get_normal().dot(wall) > 0.9:
			return false # it still has its wall beside it: caught on something that sticks out of that
	for i in t.p.get_slide_collision_count():
		var n := t.p.get_slide_collision(i).get_normal()
		if absf(n.y) < 0.3 and n.dot(t.wish) < -cos(t.p.wall_min_slide_angle + 0.09):
			return true
	return false


func _found(kind: String, t: Try, at: Vector3, high: float) -> void:
	var by := ""
	for i in t.p.get_slide_collision_count():
		var c := t.p.get_slide_collision(i)
		by += "  %s %.2v at %.2v" % [c.get_collider().name, c.get_normal(), c.get_position() - at]
	finds.append({"kind": kind, "at": at, "along": t.along, "high": high, "by": by, "from": t.at})


func _tell(part: String, n: int) -> void:
	var places: Array[Dictionary] = []
	for f in finds:
		if places.all(func(p: Dictionary) -> bool: return p.kind != f.kind or p.at.distance_to(f.at) > 0.6):
			places.append(f)
	for kind: String in ["stop", "hop"]:
		var some := places.filter(func(p: Dictionary) -> bool: return p.kind == kind)
		for f in some:
			print("  find %s %s %.2v along %.1v high %.2f from %.2v%s" % [part, kind, f.at, f.along, f.high, f.from, f.by])
		check(some.is_empty(), "%s: %d places %s a body in %d runs" % [part, some.size(), "stop" if kind == "stop" else "throw up", n])
	finds.clear()
