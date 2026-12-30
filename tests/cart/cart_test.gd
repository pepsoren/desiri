extends "res://tests/abilities/rules_test.gd"
## The cart as something solid, on the real map, one server and no network, ticked by hand.
##   tests/cart/rules.sh            everything
##   tests/cart/rules.sh ride0      one part
##   tests/cart/rules.sh --map=hill            on the other map; with the names of parts too

const SLOWER := Tuning.HAUL_TIME / 45.0 # the lengths below were measured with a haul of 45 s
const Cart := preload("res://sim/cart.gd")
const Aim := preload("res://abilities/aim.gd")
const Wire := preload("res://net/wire.gd")
const Gun := preload("res://player/gun.gd")

const EYE := 1.62

var usual := 1 # route
var yard := YARD # out of the cart's way


func fresh() -> void:
	super()
	if MapData.terrain and yard == YARD:
		var most := 0.0
		for at in MapData.terrain.stands():
			var near := INF
			for i in 4:
				for on in MapData.route_path(i / 2, i % 2):
					near = minf(near, on.distance_to(at))
			if near > most and MapData.base_of(at) < 0 and MapData.terrain.trodden(at):
				most = near
				yard = at


func _init() -> void:
	parts = ["shape", "wire", "solid", "stand", "push", "pin", "ride0", "ride1", "ride2", "corner0", "corner1", "corner2", "shots", "swing", "drop", "bell", "spawn", "pull", "rules", "replay0", "replay1", "replay2", "lean", "bots"]
	if "--map=hill" in OS.get_cmdline_user_args():
		where = "hill"
		usual = 0
		for part: String in ["ride2", "corner2", "replay2"]: # it has two routes
			parts.erase(part)


func pose(at := 0) -> Transform3D:
	return Session.cart.at(at if at else tick)


## The cart of `crew` at that share of `route`, with its body there too.
func put(crew: int, share: float, route := usual) -> void:
	game.rules.debug_skip_vote()
	game.rules.routes = [route, route] as Array[int]
	game.rules.debug_set_cart(crew, share)
	run(Cart.NOTICE + 3, true)


## Keeps it rolling with someone of its crew who is not in anybody's way.
func hauler(crew: int) -> Player:
	var p := someone(crew, yard)
	p.place(pose() * Vector3(0, Tuning.CART_LOAD.y + 0.02, 0), 0)
	return p


func inside(p: Player) -> float:
	return Cart.press(p.global_position, pose())[0]


func blocked(at: Vector3) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.38
	shape.height = 1.76
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform.origin = at + Vector3(0, 0.92, 0)
	query.collision_mask = 1 | MapData.ALL_BARRIERS
	return not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


# ---- the two boxes

func _shape() -> void:
	check(not Session.cart.is_here() and Session.cart.blocks(Vector3(0, 1, 9), Vector3(0, 1, -9), tick) < 0, "no game, no cart")
	put(0, 0.5)
	var p := pose()
	var c: Cart = Session.cart
	check(near(c.blocks(p * Vector3(9, 0.6, 0), p * Vector3(-9, 0.6, 0), tick), 7.2, 0.001), "bed 3.6 wide")
	check(near(c.blocks(p * Vector3(0, 0.6, 9), p * Vector3(0, 0.6, -9), tick), 6.7, 0.001), "4.6 long")
	check(near(c.blocks(p * Vector3(1.5, 9, 0), p * Vector3(1.5, 0, 0), tick), 7.8, 0.001), "1.2 high")
	check(near(c.blocks(p * Vector3(9, 1.6, 0), p * Vector3(-9, 1.6, 0), tick), 7.75, 0.001), "load 2.5 wide")
	check(near(c.blocks(p * Vector3(0, 1.6, 9), p * Vector3(0, 1.6, -9), tick), 7.0, 0.001), "4.0 long")
	check(near(c.blocks(p * Vector3(0, 9, 0), p * Vector3(0, 0, 0), tick), 6.9, 0.001), "2.1 high")
	check(c.blocks(p * Vector3(0.6, 0.8, -2.4), p * Vector3(0.6, 0.8, -9), tick) < 0, "the shafts stop nothing")
	check(c.blocks(p * Vector3(9, 2.2, 0), p * Vector3(-9, 2.2, 0), tick) < 0 and near(c.blocks(p * Vector3(9, 2.2, 0), p * Vector3(-9, 2.2, 0), tick, 0.2), 7.55, 0.001), "a shot just over it passes, something 20 cm thick does not")
	check(c.blocks(p * Vector3(0, 1, 0), p * Vector3(9, 1, 0), tick) == 0.0, "from inside it nothing gets out")
	check(c.covers(p * Vector3(2.3, 0, 0), 0.6, 2.0, tick) and not c.covers(p * Vector3(2.5, 0, 0), 0.6, 2.0, tick), "covers() for something round beside it")
	# against the engine's own boxes
	c.put(tick, get_world_3d().space)
	var worst := 0.0
	var differ := 0
	for i in 3000:
		var from := p * Vector3(rng.randf_range(-6, 6), rng.randf_range(0.1, 4), rng.randf_range(-6, 6))
		var to := p * Vector3(rng.randf_range(-6, 6), rng.randf_range(0.1, 4), rng.randf_range(-6, 6))
		var query := PhysicsRayQueryParameters3D.create(from, to, Cart.LAYER)
		query.hit_from_inside = true
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		var d := c.blocks(from, to, tick)
		differ += int((d >= 0) != (not hit.is_empty()))
		if hit and d >= 0:
			worst = maxf(worst, absf(from.distance_to(hit.position) - d))
	check(differ <= 2 and worst < 0.01, "3000 rays: the same as its body in the physics world (%d differ, %.1f mm at worst)" % [differ, worst * 1000])


## What a client makes of what the server sends, also when most of it is lost.
func _wire() -> void:
	put(0, 0.3)
	var there := Cart.new()
	hauler(0)
	var wrong := 0
	var worst := 0.0
	var most := 0
	for i in 900:
		if i == 300: # stolen and rolled back
			for p: Player in Session.players.values():
				p.place(yard, 0)
			game.rules._take(1)
			hauler(1)
		if i in [120, 420, 640]: # nobody there for a moment
			for p: Player in Session.players.values():
				p.place(yard, 0)
		if i in [160, 460, 700]:
			hauler(game.rules.holder)
		run(1, true)
		var b: PackedByteArray = Session.cart.write(tick)
		most = maxi(most, b.size())
		if rng.randf() < 0.5:
			there.read(b, 0, tick, true)
		if i > 20:
			for ahead: int in [-20, -5, 0, 6]:
				var d := there.at(tick + ahead).origin.distance_to(pose(tick + ahead).origin)
				worst = maxf(worst, d)
				wrong += int(d > 0.0001)
	check(wrong == 0, "with half the packets lost a client has it in the same place 6 ticks ahead of the news (%d wrong, %.3f m)" % [wrong, worst])
	check(there.read(PackedByteArray([3, 0, 0]), 0, tick, true) == -1 and there.read(PackedByteArray(), 0, tick, true) == -1, "a broken message is refused")
	check(most < 120, "at most %d bytes" % most)


# ---- walking into it and standing on it

func _solid() -> void:
	for share: float in [0.0, 0.13, 0.5, 1.0]: # on the point, on the ramp, in the arcade, at rest in a base
		put(0, share)
		var deepest := 0.0
		var reached := 0
		for side in 12:
			var way := Vector3.FORWARD.rotated(Vector3.UP, side * TAU / 12)
			var from := pose().origin + way * 4.3 + Vector3(0, 0.3, 0)
			if MapData.terrain: # on a slope
				from.y = MapData.terrain.floor_below(from + Vector3(0, 1.5, 0)) + 0.1
			if blocked(from):
				continue
			var p := someone(side % 2, from)
			p.safe_until = 0
			aims[p.id] = pose().origin + Vector3(0, EYE, 0)
			keys[p.id] = Command.FORWARD
			for i in 60:
				run(1, true)
				deepest = maxf(deepest, inside(p))
			reached += int(Vector2(p.global_position.x - pose().origin.x, p.global_position.z - pose().origin.z).length() < 3.2)
			Session._drop(p.id)
		check(deepest < 0.01 and reached >= 6, "at %.0f%%: %d people of both crews walk up to it, nobody into it (%.1f mm)" % [share * 100, reached, deepest * 1000])


func _stand() -> void:
	put(0, 0.55)
	var p := someone(1, pose() * Vector3(3.0, 0, 0))
	aims[p.id] = pose() * Vector3(-20, 1.6, 0)
	keys[p.id] = Command.FORWARD | Command.JUMP
	run(30, true)
	keys[p.id] = 0
	run(60, true)
	var h := p.global_position.y - pose().origin.y
	check(p.grounded and near(h, 1.2, 0.05), "a jump gets you onto the bed (%.2f m)" % h)
	keys[p.id] = Command.FORWARD | Command.JUMP
	run(24, true)
	keys[p.id] = 0
	run(60, true)
	h = p.global_position.y - pose().origin.y
	check(p.grounded and near(h, 2.1, 0.05), "and another onto the load (%.2f m)" % h)


# ---- being moved

## Someone in front, one at a corner, one walking against it: moved along or off to the side, never hurt.
## All of the crew that has it: by the rules it stands still while an enemy is near.
func _push() -> void:
	for crew in 2:
		for route in MapData.route_count():
			put(crew, 0.3, route)
			var people := [hauler(crew)]
			for at: Vector3 in [Vector3(0, 0, -3.2), Vector3(1.7, 0, -3.2), Vector3(-1, 0, -3.6)]:
				people.append(someone(crew, pose() * at))
			for p: Player in people:
				p.safe_until = 0
			var from := pose().origin
			var deepest := 0.0
			var jump := 0.0
			var sunk := false
			var hurt := false
			for i in int(420 * SLOWER):
				people[0].place(pose() * Vector3(0, 2.12, 0), 0)
				aims[people[3].id] = pose().origin + Vector3(0, EYE, 0)
				keys[people[3].id] = Command.FORWARD
				var was := people.map(func(p: Player) -> Vector3: return p.global_position)
				run(1, true)
				for n in range(1, 4):
					var p: Player = people[n]
					deepest = maxf(deepest, inside(p))
					jump = maxf(jump, was[n].distance_to(p.global_position))
					sunk = sunk or blocked(p.global_position)
					hurt = hurt or p.health < p.hero.health
			var gone := pose().origin.distance_to(from)
			check(gone > 7 and deepest < 0.01 and jump < 0.2 and not sunk and not hurt, "crew %d, route %d: %.1f m through three people: never in it (%.0f mm), no jump (%.0f cm a tick), no wall, unhurt" % [crew, route, gone, deepest * 1000, jump * 100])
			fresh()


## A wall behind them: let through, and out of the other side of it as soon as they walk.
func _pin() -> void:
	var stuck := 0
	var pinned := 0
	var bad := 0
	var fast := 0.0
	for crew in 2:
		for route in MapData.route_count():
			for share: float in [0.96, 0.99]:
				fresh()
				put(crew, share, route)
				var walls := []
				for x: float in [-1.5, 0.0, 1.5]: # someone between it and the wall of the base it rolls towards
					var end: Vector3 = Session.cart.at(tick) * Vector3(x, 0.3, -2.75)
					for i in 80:
						if blocked(end + pose().basis * Vector3(0, 0, -0.1)):
							break
						end += pose().basis * Vector3(0, 0, -0.1)
					walls.append(someone(crew, end))
				hauler(crew)
				var met := {}
				for i in int((1.0 - share) * Tuning.HAUL_TIME * 60) + 90: # home, and a moment longer
					var was := walls.map(func(p: Player) -> Vector3: return p.global_position)
					run(1, true)
					for n in 3:
						fast = maxf(fast, was[n].distance_to(walls[n].global_position))
						bad += int(blocked(walls[n].global_position))
						if inside(walls[n]) > 0.01:
							met[n] = true
				pinned += met.size()
				for p: Player in walls:
					var way := Vector3(pose().basis.x.x, 0, pose().basis.x.z)
					aims[p.id] = p.eye() + way * 30
					keys[p.id] = Command.FORWARD
					var at := p.global_position
					run(90, true)
					if p.global_position.distance_to(at) < 3.0 or inside(p) > 0.01:
						aims[p.id] = p.eye() - way * 30
						run(90, true)
						stuck += int(p.global_position.distance_to(at) < 3.0 or inside(p) > 0.01)
	check(stuck == 0 and bad == 0 and fast < 0.4, "between the cart and the walls of the bases: %d stuck, %d times in a wall, at most %.0f cm a tick (%d let through)" % [stuck, bad, fast * 100, pinned])
	# the general case, with a wall right behind them: a shut tunnel door, where it passes one, or a street wall
	fresh()
	put(0, 0.5)
	var wall := StaticBody3D.new()
	var box := CollisionShape3D.new()
	box.shape = BoxShape3D.new()
	(box.shape as BoxShape3D).size = Vector3(9, 6, 0.5)
	wall.add_child(box)
	map.add_child(wall)
	var at := pose()
	wall.global_transform = Transform3D(at.basis, at * Vector3(0, 0, -6))
	await get_tree().physics_frame
	await get_tree().physics_frame
	var p := someone(0, at * Vector3(0, 0, -5.2))
	hauler(0)
	var deepest := 0.0
	var beyond := 0.0
	for i in int(240 * SLOWER):
		run(1, true)
		deepest = maxf(deepest, inside(p))
		beyond = minf(beyond, (at.affine_inverse() * p.global_position).z)
	check(deepest > 0.3 and beyond > -5.4, "flat against a wall: the cart goes through them (%.1f m in), they do not go through the wall" % deepest)
	check(p.alive and p.health == p.hero.health and p.collision_mask & Cart.LAYER == 0 or inside(p) < 0.01, "unhurt, and it is not solid to them until they are clear")
	aims[p.id] = p.eye() + at.basis.x * 30
	keys[p.id] = Command.FORWARD
	run(60, true)
	check(inside(p) < 0.01 and p.collision_mask & Cart.LAYER != 0 or not Cart.close_to(p.global_position, pose()), "they walk out of it in a second and it is solid again")
	wall.free()
	await get_tree().physics_frame


## Standing on it all the way along each route, both ways.
func _ride0() -> void:
	_ride(0)


func _ride1() -> void:
	_ride(1)


func _ride2() -> void:
	_ride(2)


func _ride(route: int) -> void:
	for crew in 2:
		if true:
			fresh()
			put(crew, 0.0, route)
			var spots := [Vector3(0, 2.12, 0), Vector3(0.7, 2.12, -1.4), Vector3(-0.7, 2.12, 1.5)]
			var people := spots.map(func(at: Vector3) -> Player:
				var p := someone(crew, yard)
				p.place(pose() * at, 0)
				return p)
			run(20, true)
			var own := people.map(func(p: Player) -> Vector3: return pose().affine_inverse() * p.global_position)
			var slip := 0.0
			var air := 0
			var stops := 0
			var ticks := 0
			for lap in 2:
				for i in int(3100 * SLOWER):
					var was := game.rules.cart_s
					run(1, true)
					if game.rules.phase != RoundRules.Phase.PLAY or lap == 1 and game.rules.holder != crew and game.rules.path_crew != crew:
						break
					ticks += 1
					stops += int(is_equal_approx(was, game.rules.cart_s))
					for n in 3:
						var here: Vector3 = pose().affine_inverse() * people[n].global_position
						slip = maxf(slip, Vector2(here.x - own[n].x, here.z - own[n].z).length())
						air += int(not people[n].grounded)
					if lap == 0 and game.rules.cart_s > game.rules._length(crew) * 0.985:
						break
				if lap == 0: # stolen: all the way back, with the thieves aboard
					for p: Player in people:
						p.crew = 1 - crew
			check(ticks > 5000 * SLOWER and slip < 0.25 and air < 30 and stops <= Tuning.STEAL_TIME * 60 + 5, "crew %d, route %d: there, stolen and back, turns and ramps, %d ticks: slipped %.0f cm at most, %d times off it, %d ticks standing" % [crew, route, ticks, slip * 100, air, stops])


## People walking beside it, on the inside and the outside of every corner.
func _corner0() -> void:
	_corner(0)


func _corner1() -> void:
	_corner(1)


func _corner2() -> void:
	_corner(2)


func _corner(route: int) -> void:
	if true:
		put(0, 0.02, route)
		var h := hauler(0)
		var walkers := []
		for x: float in [-2.25, 2.25]:
			for z: float in [-1.8, 0.0, 1.8]:
				walkers.append([someone(0, pose() * Vector3(x, 0.1, z)), Vector3(x, 0.1, z)])
		var deepest := 0.0
		var jump := 0.0
		var through := 0
		var wall := 0
		for i in int(2550 * SLOWER):
			h.place(pose() * Vector3(0, 2.12, 0), 0)
			var was := walkers.map(func(w: Array) -> Vector3: return w[0].global_position)
			for w: Array in walkers:
				var to: Vector3 = pose() * (w[1] as Vector3)
				aims[w[0].id] = Vector3(to.x, w[0].eye().y, to.z)
				keys[w[0].id] = Command.FORWARD if Vector2(to.x - w[0].global_position.x, to.z - w[0].global_position.z).length() > 0.12 else 0
			run(1, true)
			for n in walkers.size():
				var p: Player = walkers[n][0]
				var into := inside(p)
				through += int(into > 0.01)
				if into <= 0.01:
					deepest = maxf(deepest, into)
				jump = maxf(jump, was[n].distance_to(p.global_position))
				wall += int(blocked(p.global_position))
		check(game.rules.cart_s > 60 and through == 0 and wall == 0 and jump < 0.25, "route %d: six people keep pressing against its sides for %.0f m: %d ticks inside it, %d in a wall, at most %.0f cm a tick" % [route, game.rules.cart_s, through, wall, jump * 100])


# ---- shots, blows and throws

func _shots() -> void:
	put(0, 0.5)
	var c := Command.new()
	var a := someone(0, pose() * Vector3(0, 0, 7))
	var b := someone(1, pose() * Vector3(0, 0, -4))
	run(3, true)
	aims[a.id] = b.global_position + Vector3(0, 1.0, 0)
	judged.clear()
	keys[a.id] = Command.FIRE
	run(30, true)
	keys[a.id] = 0
	check(judged.size() > 2 and judged.all(func(j: Dictionary) -> bool: return j.stopped == "cart" and j.victim == 0) and b.health == b.hero.health, "nobody behind it is hit (%d shots)" % judged.size())
	check(judged.all(func(j: Dictionary) -> bool: return near((pose().affine_inverse() * (j.to as Vector3)).z, 2.3, 0.02) or near((pose().affine_inverse() * (j.to as Vector3)).z, 2.0, 0.02)), "the tracer ends on it")
	aims[a.id] = b.global_position + Vector3(0, 1.0, 0)
	b.place(pose() * Vector3(0, 0.02, 3.5), 0)
	b.safe_until = 0
	run(3, true)
	aims[a.id] = b.center()
	judged.clear()
	keys[a.id] = Command.FIRE
	run(20, true)
	keys[a.id] = 0
	check(judged.any(func(j: Dictionary) -> bool: return j.victim == b.id), "someone in front of it is")
	# judged where the shooter saw it
	fresh()
	put(0, 0.5)
	hauler(0)
	a = someone(0, yard)
	run(60, true)
	c.tick = tick
	for back: int in [2, 12]:
		c.tick = tick - back
		c.frac = 0.5
		var then: Transform3D = Session.cart.at_time(Cart.picture(c))
		var edge := then * Vector3(0, 0.6, 2.3) # its tail, already gone from there by now
		var side := then.basis.x * 6
		var skims := Aim.stop(Session, a, edge + side - then.basis.z * 0.01, edge - side - then.basis.z * 0.01, c.tick, tick, Cart.picture(c))
		var misses := Aim.stop(Session, a, edge + side + then.basis.z * 0.01, edge - side + then.basis.z * 0.01, c.tick, tick, Cart.picture(c))
		check(skims[1] == "cart" and misses[1] == "", "a picture %d ticks old: a centimetre inside its tail is stopped, a centimetre behind it passes" % back)


func _swing() -> void:
	put(0, 0.5)
	var s := someone(1, pose() * Vector3(2.3, 0, 0), SUNDAY)
	var q := someone(0, pose() * Vector3(-2.3, 0, 0))
	run(3, true)
	aims[s.id] = q.center()
	acted.clear()
	keys[s.id] = Command.FIRE
	run(60, true)
	keys[s.id] = 0
	check(acted.any(func(i: Dictionary) -> bool: return i.ability == "swing") and q.health == q.hero.health, "a swing does not reach through it")
	q.place(pose() * Vector3(2.3, 0.02, 2.5), 0)
	q.safe_until = 0
	run(30, true)
	aims[s.id] = q.center()
	keys[s.id] = Command.FIRE
	run(60, true)
	check(q.health < q.hero.health, "it does reach along its side")
	keys[s.id] = 0
	fresh()
	put(0, 0.5)
	s = someone(1, pose() * Vector3(2.6, 0, 0), SUNDAY)
	q = someone(0, pose() * Vector3(-2.6, 0, 0))
	run(3, true)
	full(s)
	var was: Vector3 = q.velocity
	tap(s, Command.ULTIMATE)
	acted.clear()
	var felt := false
	for i in 120:
		run(1, true)
		felt = felt or q.kit.status[Kit.SLOW] > 0 or q.kit.status[Kit.SILENCE] > 0 or q.velocity.distance_to(was) > 1.0 or q.health < q.hero.health
	check(felt, "a Toll goes through it")


func _drop() -> void:
	var inside_it := 0
	var cracked := 0
	var found := 0
	for share: float in [0.0, 0.3, 0.5, 0.8]:
		fresh()
		put(0, share)
		var s := someone(1, pose() * Vector3(7, 0.1, 0), SUNDAY)
		run(3, true)
		var space := get_world_3d().direct_space_state
		for i in int(300 * SLOWER):
			var from := s.eye()
			var to := pose() * Vector3(rng.randf_range(-4, 4), rng.randf_range(0, 2.5), rng.randf_range(-4, 4))
			var spot := Ground.find(space, from, (to - from).normalized(), 12.0, 1.1, 2.8, Session.cart, tick)
			if spot == Vector3.INF:
				continue
			found += 1
			inside_it += int(Session.cart.covers(spot, 1.1, 2.8, tick))
			var t = Session.things.add(s, Kit.TWO, spot, tick, tick + 30, tick + 270, 300)
			game._cart_meets_bells()
			cracked += int(t.gone < tick + 270)
			Session.things.all.clear()
	check(found > 200 and inside_it == 0, "%d spots found round it, none on it" % found)
	check(cracked == 0, "and none that a standing cart would crack (%d)" % cracked)


## The bell it rolls into cracks just before the solid cart gets there: it is never held up, nor anyone on it.
func _bell() -> void:
	put(0, 0.45)
	var h := hauler(0)
	var s := someone(1, yard, SUNDAY)
	var path := MapData.route_path(0, usual)
	var t = Session.things.add(s, Kit.TWO, MapData.path_point(path, game.rules.cart_s + 6.0), tick, tick + 1, tick + 600, 300)
	var overlap := 0
	var crack := -1
	var from := game.rules.cart_s
	for i in int(300 * SLOWER):
		run(1, true)
		if t.gone < tick + 60 and crack < 0:
			crack = t.gone
		if tick < t.gone and Session.cart.covers(t.pos, 1.1, 2.8, tick):
			overlap += 1
	check(crack > 0 and overlap <= 2, "a bell in its way is gone when the cart gets there (%d ticks in it)" % overlap)
	check(h.grounded and inside(h) < 0.01 and game.rules.cart_s > from + 6, "and whoever rides on it rolls on")


func _spawn() -> void:
	var least := INF
	var in_it := 0
	for crew in 2:
		for route in MapData.route_count():
			for share: float in [0.0, 0.5, 0.7, 0.8, 0.9, 1.0]:
				fresh()
				put(crew, share, route)
				for who in 2:
					for n in 5:
						var p := someone(who, yard)
						Session.server.respawn(p)
						in_it += int(Session.cart.covers(p.global_position, 0.4, 1.8, tick))
						in_it += int(Session.cart.covers(p.global_position, 0.4, 1.8, tick + 60))
				for spot in MapData.base_spawns(0) + MapData.base_spawns(1):
					var off := pose().affine_inverse() * spot
					if absf(off.y) < 3:
						least = minf(least, Vector2(maxf(absf(off.x) - 1.8, 0), maxf(absf(off.z) - 2.3, 0)).length())
	check(in_it == 0, "360 people come back, wherever it stands: none in it (nearest place %.1f m away)" % least)


## Capturing, hauling and stealing are what they were.
## Pulled at a spot behind it: the side of the cart ends that like a wall, from wherever they come.
func _pull() -> void:
	fresh()
	put(0, 0.0)
	for way: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK, Vector3(1, 0, 0.7), Vector3(-0.6, 0, 1)]:
		var p := someone(0, yard)
		p.place(pose() * (way * 4.5), 0)
		run(5)
		p.pull(pose() * (way * -4.0), 14.0)
		run(90)
		check(not p.pulled() and inside(p) < 0.01, "a pull through the cart from %s ends at its side, not %s, at %s" % [way, p.pulled(), pose().affine_inverse() * p.global_position])
		p.place(yard, 0)


func _rules() -> void:
	put(0, 0.5)
	var p := someone(0, yard)
	for at: Array in [[4.9, true], [5.1, false]]:
		p.place(pose() * Vector3(0, 0.02, at[0]), 0)
		run(1, true)
		check(game.rules.cart_moving == at[1], "someone %.1f m behind it %s it" % [at[0], "moves" if at[1] else "does not move"])
	# aboard, on the steepest bit
	for route in MapData.route_count():
		var path := MapData.route_path(0, route)
		var best := 0.0
		var steep := 0.0
		for i in 400:
			var tilt := absf(MapData.cart_pose(path, i * 0.25).basis.z.y)
			if tilt > steep:
				steep = tilt
				best = i * 0.25
		put(0, best / MapData.path_length(path), route)
		var moved := 0
		for z: float in [-1.8, 1.8]:
			p.place(pose() * Vector3(0, 2.13, z), 0)
			run(4, true)
			moved += int(game.rules.cart_moving)
		check(moved == 2, "route %d, %.0f degrees steep: from either end of the load it still rolls" % [route, rad_to_deg(asin(steep))])
	# a thief on top of it steals it
	fresh()
	put(0, 0.5)
	hauler(1)
	run(int(Tuning.STEAL_TIME * 60) + 5, true)
	check(game.rules.holder == 1, "a thief standing on it steals it")


# ---- prediction

## Whatever they do round a moving cart, running the same commands again from any moment ends in the same place.
func _replay0() -> void:
	_replay_on(0)


func _replay1() -> void:
	_replay_on(1)


func _replay2() -> void:
	_replay_on(2)


func _replay_on(route: int) -> void:
	var worst := 0.0
	var worst_of := ""
	var runs := 0
	var rolled := 0.0
	var moved := 0.0
	if true:
		for start: float in [0.1, 0.33, 0.6]:
			for kind: String in ["against", "along", "ride", "jump", "front"]:
				fresh()
				put(0, start, route)
				var h := hauler(0)
				var at: Vector3 = {against = Vector3(2.6, 0.1, 0.5), along = Vector3(-2.25, 0.1, 0), ride = Vector3(0.5, 2.12, 0.5), jump = Vector3(2.7, 0.1, 1), front = Vector3(0.5, 0.1, -3)}[kind]
				var p := someone(0, yard)
				var first := tick + 1
				for i in 130: # the cart's way: starts, stops in the middle, rolls on
					h.place(pose() * Vector3(0, 2.12, 0) if i < 50 or i > 75 else yard, 0)
					h.grounded = true
					tick += 1
					game.tick(tick)
				p.place(Session.cart.at(first - 1) * at, 0)
				p._tick = first - 1
				var states := []
				var commands := []
				for i in 120:
					var c := Command.new()
					c.tick = first + i
					var to: Vector3 = Session.cart.at(c.tick) * Vector3(0, 0, -1 if kind == "along" else 0)
					c.yaw = atan2(p.global_position.x - to.x, p.global_position.z - to.z) if kind != "ride" else 0.0
					c.buttons = Command.FORWARD if kind in ["against", "along", "jump"] else 0
					if kind == "jump" and i % 40 < 3 or kind == "ride" and i == 60:
						c.buttons |= Command.JUMP
					commands.append(c)
					states.append(p.save())
					p.step(c)
				var end := p.global_position
				rolled += Session.cart.at(first).origin.distance_to(Session.cart.at(first + 119).origin)
				moved += end.distance_to(states[0][0])
				for from in range(0, states.size(), 7):
					p._tick = commands[from].tick - 1
					p.load_state(states[from])
					for i in range(from, commands.size()):
						p.step(commands[i])
					runs += 1
					if p.global_position.distance_to(end) > worst:
						worst = p.global_position.distance_to(end)
						worst_of = "%s, route %d at %.2f from %d" % [kind, route, start, from]
	check(rolled > 20 / SLOWER and moved > 20 / SLOWER, "(the cart rolls %.0f m and the people move %.0f m in fifteen runs)" % [rolled, moved])
	check(worst < 0.003, "%d times run again: the same end (%.1f mm off at worst: %s)" % [runs, worst * 1000, worst_of])


## Leaning on it and walking along it where the ground falls away: from any state the same to the last bit.
func _lean() -> void:
	var runs := 0
	var off := 0.0
	var touched := 0
	var route := mini(1, usual + 1)
	var length := MapData.path_length(MapData.route_path(0, route))
	for metres: float in [10.0, 13.0]:
		for phase: int in [110, 220]:
			fresh()
			put(0, metres / length, route)
			var h := hauler(0)
			var p := someone(0, yard)
			var first := tick + 1
			for i in 240:
				h.place(pose() * Vector3(0, 2.12, 0), 0)
				h.grounded = true
				tick += 1
				game.tick(tick)
			p.place(Session.cart.at(first - 1) * Vector3(2.4, 0.3, 0), 0)
			p._tick = first - 1
			var states := []
			var commands := []
			for i in 240:
				var c := Command.new()
				c.tick = first + i
				var here := Session.cart.at(c.tick).affine_inverse() * p.global_position
				var side := -signf(here.x)
				var way: Vector3 = [Vector3(side, 0, 0), Vector3(side, 0, 0), Vector3(side * 0.5, 0, -signf(here.z)),
						Vector3(-side if absf(here.x) < 2.4 else 0.0, 0, -signf(here.z))][(c.tick + phase) / 80 % 4]
				way = Session.cart.at(c.tick).basis * way
				c.set_direction(Vector2(way.x, way.z).normalized())
				commands.append(c)
				states.append(p.save())
				p.step(c)
				touched += int(Cart.press(p.global_position, Session.cart.at(c.tick), 0.03)[0] > 0.0)
			states.append(p.save())
			for from in range(0, 240, 5):
				p._tick = commands[from].tick - 1
				p.load_state(states[from])
				runs += 1
				for i in range(from, mini(240, from + 30)):
					p.step(commands[i])
					off = maxf(off, p.global_position.distance_to(states[i + 1][0]))
	check(touched > 300, "(up against it for %d ticks)" % touched)
	check(off < 0.000002, "%d times run again: the very same steps (%.3f mm off at worst)" % [runs, off * 1000])


# ---- bots

const Brain := preload("res://bots/brain.gd")
const Nav := preload("res://bots/nav.gd")


func _bot(crew: int, at: Vector3, goal: Vector3) -> Array:
	var brain := Brain.new()
	brain.nav = Nav.new(get_world_3d().direct_space_state)
	brain.others = func() -> Array: return Session.players.values()
	brain.goal = goal
	var p := Session.add_bot(brain.think, crew)
	p.place(at + Vector3(0, 0.05, 0), 0)
	p.safe_until = 0
	p.from_room = false
	return [p, brain]


## Straight past it, from every side to every other, and down from the top of it.
func _bots() -> void:
	for share: float in [0.0, 0.5, 0.85]:
		var late := 0
		var walks := 0
		var longest := 0
		for from in 8:
			for by: int in [3, 4, 5]:
				fresh()
				put(0, share)
				var a := pose().origin + Vector3.FORWARD.rotated(Vector3.UP, from * TAU / 8) * 4.2
				var b := pose().origin + Vector3.FORWARD.rotated(Vector3.UP, (from + by) * TAU / 8) * 4.2
				if MapData.terrain:
					a.y = MapData.terrain.floor_below(a + Vector3(0, 1.8, 0))
					b.y = MapData.terrain.floor_below(b + Vector3(0, 1.8, 0))
				a.y += 0.05
				b.y += 0.05
				if blocked(a) or blocked(b):
					continue
				if MapData.terrain and not (MapData.terrain.trodden(a) and MapData.terrain.trodden(b)):
					continue
				var bot := _bot(0, a, b)
				walks += 1
				var took := 0
				while took < 600 and Vector2(bot[0].global_position.x - b.x, bot[0].global_position.z - b.z).length() > 0.85:
					took += 1
					run(1)
				longest = maxi(longest, took)
				late += int(took >= 600) # now and then one turns back half way and goes round the other side: 7 to 8 s
				if took >= 600:
					print("    from %.2v to %.2v: at %.2v" % [a, b, bot[0].global_position])
		check(walks >= 6 and late == 0, "at %.0f%%: a bot walks round it, %d ways, %d too slow, the longest %.1f s" % [share * 100, walks, late, longest / 60.0])
	fresh()
	put(0, 0.5)
	var top := _bot(0, pose() * Vector3(0.3, 2.1, 0), Session.cart.outside(pose() * Vector3(2.9, 0, 0), 0.5, tick))
	run(90)
	check(top[0].global_position.y < pose().origin.y + 0.3, "and gets down from the top of it")
	# nobody is seen or shot at through it
	fresh()
	put(0, 0.5)
	var a := _bot(0, pose() * Vector3(0, 0, 6), pose() * Vector3(0, 0, 6))
	var b := someone(1, pose() * Vector3(0, 0, -3.2))
	b.health = 200
	run(120)
	check(not a[1]._sees(a[0], b) and b.health == 200 and judged.is_empty(), "nobody behind it is seen or shot at")
	b.place(pose() * Vector3(0, 2.12, 0), 0)
	b.safe_until = 0
	var saw := false
	for i in 10: # they look about like people: up to five seconds until it has seen him and fired
		run(30)
		saw = saw or a[1]._sees(a[0], b)
		if saw and not judged.is_empty():
			break
	check(saw and not judged.is_empty(), "somebody on top of it is")
	# cover
	fresh()
	put(0, 0.5)
	a = _bot(0, pose() * Vector3(0.5, 0, 3.2), pose() * Vector3(0.5, 0, 3.2))
	b = someone(1, pose() * Vector3(0, 0, 12))
	a[1].crew_job = "escort"
	run(40)
	Session.server.damage(a[0], 150, b.id)
	var hidden := 0
	for i in 200: # a second and a half to get there
		run(1)
		hidden += int(not a[1].clear(b.eye(), a[0].center()))
	check(hidden > 60, "a hauler who is hurt puts the cart between them (%d of 200 ticks)" % hidden)
