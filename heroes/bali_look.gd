extends Node3D
## Draws Bali: the body and the spear in its hands are bali_body.gd, the poses bali_moves.gd. All it knows of what he does
## comes from abilities/bali_state.gd, for his own screen and for others alike. The vault he sees from behind his shoulder,
## see motion/shoulder.gd. For whoever draws or plays something at him: point(), butt(), bracer(), fist(), foot() are where
## those are in the frame that is on screen, and flying() is how the spear should be drawn that is out of his hands.

const State := preload("res://abilities/bali_state.gd")
const Body := preload("res://heroes/bali_body.gd")
const Desiri := preload("res://desiri_look/look.gd")
const Shoulder := preload("res://motion/shoulder.gd")
const Eyes := preload("res://motion/eyes.gd")

## HIS OWN HANDS go in here. As soon as the file OWN is there it is what he sees through his own eyes, and nothing in this
## file has to change. It `extends Node3D` and is made with new(). This look then
##   - sets `player` (the Node) and `seen` (the State.Watch, already up to date in every frame) on it, and only then
##     adds it under player.head, so its origin is his eyes, -z ahead;
##   - calls `show_act(act: int, dt: float)` in every frame in which he does not see himself (act as the game says it),
##     and `wake()` in the first of them after he was seen from outside or dead;
##   - shows and hides the whole node: hidden in the vault and when he is dead. The spear in it is its own matter: gone while
##     seen.empty, there again as his hands take it (make_spear() makes the real one).
## It answers, in the world and for the frame just drawn: point(), butt(), bracer() -> Vector3, fist(right), foot(right) ->
## Vector3, let_go(), catches() -> Transform3D and jerks() -> bool as Body has them, and holds() -> bool: true while it draws the spear itself though seen.empty still says it is out (pulling it out
## of somebody), so that abilities/bali_view.gd does not draw a second one.
const OWN := "res://heroes/bali_own.gd"
const BACK := 0.20 # seconds the view takes back into his eyes
const CLEAR := 0.75 # metres from his eyes at which it is out of his head, and he is drawn
const LEADS := 0.16 # seconds in which a thrown spear comes from where his hand let go onto the line it flies

var player: Node
var seen := State.Watch.new()

var _whole: Body # all of him: for others, and for himself while his view stands behind him
var _own: Node3D # what he sees of himself through his own eyes: his hands, see OWN, or until they are there only the spear
var _hands := false # it is his hands
var _asleep := true
var _shoulder := Shoulder.new()
var _eyes := Eyes.new()
var _clock := 0.0
var _drawn := false # he sees himself from outside


func _ready() -> void:
	name = "ShowBali"
	_shoulder.stands = Vector3(-0.85, 0.05, 2.25) # past his left: the shaft is on his right
	_shoulder.back = BACK
	_whole = Body.new()
	_whole.player = player
	_whole.seen = seen
	_whole.stand_in = player.is_local
	add_child(_whole)
	if player.is_local:
		_whole.figure.hide()
		_hands = ResourceLoader.exists(OWN)
		if _hands:
			_own = (load(OWN) as GDScript).new()
			_own.set("player", player)
			_own.set("seen", seen)
		else:
			_own = Node3D.new()
			make_spear(_own, player)
		_own.visible = false
		player.head.add_child(_own)


## The real spear, into `into`: its point at the origin, the shaft towards +z. For whoever draws it out of his hands.
static func make_spear(into: Node3D, whose: Object) -> void:
	Body.make_spear(into, whose)


func _exit_tree() -> void:
	if is_instance_valid(player) and player.is_local:
		player.outside = false
		_eyes.leave(player.camera)
		Shoulder.leave(player.camera)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_own) and not _own.is_queued_for_deletion():
		_own.queue_free()


func set_crew(_color: Color) -> void:
	if not is_node_ready():
		await ready
	_whole.set_rim(Desiri.rim(player.friendly))


# ---- where things are on him, in the world, in the frame that is drawn

func _outside() -> bool:
	return not player.is_local or _drawn


## The spear's point.
func point() -> Vector3:
	return _whole.point() if _outside() else _own.point() if _hands else _own.global_position


func butt() -> Vector3:
	return _whole.butt() if _outside() else _own.butt() if _hands else _own.global_transform * Vector3(0, 0, State.LONG)


## Where the cord comes out of the bracer on his left forearm.
func bracer() -> Vector3:
	return _whole.bracer() if _outside() else _own.bracer() if _hands else player.head.global_transform * Vector3(-0.22, -0.30, -0.30)


## The knuckles of his right hand, or of the left one.
func fist(right: bool) -> Vector3:
	return _whole.fist(right) if _outside() else _own.fist(right) if _hands else player.head.global_transform * (Vector3(0.16, -0.20, -0.36) if right else Vector3(-0.13, -0.17, -0.47))


## The ball of his right foot, or of the left one.
func foot(right: bool) -> Vector3:
	return _whole.foot(right) if _outside() else _own.foot(right) if _hands else player.view.global_transform * Vector3(0.1 if right else -0.1, 0, 0)


## He has the spear in his hands and draws it himself: also while he pulls it out of somebody, though his hands count as
## empty until it is out.
func holds() -> bool:
	if _outside():
		return not seen.empty or _whole.spear.visible
	return _hands and (not seen.empty or _own.holds())


## The spear that is out of his hands as it should be drawn, its point at the origin and -z the way it looks: `its` is the
## State.Watch of whoever draws it. It leaves from where his hand let go of it, and comes home into the hand that waits.
func flying(its: State.Watch) -> Transform3D:
	var way := its.spear_way
	var at := its.spear_at
	var body: Node3D = _whole if _outside() else _own if _hands else null
	if body and its.spear == State.Spear.AIR and its.spear_since < LEADS:
		var from: Transform3D = body.let_go()
		var k := 1.0 - smoothstep(0.0, LEADS, its.spear_since)
		var line := at
		if from.origin != Vector3.ZERO:
			var off: Vector3 = from.origin - (player.view.global_position + Vector3(0, player.hero.eye, 0))
			at = line + off * k
			way = way.slerp(from.basis.y.normalized(), k * k).normalized() if way.dot(from.basis.y.normalized()) > -0.9 else way
	elif body and its.spear == State.Spear.CORD:
		var to: Transform3D = body.catches()
		var k := smoothstep(0.45, 1.0, its.spear_back)
		at = at.lerp(to.origin, k)
		var end := to.basis.y.normalized()
		way = way.slerp(end, k).normalized() if way.dot(end) > -0.98 else end if k > 0.5 else way
	elif body and body.jerks(): # loose with the first pull, past his right side, into his hand
		var to: Transform3D = body.catches()
		var k := pow(clampf((its.spear_back - 0.15) / 0.85, 0.0, 1.0), 1.5)
		at = at.lerp(to.origin, k) + _whole.global_basis.x.normalized() * 0.30 * sin(PI * pow(k, 0.6))
		var end := to.basis.y.normalized()
		way = way.slerp(end, k).normalized() if way.dot(end) > -0.98 else end if k > 0.5 else way
	var up := Vector3.UP if absf(way.y) < 0.99 else Vector3.RIGHT
	return Transform3D(Basis.looking_at(way, up), at)


# ---- every frame

func show_act(act: int, now: float) -> void:
	if not is_node_ready():
		return
	seen.follow(player, now)
	var dt := clampf((now - _clock) / 60.0, 0.0, 0.1)
	_clock = now
	if player.is_local:
		if player.alive and not player.outside:
			_see(dt)
		else:
			_eyes.leave(player.camera)
		_step_out(dt)
	if not player.is_local or player.outside:
		_whole.show_act((act & 7) - 1, seen.phase, seen.since, dt)
	if player.is_local:
		_drawn = player.outside and player.camera.position.length() > CLEAR
		_whole.figure.visible = _whole.figure.visible and _drawn
		if _hands:
			_own.visible = not _drawn and player.alive # his hands are there until he is, and again as soon as he is not
			if _own.visible:
				# also on the way out and in they are before his eyes; the head is squeezed to his field of view, the camera is not
				_own.global_transform = player.camera.global_transform * Transform3D(Basis.from_scale(player.head.scale), Vector3.ZERO)
				if _asleep:
					_own.wake()
				_own.show_act(act, dt)
			_asleep = not _own.visible
		else:
			_through_his_eyes()


## His own eyes go along: they draw in behind the point, and roll with the shoulder that a fist comes from.
func _see(dt: float) -> void:
	var goal := 0.0
	var rate := 9.0
	if seen.phase == 1 and seen.what == "thrust":
		goal = 1.5 if seen.blow == "thrust" else 1.0
		rate = 20.0
	elif seen.what == "thrust" and seen.phase != 0 and seen.since < 0.10:
		goal = -4.5 if seen.blow in ["thrust", "kick"] else -3.0
		rate = 32.0
	elif seen.leap == "fly":
		goal = 5.0
		rate = 14.0
	if seen.struck:
		_eyes.knock({"thrust": 0.35, "right": 0.75, "left": -0.95, "kick": 0.55}.get(seen.blow, 0.0))
	_eyes.step(player.camera, goal, rate, dt)


## Out for all of the vault, and in again so that his eyes are his own as his feet are.
func _step_out(dt: float) -> void:
	var over := player.alive and (seen.vault in ["plant", "rise", "top", "dive"] or seen.vault == "stuck" and not seen.hit and seen.stuck_left > BACK) as bool
	var was: bool = player.outside
	_shoulder.level = 0.55 if player.head.rotation.x > 0.0 else 0.08 # not into the ground behind him, nor him up out of the picture
	player.outside = _shoulder.step(player, over, dt)
	if player.outside and not was:
		_whole.wake()
	elif was and not player.outside:
		_whole.figure.hide()


## Until his own hands are here: only the spear, held as in chapter 8 of kits/BALI-MOVES.md.
func _through_his_eyes() -> void:
	_own.visible = not _drawn and not player.outside and not seen.empty and player.alive
	if not _own.visible:
		return
	var out := 0.0
	if seen.what == "thrust":
		out = smoothstep(0.3, 1.0, seen.wind) if seen.phase == 1 else 1.0 - smoothstep(0.05, 0.33, seen.since)
	elif seen.leap == "fly":
		out = 1.0
	var hand := Vector3(0.15, -0.21, -0.30).lerp(Vector3(0.075, -0.215, -0.47), out)
	var way := Vector3(-0.208, 0.035, -0.978).lerp(Vector3(-0.035, 0.073, -0.997), out).normalized()
	_own.transform = Transform3D(Basis.looking_at(way), hand + way * (State.LONG - lerpf(0.36, 0.19, out)))
