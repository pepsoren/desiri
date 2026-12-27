extends "res://tests/abilities/rules_test.gd"
## Reva's rules on the real map, one server and no network, ticked by hand. Numbers and sentences are from
## kits/TWO.md. The whole-map check of where a dash may end is reva_map_test, the network is tests/net/reva.py
## and what bots do with her is reva_bots_test.
##   tests/abilities/reva.sh            everything
##   tests/abilities/reva.sh blade      one part

const Blade := preload("res://abilities/reva_blade.gd")
const Dash := preload("res://abilities/reva_dash.gd")
const Rush := preload("res://abilities/reva_rush.gd")
const Unseen := preload("res://abilities/reva_unseen.gd")
const Cards := preload("res://abilities/cards.gd")
const Gun := preload("res://player/gun.gd")
const Things := preload("res://abilities/things.gd")
const Veil := preload("res://net/veil.gd")
const Wire := preload("res://net/wire.gd")
const Shop := preload("res://sim/shop_rules.gd")
const Heads := preload("res://ui/heads.gd")
const Wall := preload("res://abilities/moda_wall.gd")
# compiled here because a headless game never loads them
const LookScript := preload("res://heroes/reva_look.gd")
const BodyScript := preload("res://heroes/reva_body.gd")

var REVA := Heroes.find("reva")
var MERJENSY := Heroes.find("merjensy")
var KOSHEN := Heroes.find("koshen")
var MODA := Heroes.find("moda")
var fwd := Vector3.FORWARD # from the yard, a way with nothing in it for 24 m
var side := Vector3.RIGHT
var walls: Array[Node] = []


func _ready() -> void:
	parts = ["numbers", "blade", "timing", "turns", "dash", "air", "catch", "rush", "unseen", "shown", "first", "heads", "objectives", "others", "mirror", "death", "cards"]
	await super._ready()


func fresh() -> void:
	for w in walls:
		remove_child(w) # out of the physics world at once: no frame passes between two parts
		w.queue_free()
	walls.clear()
	super.fresh()


# ---- helpers

## The first way out of the yard with nothing in it, looked for once.
func _open_way() -> void:
	await get_tree().physics_frame
	var space := get_world_3d().direct_space_state
	for i in 72:
		var yaw := deg_to_rad(i * 5.0)
		var way := Vector3(-sin(yaw), 0, -cos(yaw))
		var right := way.cross(Vector3.UP)
		var clear := true
		for across: float in [-2.5, -1.2, 0.0, 1.2, 2.5]:
			for up: float in [0.4, 1.6]:
				var from: Vector3 = YARD + right * across + Vector3(0, up, 0)
				clear = clear and Gun.wall_point(space, from, way, 24.0).distance_to(from) > 23.9
		if clear:
			fwd = way
			side = right
			return
	check(false, "there is an open way out of the yard")


func at(d: float, across := 0.0, up := 0.0) -> Vector3:
	return YARD + fwd * d + side * across + Vector3(0, up, 0)


func yaw_of(way: Vector3) -> float:
	return atan2(-way.x, -way.z)


## Reva of `crew` at `from`, looking along `way` (level).
func reva(crew := 0, from := YARD, way := Vector3.ZERO) -> Player:
	way = fwd if way == Vector3.ZERO else way
	var p := someone(crew, from, REVA, from + Vector3(0, 1.62, 0) + way * 30.0)
	p.place(from + Vector3(0, 0.02, 0), yaw_of(way))
	p.safe_until = 0
	return p


func foe(where_: Vector3, hero := 0, crew := 1) -> Player:
	var p := someone(crew, where_, hero, where_ + Vector3(0, 1.62, 0) - fwd * 30.0)
	return p


func look(p: Player, way: Vector3) -> void:
	aims[p.id] = p.eye() + way * 30.0


func hold(p: Player, button: int, ticks: int) -> void:
	keys[p.id] |= button
	run(ticks)
	keys[p.id] &= ~button


func out(p: Player) -> bool:
	return Blade.is_out(p.kit)


func ult_on(p: Player) -> bool:
	return p.kit.phase[Kit.ULTIMATE] == Phase.ACTIVE


## Goes unseen: full charge, E, the half second.
func vanish(p: Player) -> void:
	full(p)
	tap(p, Command.ULTIMATE)
	run(31)


func hidden(viewer: Player, p: Player) -> bool:
	return Session.server.hidden(viewer, p)


## Throws and waits until it is back. Returns the ticks from leaving the hand to being caught, and how far out it got.
func fly(p: Player, each := Callable()) -> Array:
	keys[p.id] |= Command.FIRE
	for i in 30:
		run(1)
		if out(p):
			break
	keys[p.id] &= ~Command.FIRE
	var ticks := 0
	var far := 0.0
	var from := Blade.take(p.kit, Blade.FROM)
	while out(p) and ticks < 700:
		far = maxf(far, Blade.take(p.kit, Blade.AT).distance_to(from))
		if each.is_valid():
			each.call(ticks)
		run(1)
		ticks += 1
	return [ticks, far]


func wall(centre: Vector3, way: Vector3, wide := 4.0, high := 4.0, thick := 0.3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Gun.WORLD_LAYER
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(wide, high, thick)
	shape.shape = box
	body.add_child(shape)
	add_child(body)
	body.global_position = centre + Vector3(0, high / 2.0, 0)
	body.rotation.y = yaw_of(way)
	walls.append(body)
	await get_tree().physics_frame
	await get_tree().physics_frame


func bell_on(owner: Player, at_: Vector3) -> Things.Thing:
	var t := Session.things.add(owner, Kit.TWO, at_, tick - 20, tick, tick + 240, 300)
	run(1)
	return t


## Moda's wall of light with its foot at `foot`, facing `faces`, standing from `later` ticks on.
func wall_of(owner: Player, foot: Vector3, faces: Vector3, later := 0) -> Things.Thing:
	var t := Session.things.add(owner, Kit.ONE, foot, tick - 20, tick + later, tick + 600, 500)
	t.extra = Wall.yaw_byte(yaw_of(faces))
	run(1)
	return t


func flights(of: Player) -> Array:
	return acted.filter(func(a: Dictionary) -> bool: return a.ability == "blade_at" and a.player == of.id)


func hits(of: Player) -> Array:
	return acted.filter(func(a: Dictionary) -> bool: return a.ability == "blade" and a.player == of.id)


# ---- the numbers

func _numbers() -> void:
	await _open_way()
	var h: RefCounted = Heroes.all()[REVA]
	check(Heroes.all()[h.index].key == "reva" and REVA == Heroes.find("reva"), "in the hero list")
	check(h.health == 180 and near(h.speed, Tuning.RUN_SPEED * 1.08, 0.001), "180 health, runs 8%% faster than others (%.2f m/s)" % h.speed)
	check(h.gun == null and not h.many, "no gun, each crew has at most one")
	var b: Ability = h.abilities[Kit.WEAPON]
	check(b.windup == 7 and b.speed == 26.0 and b.reach == 15.0 and b.back_speed == 30.0 and b.damage == 50, "blade: 0.12 s wind-up, 26 m/s to 15 m, back at 30 m/s, 50")
	var d: Ability = h.abilities[Kit.ALT]
	check(Dash.METRES == 8.0 and d.active == 13 and d.wait == 420 and Dash.CUT == 150 and near(rad_to_deg(Dash.TILT), 30, 0.001), "dash: 8 m in 0.22 s, 30 degrees, 7 s wait, a catch takes 2.5 s off")
	var r: Ability = h.abilities[Kit.ONE]
	check(Rush.PERCENT == 40 and r.active == 240 and r.wait == 720 and r.windup == 0, "rush: 40% faster for 4 s, no wind-up, 12 s wait")
	var u: Ability = h.abilities[Kit.ULTIMATE]
	check(u.cost == 9000 and u.windup == 30 and u.active == 720 and Unseen.SHIMMER == 4.0 and Unseen.FLICKERS == 24 and Unseen.FRESH_FOR == 60 and Unseen.PERCENT == 50,
			"unseen: 150 s of charge, 0.5 s wind-up, 12 s, shimmer within 4 m, flicker 0.4 s, 50% more for 1 s")
	check(b.sound == "reva_blade_throw" and d.sound == "reva_dash" and r.sound == "reva_rush" and u.sound == "reva_unseen_windup", "each asks for its sound by name")
	var wishes: Array = Shop.BUILDS["reva"]
	check(Cards.list("reva").size() == 8 and wishes.size() >= 8, "8 cards and a build list")
	var sum := 0
	for n: int in Cards.READY_MADE["reva"]:
		sum += n
	var others_sum := 0
	for n: int in Cards.READY_MADE["sunday"]:
		others_sum += n
	check(Cards.READY_MADE["reva"].size() == 8 and sum == others_sum, "a ready-made set that spends as many points as the others (%d)" % sum)
	for icon: String in ["blade", "dash", "rush", "unseen"]:
		check(ResourceLoader.exists("res://ui/icons/reva-%s.png" % icon), "icon reva-%s" % icon)


# ---- the blade

func _blade() -> void:
	var s := reva()
	var mate := foe(at(3.0, 0.0), 0, 0)
	mate.place(at(3.0, 0.3) + Vector3(0, 0.02, 0), 0)
	var e := foe(at(6.0))
	var past := foe(at(11.0))
	var beyond := foe(at(17.0))
	var aside := foe(at(8.0, 1.6))
	run(3)
	var got := fly(s)
	check(e.health == 100, "50 on the way out and once more on the way back (%d left)" % e.health)
	check(past.health == 100, "it goes on through people: the next one too (%d left)" % past.health)
	check(beyond.health == 200 and aside.health == 200, "not past 15 m, nor somebody 1.6 m to the side")
	check(mate.health == 200, "nor a friend")
	var h := hits(s)
	check(h.size() == 4 and h.filter(func(a: Dictionary) -> bool: return a.back).size() == 2, "each once a leg (%d hits)" % h.size())
	check(near(got[1], 15.0, 0.05), "it turns at 15 m (%.2f)" % got[1])
	var list := flights(s)
	var from := Blade.take(s.kit, Blade.FROM)
	var steps: Array = []
	for i in range(1, 30):
		steps.append(list[i].at.distance_to(list[i - 1].at) * 60.0)
	check(near(steps[0], 26.0, 0.8) and near(steps[20], 26.0, 0.8), "26 m a second on the way out (%.1f)" % steps[10])
	var returning := list.filter(func(a: Dictionary) -> bool: return a.back)
	var v: float = returning[3].at.distance_to(returning[2].at) * 60.0
	check(near(v, 30.0, 0.8), "30 m a second on the way back (%.1f)" % v)
	# it comes back to where he is now
	acted.clear()
	s.place(at(0) + Vector3(0, 0.02, 0), yaw_of(fwd))
	got = fly(s, func(i: int) -> void:
		if i == 36:
			s.place(at(1.0, 2.4) + Vector3(0, 0.02, 0), yaw_of(fwd)))
	var last: Vector3 = flights(s)[-1].at
	check(flights(s)[-1].caught and last.distance_to(Blade.hand(s)) < 0.55 and last.distance_to(at(0, 0, Blade.HAND)) > 1.5,
			"and it comes back to where they are now, not where they threw from (%.2f m from the hand)" % last.distance_to(Blade.hand(s)))


func _timing() -> void:
	var s := reva()
	run(3)
	keys[s.id] = Command.FIRE
	var before: int = s.kit.memory[Blade.SERIAL]
	var first := -1
	for i in 20:
		run(1)
		if out(s):
			first = i
			break
	check(first == 7, "it leaves the hand 0.12 s after the click (%d ticks)" % first)
	var thrown: Array = [s.kit.memory[Blade.SERIAL]]
	var flown := 0
	while out(s) and flown < 200:
		run(1)
		flown += 1
		if s.kit.memory[Blade.SERIAL] != thrown[0]:
			break
	check(s.kit.memory[Blade.SERIAL] == before + 1, "nothing to throw until it is back, with the button held all along")
	check(near(flown / 60.0, 1.08, 0.09), "the whole way there and back takes about 1.1 s (%.2f)" % (flown / 60.0))
	run(12)
	check(s.kit.memory[Blade.SERIAL] == before + 2, "then the next one goes at once")
	keys[s.id] = 0
	# near a wall
	fresh()
	await wall(at(6.0), fwd)
	s = reva()
	var behind := foe(at(7.2))
	var front := foe(at(3.0))
	run(3)
	var got := fly(s)
	check(near(got[1], 5.85, 0.3), "a wall turns it round at once (at %.1f m)" % got[1])
	check(near(got[0] / 60.0, 0.45, 0.09), "near a wall it is back in about 0.45 s (%.2f)" % (got[0] / 60.0))
	check(behind.health == 200 and front.health == 100, "nobody behind the wall is hurt, the one before it twice")


func _turns() -> void:
	var s := reva()
	var sun := foe(at(9.0), SUNDAY)
	var inside := foe(at(9.0, 0.0))
	inside.place(at(9.0, 0.6) + Vector3(0, 0.02, 0), 0)
	run(3)
	var bell := bell_on(sun, at(9.0))
	var had := bell.health
	var got := fly(s)
	check(got[1] < 8.0 and flights(s).any(func(a: Dictionary) -> bool: return a.stopped == "bell"), "a bell turns it round where it is met (%.1f m)" % got[1])
	check(had - bell.health >= 50 and inside.health == 200, "and hurts the bell (%d), not who is inside" % (had - bell.health))
	# Sunday's ring
	fresh()
	s = reva()
	sun = foe(at(11.0), SUNDAY)
	run(3)
	tap(sun, Command.ABILITY_1)
	run(40)
	var charge := sun.kit.charge
	got = fly(s)
	check(sun.health == sun.hero.health and got[1] < 7.0, "the ring turns it round at its edge (%.1f m, ring at 6)" % got[1])
	check(sun.kit.charge > charge, "and counts as stopped by the ring")
	# something that can be shot
	fresh()
	s = reva()
	var m := foe(at(16.0), MERJENSY)
	run(3)
	aims[m.id] = at(9.0)
	tap(m, Command.ABILITY_2)
	run(50)
	var lamp: Things.Thing = Session.things.of(m.slot, Kit.TWO, tick)
	if lamp:
		var hp := lamp.health
		s.place(YARD + Vector3(0, 0.02, 0), yaw_of(fwd))
		look(s, ((lamp.pos + Vector3(0, 0.3, 0)) - s.eye()).normalized())
		run(2)
		got = fly(s)
		check(lamp.health == hp - 50 and flights(s).any(func(a: Dictionary) -> bool: return a.stopped == "thing"), "a lamp in the way is hurt and turns it round (%d left)" % lamp.health)
	else:
		check(false, "a lamp landed to throw at")
	# the cart
	fresh()
	game.rules.debug_skip_vote()
	run(1, true)
	game.rules.debug_set_cart(0, 0.4)
	run(2, true)
	var cart: Vector3 = game.rules.cart_pos
	var away := Vector3(1, 0, 0)
	var space := get_world_3d().direct_space_state
	for i in 16:
		var w := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 16.0)
		if Gun.wall_point(space, cart + Vector3(0, 1.0, 0), w, 7.0).distance_to(cart + Vector3(0, 1.0, 0)) > 6.9:
			away = w
			break
	s = reva(0, cart + away * 5.0, -away)
	look(s, (cart + Vector3(0, 0.9, 0) - s.eye()).normalized())
	run(2)
	got = fly(s)
	check(flights(s).any(func(a: Dictionary) -> bool: return a.stopped == "") and got[1] < 5.5, "the cart turns it round (%.1f m)" % got[1])
	# on the way back nothing turns it: a wall that has come between is passed through
	fresh()
	s = reva()
	var shy := foe(at(4.0, 2.0))
	run(3)
	keys[s.id] = Command.FIRE
	run(8)
	keys[s.id] = 0
	run(36) # it is at 15 m and turning
	s.place(at(2.0, 6.0) + Vector3(0, 0.02, 0), yaw_of(fwd))
	await wall(at(4.6, 3.4), side, 0.3, 4.0, 9.0)
	var turned := Blade.take(s.kit, Blade.AT)
	while out(s):
		run(1)
	check(flights(s)[-1].caught and (turned - YARD).dot(fwd) > 10.0, "walls do not turn it on its way back")
	# and it hurts nobody through one: asked of the blade itself, from one side of the wall to the other
	var b: Ability = s.hero.abilities[Kit.WEAPON]
	var open_way: bool = b._open(Session, s, at(4.0, 1.5, 1.2), at(3.0, 1.5, 1.0), tick, float(tick), float(tick))
	var through: bool = b._open(Session, s, at(5.2, 1.5, 1.2), at(4.0, 1.5, 1.0), tick, float(tick), float(tick))
	check(open_way and not through, "but it hurts nobody through one (%s %s, way %.2v)" % [open_way, through, fwd])
	fresh()


# ---- the dash

func _dash() -> void:
	var s := reva()
	run(3)
	var from := s.global_position
	keys[s.id] = Command.ALT
	run(1)
	keys[s.id] = 0
	var ticks := 1
	while s.kit.phase[Kit.ALT] == Phase.ACTIVE and ticks < 40:
		run(1)
		ticks += 1
	var went := s.global_position - from
	check(near(Vector2(went.x, went.z).length(), 8.0, 0.35) and ticks <= 14, "8 m in 0.22 s (%.2f m, %d ticks)" % [Vector2(went.x, went.z).length(), ticks])
	check(went.normalized().dot(fwd) > 0.999 and absf(went.y) < 0.1, "the way they look, level with the ground")
	run(30)
	var more := (s.global_position - from).length() - 8.0
	check(more < 1.0, "and does not slide on after it (%.2f m)" % more)
	check(near(s.kit.left[Kit.ALT] / 60.0, 6.5, 0.3), "then 7 s wait (%.1f s left)" % (s.kit.left[Kit.ALT] / 60.0))
	# on the ground the pitch does not count
	fresh()
	s = reva()
	run(3)
	look(s, (fwd + Vector3.UP).normalized())
	run(2)
	from = s.global_position
	tap(s, Command.ALT)
	run(14)
	check(absf(s.global_position.y - from.y) < 0.1 and near((s.global_position - from).dot(fwd), 8.0, 0.6), "looking up on the ground: still level")
	# a wall
	fresh()
	await wall(at(3.0), fwd)
	s = reva()
	run(3)
	tap(s, Command.ALT)
	run(20)
	var reached := (s.global_position - YARD).dot(fwd)
	check(reached > 2.0 and reached < 2.85 - s.hero.body_radius + 0.05, "it stops at a wall (%.2f m, the wall at 2.85)" % reached)
	# and everyone can tell, also when it goes nowhere at all, until well before the next one
	for case: Array in [[3.0, "after a run"], [0.95, "right in front of them"]]:
		fresh()
		await wall(at(case[0]), fwd)
		s = reva()
		run(3)
		var dash: RefCounted = s.hero.abilities[Kit.ALT]
		var was: int = s.kit.shown()
		var heard := []
		var back := 0.0
		keys[s.id] = Command.ALT
		for i in 40:
			run(1)
			keys[s.id] = 0
			heard.append_array(dash.sounds(was, s.kit.shown()))
			was = s.kit.shown()
			back = maxf(back, -s.velocity.dot(fwd))
		check(heard == ["reva_dash", "reva_bump"], "a wall %s: the dash and the knock are both heard, once (%s)" % [case[1], heard])
		check(was & Blade.BUMPED != 0 and was & Blade.DASHING == 0, "and it shows for a while")
		check(back > 1.0 and back <= 4.0 and s.velocity.length() < 0.1, "they come a hand's breadth off it and stand (%.1f m/s)" % back)
		check(s.can_move() if s.has_method("can_move") else s.kit.status[Kit.HELD] == 0, "and are free at once")
		run(s.kit.left[Kit.ALT] - 119)
		check(s.kit.phase[Kit.ALT] == Phase.WAITING and s.kit.shown() & Blade.BUMPED == 0, "gone again before the next dash")
	fresh()
	s = reva()
	run(3)
	tap(s, Command.ALT)
	run(20)
	check(s.kit.shown() & Blade.BUMPED == 0, "a dash that meets nothing says nothing of the kind")
	fresh()
	await wall(at(3.0), fwd.rotated(Vector3.UP, deg_to_rad(65)), 8.0)
	s = reva()
	run(3)
	tap(s, Command.ALT)
	run(20)
	var w: Node3D = walls[0]
	var n := w.global_basis.z * signf(w.global_basis.z.dot(YARD - w.global_position))
	check((s.global_position - w.global_position).dot(n) > s.hero.body_radius - 0.05, "and never gets through a wall met at a slant")
	# shields do not stop them
	fresh()
	s = reva()
	var sun := foe(at(9.0), SUNDAY)
	run(3)
	tap(sun, Command.ABILITY_1)
	run(40)
	tap(s, Command.ALT)
	run(14)
	check((s.global_position - YARD).dot(fwd) > 7.0 and s.global_position.distance_to(sun.global_position) < 3.0, "a ring does not stop them (%.1f m on)" % (s.global_position - YARD).dot(fwd))
	# held
	fresh()
	s = reva()
	run(3)
	s.kit.status[Kit.HELD] = 90
	from = s.global_position
	tap(s, Command.ALT)
	run(14)
	check(s.global_position.distance_to(from) < 0.1 and s.kit.phase[Kit.ALT] == Phase.READY, "somebody held cannot dash, and keeps it")


func _air() -> void:
	for case: Array in [[60.0, 4.0], [-60.0, -4.0], [15.0, 2.07], [0.0, 0.0]]:
		fresh()
		var s := reva(0, at(0, 0, 8.0))
		s.place(at(0, 0, 8.0), yaw_of(fwd))
		var pitch := deg_to_rad(case[0])
		look(s, fwd * cos(pitch) + Vector3.UP * sin(pitch))
		run(1)
		var from := s.global_position
		keys[s.id] = Command.ALT
		run(1)
		keys[s.id] = 0
		while s.kit.phase[Kit.ALT] == Phase.ACTIVE:
			run(1)
		var went := s.global_position - from
		var flat := Vector2(went.x, went.z).length()
		check(near(went.y, case[1], 0.4) and near(Vector3(flat, went.y, 0).length(), 8.0, 0.5),
				"in the air looking %d degrees: %.1f m up, %.1f m on" % [case[0], went.y, flat])


func _catch() -> void:
	var left: Array = []
	for catching: bool in [false, true]:
		fresh()
		var s := reva()
		run(3)
		keys[s.id] = Command.FIRE
		run(8)
		keys[s.id] = 0
		for i in 90:
			run(1)
			if s.kit.memory[Blade.STATE] == Blade.BACK and Blade.take(s.kit, Blade.AT).distance_to(Blade.hand(s)) < 7.0:
				break
		if not catching:
			while out(s):
				run(1)
		var from_dash := tick
		tap(s, Command.ALT)
		while s.kit.phase[Kit.ALT] == Phase.ACTIVE:
			run(1)
		run(40)
		check(not out(s), "(the blade is back)")
		left.append(s.kit.left[Kit.ALT] + (tick - from_dash))
	check(left[0] - left[1] == 150, "catching it in a dash takes 2.5 s off the wait (%d ticks)" % (left[0] - left[1]))


# ---- rush

func _rush() -> void:
	var went: Array = []
	for on: bool in [false, true]:
		fresh()
		var s := reva()
		run(3)
		if on:
			tap(s, Command.ABILITY_1)
		keys[s.id] = Command.FORWARD
		run(30)
		var from := s.global_position
		run(60)
		went.append(Vector2(s.global_position.x - from.x, s.global_position.z - from.z).length())
		if on:
			check(s.kit.phase[Kit.ONE] == Phase.ACTIVE and s.kit.quiet(s.kit.shown()), "no wind-up, and their steps are quiet while it lasts")
			check(near(s.kit.speed(), 1.4, 0.001), "one factor, the biggest of what hurries them (%.2f)" % s.kit.speed())
	check(near(went[1] / went[0], 1.4, 0.04), "40%% faster (%.2f against %.2f m in a second)" % [went[1], went[0]])
	var rallied: Array = []
	for on: bool in [false, true]: # Moda's Rally is 20% faster running: Rush does not add to it
		fresh()
		var s := reva()
		var mate := foe(at(-3.0), MODA, 0)
		run(3)
		full(mate)
		tap(mate, Command.ULTIMATE)
		run(90)
		if on:
			tap(s, Command.ABILITY_1)
		keys[s.id] = Command.FORWARD
		run(30)
		var from := s.global_position
		run(60)
		rallied.append(Vector2(s.global_position.x - from.x, s.global_position.z - from.z).length())
	check(near(rallied[0] / went[0], 1.2, 0.04) and near(rallied[1] / went[0], 1.4, 0.04),
			"rallied %.2f, rallied and rushing %.2f times as fast: the bigger counts, not both" % [rallied[0] / went[0], rallied[1] / went[0]])
	fresh()
	var s := reva()
	run(3)
	keys[s.id] = Command.ABILITY_1
	run(1)
	keys[s.id] = 0
	var on := 1
	while s.kit.phase[Kit.ONE] == Phase.ACTIVE and on < 600:
		run(1)
		on += 1
	check(near(on, 240, 2), "for 4 s (%d ticks)" % on)
	check(near(s.kit.left[Kit.ONE], 720, 2) and not s.kit.quiet(s.kit.shown()) and s.kit.speed() == 1.0, "then 12 s wait, counted from when it ends")
	# the cart is pushed no faster
	var pushed: Array = []
	for with_rush: bool in [false, true]:
		fresh()
		game.rules.debug_skip_vote()
		run(1, true)
		game.rules.debug_set_cart(0, 0.4)
		var p := reva(0, game.rules.cart_pos + Vector3(0, 0, 3))
		run(3, true)
		var from := game.rules.cart_s
		if with_rush:
			keys[p.id] = Command.ABILITY_1
		for i in 180:
			p.place(game.rules.cart_pos + Vector3(0, 0.05, 2.6), 0)
			run(1, true)
		pushed.append(game.rules.cart_s - from)
	check(pushed[0] > 1.0 and near(pushed[0], pushed[1], 0.05), "it adds nothing to the cart's push (%.2f and %.2f m)" % [pushed[0], pushed[1]])


# ---- unseen

func _unseen() -> void:
	var s := reva()
	var e := foe(at(20.0))
	var mate := foe(at(-6.0), 0, 0)
	run(3)
	full(s)
	keys[s.id] = Command.ULTIMATE
	run(1)
	keys[s.id] = 0
	var wind := 1
	while s.kit.phase[Kit.ULTIMATE] == Phase.WINDUP and wind < 90:
		check(not hidden(e, s), "seen all through the wind-up") if wind == 29 else null
		run(1)
		wind += 1
	check(near(wind, 30, 1) and ult_on(s), "0.5 s of wind-up (%d ticks)" % wind)
	check(s.kit.charge < 20, "it takes the whole charge")
	check(hidden(e, s) and not hidden(mate, s), "the other crew may not know where they are, their own may")
	check(s.kit.unseen() and s.kit.shown() & Blade.HIDDEN != 0, "and everyone's machine can tell what to draw")
	for d: float in [4.4, 3.6]:
		e.place(s.global_position + fwd * d, 0)
		check(hidden(e, s) == (d > 4.0), "at %.1f m: %s" % [d, "nothing" if d > 4.0 else "the shimmer"])
	e.place(at(20.0) + Vector3(0, 0.02, 0), 0)
	# dash and rush do not end it
	tap(s, Command.ALT)
	run(20)
	tap(s, Command.ABILITY_1)
	run(5)
	check(ult_on(s) and hidden(e, s), "dash and rush do not end it")
	# being hurt
	Session.server.damage(s, 10, e.id)
	run(1)
	check(ult_on(s) and not hidden(e, s), "being hurt shows them, and does not end it")
	var shows := 1
	while not hidden(e, s) and shows < 120:
		run(1)
		shows += 1
	check(near(shows, 24, 2), "for 0.4 s (%d ticks)" % shows)
	# the block sent to the other crew has no place in it
	var all: Array = Session.players.values()
	var block := Wire.write_players(tick, all)
	var blanked := Veil.blank(block, all.find(s), s)
	var o := 5 + all.find(s) * Wire.PLAYER_BYTES
	var empty := blanked[o + 12] == Kit.ACT_GONE and blanked[o + 13] == 0
	for i in range(2, 11):
		empty = empty and blanked[o + i] == 0
	var rest := blanked.duplicate()
	for i in Wire.PLAYER_BYTES:
		rest[o + i] = block[o + i]
	check(empty and rest == block and blanked[o] == s.slot, "what that crew is sent has no place, look or act of theirs, and nobody else's entry changes")
	# 12 s at most
	fresh()
	s = reva()
	run(3)
	vanish(s)
	var on := 0
	while ult_on(s) and on < 900:
		run(1)
		on += 1
	check(near(on, 720, 2), "12 s at most (%.1f)" % (on / 60.0))
	check(not s.kit.unseen(), "then seen again")
	# a throw ends it, at the start of the wind-up
	fresh()
	s = reva()
	e = foe(at(20.0))
	run(3)
	vanish(s)
	keys[s.id] = Command.FIRE
	run(1)
	keys[s.id] = 0
	check(not ult_on(s) and not hidden(e, s) and not out(s), "throwing ends it, with the wind-up still to be seen")
	# a blade that is out goes with them
	fresh()
	s = reva()
	run(3)
	keys[s.id] = Command.FIRE
	run(8)
	keys[s.id] = 0
	full(s)
	tap(s, Command.ULTIMATE)
	check(s.kit.phase[Kit.ULTIMATE] == Phase.WINDUP or not out(s), "(E can be pressed with the blade out)")
	run(31)
	check(ult_on(s) and not out(s), "a blade still out is back in the hand when they vanish")


func _shown() -> void:
	# a lamp's light shows them
	var s := reva()
	var m := foe(at(12.0), MERJENSY)
	run(3)
	aims[m.id] = at(4.0, 1.5)
	tap(m, Command.ABILITY_2)
	run(60)
	s.place(at(3.0) + Vector3(0, 0.02, 0), yaw_of(fwd))
	m.place(at(20.0) + Vector3(0, 0.02, 0), 0)
	run(3)
	vanish(s)
	run(10)
	check(ult_on(s) and Session.reveals.shows(1, s.slot) and not hidden(m, s), "a lamp's light still shows them")
	# Every light
	fresh()
	s = reva()
	m = foe(at(14.0), MERJENSY)
	run(3)
	vanish(s)
	full(m)
	tap(m, Command.ULTIMATE)
	run(100)
	check(ult_on(s) and Session.reveals.shows(1, s.slot) and not hidden(m, s), "Every light still shows them")
	# Listen
	fresh()
	s = reva()
	var k := foe(at(9.0), KOSHEN)
	run(3)
	vanish(s)
	tap(s, Command.ABILITY_1)
	tap(k, Command.ABILITY_1)
	keys[s.id] = Command.FORWARD
	run(70)
	var spots: Array = Session.reveals.said(1, tick)
	check(spots.any(func(x: Array) -> bool: return x[0].distance_to(s.global_position) < 4.0), "Listen still hears their feet, unseen and on Rush")


func _first() -> void:
	var s := reva()
	var e := foe(at(6.0))
	run(3)
	vanish(s)
	fly(s)
	var h := hits(s)
	check(h.size() == 2 and h[0].damage == 75 and h[1].damage == 50, "the first hit out of it does 50%% more, the next is plain (%d, %d)" % [h[0].damage, h[1].damage])
	# too late
	fresh()
	s = reva()
	e = foe(at(20.0))
	run(3)
	vanish(s)
	run(721)
	run(60)
	e.place(at(6.0) + Vector3(0, 0.02, 0), 0)
	run(2)
	fly(s)
	h = hits(s)
	check(h.size() == 2 and h[0].damage == 50, "a hit more than 1 s after coming out is plain (%d)" % (h[0].damage if h else 0))
	fresh()
	s = reva()
	e = foe(at(6.0))
	run(3)
	vanish(s)
	e.place(at(20.0) + Vector3(0, 0.02, 0), 0)
	run(721 - 10)
	while ult_on(s):
		run(1)
	e.place(at(6.0) + Vector3(0, 0.02, 0), 0)
	run(20)
	fly(s)
	h = hits(s)
	check(h.size() == 2 and h[0].damage == 75, "one that lands within that second does, however it ended (%d)" % (h[0].damage if h else 0))


# ---- names and bars over heads

class Looking extends Node3D: ## Stands in for a hero's look, which a headless game has not got.
	var player: Node
	var saw := true
	func show_act(_act: int, _at: float) -> void:
		saw = player.view.visible

func _heads() -> void:
	var s := reva()
	var e := foe(at(3.0))
	var mate := foe(at(-3.0), 0, 0)
	run(3)
	var heads: Control = Heads.new()
	heads.game = game
	var was: Player = Session.local
	Session.local = e
	var there := func() -> bool: # as a screen has him: drawn from what it was told
		s.draw_remote(float(tick), false)
		return heads._there(s)
	check(there.call(), "(seen, the other crew has a name and bar over them)")
	vanish(s)
	check(not there.call(), "unseen: none, even close enough for the shimmer")
	Session.server.damage(s, 5, e.id)
	run(2)
	check(not there.call(), "nor while being hurt makes them flicker")
	e.place(at(20.0), 0)
	run(2)
	check(not there.call(), "nor from further off")
	Session.local = mate
	check(there.call(), "their own crew keeps seeing it")
	Session.local = e
	while ult_on(s):
		run(30)
	run(2)
	check(there.call(), "and it is back when they are seen again")
	# a host is sent nothing, so their own screen has to leave the body out; a look may draw outside the
	# view, so the view has to be hidden by the time the look is told
	var look := Looking.new()
	look.player = s
	s.view.add_child(look)
	s.set("_look", look)
	var shown := func() -> bool:
		Session.server.draw(1.0 / 60.0)
		return look.saw
	s.kit.charge = s.hero.charge
	e.place(at(12.0), 0)
	vanish(s)
	check(not shown.call(), "on the host's own screen an unseen one is not drawn from far off")
	e.place(at(3.0), 0)
	run(2)
	check(shown.call(), "and is, as a shimmer, from close")
	Session.local = was
	s.set("_look", null)
	look.free()
	heads.free()


# ---- the point and the cart

func _objectives() -> void:
	for unseen: bool in [false, true]:
		fresh()
		game.rules.debug_skip_vote()
		run(1, true)
		var s := reva(1, Vector3(5, 0.4, -5))
		var mine := someone(0, Vector3(-5, 0.4, 5))
		if unseen:
			vanish(s)
		run(90, true)
		if unseen:
			check(ult_on(s) and game.rules.capture_crew == 0 and game.rules.capture > 0.0, "unseen on the point they do not count: the others take it (%.2f s)" % (game.rules.capture * 27))
		else:
			check(game.rules.capture == 0.0, "(seen, they hold it up)")
	var moved: Array = []
	for unseen: bool in [false, true]:
		fresh()
		game.rules.debug_skip_vote()
		run(1, true)
		game.rules.debug_set_cart(0, 0.4)
		var p := reva(0, game.rules.cart_pos + Vector3(0, 0, 3))
		run(3, true)
		if unseen:
			vanish(p)
		var from := game.rules.cart_s
		for i in 180:
			p.place(game.rules.cart_pos + Vector3(0, 0.05, 2.6), 0)
			run(1, true)
		moved.append(game.rules.cart_s - from)
	check(moved[0] > 1.0 and moved[1] < 0.2, "nor for the cart (%.2f m seen, %.2f m unseen)" % [moved[0], moved[1]])


# ---- with the others

func _others() -> void:
	# Toll: silenced, and neither rush nor unseen stops
	var s := reva()
	var sun := foe(at(5.0), SUNDAY)
	run(3)
	vanish(s)
	tap(s, Command.ABILITY_1)
	full(sun)
	tap(sun, Command.ULTIMATE)
	run(110)
	check(s.kit.status[Kit.SILENCE] > 0 and s.kit.status[Kit.SLOW] > 0, "Toll still reaches them unseen")
	check(ult_on(s) and s.kit.phase[Kit.ONE] == Phase.ACTIVE, "silence ends neither rush nor unseen")
	# Moda's wall of light turns it where it stands and takes the hit, as a bell does
	fresh()
	s = reva()
	var moda := foe(at(20.0), MODA)
	var behind := foe(at(10.0))
	run(3)
	var wall := wall_of(moda, at(6.0), -fwd)
	var went := fly(s)
	check(wall.health == 500 - 50 and went[1] < 6.5 and behind.health == behind.hero.health,
			"Moda's wall turns it there, takes 50, and nobody behind is touched (%d left, %.1f m out)" % [wall.health, went[1]])
	fresh()
	s = reva()
	moda = foe(at(20.0), MODA)
	run(3)
	wall = wall_of(moda, at(5.0), -fwd, 25) # up once it has gone past
	went = fly(s)
	check(wall.health == 500 - 50 and went[1] > 12.0, "one raised behind it is struck on the way home, once (%d left)" % wall.health)
	# a bell shuts a dash in
	fresh()
	s = reva()
	sun = foe(at(20.0), SUNDAY)
	run(3)
	var bell := bell_on(sun, s.global_position)
	tap(s, Command.ALT)
	run(20)
	check(bell.health > 0 and s.global_position.distance_to(bell.pos) < bell.ability.thing_radius, "a dash does not leave a bell from inside (%.1f m from its middle)" % s.global_position.distance_to(bell.pos))
	# under the floor
	fresh()
	s = reva()
	run(3)
	keys[s.id] = Command.FIRE
	run(8)
	keys[s.id] = 0
	var age: int = s.kit.memory[Blade.AGE]
	s.kit.under = 30
	run(10)
	check(out(s) and s.kit.memory[Blade.AGE] <= age + 1, "down a hole the blade waits for them")
	# held in a cave-in: no dash, the blade flies on
	fresh()
	s = reva()
	run(3)
	keys[s.id] = Command.FIRE
	run(8)
	keys[s.id] = 0
	s.kit.status[Kit.HELD] = 150
	run(90)
	check(not out(s), "held fast, the blade still comes back to them")


func _mirror() -> void:
	var a := reva(0, at(0))
	var b := reva(1, at(7.0), -fwd)
	run(3)
	keys[a.id] = Command.FIRE
	keys[b.id] = Command.FIRE
	run(8)
	keys[a.id] = 0
	keys[b.id] = 0
	run(90)
	check(a.health == 80 and b.health == 80, "two of them throw at each other: both take both legs (%d, %d)" % [a.health, b.health])
	vanish(a)
	check(hidden(b, a) and not hidden(a, b), "one unseen is hidden from the other, not the other way")
	vanish(b)
	check(hidden(b, a) and hidden(a, b) and not out(a) and not out(b), "both unseen, neither knows the other at 7 m")


func _death() -> void:
	var s := reva()
	var e := foe(at(12.0))
	run(3)
	keys[s.id] = Command.FIRE
	run(8)
	keys[s.id] = 0
	run(5)
	Session.server.damage(s, 999, e.id)
	run(60)
	check(not s.alive and not out(s) and e.health == 200, "if they die it falls, and hurts nobody after")
	fresh()
	s = reva()
	e = foe(at(20.0))
	run(3)
	vanish(s)
	Session.server.damage(s, 999, e.id)
	run(3)
	check(not ult_on(s) and not hidden(e, s), "dying ends unseen")


# ---- cards

func _cards() -> void:
	var s := reva()
	run(3)
	var none := PackedByteArray([0, 0, 0, 0, 0, 0])
	var own := func(who: Player, i: int, n: int) -> void: # a lambda keeps the s it was made with
		var c := PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0])
		c[i] = n
		who.kit.mods.own(none, c)
	own.call(s, 0, 3)
	var got := fly(s)
	check(near(got[1], 16.5, 0.05), "Far Blade: 0.5 m a point (%.2f m at three)" % got[1])
	own.call(s, 1, 3)
	acted.clear()
	s.place(YARD + Vector3(0, 0.02, 0), yaw_of(fwd))
	fly(s)
	var list := flights(s)
	var v: float = list[5].at.distance_to(list[4].at) * 60.0
	check(near(v, 26.0 * 1.09, 0.8), "Fast Blade: 3%% a point (%.1f m/s)" % v)
	var waits := func(button: int, slot: int) -> Array:
		fresh()
		var p := reva()
		run(3)
		var c := PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0])
		c[{Kit.ALT: 2, Kit.ONE: 4}[slot]] = 3
		p.kit.mods.own(none, c)
		tap(p, button)
		while p.kit.phase[slot] == Phase.ACTIVE:
			run(1)
		return [p.kit.left[slot]]
	var dash: int = waits.call(Command.ALT, Kit.ALT)[0]
	check(near(dash, 420 - 45, 2), "Quick Dash: 0.25 s a point (%d ticks left)" % dash)
	var rush: int = waits.call(Command.ABILITY_1, Kit.ONE)[0]
	check(near(rush, 720 - 72, 2), "Quick Rush: 0.4 s a point (%d ticks left)" % rush)
	for case: Array in [[5, Kit.ONE, Command.ABILITY_1, 240 + 45, "Long Rush: 0.25 s a point"], [7, Kit.ULTIMATE, Command.ULTIMATE, 720 + 90, "Long Unseen: 0.5 s a point"]]:
		fresh()
		s = reva()
		run(3)
		own.call(s, case[0], 3)
		if case[1] == Kit.ULTIMATE:
			vanish(s)
		else:
			tap(s, case[2])
		var on := 2 if case[1] == Kit.ONE else 1
		while s.kit.phase[case[1]] == Phase.ACTIVE and on < 1200:
			run(1)
			on += 1
		check(near(on, case[3], 3), "%s (%d ticks)" % [case[4], on])
	fresh()
	s = reva()
	var e := foe(at(20.0))
	run(3)
	own.call(s, 6, 3)
	vanish(s)
	e.place(s.global_position + fwd * 3.5, 0)
	var near_one := hidden(e, s)
	e.place(s.global_position + fwd * 3.0, 0)
	check(near_one and not hidden(e, s), "Thin Air: the shimmer shows 0.25 m closer a point (3.25 m at three)")
	var cut: Array = []
	for points: int in [0, 3]:
		fresh()
		s = reva()
		run(3)
		own.call(s, 3, points)
		keys[s.id] = Command.FIRE
		run(8)
		keys[s.id] = 0
		for i in 90:
			run(1)
			if s.kit.memory[Blade.STATE] == Blade.BACK and Blade.take(s.kit, Blade.AT).distance_to(Blade.hand(s)) < 7.0:
				break
		var start := tick
		tap(s, Command.ALT)
		run(40)
		cut.append(s.kit.left[Kit.ALT] + (tick - start))
	check(near(cut[0] - cut[1], 45, 1), "Clean Catch: 0.25 s more off a point (%d ticks at three)" % (cut[0] - cut[1]))
