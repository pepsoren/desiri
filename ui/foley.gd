extends Node
## The sounds nobody sends: each machine makes them from what it sees. Footsteps and jumps from how the
## players move on screen, your reload, the cart, the point being taken and the wind.

const Sound := preload("res://ui/sound.gd")
const Player := preload("res://player/player.gd")
const Gun := preload("res://player/gun.gd")
const Leap := preload("res://abilities/mender_leap.gd")
const Bali := preload("res://ui/ears_bali.gd")
const Seed := preload("res://abilities/sella_seed.gd")
const Kit := preload("res://abilities/kit.gd")
const Ability := preload("res://abilities/ability.gd")

const SAMPLE := 1.0 / 30.0 # seconds between looks at everyone
## Metres between two sounds of someone's feet. One a stride, not one a foot: each hero then has their own
## pace (motion/styles.gd: fast), and ten people running are no longer a rattle.
const STRIDES := {"sunday": 3.4, "ines": 3.25, "koshen": 2.4, "merjensy": 3.9, "morra": 2.7, "moda": 3.3, "reva": 3.6, "azza": 2.9, "sella": 2.6, "korda": 3.2, "anka": 3.4, "mender": 3.0, "bali": 3.1, "lejen": 3.2}
const STRIDE := 3.2
## Steps that are meant to be heard coming (Kit.heavy): hero -> [the first word of their sounds, metres a stride].
const HEAVY := {"lejen": ["lejen_tread", 2.87]}
const HEAVY_OWN_DB := -9.0
const HEARD_WITHIN := 22.0
const OWN_DB := -22.0 # felt more than heard
const THROWN := 11.0 # metres a second upwards: no legs do that
const FRIENDS_WITHIN := 7.0 # metres: your own crew's feet tell you nothing further off

const WIND_UNDER := -7.0 # dB: the wind, while there is music
const CARTS := {"ring": "truck"} # map -> the first word of its cart's sounds; every other is a "cart" of wood

var _foot := {} # player id -> which one is next
var _leapt := {} # player id -> when they were last seen in Jubal's leap
var game: Node
var sound: Sound
var hud: Control
var music: Node ## ui/music.gd

var _feet := {} # id -> {at, walked, air, grounded, crew}
var _clock := 0.0
var _cart: AudioStreamPlayer3D
var _cart_kind := "cart" # whose sounds: the wooden wagon's, or on Danton those of the steel truck
var _point: AudioStreamPlayer3D
var _wind: AudioStreamPlayer
var _hushed := 0.0
var _airs := 0.0 # dB of the wind just now
var _cart_was := Vector3.INF
var _cart_on := 0.0
var _claimed := false # they are taking it
var _capture_was := 0.0
var _rising := 0.0 # seconds left in which the point still counts as being taken
var _point_on := 0.0
var _reloading := false
var _rolled := false
var _still := 0.0
var _creak := 0.0
var _reload_for := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	if not sound.enabled:
		set_process(false)
		return
	_cart_kind = CARTS.get(MapData.key, "cart")
	_cart = sound.looper(self, _cart_kind + "_loop", "cart")
	_point = sound.looper(self, "capture_loop", "point")
	_point.position = Vector3(0, MapData.point_y() + 0.5, 0)
	_wind = sound.looper(self, "ambient")
	sound.run(_wind, 1.0)


func _process(dt: float) -> void:
	_reload(dt)
	_clock += dt
	if _clock < SAMPLE:
		return
	var passed := _clock
	_clock = 0.0
	_airs = move_toward(_airs, WIND_UNDER if music and music.plays() else 0.0, passed * 4.0)
	_hushed = move_toward(_hushed, -10.0 if sound.hush else 0.0, 30.0 * passed) # a crate brings its own yard
	sound.run(_wind, 1.0, _airs + _hushed)
	if not Session.local or game.state.is_empty():
		_feet.clear()
		_cart.stop()
		_point.stop()
		_cart_was = Vector3.INF
		return
	_footsteps(passed)
	_cart_wheels(passed)
	_capture(passed)


# ---- feet

func _footsteps(dt: float) -> void:
	var me: Player = Session.local
	var space := me.get_world_3d().direct_space_state
	for p: Player in Session.players.values():
		var at: Vector3 = p.view.global_position
		var f: Dictionary = _feet.get(p.id, {})
		var moved: Vector3 = at - f.at if f else Vector3.ZERO
		var bits: int = p.kit.shown() if p == me else p.track.shown
		var heavy: float = p.kit.heavy(bits) # metres, 0 for the usual
		# gone, new, respawned or out of earshot: start over, silently
		if not p.alive or not p.view.visible or not f or moved.length() > 3.0 or p.kit.quiet(bits) \
				or p != me and at.distance_to(me.view.global_position) > (FRIENDS_WITHIN if p.crew == me.crew else maxf(HEARD_WITHIN, heavy)):
			_feet[p.id] = {"at": at, "walked": STRIDE * 0.5, "air": 0.0, "grounded": true}
			continue
		f.at = at
		_leaps(p) # asked every time: his leap may be over a moment before he is seen to stand
		var rise := moved.y / dt
		var ray := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.3, 0), at - Vector3(0, 0.3, 0), Gun.WORLD_LAYER)
		var grounded := rise < 5.0 and not space.intersect_ray(ray).is_empty()
		if grounded:
			if not f.grounded and f.air > 0.2 and not _leaps(p):
				_step(p, "land", at)
				f.walked = 0.0
			var along := Vector2(moved.x, moved.z).length()
			var treads: bool = heavy > 0.0 and HEAVY.has(p.hero.key)
			var stride: float = HEAVY[p.hero.key][1] if treads else STRIDES.get(p.hero.key, STRIDE)
			if along / dt > 2.0:
				f.walked += along
				if f.walked >= stride and (_charges(p) or _leaps(p)):
					f.walked = 0.0
				elif f.walked >= stride:
					f.walked = fmod(f.walked, stride) + randf_range(-0.06, 0.06) * stride
					if treads:
						_tread(p, at)
					else:
						_step(p, "step_" + _surface(at), at)
			else:
				f.walked = stride * 0.6 # the first step comes soon after setting off
			f.air = 0.0
		else:
			if f.grounded and rise > 2.5 and _lifted(p, rise):
				if p.hero.key == "sella":
					_step(p, "coat", at)
			elif f.grounded and rise > 2.5:
				_step(p, "jump", at)
				if rise > 8.2: # kicked up off a wall
					_step(p, "step_" + _surface(at), at)
			f.air += dt
		f.grounded = grounded


## Anka's charge is one sound, with her feet in it (ui/ears_anka.gd).
static func _charges(p: Player) -> bool:
	return p.hero.key == "anka" and (p.kit.act() if p.is_local else p.track.act) & Kit.ACT_WHAT == (Kit.ONE + 1 | Ability.Phase.ACTIVE << 3)


## Jubal's leap: the hop, the bound and coming down have sounds of their own (ui/ears_mender.gd), and so do Bali's leap and vault.
func _leaps(p: Player) -> bool:
	if p.hero.key == "bali":
		return Time.get_ticks_msec() < int(Bali.aloft.get(p.slot, 0))
	if p.hero.key == "mender" and Leap.in_it(p):
		_leapt[p.id] = Time.get_ticks_msec()
	return Time.get_ticks_msec() - int(_leapt.get(p.id, -1000)) < 200


## Up, but not by their own legs: thrown, or a Sella under her seed head.
func _lifted(p: Player, rise: float) -> bool:
	return rise > THROWN or _leaps(p) or p.hero.key == "sella" and (p.kit.shown() if p.is_local else p.track.shown) & Seed.SHOWN_UP != 0


func _surface(at: Vector3) -> String:
	if MapData.terrain: # a bridge has room beneath, the ground has not
		return "wood" if MapData.terrain.floor_below(at - Vector3(0, 0.8, 0), 14.0) > -INF else "stone"
	if at.y > 0.8: # rooftops, porches and the ramps up to them
		return "wood"
	if at.y < 0.2:
		for b: AABB in MapData.water_areas():
			if at.x >= b.position.x and at.x <= b.end.x and at.z >= b.position.z and at.z <= b.end.z:
				return "water"
	return "stone"


func _step(p: Player, what: String, at: Vector3) -> void:
	if what == "jump" and p.hero.key == "azza": # her cape goes up with her
		_step(p, "cape", at)
	elif what == "jump" and p.hero.key in ["sella", "korda", "anka", "mender", "bali", "lejen"]: # so does a coat, or armour
		_step(p, "coat", at)
	if what == "cape":
		what = "azza_cape"
	elif what == "coat":
		what = p.hero.key + "_coat"
	elif what != "jump":
		what = Sound.feet(p.hero.key, what.trim_prefix("step_"))
	_foot[p.id] = 1 - int(_foot.get(p.id, 0)) # nobody walks evenly: one foot is the heavier
	var db: float = (0.0 if _foot[p.id] else -2.0) + randf_range(-1.0, 0.5)
	if p == Session.local:
		sound.play(what, OWN_DB + db)
	else:
		sound.play_at(what, at + Vector3(0, 0.1, 0), db, p.slot, "step")


## A stride of somebody who wants to be heard: no less for the third in line, and further than any other.
func _tread(p: Player, at: Vector3) -> void:
	var what: String = HEAVY[p.hero.key][0] + "_" + _surface(at)
	if p == Session.local:
		sound.play(what, HEAVY_OWN_DB + randf_range(-1.5, 0.5))
	else:
		sound.play_at(what, at + Vector3(0, 0.1, 0), randf_range(-1.5, 0.5), p.slot)


# ---- your gun

func _reload(dt: float) -> void:
	var me: Player = Session.local
	var now: bool = me != null and me.alive and me.is_reloading()
	_reload_for += dt
	if me and me.hero.key == "lejen": # piece by piece: ui/ears_lejen.gd
		_reloading = false
		return
	if now and not _reloading:
		if me.ammo == 0:
			sound.play("empty")
		sound.play("ines_reload" if me.hero.key == "ines" else "reload")
		_reload_for = 0.0
	elif _reloading and not now and me and (not me.hero.gun or _reload_for < me.hero.gun.reload_ticks / float(Gun.TICKS) - 0.2):
		sound.stop_reload() # cut short: killed, or a new round
	_reloading = now


# ---- the cart and the point

func _cart_wheels(dt: float) -> void:
	var kind: String = CARTS.get(MapData.key, "cart")
	if kind != _cart_kind: # another map
		_cart_kind = kind
		sound.reloop(_cart, kind + "_loop")
	var at: Vector3 = hud.cart_at
	var speed := at.distance_to(_cart_was) / dt if _cart_was != Vector3.INF else 0.0
	_cart_was = at
	_cart.position = at + Vector3(0, 0.8, 0)
	var rolls := speed > 0.2 and speed < 20.0
	_cart_on = move_toward(_cart_on, 1.0 if rolls else 0.0, dt / 0.5)
	sound.run(_cart, _cart_on, 0.0, 0.94 + 0.06 * _cart_on)
	if rolls != _rolled:
		_still += dt
		if _still > 0.3: # not for every bump and tug
			_rolled = rolls
			_creak = randf_range(1.5, 4.0)
			sound.play_at(_cart_kind + ("_go" if rolls else "_stop"), _cart.position)
	else:
		_still = 0.0
	if _rolled:
		_creak -= dt
		if _creak <= 0.0: # when it likes, never in a beat
			_creak = randf_range(2.5, 8.0)
			sound.play_at(_cart_kind + "_creak", _cart.position, randf_range(-5.0, 0.0))


func _capture(dt: float) -> void:
	var state: Dictionary = game.state
	var taking: bool = state.phase == RoundRules.Phase.PLAY and state.holder < 0
	var bar: float = state.capture if taking else 0.0
	if bar > _capture_was + 0.0001:
		_rising = 0.25
	if taking and int(bar * 4.0) > int(_capture_was * 4.0) and int(bar * 4.0) < 4:
		sound.play_at("capture_step", _point.position, -3.0 + 3.0 * bar)
	_capture_was = bar
	# the HUD turns to STOP THEM: they have begun to take the point, or the cart from us
	var claimed: bool = Session.local != null and state.phase == RoundRules.Phase.PLAY \
			and (bar > 0.0 and state.capture_crew == 1 - Session.local.crew or state.holder == Session.local.crew and state.steal > 0.0)
	if claimed and not _claimed:
		sound.play("claim")
	_claimed = claimed
	_rising -= dt
	var level := 0.0
	if bar > 0.0:
		level = 1.0 if _rising > 0.0 else 0.0 # contested or slipping back: it falls silent
	_point_on = move_toward(_point_on, level, dt / 0.6)
	sound.run(_point, _point_on, -8.0 * (1.0 - bar), 0.8 + 0.4 * bar) # wakes up as the bar fills

