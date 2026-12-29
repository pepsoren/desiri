extends RefCounted
## Bali's body played without the game: a stand-in player and a State.Watch that is filled in by hand, with the times and
## ways of his rules. For tests/motion/bali_flow.gd (numbers) and bali_sheet.gd (pictures).

const Film := preload("res://tests/motion/film.gd")
const State := preload("res://abilities/bali_state.gd")
const DT := 1.0 / 60.0
static var Vault: GDScript = load("res://abilities/bali_vault.gd")
const W := 1
const A := 2
const R := 3

class Seen extends State.Watch:
	func follow(_p: Node, _now: float) -> void: pass

var p: Node3D
var body: Node3D
var seen := Seen.new()
var velocity := Vector3.ZERO
var walk := Vector2.ZERO ## x right, y ahead, 1 is full speed
var spin := 0.0
var pitch := 0.0
var height := 0.0 ## of the ground he stands on
var clock := 0.0
var _vy := 0.0
var _steps: Array = [] # what is still to come: one Callable a frame
var after := 0


func _init(world: Node, hero: RefCounted, in_game := true) -> void:
	p = Film.Stub.new()
	p.hero = hero
	p.view = Node3D.new()
	p.add_child(p.view)
	p.view.add_child(p.head)
	p.head.position.y = hero.eye
	world.add_child(p)
	_dress(in_game)


func _dress(in_game: bool) -> void:
	body = load("res://heroes/bali_body.gd").new()
	body.player = p
	if in_game:
		body.seen = seen
	p.view.add_child(body)
	body.set_rim(Color("3d8bfd"))


func ahead() -> Vector3:
	return Basis(Vector3.UP, p.view.rotation.y) * Vector3.FORWARD


var _cuts := false


## One frame. What the rules do comes first, then the body is drawn.
func step() -> void:
	clock += DT
	seen.struck = false
	seen.leaped = false
	seen.landed = false
	seen.cut = _cuts # told from outside of a step: he sees it in the next one
	_cuts = false
	seen.thrown = false
	seen.sticks = false
	seen.torn = false
	seen.gripped = false
	seen.home = false
	seen.since += DT
	seen.vault_since += DT
	seen.spear_since += DT
	var carried := false
	if _steps:
		carried = _steps.pop_front().call() == true
	p.view.rotation.y += spin * DT
	p.head.rotation.x = move_toward(p.head.rotation.x, pitch, DT * 6.0)
	if not carried:
		var wish := Basis(Vector3.UP, p.view.rotation.y) * Vector3(walk.x, 0, -walk.y) * 7.0
		var flat := Vector3(velocity.x, 0, velocity.z).move_toward(wish if p.alive else Vector3.ZERO, (70.0 if p.position.y <= height + 0.001 else 20.0) * DT)
		_vy -= 15.0 * DT
		p.position += Vector3(flat.x, _vy, flat.z) * DT
		if p.position.y <= height:
			p.position.y = height
			_vy = 0.0
		velocity = Vector3(flat.x, _vy, flat.z)
	p.grounded = p.position.y <= height + 0.001
	p.velocity = velocity
	_draw()


func _draw() -> void:
	body.show_act(-1, 0, 0.0, DT)


func idle() -> bool:
	return _steps.is_empty()


func stop() -> void:
	_steps.clear()


func jump() -> void:
	_vy = 6.5
	p.position.y += 0.02


func _say(what: String, phase: int, more := {}) -> void:
	seen.what = what
	seen.phase = phase
	seen.since = 0.0
	for key: String in more:
		seen.set(key, more[key])


func _wait(frames: int, still := false) -> void:
	for i in frames:
		_steps.append(_stand if still else _nothing)


func _nothing() -> void:
	pass


func _stand() -> bool:
	velocity = Vector3.ZERO
	return true


func _over() -> void:
	_say("", 0)


# ---- his moves, with the ticks of the rules

func thrust(times := 1, blows: Array = ["thrust"]) -> void:
	for n in times:
		var blow: String = blows[n % blows.size()]
		var fists := blow != "thrust"
		var wind: int = State.FIST_WINDUP if fists else State.THRUST_WINDUP
		_steps.append(func() -> void: _say("thrust", W, {"blow": blow, "empty": fists}))
		_wait(wind - 1)
		_steps.append(func() -> void: _say("thrust", R, {"struck": true}))
		_wait((State.FIST_EVERY if fists else State.THRUST_EVERY) - wind - 1)
	_steps.append(_over)


func leap(hit := false, up := 0.0, ticks := 32) -> void:
	_steps.append(func() -> void: _say("leap", W, {"leap": "sink", "hit": false}))
	_wait(State.SINK - 1)
	var way := [Vector3.ZERO]
	_steps.append(func() -> void:
		way[0] = Basis(Vector3.UP, p.view.rotation.y) * Vector3(0, sin(up), -cos(up))
		_say("leap", A, {"leap": "fly", "leaped": true, "leap_way": way[0]}))
	for i in ticks:
		_steps.append(func() -> bool:
			velocity = (way[0] as Vector3) * 15.0
			p.position += velocity * DT
			p.position.y = maxf(p.position.y, height)
			return true)
	_steps.append(func() -> void:
		_say("", 0, {"leap": "", "landed": true, "hit": hit})
		_vy = 0.0
		if hit:
			velocity = Vector3.ZERO)


## `far`: metres ahead of the top that he aims at; `room`: from him to where the butt can be planted; `rise`: ticks until he
## clicks; `turn`: how far to the side he dives.
func vault(far := 5.0, hit := false, room := 1.1, rise := 36, waits := 8, turn := 0.0, short := 0.9) -> void:
	var o := {}
	_steps.append(func() -> bool:
		o.way = ahead()
		o.at = p.position
		_say("vault", W, {"vault": "plant", "vault_since": 0.0, "plant": p.position + ahead() * room, "plant_way": ahead(), "hit": false})
		return _stand())
	_wait(State.PLANT - 1, true)
	var tips := ceili(maxf(0.0, (Vault.height(rise) - Vault.height(rise - 1)) * 60.0 - Vault.TIPS) / (Vault.BRAKES / 60.0)) # an early click takes the rest of the rise out of him
	waits = maxi(waits, tips)
	for i in rise + waits:
		_steps.append(func() -> bool:
			if i == 0:
				_say("vault", A, {"vault": "rise", "vault_since": 0.0})
			if i == rise and waits > 0:
				seen.vault = "top"
				seen.vault_since = 0.0
				seen.plant = Vector3.INF
			if i < rise:
				var was := p.position
				p.position = (o.at as Vector3) + (o.way as Vector3) * Vault.gone(i + 1) + Vector3.UP * Vault.height(i + 1)
				velocity = (p.position - was) / DT
			else: # as _float() in abilities/bali_vault.gd
				var flat := Vector3(velocity.x, 0, velocity.z).move_toward((o.way as Vector3) * Vault.GLIDES, Vault.EASES * DT)
				var up := maxf(0.0, velocity.y - Vault.BRAKES * DT) if velocity.y > 0.0 else maxf(-Vault.SINKING, velocity.y - Vault.SINKS * DT)
				velocity = flat + Vector3.UP * up
				p.position += velocity * DT
			if i >= rise + waits - 8:
				p.view.rotation.y += turn / 8.0
			return true)
	_steps.append(func() -> bool:
		o.from = p.position
		o.mark = p.position + ahead() * far
		o.mark.y = height
		o.feet = o.mark - ahead() * short
		seen.vault = "dive"
		seen.vault_since = 0.0
		seen.plant = Vector3.INF
		seen.mark = o.mark
		seen.dive_from = o.from
		seen.dive_whole = State.dive_ticks((o.mark as Vector3).distance_to(o.from) - 0.6) / 60.0
		seen.dive_share = 0.0
		o.t = 0.0
		pitch = -atan2(p.position.y + 1.6 - height, far)
		return _dives(o, hit))
	for i in 60:
		_steps.append(func() -> bool: return _dives(o, hit))


func _dives(o: Dictionary, hit: bool) -> bool:
	if o.has("down"):
		o.down += 1
		var ends := 1 if hit else State.STUCK
		if o.down == ends:
			_say("", 0, {"vault": "", "hit": hit})
			pitch = 0.0
			stop()
		velocity = Vector3.ZERO
		return true
	var way: Vector3 = o.feet - p.position
	var goes := State.dive_speed(roundi(o.t * 60.0)) * DT
	o.t += DT
	seen.dive_share = clampf(o.t / seen.dive_whole, 0.0, 1.0)
	if way.length() <= goes:
		p.position = o.feet
		o.down = 0
		_say("vault", A, {"vault": "stuck", "vault_since": 0.0, "landed": true, "hit": hit})
		seen.dive_share = 1.0
	else:
		p.position += way.normalized() * goes
	velocity = way.normalized() * goes / DT
	_vy = 0.0
	return true


## The throw, and what comes after in `row`, until the cord ("cord") or his hand ("grip") brings it back.
func ult(row: Array = ["right", "left", "kick"], how := "cord", pause := 30, high := 1.12) -> void:
	throws(pause)
	if row:
		thrust(row.size(), row)
	back(how, 20, high)


func throws(pause := 30) -> void:
	_steps.append(func() -> void: _say("throw", W))
	_wait(State.THROW - 1)
	_steps.append(func() -> void:
		_say("", 0, {"empty": true, "thrown": true, "spear": State.Spear.AIR, "spear_since": 0.0})
		seen.spear_way = ahead()
		seen.spear_at = p.position + Vector3(0, 1.6, 0) + ahead() * 0.5)
	_wait(pause)
	_steps.append(func() -> void:
		seen.spear = State.Spear.PERSON
		seen.sticks = true
		seen.spear_at = p.position + ahead() * 1.9 + Vector3(0, 1.1, 0))


## `high`: where the point is, over the ground. Not in a person (1.12) it lies on the line from his eyes, 2.4 m off.
func back(how := "cord", pause := 20, high := 1.12) -> void:
	_steps.append(func() -> void: seen.empty = true)
	_wait(pause)
	var long: int = State.TEAR if how == "cord" else State.GRIP
	_steps.append(func() -> void:
		_say("back", R, {"spear": State.Spear.CORD if how == "cord" else State.Spear.GRIP, "spear_since": 0.0, "torn": how == "cord", "gripped": how == "grip"})
		seen.spear_at = p.position + ahead() * 1.75 + Vector3(0, 1.12, 0)
		seen.spear_way = ahead().rotated(Vector3.UP, 0.25)
		if high != 1.12:
			seen.spear_way = Vector3(0, high - 1.6, 0) + ahead() * sqrt(2.4 * 2.4 - (high - 1.6) * (high - 1.6))
			seen.spear_way = seen.spear_way.normalized()
			seen.spear_at = p.position + Vector3(0, 1.6, 0) + seen.spear_way * 2.4)
	_wait(long - 1)
	_steps.append(func() -> void: _say("", 0, {"empty": false, "home": true, "spear": State.Spear.HAND, "spear_at": Vector3.INF}))


func jumpkick(hit := false) -> void:
	_steps.append(func() -> void: seen.empty = true)
	leap(hit)


func cut() -> void:
	stop()
	var was := seen.vault
	_say("", 0, {"leap": "", "vault": "", "plant": Vector3.INF})
	_cuts = true
	if seen.spear == State.Spear.GRIP: # his hand is off it, and it sticks where it stuck
		seen.spear = State.Spear.WORLD
	if was != "":
		seen.mark = Vector3.INF
		velocity = Vector3.ZERO # broken off in the air he drops from there
		_vy = 0.0


func die() -> void:
	cut()
	p.alive = false
	p.track.alive = false


static func floor_under(world: Node) -> void:
	var it := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	it.add_child(shape)
	world.add_child(it)
