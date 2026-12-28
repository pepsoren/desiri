extends Node3D
## Draws what the new healer puts in the world: gobs of spit and quills in the air, quills standing in walls and in
## people, the leap, the run of the creature and what its quills do. Made once by things_view.gd. Single moments are in
## vfx/book_mender.gd.

const Kit := preload("res://abilities/kit.gd")
const Ability := preload("res://abilities/ability.gd")
const Fetch := preload("res://abilities/mender_fetch.gd")
const Quill := preload("res://abilities/mender_quill.gd")
const State := preload("res://abilities/mender_state.gd")
const Buddy := preload("res://heroes/mender_buddy.gd")
const Player := preload("res://player/player.gd")
const Gun := preload("res://player/gun.gd")
const Aim := preload("res://abilities/aim.gd")
const Lob := preload("res://abilities/lob.gd")
const Shape := preload("res://abilities/shape.gd")
const Vfx := preload("res://vfx/vfx.gd")
const Ink := preload("res://vfx/ink.gd")
const Draw := preload("res://vfx/kit.gd")
const People := preload("res://vfx/people.gd")

const BAD := Color("ff3b30") # where it cannot go
const JOINS := 7.0 # ticks in which a shot drawn from the mouth joins the line it really flies
const TAIL := 12.0 # ticks of its way a gob drags behind it
const STAYS := 4.0 # seconds a quill stands in a wall
const MOST := 90 # quills standing about, the oldest go first
const LATE := 30.0 # ticks after which what happened is old news
const BEAT := 1.15 # seconds between two swallows of a quill in a friend
const LOW := 30 # quills of a burst that fly along the ground
const MARKS := 6 # quills at the edge of the view of who has them in them: one goes as each sixth of the time is up
const SIGN := 3 # quills over the head of somebody who takes more damage: one falls off as each third of it is up
const INK := Color("12141f") # round that sign

var view: Node3D # things_view.gd

var _shots := [] # {slot, born, from, way, start, a: the ability, own, side, off, quill, end, met, hidden, until}
var _stand := [] # quills in stone: [at, way, size, born, until, turn]
var _runs := {} # Thing -> {buddy, area, rim, foot, burst}
var _in := {} # Thing of somebody with quills in them -> {..}
var _jumps := {} # slot -> {hop, jump, was}
var _circle: Draw.Piece # while he aims


func _ready() -> void:
	Session.told.connect(_on_told)


## The time the others are drawn at.
func _their_now() -> float:
	return Session.client.view_tick if Session.client else view.now()


func _process(_dt: float) -> void:
	if Draw.off or not Vfx.stage:
		_draw_buddies(view.now())
		return
	var now: float = view.now()
	_draw_buddies(now)
	_draw_shots()
	_draw_standing()
	_draw_runs(now)
	_draw_people(now)
	_draw_leaps()
	_draw_aim()


# ---- spit and quills in the air

func _on_told(kind: String, data: Array) -> void:
	match kind:
		"mender_spit", "mender_quill":
			_throw(data, kind == "mender_quill")
		"mender_spit_end", "mender_quill_end":
			for r: Dictionary in _shots:
				if r.slot == data[0] and r.born == data[1] and r.quill == (kind == "mender_quill_end"):
					r.end = data[2]
					r.met = data[3]
					r.until = Time.get_ticks_msec() * 0.001 + 0.5 # not waiting for one it never reaches


func _throw(data: Array, quill: bool) -> void:
	var p: Player = Session.by_slot(data[0])
	if not p or p.hero.key != "mender":
		return
	var own: bool = p.is_local
	var from: Vector3 = data[2]
	var off := _mouth(p) - from
	_shots.append({slot = data[0], born = data[1], from = from, way = data[3], start = float(data[4]), a = p.hero.abilities[Kit.ALT if quill else Kit.WEAPON],
			own = own, side = view._color(p.crew), crew = p.crew, off = off, speed = float(data[5]) if data.size() > 5 else p.hero.abilities[Kit.ALT if quill else Kit.WEAPON].speed, quill = quill, end = Vector3.INF, met = "", hidden = false, until = 0.0})
	Vfx.play("mender_quill" if quill else "mender_spit", from + off, {"way": data[3], "own": own, "side": view._color(p.crew)})


## The creature's mouth, as it is drawn.
func _mouth(p: Player) -> Vector3:
	var look: Node = p.look_node()
	if look and look.has_method("mouth") and look.is_node_ready():
		var at: Vector3 = look.mouth()
		if at.is_finite():
			return at
	if p.is_local and p.camera:
		return p.camera.global_transform * Vector3(0.24, -0.15, -0.55)
	return p.view.global_transform * Vector3(-0.36, p.hero.eye - 0.08, -0.35)


## Where it is drawn at that age.
func _where(r: Dictionary, age: float) -> Vector3:
	var line := Lob.at(r.from, r.way, r.speed, r.a.gravity, maxf(0.0, age))
	var k := clampf(1.0 - age / JOINS, 0.0, 1.0)
	return line + r.off * k * k


func _draw_shots() -> void:
	var keep := []
	for r: Dictionary in _shots:
		if _fly(r):
			keep.append(r)
	_shots = keep


## One frame of one shot. False once it is over.
func _fly(r: Dictionary) -> bool:
	var age: float = (view.now() if r.own else _their_now()) - r.start
	if age < 0.0:
		return true
	var clock := Time.get_ticks_msec() * 0.001
	var at := Lob.at(r.from, r.way, r.speed, r.a.gravity, age)
	var way := Lob.way_at(r.way, r.speed, r.a.gravity, age).normalized()
	if r.end != Vector3.INF: # the server has said where: it stops when it gets there
		var there := Vector2(r.end.x - r.from.x, r.end.z - r.from.z).length()
		if r.hidden or there < 0.5 or clock > r.until or r.met == "magnet" or Vector2(at.x - r.from.x, at.z - r.from.z).length() >= there - 0.15:
			_ended(r, r.end, r.met, way)
			return false
	if r.hidden:
		return clock < r.until
	if age > 240.0 or at.distance_to(r.from) > r.a.reach:
		_ended(r, at, "", way)
		return false
	var was := Lob.at(r.from, r.way, r.speed, r.a.gravity, maxf(0.0, age - 1.0))
	var stop := Lob.wall(get_world_3d().direct_space_state, was, at)
	if stop != at:
		_ended(r, stop, "wall", way)
		return false
	if _met(r, was, at): # out of sight until the server says what became of it
		r.hidden = true
		r.until = clock + 0.5
		return true
	if r.quill:
		_draw_quill(r, age, way)
	else:
		_draw_spit(r, age, way)
	return true


## Whether anything but stone is in the way of it here.
func _met(r: Dictionary, was: Vector3, at: Vector3) -> bool:
	var now: float = view.now()
	if Session.cart.blocks(was, at, now) >= 0.0 or Session.things.screen(r.crew, was, at, int(now), now)[0] < INF:
		return true
	for t: RefCounted in Session.things.walls(int(now)):
		if Shape.cross_bell(was, at, t.pos, t.ability.thing_radius, t.ability.thing_height) >= 0.0:
			return true
	if not r.quill and Aim.drawn_magnet(r.crew, was, at, 0.16)[0] < INF:
		return true
	for q: Player in Session.players.values():
		if q.slot != r.slot and (q.crew == r.crew) == r.quill and _to_be_seen(q):
			if Gun.body_hit(was, at, _feet(q), q.hero.body_radius + 0.16, q.hero.body_height) >= 0.0:
				return true
	return false


## A heavy wet lump, raw inside: it wobbles, drags a lumpy string that sags behind it, and loses drops. The string lies on
## the way it came, so the whole arc is seen; a thin outer edge says whose it is.
func _draw_spit(r: Dictionary, age: float, way: Vector3) -> void:
	var stage: Draw = Vfx.stage
	var eye: Vector3 = stage.eye()
	var at := _where(r, age)
	var size := 0.42 * _bulk(r, at, 15.0)
	var last := at
	var a := size * 0.50
	const STEPS := 7
	for i in STEPS:
		var back := minf(age, TAIL * (i + 1.0) / STEPS)
		var next := _where(r, age - back) - Vector3(0, 0.0016 * back * back * (1.0 + 0.4 * sin(r.born + i * 2.1)), 0) # it sags
		if next.distance_to(last) < 0.02:
			break
		var b := 0.36 * _bulk(r, next, 15.0) * (1.0 - (i + 1.0) / STEPS) * (0.60 if i % 2 else 0.17) # thick and thin by turns
		stage.cord(_behind(next, eye), _behind(last, eye), Vector2(b * 1.12, a * 1.12) + Vector2.ONE * 0.022 * _bulk(r, next, 15.0), r.side, 0.0, Draw.SOLID, 0.0, 0.0, i * 0.31)
		stage.cord(next, last, Vector2(b, a) + Vector2.ONE * 0.006, Ink.MENDER, 0.0, Draw.SOLID, 0.0, 0.0, i * 0.31)
		last = next
		a = b
	var beat := floorf(age / 4.0)
	var wobble := 0.20 * sin(age * 0.8 + r.born)
	stage.still(Draw.SPLAT, _behind(at, eye), size * 1.75, r.side, 0.0, fmod(beat * 0.37, 1.0))
	stage.still(Draw.SPLAT2, at, size * (1.62 + wobble), Ink.MENDER, 0.0001, fmod(beat * 0.37 + 0.2, 1.0))
	stage.still(Draw.SPLAT, (at + way * size * 0.12).move_toward(eye, 0.05), size * (0.95 - wobble), Ink.MENDER_CORAL, 0.02, fmod(beat * 0.61, 1.0))
	stage.still(Draw.DROP, (at + Vector3(0, size * 0.16, 0)).move_toward(eye, 0.07), size * 0.30, Ink.QUILL, 0.9, 0.0, 0.0, false, way, 1.3) # the wet of it
	if stage.clock > r.get("drip", 0.0):
		r.drip = stage.clock + 0.04
		stage.bit(Draw.SPLAT, at - way * size * 0.6, way * 5.0 + Vector3(randf_range(-0.8, 0.8), randf_range(-0.6, 0.8), randf_range(-0.8, 0.8)), Vector2(0.40, 0.18) * size, 0.45, Ink.MENDER, 0.05, {"pull": 12.0, "drag": 2.0})


## A hair further from the eye: under what is drawn at `at`.
static func _behind(at: Vector3, eye: Vector3) -> Vector3:
	return eye + (at - eye) * 1.02


## How big to draw a part of a shot at `at`: larger far off, and smaller just out of one's own
## shoulder or right past one's face.
func _bulk(r: Dictionary, at: Vector3, from: float) -> float:
	var metres := at.distance_to(Vfx.stage.eye())
	return clampf(metres / from, 1.0, 2.1) * clampf(metres / (6.0 if r.own else 4.0), 0.10, 1.0)


## Slim, straight and fast: the thing itself, turning about its length, and a short dry stroke behind it.
func _draw_quill(r: Dictionary, age: float, way: Vector3) -> void:
	var stage: Draw = Vfx.stage
	var eye: Vector3 = stage.eye()
	var at := _where(r, age)
	var big := _bulk(r, at, 13.0)
	stage.stuck(Draw.QUILL, at, _turn(way, age * 0.5), 0.95 * big, Ink.QUILL)
	var tail := _where(r, age - minf(age, 4.0))
	if tail.distance_to(at) > 0.1:
		stage.cord(_behind(tail, eye), _behind(at, eye), Vector2(0.02, 0.085) * big, r.side, 0.0, Draw.TORN)
		stage.cord(tail.lerp(at, 0.35), at, Vector2(0.01, 0.055) * big, Ink.QUILL, 0.9, Draw.SOLID)


static func _turn(way: Vector3, round_ := 0.0) -> Quaternion:
	return Quaternion(Vector3.UP, way.normalized()) * Quaternion(Vector3.UP, round_) if way.y > -0.999 else Quaternion(Vector3.RIGHT, PI)


func _ended(r: Dictionary, at: Vector3, met: String, way: Vector3) -> void:
	var stage: Draw = Vfx.stage
	var hit := {}
	if met == "wall":
		var query := PhysicsRayQueryParameters3D.create(at - way * 0.4, at + way * 0.4, Lob.MASK)
		hit = get_world_3d().direct_space_state.intersect_ray(query)
	var out: Vector3 = hit.normal if hit else -way
	var more := {"way": out, "came": way, "side": r.side, "solid": not hit.is_empty(), "own": false}
	if not r.quill:
		if met == "player":
			for q: Player in Session.players.values(): # in one's own eyes there is nothing to see of it
				more.own = more.own or q.is_local and q.crew != r.crew and at.distance_to(_feet(q) + Vector3(0, 1.0, 0)) < 1.4
			Vfx.play("mender_spit_hit", at, more)
		elif met:
			Vfx.play("mender_splat", hit.position if hit else at, more)
		return
	if met == "player": # it is drawn in them as soon as the server's Thing is here
		return
	var wet: bool = hit and hit.normal.y > 0.7 and People.in_water(hit.position)
	if hit and not wet:
		Vfx.play("mender_quill_wall", hit.position, more)
		_plant(hit.position, (way + Vector3(0, 0.5 if absf(hit.normal.y) < 0.6 else 0.0, 0)).normalized(), 0.85 * sqrt(stage.far_big(hit.position)), STAYS) # it hangs, or who threw it would only see its end
	else:
		stage.scrap(Draw.QUILL, at, way * -1.2 + Vector3(0, 2.0, 0) if met else way * 9.0, 0.85, 1.3, Ink.QUILL, stage.floor_at(at, 8.0).y, {"spin": 9.0})


# ---- quills that stand in stone

## It has gone in at `at` along `way`, a fifth of its length deep.
func _plant(at: Vector3, way: Vector3, size: float, seconds: float, late := 0.0) -> void:
	if _stand.size() >= MOST:
		_stand.pop_front()
	var born: float = Vfx.stage.clock + late
	_stand.append([at - way * size * 0.30, way, size, born, born + seconds, _turn(way, born * 7.0)])


func _draw_standing() -> void:
	var stage: Draw = Vfx.stage
	var eye := get_viewport().get_camera_3d()
	var keep := []
	for q: Array in _stand:
		if stage.clock >= q[4]:
			continue
		keep.append(q)
		var age: float = stage.clock - q[3]
		if age < 0.0 or eye and not eye.is_position_in_frustum(q[0]):
			continue
		var turned: Quaternion = q[5]
		if age < 0.7: # it still shivers
			var side: Vector3 = q[1].cross(Vector3.UP if absf(q[1].y) < 0.9 else Vector3.RIGHT).normalized()
			turned = _turn(q[1] + side * 0.16 * exp(-age * 7.0) * sin(age * 75.0), q[3] * 7.0)
		stage.stuck(Draw.QUILL, q[0], turned, q[2] * clampf((q[4] - stage.clock) / 0.5, 0.0, 1.0), Ink.QUILL)
	_stand = keep


# ---- the leap

func _draw_leaps() -> void:
	for p: Player in Session.players.values():
		if p.hero.key != "mender":
			_jumps.erase(p.slot)
			continue
		var at := _feet(p)
		if not _jumps.has(p.slot):
			_jumps[p.slot] = {hop = false, jump = false, was = at, way = Vector3.FORWARD, next = 0.0}
		var j: Dictionary = _jumps[p.slot]
		var act: int = p.kit.act() if p.is_local else p.track.act
		var there: bool = _alive(p) and p.view.is_visible_in_tree()
		var jump: bool = there and State.shown_of(p) & State.JUMPED != 0
		var hop: bool = there and not jump and act & Kit.ACT_SLOT == Kit.ONE + 1 and (act & Kit.ACT_PHASE) >> 3 == Ability.Phase.ACTIVE
		var moved: Vector3 = (at - j.was) * Vector3(1, 0, 1)
		if moved.length() > 0.04 and moved.length() < 2.0:
			j.way = moved.normalized()
		elif hop and not j.hop:
			j.way = -p.view.global_basis.z
		var more := {"way": j.way, "side": view._color(p.crew), "own": p.is_local}
		var floor_: Vector3 = Vfx.stage.floor_at(at, 3.0) if jump != j.jump or hop and not j.hop else at
		if hop and not j.hop:
			Vfx.play("mender_leap", floor_, more)
		if jump and not j.jump:
			more.way = -p.view.global_basis.z
			Vfx.play("mender_bound", floor_, more)
		elif j.jump and not jump and there:
			Vfx.play("mender_down", floor_, more)
		if (jump or hop) and Vfx.stage.clock > j.next and at.distance_to(j.get("last", at)) < 2.5:
			j.next = Vfx.stage.clock + 0.04
			if j.has("last") and jump and at.distance_to(j.last) > 0.1:
				Vfx.play("mender_trail", at, {"from": j.last, "side": more.side})
			j.last = at
		elif not jump and not hop:
			j.erase("last")
		j.hop = hop
		j.jump = jump
		j.was = at


# ---- the creature on its own

func _draw_buddies(now: float) -> void:
	for t: RefCounted in Session.things.all:
		if t.ability is Fetch and Fetch.is_run(t) and now < t.gone and not _runs.has(t):
			var b := Buddy.new()
			b.run = t
			add_child(b)
			_runs[t] = {"buddy": b, "foot": 0.0, "burst": now > t.lands + LATE}
	for t: RefCounted in _runs.keys():
		if now >= t.gone or t not in Session.things.all:
			_runs[t].buddy.queue_free()
			if _runs[t].get("area"):
				_runs[t].area.let_go(Vfx.stage.clock, 0.15)
			_runs.erase(t)
		else:
			_runs[t].buddy.follow(now)


## The circle it will go off in, for everyone from the moment it runs: the rim is its crew's, it fills up as the creature
## comes nearer, and strokes stand up round it so that it is seen over cover and from inside.
func _draw_runs(now: float) -> void:
	var stage: Draw = Vfx.stage
	for t: RefCounted in _runs:
		var run: Dictionary = _runs[t]
		var side: Color = view._color(t.crew)
		if now >= t.lands:
			if run.get("area"):
				run.area.let_go(stage.clock, 0.12)
				run.area = null
			if not run.burst:
				run.burst = true
				_burst(t, side)
			continue
		if not run.has("area"):
			run.area = stage.mark(Draw.AREA, t.pos, Fetch.RADIUS, 0.0, {"tint": Ink.MENDER_CORAL, "crew": side})
			run.rim = []
			for i in 12:
				var foot: Vector3 = t.pos + Vector3.RIGHT.rotated(Vector3.UP, (i + 0.25 * sin(i * 2.7)) * TAU / 12.0) * Fetch.RADIUS
				foot = stage.floor_at(foot + Vector3(0, 1.2, 0), 4.0)
				run.rim.append(foot if absf(foot.y - t.pos.y) < 1.8 else Vector3.INF)
		var share := clampf((now - t.born) / maxf(1.0, t.lands - t.born), 0.0, 1.0)
		run.area.put("fill", share)
		for i: int in run.rim.size():
			var foot: Vector3 = run.rim[i]
			if foot != Vector3.INF:
				var out: Vector3 = ((foot - t.pos) * Vector3(1, 0, 1)).normalized()
				var along := out.cross(Vector3.UP)
				var far := clampf(foot.distance_to(stage.eye()) / 13.0, 1.0, 1.9)
				for k in 3: # a tuft of three hairs that stands up more and more, as on its back
					var high: float = (0.30 + 0.75 * share) * [0.7, 1.0, 0.55][(k + i) % 3] * minf(1.0, (now - t.born) / 8.0) * (1.0 + 0.10 * sin(now * 0.9 + i + k * 2.0) * share)
					var root := foot + along * (k - 1) * 0.17 * far
					stage.cord(root, root + (Vector3.UP + out * 0.35 + along * (k - 1) * 0.22) * high * far, Vector2(0.075, 0.012) * far, side, 0.0, Draw.SOLID, 0.0, 0.0, i * 0.13)
		# its feet: a puff at every stride, a bigger one where it jumps
		var place := Fetch.place(t, now)
		var way: Vector3 = ((t.pos - Fetch.start(t)) * Vector3(1, 0, 1)).normalized()
		var since: float = (now - t.born) / 60.0
		if not run.has("off"): # off the arm, where he is drawn first
			run.off = true
			var by: Player = Session.by_slot(t.owner)
			if since < 0.25 and not (by and by.is_local): # his own is played at the kick, see heroes/mender_look.gd
				var under: Vector3 = stage.floor_at(run.buddy.global_position + Vector3(0, 0.3, 0), 4.0)
				Vfx.play("mender_off", run.buddy.global_position + Vector3(0, 0.25, 0) - way * 0.35, {"way": way, "side": side, "floor": under.y})
		if place.up > 0.0:
			if not run.has("up"):
				run.up = true
				run.down = true
				Vfx.play("mender_pounce", stage.floor_at(place.at + Vector3(0, 1.5, 0), 6.0), {"way": way})
		elif since < Buddy.DOWN: # still in the air
			run.foot = Fetch._flat(place.at, Fetch.start(t)) + 0.6
		elif not run.has("down"):
			run.down = true
			if since < Buddy.DOWN + 0.25:
				Vfx.play("mender_ground", stage.floor_at(run.buddy.global_position + Vector3(0, 1.5, 0), 6.0), {"way": way})
		elif Fetch._flat(place.at, Fetch.start(t)) > run.foot:
			run.foot += 0.95
			run.left = not run.get("left", false)
			var foot: Vector3 = run.buddy.global_position + way.cross(Vector3.UP) * (0.16 if run.left else -0.16)
			Vfx.play("mender_paw", stage.floor_at(foot + Vector3(0, 1.5, 0), 6.0), {"way": way})


## Where each quill comes to rest is worked out once: in a wall, in the ground, or against something that throws it off.
func _burst(t: RefCounted, side: Color) -> void:
	var stage: Draw = Vfx.stage
	var from: Vector3 = t.pos + Vector3(0, Fetch.HIGH, 0)
	var space := get_world_3d().direct_space_state
	var rays := []
	for i in Vfx.some(LOW):
		var a := (i + randf_range(-0.42, 0.42)) * TAU / Vfx.some(LOW)
		var reach := Fetch.RADIUS * (randf_range(0.80, 1.02) if i % 3 else randf_range(0.45, 0.75))
		var to := from + Vector3(cos(a) * reach, randf_range(-0.6, 0.8) if i % 4 else randf_range(1.0, 2.4), sin(a) * reach)
		var way := (to - from).normalized()
		var stop := Lob.wall(space, from, to)
		if _solid(from, stop):
			stage.scrap(Draw.QUILL, stop - way * 0.3, -way * 2.0 + Vector3(0, 2.0, 0), 0.6, 1.4, Ink.QUILL, t.pos.y)
			rays.append(stop)
			continue
		rays.append(stop)
		if stop != to:
			_plant(stop, way, randf_range(0.55, 0.85), randf_range(2.6, 4.2), 0.10)
			continue
		var down := (way + Vector3(0, -randf_range(0.7, 1.6), 0)).normalized() # spent, it comes down slanting
		var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(stop, stop + down * 5.0, Lob.MASK))
		if ground and ground.normal.y > 0.5:
			_plant(ground.position, down, randf_range(0.5, 0.85), randf_range(2.6, 4.2), 0.16)
	Vfx.play("mender_burst", from, {"rays": rays, "floor": t.pos.y, "side": side})


func _solid(from: Vector3, to: Vector3) -> bool:
	var now: float = view.now()
	if Session.cart.blocks(from, to, now) >= 0.0:
		return true
	for t: RefCounted in Session.things.walls(int(now)):
		if Shape.cross_bell(from, to, t.pos, t.ability.thing_radius, t.ability.thing_height) >= 0.0:
			return true
	return false


# ---- quills in people

func _draw_people(now: float) -> void:
	for t: RefCounted in Session.things.all:
		if t.ability is Quill and t.lands < t.gone or t.ability is Fetch and not Fetch.is_run(t) and t.lands < t.gone:
			if now >= t.lands and not _in.has(t):
				_in[t] = {"fresh": now - t.lands < LATE, "beat": 0.0, "over": SIGN}
	for t: RefCounted in _in.keys():
		var drawn: Dictionary = _in[t]
		var who: Player = Session.by_slot(t.extra & ~State.MARK)
		if t not in Session.things.all or now >= t.gone or not who:
			if who and t.ability is Quill and drawn.get("seen", false) and not _again(t, now):
				Vfx.play("mender_quill_out", drawn.root, {"floor": _feet(who).y})
			_in.erase(t)
			continue
		if t.ability is Quill:
			_draw_healed(t, drawn, who, now)
		else:
			_draw_open(t, drawn, who, now)
		drawn.fresh = false


## Another quill of the same healer is in them already: this one was only made new.
func _again(t: RefCounted, now: float) -> bool:
	return Session.things.all.any(func(o: RefCounted) -> bool: return o != t and o.ability == t.ability and o.owner == t.owner and o.extra == t.extra and now < o.gone)


## Of the whole time, how much is left.
func _left(t: RefCounted, now: float) -> float:
	return clampf((t.gone - now) / maxf(1.0, t.gone - t.lands), 0.0, 1.0)


## A friend with a quill in them. It stands out of their shoulder, full of sap that sinks as the time runs out, and every
## second or so they swallow: a wet beat at the chest and at the feet.
func _draw_healed(t: RefCounted, drawn: Dictionary, who: Player, now: float) -> void:
	var stage: Draw = Vfx.stage
	var share := _left(t, now)
	if who.is_local:
		if not who.camera or not who.alive:
			return
		# low at the left edge of one's own view, small
		var foot := _edge(-1.0, -0.30, 0.6)
		var up := _edge(-0.87, -0.14, 0.6)
		var beat := pow(maxf(0.0, sin(stage.clock * TAU / BEAT)), 3.0)
		_sap(foot, (up - foot).normalized(), up.distance_to(foot) * 1.5, share, 0.48)
		stage.still(Draw.SPLAT2, foot, 0.10 + 0.05 * beat, Ink.MENDER, 0.05, 0.3)
		drawn.root = foot
		return
	drawn.seen = _to_be_seen(who)
	if not drawn.seen:
		return
	var mine: bool = t.crew == Session.local.crew if Session.local else true
	var body := _torso(who)
	var metres := body.origin.distance_to(stage.eye())
	var far := clampf(metres / 11.0, 1.0, 2.7) if mine else clampf(metres / 20.0, 1.0, 1.5)
	# out of the back of the shoulder, up and away from the middle
	var way := (body.basis * Vector3(0.62, 1.0, 0.42)).normalized()
	var root := body * Vector3(0.10, 0.10, 0.03)
	_sap(root, way, 0.42 + 0.44 * far, share, far)
	drawn.root = root + way * 0.4
	if drawn.fresh:
		Vfx.play("mender_quill_in", root + way * 0.2, {"side": view._color(t.crew)})
		drawn.beat = stage.clock + 0.35
	if stage.clock > drawn.beat:
		drawn.beat = stage.clock + BEAT
		Vfx.play("mender_pulse", body.origin, {"feet": stage.floor_at(_feet(who), 1.5), "loud": 1.0 if mine else 0.3})


## A quill out of `root` along `way`, `long` metres of it to be seen, and in it what is left to give.
func _sap(root: Vector3, way: Vector3, long: float, share: float, wide: float) -> void:
	var stage: Draw = Vfx.stage
	var eye: Vector3 = stage.eye()
	# its point is in them: what sticks out is the thick raw end
	stage.stuck(Draw.QUILL, root + way * long * 0.5, _turn(-way), long * 1.05, Ink.QUILL)
	if share > 0.02:
		var top := root + way * long * (0.12 + 0.80 * share)
		stage.cord((root + way * long * 0.06).move_toward(eye, 0.05 * wide), top.move_toward(eye, 0.05 * wide), Vector2(0.075, 0.095) * wide, Ink.MENDER, 0.0, Draw.SOLID, 0.0, 0.0, 0.3)
		stage.still(Draw.SPLAT, top.move_toward(eye, 0.06 * wide), 0.13 * wide, Ink.MENDER, 0.05, 0.2)


## An enemy of his with quills in them: whoever may shoot them sees at a glance that it pays. The quills stand out all
## round, the wounds drip, and over the head three big ones point down on them: from the
## outside in, one falls as each third of the time is up. Their own crew only sees the quills.
func _draw_open(t: RefCounted, drawn: Dictionary, who: Player, now: float) -> void:
	var stage: Draw = Vfx.stage
	var share := _left(t, now)
	var count := ceili(share * MARKS)
	if who.is_local:
		if who.camera and who.alive:
			for i in count: # from both edges, low: as many as there are sixths left
				var left := i % 2 == 0
				var y := -0.62 + 0.30 * floorf(i / 2.0)
				var foot := _edge(-1.02 if left else 1.02, y, 0.6)
				var tip := _edge(-0.86 if left else 0.86, y + 0.10, 0.6)
				stage.stuck(Draw.QUILL, foot.lerp(tip, 0.35), _turn(foot - tip), foot.distance_to(tip) * 1.5, Ink.QUILL)
				stage.still(Draw.SPLAT + i % 2, foot, 0.085 + 0.02 * sin(stage.clock * 5.0 + i), Ink.MENDER_CORAL, 0.2, fmod(i * 0.37, 1.0))
		return
	if not _to_be_seen(who):
		return
	var body := _torso(who)
	var metres := body.origin.distance_to(stage.eye())
	var far := clampf(metres / 15.0, 1.0, 2.0)
	if drawn.fresh:
		var by: Player = Session.by_slot(t.owner)
		var from := body.origin + Vector3(0, -0.4, 2.0)
		for run: RefCounted in _runs:
			if run.owner == t.owner:
				from = run.pos + Vector3(0, Fetch.HIGH, 0)
		Vfx.play("mender_pierced", body.origin, {"from": from, "side": view._color(by.crew) if by else Ink.QUILL})
	for i in 8: # round them at no two angles, each its own length
		var a := i * 2.399963
		var out := body.basis * Vector3(cos(a), 0.55 * sin(i * 1.7) + 0.35, sin(a)).normalized()
		var long := (0.42 + 0.16 * sin(i * 3.1)) * far
		var root := body * Vector3(cos(a) * 0.10, 0.12 - 0.075 * i, sin(a) * 0.08)
		stage.stuck(Draw.QUILL, root + out * (0.12 + long * 0.5), _turn(-out, i), long * 1.2, Ink.QUILL)
	if stage.clock > drawn.beat:
		drawn.beat = stage.clock + 0.28
		var a := randf() * TAU
		Vfx.play("mender_drip", body * Vector3(cos(a) * 0.26, randf_range(-0.35, 0.15), sin(a) * 0.26))
	if not Session.local or Session.local.crew != t.crew:
		return
	# a little before them, so that an awning over their head does not hide it; as big on the screen as if it hung there
	var eye: Vector3 = stage.eye()
	var near := clampf(1.0 - 2.5 / maxf(metres, 0.1), 0.5, 1.0)
	var big := clampf(metres / 13.0, 0.75, 2.8) * near
	var middle := _feet(who) + Vector3(0, who.hero.body_height + 0.55 + 0.036 * metres, 0)
	middle = eye + (middle - eye) * near
	var across := (middle - eye).cross(Vector3.UP).normalized()
	middle -= Vector3(0, 0.06 * big * pow(maxf(0.0, sin(stage.clock * 5.2)), 6.0), 0) # it jabs at them now and then
	var over := ceili(share * SIGN)
	for i in SIGN:
		var out := Vector3.UP * cos((i - 1) * 0.62) + across * sin((i - 1) * 0.62)
		var long := (0.92 if i == 1 else 0.70) * big
		var rank := [1, 0, 2][i] as int # the one in the middle is the last
		if rank >= over:
			if rank < drawn.over:
				Vfx.play("mender_shed", middle + out * 0.4 * big, {"size": 0.8 * big, "floor": _feet(who).y})
			continue
		var tip := middle + out * (0.02 if i == 1 else 0.12) * big
		var belly := tip + out * long * 0.62
		var root := tip + out * long
		var back := (middle - eye).normalized() * 0.05
		stage.cord(tip - out * 0.07 * big + back, belly + back, Vector2(0.06, 0.25) * big, INK, 0.0, Draw.NEAR, 0.0, 0.0, 0.1)
		stage.cord(belly + back, root + out * 0.04 * big + back, Vector2(0.25, 0.17) * big, INK, 0.0, Draw.NEAR, 0.0, 0.0, 0.1)
		stage.cord(tip, belly, Vector2(0.01, 0.16) * big, Ink.MENDER_CORAL, 0.0, Draw.NEAR, 0.0, 0.0, 0.1)
		stage.cord(belly, root, Vector2(0.16, 0.08) * big, Ink.MENDER_CORAL, 0.0, Draw.NEAR, 0.0, 0.0, 0.1)
	drawn.over = over


# ---- while he aims

## Where it would run to, coral if it may and red if not; and until the server's own circle is here, where he sent it.
func _draw_aim() -> void:
	var found := {}
	var me: Player = Session.local
	if me and me.alive and me.hero.key == "mender":
		var a: Ability = me.hero.abilities[Kit.ULTIMATE]
		if me.kit.held >> Kit.ULTIMATE & 1 and me.kit.can_use(Kit.ULTIMATE):
			found = a.plan(me, me.look.x, me.look.y, Session.things)
		elif me.kit.phase[Kit.ULTIMATE] in [Ability.Phase.WINDUP, Ability.Phase.ACTIVE] and me.kit.spot != Vector3.INF and me.kit.memory[State.TRIP] > Fetch.BACK \
				and not _runs.keys().any(func(t: RefCounted) -> bool: return t.owner == me.slot):
			found = {"at": me.kit.spot, "ok": true}
	if found.is_empty():
		if _circle:
			_circle.let_go(Vfx.stage.clock, 0.08)
		_circle = null
		return
	var color := Ink.MENDER_CORAL if found.ok else BAD
	if not _circle:
		_circle = Vfx.stage.mark(Draw.AREA, found.at, Fetch.RADIUS, 0.0, {"tint": color, "crew": color})
	_circle.at(Draw.flat(found.at, Fetch.RADIUS))
	_circle.put("tint", color)
	_circle.put("crew", Ink.QUILL if found.ok else BAD)


# ---- where people are

static func _alive(p: Player) -> bool:
	return p.alive if p.is_local else p.track.alive


static func _feet(p: Player) -> Vector3:
	return p.view.global_position


## Whether anything may be drawn on them: not on somebody hidden, under the floor or gone.
static func _to_be_seen(p: Player) -> bool:
	if p.is_local:
		return p.alive
	var what: int = p.track.act & Kit.ACT_WHAT
	return p.track.alive and p.view.is_visible_in_tree() and what != Kit.ACT_UNDER and what != Kit.ACT_GONE and (p.friendly or not p.kit.veiled(p.track.shown))


## Their chest as it leans and turns: x to their right, -z ahead.
func _torso(p: Player) -> Transform3D:
	var turn := Basis(Vector3.UP, p.view.global_rotation.y)
	var figure: Node3D = _figures.get(p.slot) if is_instance_valid(_figures.get(p.slot)) else null
	if not figure or not p.look_node() or not p.look_node().is_ancestor_of(figure):
		figure = People.figure(p) # looking for it takes long
		_figures[p.slot] = figure
	if figure and figure.is_node_ready() and figure.get("mover") and figure.skeleton.find_bone("chest") >= 0:
		var chest: Node3D = figure.mark("chest")
		var rest: Basis = figure.skeleton.get_bone_global_rest(figure.skeleton.find_bone("chest")).basis
		var bent: Basis = (chest.basis * rest.inverse()).orthonormalized()
		var axes: Basis = figure.skeleton.global_basis.orthonormalized()
		return Transform3D((axes * bent * axes.inverse()) * turn, chest.global_position)
	return Transform3D(turn, _feet(p) + Vector3(0, p.hero.body_height * 0.70, 0))

var _figures := {} # slot -> their figure


## A place near the edge of one's own view: x and y from -1 to 1, `deep` metres ahead.
func _edge(x: float, y: float, deep: float) -> Vector3:
	var c := get_viewport().get_camera_3d()
	var size := get_viewport().get_visible_rect().size
	var high := tan(deg_to_rad(c.fov) * 0.5) * deep
	return c.global_transform * Vector3(x * high * size.x / size.y, y * high, -deep)
