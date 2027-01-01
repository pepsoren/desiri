extends "res://abilities/ability.gd"
## His Q: he throws the spear and fights on with empty hands. In somebody it holds them for a moment, and until it
## is out again they take more damage, from him alone. ACTIVE from the throw until he pulls it back; RECOVER is the pull
## itself, by hand (State.BY_HAND) or on the cord. The spear is a Thing all that time, see bali_state.gd, so whoever joins
## late sees it too. What becomes of it is the server's to say.

const State := preload("res://abilities/bali_state.gd")
const Place := State.Place
const Kit := preload("res://abilities/kit.gd")
const Lob := preload("res://abilities/lob.gd")
const Line := preload("res://abilities/bali_line.gd")
const Ground := preload("res://abilities/ground.gd")
const Cart := preload("res://sim/cart.gd")

const WAIT := 14.0 # seconds, from when it is in his hands again
const DAMAGE := 40
const HOLDS := 24 # ticks
const MORE := 0.15
const OUT := 45 # as he pulls it out of somebody by hand
const TAKES := 3.2 # metres from his eye to where it is in them
const RADIUS := 0.15
const IN_AIR := 60 # ticks at most, 35 m take 46
const HASTE := 1.1
const FALLS := 40.0 # metres it falls to the floor when what it was in is gone


## One that is out of his hands, on the server.
class Out:
	var thing: RefCounted
	var place := Place.AIR
	var who: Node # it is in them
	var life := 0
	var hero := 0
	var held_by: RefCounted # the bell or the screen it is in
	var last := Vector3.INF # where they were, for one who leaves
	var way := Vector3.FORWARD # in the world
	var back := false # he is pulling


class Spear:
	extends Lob.Shot
	var ability: RefCounted
	var out: Out

	func ends(server: RefCounted, thrower: Node, stop: Vector3, met: String, who: Variant, _a: Vector3, _b: Vector3) -> void:
		ability.comes_to(server, thrower, out, stop, Lob.way_at(direction, speed, gravity, age).normalized(), met, who, picture + age)


var is_balis_spear := true
var _out := {} # server: his slot -> Out


func _init() -> void:
	title = "Empty hands"
	attacks = true
	windup = State.THROW
	active = IN_AIR + State.LASTS
	recover = State.TEAR
	wait = seconds(WAIT)
	windup_speed = 0.7
	needs_view = true
	free_hands = true
	ends_on_death = true
	sound = "bali_throw_wind"


func other_sounds() -> PackedStringArray:
	return ["bali_throw", "bali_spear_fly", "bali_spear_in", "bali_spear_wall", "bali_grip", "bali_spear_out", "bali_cord", "bali_home"]


func recover_ticks(kit: RefCounted) -> int:
	return State.GRIP if kit.memory[State.FLAGS] & State.BY_HAND else State.TEAR


func haste(_kit: RefCounted) -> float:
	return HASTE


func pace(kit: RefCounted) -> float:
	return HASTE if kit.phase[slot] == Phase.RECOVER else 1.0


## Whom the spear is in is looked at with the picture he has.
func looking(kit: RefCounted) -> bool:
	return kit.phase[slot] == Phase.WINDUP and kit.left[slot] <= 2 or kit.phase[slot] == Phase.ACTIVE


func lasts(p: Node) -> int:
	return State.LASTS + p.kit.mods.card_ticks("deep_spear")


func predicted(p: Node, _c: RefCounted, moment: Moment) -> void:
	if moment == Moment.START:
		p.kit.memory[State.FLAGS] &= ~State.BY_HAND
	elif moment == Moment.LAND:
		p.kit.memory[State.BLOW] = 0
		if p.kit.phase[Kit.ALT] == Phase.WAITING: # with it the kick is there at once
			p.kit.phase[Kit.ALT] = Phase.READY
			p.kit.left[Kit.ALT] = 0


# ---- taking it back by hand

func usable(p: Node) -> bool:
	return p.kit.phase[slot] != Phase.ACTIVE or usable_now(p)


func face(p: Node) -> Dictionary:
	return {"title": "Take back", "icon": "bali-back"} if p.kit.phase[slot] == Phase.ACTIVE and usable_now(p) else {}


## Whether Q takes it back: near enough to where it is, with nothing in between. With `c`, inside step(), people are where
## he sees them on that command; without, where they are drawn.
func usable_now(p: Node, c: RefCounted = null) -> bool:
	if p.kit.phase[slot] != Phase.ACTIVE:
		return false
	var tick: int = c.tick if c else p._tick
	var t := State.spear_of(p.slot, tick)
	if not t or State.place_of(t) not in [Place.PERSON, Place.WORLD, Place.CART] or tick < t.lands:
		return false
	var at: Vector3 = t.pos
	if State.in_person(t):
		var q: Node = Session.by_slot(t.extra & 255)
		if not q or not q.alive or Kit.absent(q.track.act):
			return false
		var feet: Vector3 = q.global_position
		if c:
			if not q.track.sample(State.view_of(p, c)):
				return false
			feet = q.track.pos
		at = feet + Vector3(0, q.hero.body_height * State.IN_AT, 0)
	elif State.place_of(t) == Place.CART:
		at = Session.cart.at(tick) * at
	var eye: Vector3 = p.global_position + Vector3(0, p.hero.eye, 0)
	if eye.distance_to(at) > TAKES + (0.0 if not State.in_person(t) else 0.4): # measured to their skin, not to their spine
		return false
	var near := at.move_toward(eye, 0.25) # it stands in the wall
	return not Ground.ray(p.get_world_3d().direct_space_state, eye, near) \
			and (State.place_of(t) == Place.CART or Session.cart.blocks(eye, near, tick) < 0.0)


func over(p: Node, c: RefCounted) -> bool:
	if c.held(Kit.BUTTONS[slot]) and not p.kit.held >> slot & 1 and usable_now(p, c):
		p.kit.memory[State.FLAGS] |= State.BY_HAND
		return true
	return false


# ---- his own screen

## He sees it leave his hand and fly at once, and stop where it looks as if it would.
func on_client(session: Node, p: Node, c: RefCounted, moment: Moment, eye: Vector3) -> bool:
	if moment != Moment.LAND:
		return false
	var way: Vector3 = c.look_direction()
	var f := {"born": float(c.tick), "from": eye, "way": way, "ends": float(IN_AIR), "met": "", "who": null}
	for age in IN_AIR:
		var a := Lob.at(eye, way, State.THROW_SPEED, State.THROW_FALLS, age)
		var b := Lob.at(eye, way, State.THROW_SPEED, State.THROW_FALLS, age + 1)
		var m := Line.first(session, p, c, a, b, RADIUS * 2.0, c.view)
		if m.met or b.distance_to(eye) > State.THROW_REACH:
			f.ends = age + (clampf(m.d / a.distance_to(b), 0.0, 1.0) if m.met else 1.0)
			f.met = m.met
			f.who = m.who
			break
	State.note(p, "throw", f)
	session.told.emit("bali_throw", [p.slot, c.tick, eye, way])
	return false


# ---- server: the throw

func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, eye: Vector3) -> void:
	if moment != Moment.LAND:
		return
	var now: int = server.now()
	var way: Vector3 = c.look_direction()
	_forget(p, now)
	var out := Out.new()
	out.way = way
	out.last = eye
	out.thing = p.things.add(p, slot, eye, now, now + IN_AIR, now + p.kit.mods.active(self) + State.TEAR)
	_say(p.things, out, eye, way, now)
	_out[p.slot] = out
	var shot := Spear.new()
	shot.ability = self
	shot.out = out
	shot.owner = p.slot
	shot.by = p.id
	shot.crew = p.crew
	shot.from = eye
	shot.direction = way
	shot.speed = State.THROW_SPEED
	shot.gravity = State.THROW_FALLS
	shot.radius = RADIUS
	shot.reach = State.THROW_REACH
	shot.damage = DAMAGE
	shot.basic = false # her magnet takes only what a left click sends, see kits/ANKA.md
	shot.launched = now
	shot.born = c.tick
	shot.behind = now - server.seen_by(p, c)
	shot.picture = server.cart_seen(c)
	shot.news = "bali_throw"
	server.flying.append(shot)
	var others: Array = server.session().players.keys().filter(func(id: int) -> bool: return id != p.id)
	if others:
		server.tell("bali_throw", [p.slot, c.tick, eye, way], others)
	server.acted.emit({ability = "throw", player = p.id, tick = c.tick, from = eye, way = way})


## Puts what is sent of it right.
func _say(things: RefCounted, out: Out, pos: Vector3, way: Vector3, now: int, slot_of := 0) -> void:
	var packed := State.pack_spear(out.place, way, slot_of)
	out.thing.health = packed[1]
	out.thing.extra = packed[0]
	things.move(out.thing, pos, now)


## It has stopped at `stop`, having met `met` with `who`.
func comes_to(server: RefCounted, p: Node, out: Out, stop: Vector3, way: Vector3, met: String, who: Variant, picture: float) -> void:
	if _out.get(p.slot) != out or not p.alive or p.kit.phase[slot] != Phase.ACTIVE or out.thing.gone <= server.now():
		return # he fell, or a new round began
	var now: int = server.now()
	var victim: Node = who if met == "player" else null
	out.way = way
	out.last = stop
	if victim:
		server.damage(victim, DAMAGE, p.id)
		if not victim.alive or victim.is_safe(now):
			victim = null
			_drop(server, p, out, stop)
	match met:
		"player":
			if victim:
				victim.kit.affect(Kit.HELD, HOLDS)
				_into(server, p, out, victim)
		"bell", "screen":
			server.hurt_thing(who, DAMAGE, p)
			_stands(server, p, out, stop, way)
			out.held_by = who
		"thing":
			server.hurt_thing(who, DAMAGE, p)
			_drop(server, p, out, stop)
		"ring":
			who.kit.earn(DAMAGE * who.hero.charge_per_stopped)
			_drop(server, p, out, stop)
		"cart":
			var pose: Transform3D = server.session().cart.at_time(picture)
			out.place = Place.CART
			_say(p.things, out, pose.affine_inverse() * stop, pose.basis.inverse() * way, now)
		"wall":
			_stands(server, p, out, stop, way)
		_:
			_drop(server, p, out, stop)
	p.kit.left[slot] = State.LOOSE if met == "player" and not victim else lasts(p) # it fell out of the dead at once
	out.thing.lands = now
	out.thing.gone = now + p.kit.left[slot] + State.TEAR
	server.tell("bali_stick", [p.slot, victim.slot if victim else -1, met, stop, way])
	server.acted.emit({ability = "stick", player = p.id, tick = now, met = met if met else "nothing", hit = [who.id] if met == "player" else [], at = stop, held = victim != null})


func _into(server: RefCounted, p: Node, out: Out, q: Node) -> void:
	out.place = Place.PERSON
	out.who = q
	out.life = q.life
	out.hero = q.hero.index
	_say(p.things, out, q.global_position, Basis(Vector3.UP, -q.yaw) * out.way, server.now(), q.slot)


func _stands(server: RefCounted, p: Node, out: Out, at: Vector3, way: Vector3) -> void:
	out.place = Place.WORLD
	out.who = null
	out.held_by = null
	out.last = at
	out.way = way
	_say(p.things, out, at, way, server.now())


## Down to the floor under `at`, or where it is if there is none.
func _drop(server: RefCounted, p: Node, out: Out, at: Vector3) -> void:
	var down := Ground.ray(p.get_world_3d().direct_space_state, at + Vector3(0, 0.05, 0), at - Vector3(0, FALLS, 0))
	var flat := Vector3(out.way.x, 0, out.way.z).normalized()
	_stands(server, p, out, down.position if down else at, (flat * 0.45 + Vector3.DOWN).normalized())


# ---- server: every tick while it is out

func serve(server: RefCounted, p: Node) -> void:
	var out: Out = _out.get(p.slot)
	if not out:
		return
	var now: int = server.now()
	if out.thing.gone <= now or not p.alive: # a new round, or his death
		_forget(p, now)
		return
	match p.kit.phase[slot]:
		Phase.ACTIVE:
			_look_after(server, p, out)
		Phase.RECOVER:
			if not out.back:
				_pull(server, p, out)
			elif out.place == Place.HAND_PERSON and is_instance_valid(out.who):
				out.last = _in_them(out.who)
		_:
			if out.back:
				_home(server, p, out)
			_forget(p, now)


static func _in_them(q: Node) -> Vector3:
	return q.global_position + Vector3(0, q.hero.body_height * State.IN_AT, 0)


static func _still(out: Out) -> bool:
	return is_instance_valid(out.who) and not out.who.is_queued_for_deletion() and out.who.alive and out.who.life == out.life and out.who.hero.index == out.hero


func _look_after(server: RefCounted, p: Node, out: Out) -> void:
	var now: int = server.now()
	if out.place == Place.PERSON:
		if _still(out):
			out.last = _in_them(out.who)
		else: # nobody is left to be in: it comes loose, and he tears it back
			_drop(server, p, out, out.last)
			p.kit.left[slot] = mini(p.kit.left[slot], State.LOOSE)
	elif out.held_by and (not out.held_by.stands(now) or out.held_by.health <= 0):
		_drop(server, p, out, out.last)
	if out.place == Place.AIR:
		return
	var gone: int = now + p.kit.left[slot] + State.TEAR
	if absi(gone - out.thing.gone) > 3: # his commands are what counts, and they do not come as evenly as ticks
		out.thing.gone = gone
		out.thing.changed = now


## He pulls: by hand, or on the cord.
func _pull(server: RefCounted, p: Node, out: Out) -> void:
	var now: int = server.now()
	out.back = true
	if p.kit.memory[State.FLAGS] & State.BY_HAND:
		if out.place == Place.PERSON and not _still(out):
			_drop(server, p, out, out.last)
		var victim: int = out.who.slot if out.place == Place.PERSON else -1
		out.place += Place.HAND_PERSON - Place.PERSON
		out.thing.extra = out.thing.extra & 0x1FFF | out.place << 13
		server.tell("bali_grip", [p.slot, victim, out.last])
		server.acted.emit({ability = "grip", player = p.id, tick = now, victim = victim})
	else:
		if out.place == Place.CART:
			out.last = server.session().cart.at(now) * out.thing.pos
			out.way = server.session().cart.at(now).basis * State.way_in(out.thing)
		elif out.place == Place.AIR: # it never came down: his commands ran ahead
			out.last = p.eye()
		_stands(server, p, out, out.last, out.way)
		out.place = Place.CORD
		_say(p.things, out, out.last, out.way, now)
		server.tell("bali_cord", [p.slot, out.last])
		server.acted.emit({ability = "cord", player = p.id, tick = now, at = out.last})
	out.thing.gone = now + p.kit.left[slot] + State.SLACK
	out.thing.changed = now


## His hands are full again. Out of somebody by hand it hurts once more, with what being open to him adds.
func _home(server: RefCounted, p: Node, out: Out) -> void:
	var hit := []
	if out.place == Place.HAND_PERSON and _still(out):
		var q: Node = out.who
		hit = [q.id]
		server.tell("bali_out", [p.slot, q.slot, _in_them(q)])
		server.damage(q, OUT, p.id)
	elif out.place in [Place.HAND_WORLD, Place.HAND_CART]:
		server.tell("bali_out", [p.slot, -1, out.last])
	server.acted.emit({ability = "home", player = p.id, tick = server.now(), hit = hit})


func _forget(p: Node, now: int) -> void:
	_out.erase(p.slot)
	for t: RefCounted in p.things.all:
		if t.owner == p.slot and t.slot == slot and t.ability == self:
			p.things.remove(t, now)


func on_owner_died(server: RefCounted, p: Node) -> void:
	_forget(p, server.now())


func on_owner_left(server: RefCounted, p: Node) -> void:
	_forget(p, server.now())


## More from him alone, and only while it is in them.
func opens_for(t: RefCounted, p: Node, by: Node, _tick: int) -> float:
	return MORE if by.slot == t.owner and p.crew != t.crew and State.in_person(t) and t.extra & 255 == p.slot else 0.0


# ---- for bots

## Whoever it is in keeps away from him while he comes at them with his fists.
func bot_react(p: Node, c: RefCounted, brain: RefCounted, t: RefCounted, move: Vector3) -> Vector3:
	if t.crew == p.crew or not State.in_person(t) or t.extra & 255 != p.slot or p.hero.bot_reach < 6.0 or brain.firm or c.tick - t.changed < int(20 * brain.level.notice):
		return move
	var by: Node = Session.by_slot(t.owner)
	if not by or not by.alive or by.global_position.distance_to(p.global_position) > 7.0:
		return move
	var back: Vector3 = brain.back_off(p, by.global_position)
	return back if back != Vector3.ZERO else move
