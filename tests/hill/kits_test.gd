extends "res://tests/abilities/rules_test.gd"
## What is thrown, planted, dug and flown, on the slopes, bridges and edges of the hill. One server, no network.
##   tests/hill/kits.sh            everything
##   tests/hill/kits.sh kite       one part

const Lamp := preload("res://abilities/merjensy_lamp.gd")
const Dig := preload("res://abilities/koshen_dig.gd")
const Kite := preload("res://abilities/morra_kite.gd")
const Above := preload("res://abilities/morra_sky.gd")
const Things := preload("res://abilities/things.gd")
const TRIES := 400

var SUNDAY_ := Heroes.find("sunday")
var KOSHEN := Heroes.find("koshen")
var MORRA := Heroes.find("morra")
var MERJENSY := Heroes.find("merjensy")
var ground: Terrain
var stands := PackedVector3Array()
var space: PhysicsDirectSpaceState3D


func _init() -> void:
	where = OS.get_environment("MAP") if OS.get_environment("MAP") else "hill"
	parts = ["throws", "holes", "cave", "kite", "peg", "fall"]


func fresh() -> void:
	super()
	ground = MapData.terrain
	space = map.get_world_3d().direct_space_state
	if stands.is_empty():
		stands = ground.stands()


## Somewhere to stand, for which `fits` is true.
func spot(fits := Callable()) -> Vector3:
	for i in 4000:
		var at := stands[rng.randi() % stands.size()]
		if not fits.is_valid() or fits.call(at):
			return at
	return Vector3.INF


func steep(at: Vector3) -> float:
	var hit := Ground.ray(space, at + Vector3(0, 0.6, 0), at - Vector3(0, 1, 0))
	return rad_to_deg(acos(hit.normal.y)) if hit else 90.0


# ---- lamps and bells

func _throws() -> void:
	var bell := {n = 0, bad = 0, far = 0}
	var lamp := {n = 0, bad = 0, far = 0}
	var looks := 0
	var spent := 0
	while looks < TRIES:
		var from := spot()
		var at := spot(func(q: Vector3) -> bool: return q.distance_to(from) < 11.0 and q.distance_to(from) > 3.0)
		var eye := from + Vector3(0, 1.62, 0)
		if at == Vector3.INF or Ground.ray(space, eye, at + Vector3(0, 0.2, 0)):
			continue
		looks += 1
		var way := (at + Vector3(0, 0.05, 0) - eye).normalized()
		var began := Time.get_ticks_usec()
		var b := Ground.find(space, eye, way, 12.0, 1.1, 2.8)
		var l := Lamp.landing(space, eye, way, 12.0)
		spent += Time.get_ticks_usec() - began
		for found: Array in [[b, bell], [l, lamp]]:
			if found[0] == Vector3.INF:
				continue
			found[1].n += 1
			var down := Ground.ray(space, found[0] + Vector3(0, 0.5, 0), found[0] - Vector3(0, 0.1, 0))
			found[1].far += int(found[0].distance_to(from) > at.distance_to(from) + 3.0) # over an edge, or down a slope
			if not down or absf(down.position.y - found[0].y) > 0.4 or MapData.kept(found[0]):
				found[1].bad += 1
				print("  wrong: %s looking from %s at %s" % [found[0], from, at])
	check(bell.n > looks * 0.7 and bell.bad == 0 and bell.far < looks * 0.03, "a bell finds room at %d of %d places looked at, %d of them wrong, %d further on" % [bell.n, looks, bell.bad, bell.far])
	check(lamp.n > looks * 0.8 and lamp.bad == 0 and lamp.far < looks * 0.03, "a lamp at %d of %d, %d of them wrong, %d further on" % [lamp.n, looks, lamp.bad, lamp.far])
	print("  %.0f us for both" % (float(spent) / looks))
	var steepest := 0.0
	var m := someone(0, spot(), MERJENSY)
	var stood := 0
	for i in 40:
		m.place(spot() + Vector3(0, 0.02, 0), 0)
		m.velocity = Vector3.ZERO
		aims[m.id] = m.eye() + Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.8, 0.3), rng.randf_range(-1, 1)) * 10.0
		run(3)
		for k in Lamp.COUNT:
			Lamp._put(m.kit, k, Lamp.RACK, Lamp.generation(m.kit, k), 0)
		m.kit.left[Kit.TWO] = 0
		m.kit.phase[Kit.TWO] = Phase.READY
		tap(m, Command.ABILITY_2)
		for t: Things.Thing in Session.things.all:
			if t.ability is Lamp and t.gone > tick and t.born >= tick - 2:
				stood += 1
				steepest = maxf(steepest, steep(t.pos))
	check(stood > 20 and steepest < 39.0, "%d of 40 lamps thrown anywhere stand, on at most %.0f degrees" % [stood, steepest])


# ---- Koshen

func _holes() -> void:
	var k := someone(0, spot(), KOSHEN)
	var allowed := 0
	var wrong: Array = []
	var why := {}
	var spent := 0
	var levels := 0
	var asked := 0
	var body := CapsuleShape3D.new()
	body.radius = 0.35
	body.height = 1.6
	var fits := PhysicsShapeQueryParameters3D.new()
	fits.shape = body
	fits.collision_mask = Ground.MASK
	for i in TRIES:
		var from := spot()
		k.place(from + Vector3(0, 0.02, 0), 0)
		k.grounded = true
		for look in 3:
			asked += 1
			var began := Time.get_ticks_usec()
			var found := Dig.plan(k, rng.randf() * TAU, Dig.pitch_for(rng.randf_range(4.0, 14.0), k.hero.eye), Session.things)
			spent += Time.get_ticks_usec() - began
			if not found.ok:
				why[found.why] = why.get(found.why, 0) + 1
				continue
			allowed += 1
			levels += int(absf(found.exit.y - found.entrance.y) > 1.5)
			fits.transform.origin = found.exit + Vector3(0, 1.15, 0)
			if MapData.kept(found.exit) or not ground.trodden(found.exit) or space.intersect_shape(fits, 1):
				wrong.append(found.exit)
	check(allowed > asked * 0.35, "%d of %d looks find a place for the exit, %d of them higher or lower (refused: %s)" % [allowed, asked, levels, why])
	check(wrong.is_empty(), "a body fits there, on ground one can walk to (%s)" % [wrong.slice(0, 4)])
	print("  %.0f us a look" % (float(spent) / asked))
	# through one, on a slope
	var from := spot(func(q: Vector3) -> bool: return steep(q) > 9.0 and steep(q) < 20.0 and Dig.plan(_at(k, q), 1.0, Dig.pitch_for(9.0, k.hero.eye), Session.things).ok)
	k.place(from + Vector3(0, 0.02, 0), 1.0)
	run(3)
	var to: Vector3 = Dig.plan(k, 1.0, Dig.pitch_for(9.0, k.hero.eye), Session.things).exit
	aims[k.id] = k.eye() + Basis.from_euler(Vector3(Dig.pitch_for(9.0, k.hero.eye), 1.0, 0)) * Vector3.FORWARD * 10.0
	tap(k, Command.ABILITY_2)
	run(60)
	keys[k.id] = Command.JUMP
	run(30)
	keys[k.id] = 0
	run(60)
	check(k.global_position.distance_to(to) < 1.5, "on a slope: in at one end and out at the other (%.1f m from it)" % k.global_position.distance_to(to))


func _at(p: Player, at: Vector3) -> Player:
	p.place(at + Vector3(0, 0.02, 0), 0)
	p.grounded = true
	return p


func _cave() -> void:
	var k := someone(0, spot(), KOSHEN)
	var cave = k.hero.abilities[Kit.ULTIMATE]
	var round_it := func(q: Vector3) -> Array:
		return range(16).map(func(i: int) -> Vector3:
			var at: Vector3 = q + Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 16.0) * (cave.radius - 0.4)
			at.y = ground.floor_below(at + Vector3(0, 3, 0), 8.0)
			return at).filter(func(at: Vector3) -> bool: return ground.straight(q, at)) # the same floor, not a terrace above it
	var middle := spot(func(q: Vector3) -> bool: return steep(q) > 5.0 and steep(q) < 22.0 and round_it.call(q).size() > 9)
	var up := Vector3.INF
	var down := Vector3.INF
	for at: Vector3 in round_it.call(middle):
		if up == Vector3.INF or at.y > up.y:
			up = at
		if down == Vector3.INF or at.y < down.y:
			down = at
	check(cave.inside(up, middle) and cave.inside(down, middle), "on a slope of %.0f degrees its floor gives way all round (%.1f up, %.1f down)" % [steep(middle), up.y - middle.y, middle.y - down.y])
	var under := spot(_bridged)
	if under == Vector3.INF:
		print("  no bridge one can walk on and under")
		return
	var over := Vector3(under.x, _top(under), under.z)
	check(not cave.inside(over, under) and not cave.inside(under, over), "nobody on a bridge %.1f m over it" % (over.y - under.y))


## Under a bridge or a roof one can walk on.
func _bridged(q: Vector3) -> bool:
	var top := _top(q)
	return top - q.y > 3.0 and top - q.y < 9.0 and ground.trodden(Vector3(q.x, top, q.z))


func _top(q: Vector3) -> float:
	var over := ground.cell_at(q + Vector3(0, 6, 0), 3.0, 3.0)
	return ground.cell_y(over) if over >= 0 else -INF


# ---- Morra

func _kite() -> void:
	var m := someone(0, spot(), MORRA)
	run(90)
	for route in 2:
		var path := MapData.route_path(0, route)
		var open := 0
		var folded := 0
		var worst := 0.0
		var spent := 0
		for i in range(4, path.size() - 12):
			m.place(path[i] + Vector3(0, 0.05, 0), 0)
			var began := Time.get_ticks_usec()
			run(20) # 3 m a second, as she walks with a bow drawn
			spent += Time.get_ticks_usec() - began
			var t := Kite.kite(Session.things, m.slot, tick)
			var under := Vector3(t.pos.x, ground.floor_below(t.pos, 9.0), t.pos.z)
			if i < 12 or under.y == -INF:
				continue
			var sky := true
			for side: Vector3 in [Vector3.ZERO, Vector3(1.3, 0, 0), Vector3(-1.3, 0, 0), Vector3(0, 0, 1.3), Vector3(0, 0, -1.3)]:
				for back in 3:
					sky = sky and ground.roof_above(under + (path[i - back] - path[i]) + side + Vector3(0, 2.5, 0), 9.0) == INF
			if sky:
				open += 1
				folded += int(Kite.mode(t) != Kite.FULL)
				worst = maxf(worst, absf(t.pos.y - under.y - Kite.HIGH))
		check(open > 10 and folded <= open * 0.1, "%s: open at %d of the %d places with sky, %.1f m off its height at most" % [MapData.route_names()[route], open - folded, open, worst])
		print("  %.0f us a tick" % (spent / 20.0 / path.size()))
	var under := spot(_bridged)
	if under == Vector3.INF:
		print("  no bridge one can walk on and under")
		return
	m.place(under + Vector3(0, 0.05, 0), 0)
	run(240)
	var t := Kite.kite(Session.things, m.slot, tick)
	var roof := ground.roof_above(under + Vector3(0, 1.5, 0), 9.0)
	check(t != null and t.pos.y < roof, "under a bridge it is under it too (%.1f of %.1f m, mode %d)" % [t.pos.y - under.y, roof - under.y, Kite.mode(t)])


func _peg() -> void:
	var m := someone(0, spot(), MORRA)
	var stood := 0
	var tried := 0
	for i in 30:
		var at := spot(func(q: Vector3) -> bool: return steep(q) < 25.0)
		fresh()
		m = someone(0, at, MORRA)
		run(90)
		if not m.grounded:
			continue
		tried += 1
		tap(m, Command.ABILITY_1)
		run(60)
		var peg: Things.Thing = Session.things.of(m.slot, Kit.ONE, tick)
		if peg and absf(ground.floor_below(peg.pos + Vector3(0, 0.5, 0), 2.0) - peg.pos.y) < 0.1:
			stood += 1
	check(stood >= tried * 0.9, "the stake goes into the ground at %d of %d places" % [stood, tried])


# ---- the edge

func _fall() -> void:
	var said := []
	var hear := func(victim: int, killer: int) -> void: said.append([victim, killer])
	Session.player_died.connect(hear)
	for row: Array in [[0, 0, "who falls off alone is dead, to nobody's credit"], [120, 1, "hurt two seconds before: it counts for who did it"],
			[400, 0, "hurt more than five seconds before: it does not"]]:
		fresh()
		var a := someone(0, spot())
		var b := someone(1, spot())
		run(5)
		if row[0]:
			Session.server.damage(b, 10, a.id)
			run(row[0])
		b.global_position = Vector3(0, MapData.low() - 1.0, 0)
		run(2)
		check(not b.alive and said == [[b.id, a.id if row[1] else 0]], row[2])
		said.clear()
	Session.player_died.disconnect(hear)
