extends CharacterBody3D
## One player. The node itself stands where the simulation says; $View is what is drawn.
## The same step() runs on the server and, as a guess, on the owner's machine.

const T := preload("res://sim/tuning.gd")
const Gun := preload("res://player/gun.gd")
const Command := preload("res://net/command.gd")
const Track := preload("res://net/track.gd")
const Heroes := preload("res://heroes/list.gd")
const Hero := preload("res://heroes/hero.gd")
const Kit := preload("res://abilities/kit.gd")
const Things := preload("res://abilities/things.gd")
const Shape := preload("res://abilities/shape.gd")
const Rooms := preload("res://sim/rooms.gd")
const Cart := preload("res://sim/cart.gd")
const Ground := preload("res://abilities/ground.gd")
const Skins := preload("res://main/skins.gd")

const GROUND_ACCEL := 70.0 # full speed in a tenth of a second
const AIR_ACCEL := 20.0
const FLUNG_ACCEL := 9.0 # thrown by an ability they steer less, and keep their speed with no key held
const GLIDE_ACCEL := 7.0
const DASH_SNAP := 1.0 # metres a dash along the ground reaches down for it
const PULL_LEAST := 0.3 # of its speed: a pull that gets them less near than this has ended
const EASE := 3.0 # metres a second at which someone inside the cart is moved out of it
const GAP := 0.006 # metres a moving cart keeps clear of them: the engine settles three things touching at once a little differently on each machine
const TICK := 1.0 / Gun.TICKS
const NEAR_SMOOTH := 2.0 # metres of a correction that are smoothed over at most
const FAR_SMOOTH := 6.5 # and of one while they are thrown about: at 200 ms a charge runs four of them unheard of
const BLUE := Color("3d8bfd")
const RED := Color("f0453a")
static var foe_color := RED ## How this machine shows enemies, see the settings.

signal shot(from: Vector3, to: Vector3) ## At once on the shooter's own screen, on others when they hear of it.
signal hit_landed(victim_id: int, damage: int) ## Only for the shooter, and only once the server agrees.
signal hurt(damage: int)
signal died(killer_id: int)
signal respawned
signal did(slot: int, moment: int, met: bool) ## Only on the owner's machine, at once: a step of an ability, and whether it looks like it met something.
signal corrected(metres: float) ## The server disagreed with this player's own prediction.

# Who
var id := 0 # peer id for people, negative for bots
var slot := 0
var crew := 0
var is_local := false
var friendly := false # on the crew of whoever sits at this machine
## func(player, command) fills in the command each tick. For bots and tests; people use the keyboard.
var brain := Callable()
var hero: Hero = Heroes.all()[0] # change it with set_hero()
var skins := {"outfit": "", "weapon": ""} ## What is seen of wear(): only ever skins of `hero`.
var kit := Kit.new() # abilities and status effects, also part of the state below
var things: Things # what abilities have put in the world, shared by all
var rooms: Rooms # whether the tunnel rooms are open, shared by all
var cart: Cart # the solid cart, shared by all
var _aside := false # on the hill: beside the cart and clear of it, so to be kept out of it

# State the prediction needs, see save() and load_state()
var grounded := false
var ammo := T.GUN_MAG
var next_fire := 0 # tick
var reload_end := -1 # tick, -1 when not reloading
var alive := true
var life := 0 # goes up on every respawn
var safe_until := 0 # tick: nothing harms them before that, or until they attack. 0 when it is over
var from_room := false # came back in a tunnel room and has not walked out yet
var jump_was := false # the jump key in the last command, so that a new press can be told

# State only the server decides
var health: int = T.HEALTH
var protected := false

# Being pulled in a straight line, part of the predicted state: feet travel to `pull_to` at `pull_speed`.
# With a speed of 0 it is only aimed, and pull_to waits for pull().
var pull_to := Vector3.INF
var pull_speed := 0.0
var pull_slot := -1 # the ability it is for, -1 none: see pull()
var flung := false # in the air from a fling() and not down again, also predicted

var acked := -1 ## The owner's machine: the newest of its commands the server has run.

var yaw := 0.0
var pitch := 0.0
var look := Vector2.ZERO # yaw and pitch of this machine's mouse right now, ahead of the last tick
var drawn_tick := 0.0 # what the last frame showed: other players at this server tick,
var drawn_frac := 1.0 # and this player's own eye this far between its last two ticks
var track := Track.new()

var _tick := 0 # newest command run
var _before := Vector3.ZERO # position one command earlier, for drawing between ticks
var reloading_seen := false # others' machines are only told that much
var _smooth := Vector3.ZERO # leftover of the last correction, fades out

var _wears := ["", "", ""] # hero, outfit, weapon as last told
var _look: Node3D # draws the hero, null for the plain body
var _bare: Array[Node] = [] # what the head carries without a hero

@onready var view: Node3D = $View
@onready var head: Node3D = $View/Head
@onready var camera: Camera3D = $View/Head/Camera


func _init() -> void:
	kit.set_hero(hero)


func _ready() -> void:
	_before = global_position
	_mind_doors(0)
	_bare = head.get_children()
	_dress()
	set_friendly(friendly)
	if is_local:
		$View/Body.hide()
		$View/Head/Visor.hide()
		$View/Head/Gun.scale *= 0.55
		$View/Head/Gun.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		camera.make_current()


func set_friendly(yes: bool) -> void:
	friendly = yes
	var paint := StandardMaterial3D.new()
	paint.albedo_color = BLUE if yes else foe_color
	$View/Body.material_override = paint
	if _look:
		_look.set_crew(paint.albedo_color)


func set_hero(index: int) -> void:
	if index == hero.index or index < 0 or index >= Heroes.all().size():
		return
	hero = Heroes.all()[index]
	skins = _fitting()
	kit.set_hero(hero)
	pull_off()
	ammo = hero.gun.mag if hero.gun else 0
	reload_end = -1
	health = hero.health
	if is_node_ready():
		_dress()


## What they wear as the hero `key`. It shows while they are that hero; a name that is no skin of theirs does nothing.
func wear(key: String, outfit: String, weapon: String) -> void:
	_wears = [key, outfit, weapon]
	var now := _fitting()
	if now == skins:
		return
	skins = now
	if is_node_ready():
		_dress()


func _fitting() -> Dictionary:
	var out := {}
	for i in Skins.PARTS.size():
		var skin: String = _wears[i + 1]
		out[Skins.PARTS[i]] = skin if hero.key == _wears[0] and Skins.exists(hero.key, Skins.PARTS[i], skin) else ""
	return out


## Swaps the plain body for the hero's own.
func _dress() -> void:
	if _look:
		_look.queue_free()
		_look = null
		for held: Node in head.get_children(): # the hands and weapon it hung before our own eyes
			if not held in _bare:
				held.queue_free()
	$View/Body.visible = not is_local and hero.look == ""
	$View/Head/Visor.visible = not is_local and hero.look == ""
	$View/Head/Gun.visible = hero.gun != null and not hero.draws_gun
	head.position.y = hero.eye
	if hero.look and DisplayServer.get_name() != "headless":
		_look = load(hero.look).new()
		_look.player = self
		view.add_child(_look)
		_look.set_crew(BLUE if friendly else foe_color)


## The view of the player at this machine is out of their own eyes for now, see motion/shoulder.gd: what is drawn
## of them is drawn as for others.
var outside := false


## The node that draws this hero, null for the plain body and on a headless machine.
func look_node() -> Node3D:
	return _look


## The hero's health, and what an item adds.
func max_health() -> int:
	return hero.health + kit.mods.stew()


## What a shot of theirs that hits at once is drawn and heard as just now, "" for the plain one. See Ability.shoots.
func shoots() -> String:
	var act: int = kit.act() if is_local else track.act
	var slot := (act & Kit.ACT_SLOT) - 1
	var a: RefCounted = hero.abilities[slot] if slot >= 0 and slot < hero.abilities.size() else null
	return a.shoots if a and a.shoots else hero.shoots(kit.shown() if is_local else track.shown)


func is_reloading() -> bool:
	return reload_end >= 0 or reloading_seen


# ---- simulation

## Runs one command. True if the gun went off; ask eye() for the muzzle BEFORE calling this.
## What the abilities did is in kit.moments afterwards.
func step(c: Command) -> bool:
	var last := _tick
	_tick = c.tick
	kit.begin()
	kit.mods.follow(last, c.tick)
	if not alive:
		kit.rest(self, c)
		for slot: int in hero.used:
			hero.abilities[slot].when_down(self, c)
		_before = global_position
		pull_off()
		jump_was = false
		flung = false
		return false
	yaw = c.yaw
	pitch = c.pitch
	if c.tick >= safe_until:
		safe_until = 0
	if kit.under > 0:
		_step_under(c)
		return false
	if things:
		things.touch(self, c, last)
	kit.step(self, c)
	for m: Array in kit.moments:
		hero.abilities[m[0]].on_step(self, c, m[1])
	var ready := hero.gun != null and hero.gun_step(self, c)
	var fired := _step_gun(c) if ready and kit.can_fire() else false
	if fired or kit.moments.any(func(m: Array) -> bool: return m[1] == Kit.Moment.START):
		safe_until = 0
	_before = global_position
	var was_grounded := grounded
	_meet_cart(last, c.tick)
	var clear := global_position
	_step_move(c)
	if _aside:
		_leave_cart(cart.at(c.tick), clear)
		if pulled() and (global_position - clear).dot((pull_to - clear).normalized()) < pull_speed * TICK * PULL_LEAST:
			_end_pull() # the side of the cart holds them, like a wall
	if things and grounded and things.all and kit.holes_take():
		_step_holes(c, was_grounded)
	for slot: int in hero.used:
		hero.abilities[slot].after_move(self, c)
	jump_was = c.held(Command.JUMP)
	if from_room and not MapData.in_own_room(crew, global_position): # the first time out: a moment's protection
		from_room = false
		safe_until = c.tick + int(T.TUNNEL_PROTECTION * Gun.TICKS)
	return fired


## Onto a hole: below ground at once.
func _step_holes(c: Command, was_grounded: bool) -> void:
	for t in things.all:
		var to: Vector3 = t.ability.takes(t, self, c, _before, was_grounded)
		if to != Vector3.INF:
			kit.go_under(to)
			kit.reached.append([t, to])
			velocity = Vector3.ZERO
			return


## Below ground nothing can be done. Waits go on; at the end they are out of the other hole.
func _step_under(c: Command) -> void:
	kit.rest(self, c)
	velocity = Vector3.ZERO
	kit.under -= 1
	if kit.under == 0:
		kit.hole_rest = Kit.HOLE_REST
		global_position = kit.under_to + Vector3(0, 0.008, 0) # near enough for _agree() to find the floor
		grounded = true
		_agree()
	_before = global_position


## Nothing harms them at `tick`: below ground, just come back, or in their own tunnel room while it is open.
func is_safe(tick: int) -> bool:
	return kit.under > 0 or safe_until > tick or MapData.in_own_room(crew, global_position) and (not rooms or rooms.open(crew, tick))


## The other crew's tunnel doors are walls. Their own are too while the tunnels are shut, but only from
## outside: whoever is in there, or in the doorway, can leave.
func _mind_doors(tick: int) -> void:
	var mask := Gun.WORLD_LAYER | MapData.FENCE | MapData.barrier_layer(crew)
	if rooms and not rooms.open(crew, tick) and not MapData.in_own_room(crew, global_position) and not MapData.in_own_doorway(crew, global_position):
		mask |= MapData.barrier_layer(1 - crew)
	if mask != collision_mask:
		collision_mask = mask


func _step_gun(c: Command) -> bool:
	if reload_end >= 0:
		if c.tick < reload_end:
			return false
		reload_end = -1
		ammo = hero.gun.mag
	var wants := hero.wants_shot(self, c)
	var counted := hero.gun.mag > 0 and not hero.endless(self)
	if counted and (ammo < hero.gun.mag and c.held(Command.RELOAD) or ammo == 0 and wants): # 0: no magazine
		reload_end = c.tick + roundi(kit.mods.reload(hero.gun) / (1.0 + kit.quick))
		return false
	if not wants or c.tick < next_fire:
		return false
	if counted:
		ammo -= 1
	next_fire = c.tick + hero.fire_gap(self)
	hero.after_shot(self, c)
	return true


# ---- being pulled

## Pulls the feet straight to `to`. It stops at the first thing the body cannot pass; a floor is only
## slid along. Nothing happens to somebody who is held. With a `slot` it is on behalf of that ability:
## it ends when that is no longer ACTIVE, and its arrived() is told. Call it only from inside step().
func pull(to: Vector3, speed: float, slot := -1) -> void:
	if slot < 0 and kit.steady():
		return
	pull_off()
	if to != Vector3.INF and not _is_held():
		pull_to = to
		pull_speed = speed
		pull_slot = slot


## Throws them: from here on they fly on by themselves. Call it only from inside step(), before moving.
func fling(way: Vector3) -> void:
	velocity = way
	grounded = false
	flung = true
	_agree()


func pulled() -> bool:
	return pull_speed > 0.0


func pull_off() -> void:
	pull_to = Vector3.INF
	pull_speed = 0.0
	pull_slot = -1


func _is_held() -> bool:
	return kit.status[Kit.HELD] > 0


## The pull, or hanging in the air by an ability. True if this command's movement is done with.
func _step_held_up(c: Command) -> bool:
	if pulled() and (_is_held() or pull_slot >= 0 and kit.phase[pull_slot] != Kit.Phase.ACTIVE):
		pull_off()
	if pulled():
		_step_pull(c)
		return true
	for slot: int in hero.used:
		if kit.phase[slot] != Kit.Phase.ACTIVE:
			continue
		if hero.abilities[slot].steers(self, c):
			return true
		var carried: Vector2 = hero.abilities[slot].carries(self)
		if carried != Vector2.ZERO:
			_step_carried(c, carried, hero.abilities[slot])
			return true
		if hero.abilities[slot].holds(self):
			velocity = Vector3.ZERO
			grounded = false
			return true
	return false


## One command of a dash along `way` at `speed`: walls, doors, fences, bells and the cart stop it. With `hug`
## it keeps to the ground, up and down slopes. False once it is no longer getting on. Only from inside step().
func dash_along(c: Command, way: Vector3, speed: float, hug: bool) -> bool:
	velocity = way * speed
	var blocked := false
	var walls := _bells(c.tick)
	for t in walls:
		var limited := Shape.limit(global_position, velocity, t.pos, t.ability.thing_radius, t.ability.thing_height)
		blocked = blocked or limited != velocity
		velocity = limited
	var before := global_position
	var snap := floor_snap_length
	floor_snap_length = DASH_SNAP if hug else 0.0
	floor_constant_speed = true # as far up a slope as along the flat
	floor_block_on_wall = not hug # see _step_move()
	move_and_slide()
	floor_block_on_wall = true
	floor_snap_length = snap
	floor_constant_speed = false
	grounded = is_on_floor()
	for t in walls:
		_beside(t)
	for i in get_slide_collision_count():
		var normal := get_slide_collision(i).get_normal()
		if normal.y < 0.7 and normal.dot(way) < -0.5: # head on; a glancing wall is slid along
			blocked = true
	return not blocked and (global_position - before).dot(way) > speed * TICK * 0.3


## Slowly through the air under something that has to fit there too.
func _step_carried(c: Command, how: Vector2, by: RefCounted) -> void:
	var d := c.direction()
	var wish := (Basis(Vector3.UP, c.yaw) * Vector3(d.x, 0, d.y)).normalized() * how.x
	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(wish, GLIDE_ACCEL * TICK)
	if flat != Vector3.ZERO and by.has_room(self, global_position) and not by.has_room(self, global_position + flat * TICK):
		var along := [Vector3(flat.x, 0, 0), Vector3(0, 0, flat.z)].filter(func(v: Vector3) -> bool: return v != Vector3.ZERO and by.has_room(self, global_position + v * TICK))
		flat = along[0] if along else Vector3.ZERO
	velocity = flat + Vector3.DOWN * how.y
	var walls := _bells(c.tick)
	for t in walls:
		velocity = Shape.limit(global_position, velocity, t.pos, t.ability.thing_radius, t.ability.thing_height)
	move_and_slide()
	grounded = is_on_floor()
	for t in walls:
		_beside(t)


func _step_pull(c: Command) -> void:
	var to := pull_to - global_position
	var step := pull_speed * TICK
	var last := to.length() <= step
	var way := to.normalized()
	velocity = to / TICK if last else way * pull_speed
	var stopped := false
	var walls := _bells(c.tick)
	for t in walls:
		var limited := Shape.limit(global_position, velocity, t.pos, t.ability.thing_radius, t.ability.thing_height)
		stopped = stopped or limited != velocity
		velocity = limited
	var before := global_position
	move_and_slide()
	grounded = is_on_floor()
	for t in walls:
		_beside(t)
	for i in get_slide_collision_count():
		if get_slide_collision(i).get_normal().y <= 0.7: # a wall or a ceiling
			stopped = true
	if not last and (global_position - before).dot(way) < step * PULL_LEAST: # no longer getting nearer
		stopped = true
	if last or stopped:
		_end_pull()
	elif pull_slot >= 0: # carried, not walking
		grounded = false
		_agree()


## There, or held up. From here on they fall like anybody, unless something holds them.
func _end_pull() -> void:
	var by := pull_slot
	velocity = Vector3.ZERO
	pull_off()
	if by >= 0:
		grounded = false
		_agree()
		hero.abilities[by].arrived(self)


## The bells that stand in this player's way.
func _bells(tick: int) -> Array[Things.Thing]:
	var walls := things.walls(tick) if things and things.all else ([] as Array[Things.Thing])
	if safe_until > 0: # the other crew's bells do not hold someone who cannot be harmed
		walls = walls.filter(func(t: Things.Thing) -> bool: return t.crew == crew)
	return walls


## True if something held them up or moved them, instead of their own feet.
func _step_move(c: Command) -> bool:
	if _step_held_up(c):
		return true
	var d := c.direction()
	var legs: float = kit.mods.run(kit) if grounded else 1.0
	var rally: float = kit.hurry if grounded else 0.0
	var speed := kit.speed(legs, rally)
	if kit.speed() < 1.0 and things and things.frees_slow(global_position, c.tick):
		speed = legs + rally
	var rooted := kit.rooted()
	var wish := (Basis(Vector3.UP, c.yaw) * Vector3(d.x, 0, d.y)).normalized() * hero.speed * speed * kit.pace()
	flung = flung and not grounded
	var flat := Vector3(velocity.x, 0, velocity.z)
	if not flung:
		flat = flat.move_toward(wish, (GROUND_ACCEL if grounded else AIR_ACCEL) * TICK)
	elif wish != Vector3.ZERO:
		flat = flat.move_toward(wish, FLUNG_ACCEL * TICK)
	if rooted:
		flat = Vector3.ZERO
	velocity = Vector3(flat.x, velocity.y, flat.z)
	if grounded and c.held(Command.JUMP) and not rooted and not kit.kept_down():
		velocity.y = T.WALL_JUMP_SPEED if _into_wall(wish) else T.JUMP_SPEED
	else:
		velocity.y -= T.GRAVITY * TICK
	var walls := _bells(c.tick)
	for t in walls:
		velocity = Shape.limit(global_position, velocity, t.pos, t.ability.thing_radius, t.ability.thing_height)
	# on the ground one step that touches two walls must not stop them dead; in the air they would get higher up steep faces
	floor_block_on_wall = not grounded or velocity.y > 0.0
	move_and_slide()
	floor_block_on_wall = true
	grounded = is_on_floor()
	for t in walls:
		_beside(t)
	return false


## Whether they are moving into something steep right in front of that way. Which way they look does not matter.
func _into_wall(wish: Vector3) -> bool:
	if wish == Vector3.ZERO:
		return false
	var way := wish.normalized()
	if _aside:
		var side: Array = Cart.press(global_position + Vector3(0, 0.3, 0) + way * T.WALL_REACH, cart.at(_tick))
		if side[0] > 0.0 and absf(side[1].y) < 0.4 and side[1].dot(way) < -0.35:
			return true
	var hit := KinematicCollision3D.new()
	return test_move(global_transform.translated(Vector3(0, 0.3, 0)), way * T.WALL_REACH, hit) and absf(hit.get_normal().y) < 0.4 and hit.get_normal().dot(way) < -0.35


## The cart takes along whoever stands on it and moves aside whoever is in its way, as far as walls and shut
## doors allow. Someone it cannot move is let through: it is not solid to them until they are clear of it.
func _meet_cart(last: int, tick: int) -> void:
	_mind_doors(tick)
	_aside = false
	if not cart or not cart.is_here():
		return
	var was := cart.at(last)
	var pose := Cart.after(was, cart.at(tick))
	if not Cart.close_to(global_position, was) and not Cart.close_to(global_position, pose):
		return
	var left := EASE * TICK
	if was != pose and was.origin.distance_to(pose.origin) < 2.0:
		var along := pose * (was.affine_inverse() * global_position) - global_position
		left += along.length()
		if grounded and Cart.carries(global_position, was):
			_shift(along)
	for i in 4:
		var press := Cart.press(global_position, pose, GAP if was != pose else 0.0)
		var way: Vector3 = press[1]
		var need: float = press[0] if way.y < 0.7 else press[0] - GAP
		if need < 0.002 or left < 0.001:
			break
		if way.y < 0.7: # to the side, not up
			var flat := _flat_way(way, pose)
			need /= clampf(flat.length(), 0.3, 1.0)
			way = flat.normalized()
		need = minf(need, left)
		left -= need
		_shift(way * need)
	_mind_cart(pose, tick)


func _flat_way(way: Vector3, pose: Transform3D) -> Vector3:
	if Vector2(way.x, way.z).length() < 0.1:
		way = global_position - pose.origin
	return Vector3(way.x, 0, way.z)


## On the hill, after a move: out of the side of the cart they walked into, along it. The engine would have to settle
## their feet between its leaning side and a floor that slopes, and does that differently on each machine.
## With no way out there, back to where they were `clear` of it.
func _leave_cart(pose: Transform3D, clear: Vector3) -> void:
	for i in 4:
		var press := Cart.press(global_position, pose)
		if press[0] < 0.0005:
			return
		var flat := _flat_way(press[1], pose)
		var out := flat.normalized()
		_shift(out * press[0] / clampf(flat.length(), 0.3, 1.0))
		velocity -= out * minf(0.0, velocity.dot(out))
	if Cart.press(global_position, pose)[0] > 0.005:
		global_position = clear
		velocity = Vector3(0, minf(0.0, velocity.y), 0)


## Moves this player that far, sliding along what is in the way.
func _shift(motion: Vector3) -> void:
	for i in 3:
		var hit := move_and_collide(motion)
		if not hit:
			return
		motion = hit.get_remainder().slide(hit.get_normal())


## Makes the cart solid to them, unless they are in it.
func _mind_cart(pose: Transform3D, tick: int) -> void:
	if Cart.press(global_position, pose)[0] < 0.01:
		if MapData.terrain and (pose.affine_inverse() * global_position).y < T.CART_BED.y - 0.02:
			_aside = true
			return
		cart.put(tick, get_world_3d().space)
		collision_mask |= Cart.LAYER


## Keeps this player on their side of a standing bell: stops them at it, never shoves them.
func _beside(t: Things.Thing) -> void:
	var r: float = t.ability.thing_radius
	var h: float = t.ability.thing_height
	if Shape.broken(_before, global_position, t.pos, r, h):
		var fell := 0.0 if grounded else global_position.y - _before.y
		global_position = _before
		if fell: # as a move of its own: straight back at the new height could be inside the ledge they stepped off
			move_and_collide(Vector3(0, fell, 0))
		velocity.x = 0
		velocity.z = 0
	var ease := Shape.ease(global_position, t.pos, r, h)
	if ease != Vector3.ZERO: # it came down on them: let them slide clear, as far as the walls allow
		move_and_collide(ease)
	if velocity.y <= 0.0 and Shape.on_top(global_position, t.pos, r, h):
		velocity.y = 0
		grounded = true


## Everything step() depends on.
func save() -> Array:
	return [global_position, velocity, grounded, ammo, next_fire, reload_end, alive, life, kit.save(), -1 if from_room else safe_until,
			[pull_to, pull_speed, pull_slot], jump_was, flung]


func load_state(s: Array) -> void:
	if s[8][0] != hero.index:
		set_hero(s[8][0])
	global_position = s[0]
	velocity = s[1]
	grounded = s[2]
	ammo = s[3]
	next_fire = s[4]
	reload_end = s[5]
	alive = s[6]
	life = s[7]
	kit.load_state(s[8])
	from_room = s[9] < 0
	safe_until = maxi(0, s[9])
	pull_to = s[10][0]
	pull_speed = s[10][1]
	pull_slot = s[10][2]
	jump_was = s[11]
	flung = s[12]
	_before = global_position
	_agree()


## The engine keeps its own idea of whether this body was on the floor, and snaps it down by that.
## After a jump in time or place it has to match `grounded`, or the next steps differ between machines.
func _agree() -> void:
	if is_on_floor() == grounded:
		return
	_mind_doors(_tick)
	if cart and cart.is_here() and Cart.close_to(global_position, cart.at(_tick)):
		_mind_cart(cart.at(_tick), _tick)
	var at := global_position
	var v := velocity
	velocity = Vector3.DOWN if grounded else Vector3.UP
	move_and_slide()
	global_position = at
	velocity = v


func place(at: Vector3, facing: float) -> void:
	global_position = at
	_before = at
	velocity = Vector3.ZERO
	grounded = false
	flung = false
	_agree()
	pull_off()
	yaw = facing
	pitch = 0.0
	look = Vector2(facing, 0)
	pull_off()
	ammo = hero.gun.mag if hero.gun else 0
	reload_end = -1
	_smooth = Vector3.ZERO


## The eye as drawn `frac` of the way between the last two ticks.
func eye(frac := 1.0) -> Vector3:
	return _before.lerp(global_position, frac) + Vector3(0, hero.eye, 0)


func center() -> Vector3:
	return global_position + Vector3(0, T.PLAYER_HEIGHT / 2, 0)


# ---- drawing

func smooth_over(jump: Vector3) -> void:
	_smooth += jump
	if not alive:
		return
	if _smooth.length() > (FAR_SMOOTH if _swept() else NEAR_SMOOTH): # too far to hide, better to be there at once
		_smooth = Vector3.ZERO


## Thrown about at great speed just now, by themselves or others, with nothing between here and where the view was:
## then even a long correction is a fast glide along the way they are going anyway, and a jump would hide it.
func _swept() -> bool:
	var by: RefCounted = hero.carrier
	if not pulled() and not (by and kit.phase[by.slot] in [Kit.Phase.ACTIVE, Kit.Phase.RECOVER]):
		return false
	var up := Vector3(0, hero.eye, 0)
	return Ground.ray(get_world_3d().direct_space_state, global_position + up, global_position + _smooth + up).is_empty()


## The player at this machine: drawn from its own simulation, turned by the live mouse.
func draw_local(at_tick: float, frac: float, dt: float) -> void:
	drawn_tick = at_tick
	drawn_frac = frac
	if alive: # someone who dies had walked on before hearing of it: the view stays where they saw it happen
		_smooth *= exp(-14.0 * dt)
	view.global_position = _before.lerp(global_position, frac) + _smooth
	view.rotation.y = look.x
	head.rotation.x = look.y
	head.position.y = hero.eye - (1.1 if kit.under > 0 else 0.0) # the view goes down with them
	if _look:
		_look.show_act(kit.act() if alive else 0, _tick + frac)


## Everyone else: drawn where the server had them at `at_tick`. On a client the node itself goes
## there too, so markers and tests see one position. On the server the node is the truth, leave it.
## `hide`: a host, whose own player may not know where this one is (a client is not sent it at all).
func draw_remote(at_tick: float, move_node: bool, hide := false) -> void:
	if not track.sample(at_tick):
		return
	var act: int = Kit.ACT_GONE if hide else track.act
	if move_node:
		global_position = track.pos
		yaw = track.yaw
		pitch = track.pitch
	var me: Node = Session.local
	var by: RefCounted = null if not me or me == self else me.hero.carrier if me.hero.carrier else hero.carrier
	view.global_position = by.drawn_at(me, self, track.pos) if by else track.pos
	view.visible = track.alive and not Kit.absent(act) # before the look, which may draw outside the view
	view.rotation.y = track.yaw
	head.rotation.x = track.pitch
	if _look:
		_look.show_act(act if track.alive else 0, at_tick)
