extends RefCounted
## What one Bali does, drawn: every frame it is given what abilities/bali_state.gd says of him, draws what lasts (the
## wake of a leap, the trace of a vault, the marks on the ground, the cord, the sign on whoever has his spear in them)
## and plays each moment of vfx/book_bali.gd when its time is there. abilities/bali_view.gd makes one for each of them.
## His body, once it is here, may say where things are: point(), butt(), bracer(), fist(right), foot(right). What it does
## not say is worked out from where he stands.

const State := preload("res://abilities/bali_state.gd")
const Spear := State.Spear
const Thrust := preload("res://abilities/bali_thrust.gd")
const Leap := preload("res://abilities/bali_leap.gd")
const Vault := preload("res://abilities/bali_vault.gd")
const Throw := preload("res://abilities/bali_throw.gd")
const Act := preload("res://abilities/kit.gd")
const Moment := preload("res://abilities/ability.gd").Moment
const Shape := preload("res://abilities/shape.gd")
const Gun := preload("res://player/gun.gd")
const Vfx := preload("res://vfx/vfx.gd")
const Kit := preload("res://vfx/kit.gd")
const Ink := preload("res://vfx/ink.gd")

const INK := Color("12160d") # round the sign
const CORD := 14 # pieces of the cord
const WAKE := 4.6 # metres behind the point
const FALL := 6.0 # of a dive
const SAG := 0.55 # metres at most
const TIGHT := 0.7 # seconds before he tears it back that the cord begins to draw
const RUSH := 0.15 # seconds his own air goes on after the leap
const THREAD := 0.0075 # the cord is never thinner than this for each metre it is away: about three pixels
const TICK := 0.035 # seconds between two of what comes many times a second
const OLD := 30.0 # ticks after which what somebody told is no news

var p: Node
var own := false ## seen from his own eyes just now
var side := Color.WHITE

var _met := false # his own blow met something, his own machine says so at once
var _told := [] # [tick, blow, victim's slot, at, met] of others' blows, until this screen is there
var _last := {} # name -> when it came last
var _fly_from := Vector3.INF
var _fly_way := Vector3.FORWARD
var _kicks := false
var _was_vault := ""
var _bitten := false
var _plant := Vector3.INF
var _way := Vector3.DOWN # of the dive
var _mark := Vector3.INF
var _aim: Kit.Piece
var _warn: Kit.Piece
var _air := Vector3.INF
var _whole := 6.0
var _floor := [] # heights under the cord, looked up now and then
var _floor_at := -1.0
var _gripped: Node
var _rush_from := -1.0 # when his own leap began, below 0: no air
var _rush_to := INF # and ended
var _rush_way := Vector3.FORWARD
var _sprung := false
var _hang := [] # what hangs still in the air at the top of the vault
var _spear_was := Vector3.INF
var _spear_way := Vector3.FORWARD


func _init(who: Node) -> void:
	p = who
	Session.told.connect(_on_told)
	p.did.connect(_on_did)


func end() -> void:
	if Session.told.is_connected(_on_told):
		Session.told.disconnect(_on_told)
	if is_instance_valid(p) and p.did.is_connected(_on_did):
		p.did.disconnect(_on_did)
	_drop_marks()


func _drop_marks() -> void:
	for piece: Kit.Piece in [_aim, _warn]:
		if piece and is_instance_valid(Vfx.stage):
			piece.let_go(Vfx.stage.clock, 0.08)
	_aim = null
	_warn = null


func _on_did(slot: int, moment: int, met: bool) -> void:
	if slot == Act.WEAPON and moment == Moment.LAND:
		_met = met


## News is here before the picture is: it waits for its tick.
func _on_told(what: String, said: Array) -> void:
	if what == "bali_hit" and said[0] == p.slot and not p.is_local:
		_told.append([Session.client.newest if Session.client else 0.0, said[1], said[2], said[3], said[4]])


# ---- where he is

func _asked(method: String, args := []) -> Vector3:
	var look: Node = p.look_node()
	if look and look.has_method(method) and look.is_node_ready():
		var at: Variant = look.callv(method, args)
		if at is Vector3 and at.is_finite():
			return at
	return Vector3.INF


func _eye() -> Vector3:
	return p.head.global_position if p.is_local else p.view.global_position + Vector3(0, p.hero.eye, 0)


func _look() -> Vector3:
	return -p.head.global_basis.z


## A place on him: `seen` in the axes of his own view, `body` in those of his body for everybody else.
func _on_him(method: String, seen: Vector3, body: Vector3, args := []) -> Vector3:
	var at := _asked(method, args)
	if at != Vector3.INF:
		return at
	return p.camera.global_transform * seen if own else p.view.global_transform * body


func _bracer() -> Vector3:
	return _on_him("bracer", Vector3(-0.34, -0.36, -0.62), Vector3(-0.34, 1.08, -0.22))


## [butt, point] of the spear in his hands. way: where it looks if his body does not say.
func _shaft(way: Vector3, seen: Vector3, body: Vector3) -> Array:
	var point := _asked("point")
	var butt := _asked("butt")
	if point != Vector3.INF and butt != Vector3.INF:
		return [butt, point]
	var middle: Vector3 = p.camera.global_transform * seen if own else p.view.global_transform * body
	return [middle - way * State.LONG * 0.5, middle + way * State.LONG * 0.5]


func _every(what: String, seconds := TICK) -> bool:
	var clock: float = Vfx.stage.clock
	if clock < _last.get(what, -1.0):
		return false
	_last[what] = clock + seconds * (2.5 if Vfx.reduced else 1.0)
	return true


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, Gun.WORLD_LAYER))


## What a straight blow of his comes to on this screen: {at, met: "", "wall", "cart" or "thing", out}.
func _line(from: Vector3, way: Vector3, far: float, now: float) -> Dictionary:
	var to := from + way * far
	var out := {"at": to, "met": "", "out": -way}
	var hit := _ray(from, to)
	if hit:
		out = {"at": hit.position, "met": "wall", "out": hit.normal}
	if Session.cart.is_here():
		var cart: float = Session.cart.blocks(from, out.at, now)
		if cart >= 0.0:
			out = {"at": from + way * cart, "met": "cart", "out": -way}
	for t: RefCounted in Session.things.walls(int(now)):
		var d := Shape.cross_bell(from, out.at, t.pos, t.ability.thing_radius, t.ability.thing_height)
		if d >= 0.0:
			out = {"at": from + way * d, "met": "thing", "out": -way}
	var screen: Array = Session.things.screen(p.crew, from, out.at, int(now), now)
	if screen[1]:
		out = {"at": from + way * screen[0], "met": "thing", "out": -way}
	return out


## The first of the other crew on that line as they are drawn: metres along it, or -1.
func _somebody(from: Vector3, to: Vector3, more: float) -> float:
	var best := -1.0
	for q: Node in Session.players.values():
		if q.crew != p.crew and q.alive and (q.view.visible or q.is_local):
			var d := Gun.body_hit(from, to, q.view.global_position, q.hero.body_radius + more, q.hero.body_height + more)
			if d >= 0.0 and (best < 0.0 or d < best):
				best = d
	return best


static func _is_me(q: Node) -> bool:
	return q != null and q.is_local


# ---- a frame

## drawn: his spear as it is on the screen while it is out of his hands, its point at the origin and -z where it looks.
func follow(seen: State.Watch, now: float, drawn: Transform3D) -> void:
	if not is_instance_valid(Vfx.stage) or Kit.off:
		return
	own = p.is_local and not p.outside
	side = Ink.of(p)
	var alive: bool = p.alive if p.is_local else p.track.alive
	var there: bool = alive and (p.is_local or p.view.is_visible_in_tree())
	if there:
		_blows(seen, now)
		_leap(seen, now)
		_rush()
		_vault(seen)
		_wind_up(seen)
	else:
		_told.clear()
		_met = false
		_fly_from = Vector3.INF
		_rush_from = -1.0
		_hang.clear()
	if not there or seen.vault != "dive":
		if _warn:
			_warn.let_go(Vfx.stage.clock, 0.05)
			_warn = null
	_aims(there)
	_spear(seen, there, now, drawn)
	_was_vault = seen.vault if there else ""


# ---- left click

func _blows(seen: State.Watch, now: float) -> void:
	if seen.struck:
		var blow := State.BLOWS.find(seen.blow)
		var way := _look()
		var eye := _eye()
		var far := Thrust.reach(p, blow)
		var end := _line(eye, way, far, now)
		var met: String = end.met
		if p.is_local and _met:
			var d := _somebody(eye, end.at, 0.35)
			if d >= 0.0:
				end.at = eye + way * d
				met = "player"
			elif met == "":
				met = "thing"
		_met = false
		if blow == 0:
			var from := _on_him("", Vector3(0.20, -0.24, -0.95), Vector3(0.10, 1.16, -0.75))
			if not own and _asked("point") != Vector3.INF: # everybody else sees the shaft: the air goes along it and on
				var shaft := _shaft(way, Vector3.ZERO, Vector3.ZERO)
				var along: Vector3 = (shaft[1] - shaft[0]).normalized()
				if along.dot(way) > 0.85:
					from = shaft[0].lerp(shaft[1], 0.45)
					way = along
					var on := maxf((end.at - from).dot(way), 0.0)
					if met in ["", "wall", "cart"]:
						end = _line(from, way, far - (from - eye).dot(way), now)
						met = end.met
					else:
						end.at = from + way * on
			elif own and _asked("point") != Vector3.INF: # he sees it too: out of the blade and on, not from beside his hands
				var shaft := _shaft(way, Vector3.ZERO, Vector3.ZERO)
				from = shaft[0].lerp(shaft[1], 0.72)
			if from.distance_to(end.at) > 0.5 and (end.at - from).dot(way) > 0.0:
				Vfx.play("bali_thrust", from, {"to": end.at, "way": way, "side": side, "own": own, "free": met == ""})
			if met in ["wall", "cart"]:
				Vfx.play("bali_thrust_wall", end.at, {"way": end.out, "came": way, "iron": met == "cart", "own": own})
			elif met in ["player", "thing"] and p.is_local:
				Vfx.play("bali_thrust_hit", end.at, {"way": way, "side": side, "own": own, "me": false})
		else:
			var kick := blow == 3
			var right := blow != 2
			var aside := way.cross(Vector3.UP).normalized() * (0.0 if kick else 0.10 if right else -0.10)
			var at: Vector3 = _asked("foot" if kick else "fist", [right])
			if at == Vector3.INF:
				at = eye + way * (minf(1.5, eye.distance_to(end.at) - 0.1) if own else 1.15) + aside - Vector3(0, 0.55 if kick else 0.22, 0) * (0.7 if own else 1.0)
			var lean := way.cross(Vector3.UP).normalized() * (0.0 if kick else -0.5 if right else 0.5) # a fist comes a little from its side
			var from: Vector3 = p.camera.global_transform * (Vector3(0.12, -0.75, -0.75) if kick else Vector3(0.21 if right else -0.21, -0.25, -0.50)) if own else at - way * (0.95 if kick else 0.75) - lean * 0.3 - Vector3(0, 0.45 if kick else 0.1, 0)
			var ends: Vector3 = eye + way * (minf(eye.distance_to(end.at) - 0.15, Thrust.reach(p, blow)) if own else 1.55) - Vector3(0, 0.30 if kick else 0.12, 0)
			if not own: # as everybody else sees it: from the knuckles or the sole on to where it is meant for
				var on_way := (ends - at).normalized() if ends.distance_to(at) > 0.2 else way
				from = at - on_way * (0.30 if kick else 0.45)
				ends = at + on_way * maxf(0.55, ends.distance_to(at))
			Vfx.play("bali_fist", at, {"way": way, "kick": kick, "side": side, "own": own, "from": from, "to": ends})
			if met and (p.is_local or met in ["wall", "cart"]):
				Vfx.play("bali_kick_hit" if kick and met == "player" else "bali_fist_hit", end.at - (Vector3(0, 0.25, 0) if own else Vector3.ZERO), {"way": way, "own": own, "me": false, "aside": 1.0 if right else -1.0})
	# what the server said of somebody else's
	var keep := []
	for t: Array in _told:
		if now < t[0]:
			keep.append(t)
		elif now < t[0] + OLD and t[4] in ["player", "thing", "bell", "screen"]:
			var q: Node = Session.by_slot(t[2]) if t[2] >= 0 else null
			var way := _look()
			Vfx.play("bali_kick_hit" if t[1] == 3 and q else "bali_fist_hit" if t[1] else "bali_thrust_hit", t[3], {"way": way, "side": side, "own": false, "me": _is_me(q), "aside": -1.0 if t[1] == 2 else 1.0})
	_told = keep


# ---- right click

func _leap(seen: State.Watch, now: float) -> void:
	var stage: Node3D = Vfx.stage
	var feet: Vector3 = p.view.global_position
	if seen.leap == "sink" and _last.get("sank", "") != "sink":
		Vfx.play("bali_sink", stage.floor_at(feet, 1.5), {"way": _look(), "own": own})
	_last["sank"] = seen.leap
	if seen.leaped:
		_fly_way = seen.leap_way
		_kicks = seen.empty
		_fly_from = _tip()
		_rush_from = stage.clock if own else -1.0
		_rush_to = INF
		var floor_: Vector3 = stage.floor_at(feet, 1.2)
		if floor_.y > feet.y - 1.0 and floor_ != feet:
			Vfx.play("bali_leap", floor_, {"way": _fly_way, "own": own, "kick": _kicks})
	if seen.leap == "fly" and _fly_from != Vector3.INF:
		_fly_way = seen.leap_way
		var tip := _tip()
		var long := minf(WAKE, tip.distance_to(_fly_from) + 0.8)
		if _kicks: # no blade: two dull stubs behind the foot
			for i in 2:
				var off := Kit.facing(_fly_way).x * (0.12 if i else -0.12)
				if not own:
					stage.cord(tip + off - _fly_way * minf(2.6 - 0.8 * i, long), tip + off - _fly_way * 0.05, Vector2(0.04, 0.30) * stage.far_big(tip), Ink.BALI, 0.3, Kit.PRESS, 0.0, 0.0, 0.3 + i)
		else:
			var far: float = stage.far_big(tip)
			if own:
				stage.cord(_on_him("", Vector3(0.22, -0.26, -0.95), Vector3.ZERO), tip, Vector2(0.08, 0.15), Ink.BALI, 0.6, Kit.GUST, 0.0, 0.0, 0.3)
			else:
				stage.cord(tip - _fly_way * long, tip, Vector2.ONE * 0.38 * far * minf(1.0, long / 2.4), Ink.BALI, 0.5, Kit.BLADE, 0.0, 0.0, 0.3)
				var low := Vector3(0, -0.24 * far, 0)
				stage.cord(tip + low - _fly_way * long * 0.9, tip + low - _fly_way * 0.7, Vector2.ONE * 0.12 * far, side, 0.0, Kit.BLADE, 0.0, 0.0, 0.7)
		if _every("wake"):
			Vfx.play("bali_wake", tip, {"way": _fly_way, "own": own})
	elif _fly_from != Vector3.INF: # over
		var tip := _tip()
		var long := minf(WAKE, tip.distance_to(_fly_from) + 0.8)
		if not own and not _kicks: # the line stays a moment longer than he does
			stage.strip(tip - _fly_way * long, tip, Vector2.ONE * 0.42 * stage.far_big(tip), 0.28, Ink.BALI, 0.5, {"style": Kit.BLADE})
		_fly_from = Vector3.INF
		_rush_to = stage.clock
		if seen.landed:
			if seen.hit:
				var at := tip
				var me := false
				for q: Node in Session.players.values(): # in whoever is nearest before the point
					if q.crew != p.crew and (q.view.visible or q.is_local):
						var chest: Vector3 = q.view.global_position + Vector3(0, clampf(tip.y - q.view.global_position.y, 0.6, q.hero.body_height - 0.25), 0)
						if chest.distance_to(tip) < 1.3:
							at = chest
							me = q.is_local
				Vfx.play("bali_kick_hit" if _kicks else "bali_leap_hit", at, {"way": _fly_way, "side": side, "own": own, "me": me, "fly": true})
			else:
				var from: Vector3 = p.view.global_position + Vector3(0, p.hero.eye - Leap.CHEST, 0)
				var end := _line(from, _fly_way, (Leap.FOOT if _kicks else Leap.POINT) + 0.5, now)
				if end.met and not _kicks: # the point stopped him at something hard
					Vfx.play("bali_thrust_wall", end.at, {"way": end.out, "came": _fly_way, "iron": end.met == "cart", "own": own, "heavy": 2.0})
				var floor_: Vector3 = stage.floor_at(feet, 1.2)
				if floor_ != feet:
					Vfx.play("bali_slide", floor_, {"way": _fly_way})


## The air he is shot through, his own eyes: broad blades of it slide past at the edges of the picture and out behind him.
## The middle stays clear. Strongest as he leaves the ground, gone a moment after he is down.
func _rush() -> void:
	if _rush_from < 0.0:
		return
	var stage: Node3D = Vfx.stage
	var over: float = maxf(0.0, stage.clock - _rush_to) / RUSH
	if over >= 1.0 or not own:
		_rush_from = -1.0
		return
	var since: float = stage.clock - _rush_from
	var strong := minf(1.0, since / 0.04) * lerpf(1.0, 0.55, minf(1.0, since / 0.5)) * (0.75 if _kicks else 1.0)
	var way := _fly_way
	var right := way.cross(Vector3.UP).normalized()
	var up := right.cross(way)
	var eye: Vector3 = stage.eye()
	var n := 5 if Vfx.reduced else 13
	for i in n:
		var t: float = since / (0.19 + 0.06 * fposmod(i * 0.618, 1.0)) + fposmod(i * 0.377, 1.0)
		var turn := floorf(t)
		var h := fposmod(sin(turn * 12.99 + i * 78.23) * 437.58, 1.0)
		var a := (i + 0.15 + 0.7 * h) * TAU / n
		var out := right * cos(a) * lerpf(1.9, 2.3, h) + up * sin(a) * lerpf(1.05, 1.3, h)
		var near := lerpf(2.3, -1.2, t - turn)
		var wide := lerpf(0.12, 0.46, fposmod(h * 7.31, 1.0)) * strong * (1.0 - over)
		stage.cord(eye + out + way * minf(near + 3.2, 4.7), eye + out + way * near, Vector2(0.02, wide), Ink.BALI, 0.5, Kit.GUST, over * 0.7, 0.0, h)


## Where the point is in flight, or the foot: as it is drawn, and for his own eyes on the line it truly hits along.
func _tip() -> Vector3:
	var drawn := _asked("foot", [true]) if _kicks else _asked("point") if not own else Vector3.INF
	if drawn != Vector3.INF:
		return drawn
	return p.view.global_position + Vector3(0, p.hero.eye - Leap.CHEST, 0) + _fly_way * (Leap.FOOT if _kicks else Leap.POINT)


# ---- the vault

func _vault(seen: State.Watch) -> void:
	var stage: Node3D = Vfx.stage
	var feet: Vector3 = p.view.global_position
	if seen.vault == "plant":
		if _was_vault != "plant":
			_bitten = false
		if not _bitten and seen.vault_since > 0.155 and seen.plant != Vector3.INF:
			_bitten = true
			Vfx.play("bali_plant", seen.plant, {"way": seen.plant_way, "own": p.is_local})
	if seen.vault == "plant":
		_sprung = false
	if seen.plant != Vector3.INF:
		_plant = seen.plant
		if _bitten and (seen.vault == "plant" or seen.vault_since * 60.0 < State.LIFTS): # his weight bends the pole
			var bend := clampf((seen.vault_since - 0.155) / 0.095, 0.0, 1.0) if seen.vault == "plant" else 1.0
			_bow(_plant, _on_him("point", Vector3.ZERO, Vector3(0.15, 2.0, -0.35)), seen.plant_way, 0.24 * bend)
	if seen.vault == "rise" and not _sprung and seen.vault_since * 60.0 >= State.LIFTS and _plant != Vector3.INF:
		_sprung = true
		Vfx.play("bali_spring", _plant, {"to": _plant + (seen.plant_way * 1.5 + Vector3.UP * 5.0).normalized() * 5.2, "way": seen.plant_way})
	if seen.vault == "rise" and _plant != Vector3.INF: # one line from where it stood to him: it lets go of the ground and follows
		var k := clampf(seen.vault_since * 60.0 / State.RISE, 0.0, 1.0)
		var top := _asked("butt") if k > 0.3 else Vector3.INF
		top = top if top != Vector3.INF else feet + Vector3(0, 0.35, 0)
		if top.distance_to(_plant) > 0.6:
			stage.cord(_plant, top, Vector2.ONE * 0.36 * stage.far_big(feet), Ink.BALI, 0.5, Kit.BLADE, minf(0.94, k * 1.05), 0.0, 0.2)
		if k < 0.85 and _every("rise", 0.03):
			Vfx.play("bali_rise", feet + Vector3(0, 0.5, 0), {"early": k < 0.3})
	if seen.vault == "top" or seen.vault == "rise" and seen.vault_since * 60.0 > State.RISE - 10: # a held breath: all of it runs together into the shaft
		var way := _look()
		var to := State.aim(p)
		if to.get("ok", false):
			way = (to.at - feet - Vector3(0, 1.2, 0)).normalized()
		elif way.y > -0.3:
			way = (way * Vector3(1, 0, 1) + Vector3(0, -0.6, 0)).normalized()
		_gather(_shaft(way, Vector3(0.2, -0.1, -0.6), Vector3(0.22, 1.35, -0.15)), clampf(0.35 + seen.vault_since * 6.0, 0.0, 1.0) if seen.vault == "top" else 0.35 * clampf((seen.vault_since * 60.0 - State.RISE + 10) / 10.0, 0.0, 1.0))
		_breath(feet + Vector3(0, 1.1, 0))
	elif not _hang.is_empty(): # and it falls behind him
		for h: Array in _hang:
			stage.bit(Kit.NEEDLE, h[0], Vector3(0, 1.5, 0) + h[1] * 2.0, Vector2(0.075, 0.03) * h[2], 0.35, h[3], 0.2, {"lie": Kit.ALONG, "long": 5.0, "pull": 4.0})
		_hang.clear()
	if seen.vault == "dive" and seen.mark != Vector3.INF:
		_mark = seen.mark
		var middle := feet + Vector3(0, 0.95, 0)
		_way = (_mark - middle).normalized()
		var far: float = stage.far_big(middle)
		var tip := _asked("point")
		tip = tip if tip != Vector3.INF else middle.move_toward(_mark, 1.35)
		var top: Vector3 = seen.dive_from + Vector3(0, 0.95, 0) if seen.dive_from != Vector3.INF else middle - _way * 2.0
		if _was_vault != "dive":
			Vfx.play("bali_dive", top, {"to": _mark, "seconds": seen.dive_whole, "side": Ink.BALI_LINEN if p.is_local else side})
		if not _warn:
			_warn = stage.mark(Kit.POINTS, _mark, Vault.NEAR, 0.0, {"tint": Ink.BALI if p.is_local else side, "crew": Ink.BALI_LINEN if p.is_local else side.lightened(0.35)})
		_warn.put("fill", clampf(0.12 + 0.88 * seen.dive_share, 0.0, 1.0))
		stage.cord(tip - _way * minf(2.8 if p.is_local else FALL, tip.distance_to(top) + 1.6), tip, Vector2.ONE * (0.24 if p.is_local else 0.46) * far, Ink.BALI, 0.6, Kit.BLADE, 0.0, 0.0, 0.4)
		if _every("fall", 0.03):
			Vfx.play("bali_wake", tip, {"way": _way, "own": false})
	if seen.landed and _was_vault == "dive" and _mark != Vector3.INF:
		var from := _mark - _way * (2.2 if p.is_local else FALL * 0.8) # on his own screen it would run into the camera behind him
		stage.strip(from, _mark, Vector2.ONE * (0.30 if p.is_local else 0.46) * stage.far_big(_mark), 0.24, Ink.BALI, 0.6, {"style": Kit.BLADE})
		Vfx.play("bali_land", _mark, {"way": _way, "hit": seen.hit, "side": side, "own": p.is_local, "stuck": maxf(0.05, seen.stuck_left)})
	if seen.vault == "stuck" and not seen.hit and _mark != Vector3.INF:
		var left := clampf(seen.stuck_left / (State.STUCK / 60.0), 0.0, 1.0)
		var shaft := _shaft(_way, Vector3.ZERO, Vector3.ZERO) if _asked("point") != Vector3.INF else [_mark - _way * State.LONG, _mark]
		var up: Vector3 = (shaft[0] - shaft[1]).normalized()
		var across: Vector3 = Kit.facing(up).x
		var eye: Vector3 = stage.eye()
		across = up.cross(eye - shaft[0]).normalized() if absf(up.dot((eye - shaft[0]).normalized())) < 0.95 else across
		var far: float = stage.far_big(_mark)
		for i in 2: # it trembles: two strokes that jump about beside the shaft, less and less
			var off := across * (0.13 + 0.09 * absf(sin(stage.clock * 38.0 + i))) * (1.0 if i else -1.0) * (0.35 + 0.65 * left) * far
			var foot: Vector3 = shaft[1] + up * (0.75 + 0.15 * i)
			stage.cord(foot + off * 0.6, foot + off + up * (0.55 + 0.35 * left), Vector2(0.02, 0.05) * far, Ink.BALI_LINEN, 0.0, Kit.TORN)
		if _every("stuck", 0.05):
			Vfx.play("bali_stuck", _mark)
	elif _was_vault == "stuck" and seen.vault == "" and _mark != Vector3.INF and not seen.hit and not seen.cut:
		Vfx.play("bali_free", _mark, {"way": -_way})


## The pole bent under him, drawn as the air that gives way on its outer side.
func _bow(foot: Vector3, top: Vector3, way: Vector3, bend: float) -> void:
	var stage: Node3D = Vfx.stage
	var far: float = stage.far_big(foot)
	const N := 7
	var last := foot
	for i in range(1, N + 1):
		var u := i / float(N)
		var at := foot.lerp(top, u) + way * bend * 4.0 * u * (1.0 - u)
		var wide := sin(PI * clampf(u - 0.5 / N, 0.0, 1.0)) * 0.16 * far
		stage.cord(last, at, Vector2(sin(PI * (u - 1.0 / N)), sin(PI * u)).max(Vector2(0.12, 0.12)) * 0.16 * far, Ink.BALI if wide > 0.08 * far else Ink.BALI_OLIVE, 0.0, Kit.NEAR, 0.0, 0.0, 0.2)
		last = at


## His held breath: chaff that came up with him hangs still round him, all of it at once.
func _breath(middle: Vector3) -> void:
	var stage: Node3D = Vfx.stage
	if _hang.is_empty():
		var n := Vfx.some(22)
		var far: float = stage.far_big(middle)
		for i in n:
			var a := (i + randf_range(-0.3, 0.3)) * TAU / n
			var out := Vector3(cos(a), randf_range(-0.55, 0.75), sin(a)) * randf_range(0.9, 1.7) * sqrt(far)
			_hang.append([middle + Vector3(0, 0.25, 0) + out, (out.normalized() + Vector3(0, randf_range(-1, 1), 0)).normalized(), far * randf_range(0.7, 1.3), [Ink.BALI, Ink.BALI_LINEN, Ink.BALI][i % 3]])
	for h: Array in _hang:
		if (h[0] as Vector3).distance_to(stage.eye()) > 2.4:
			stage.still(Kit.NEEDLE, h[0], 0.13 * h[2], h[3], 0.2, 0.0, 0.0, false, h[1], 5.0)


## The air runs together into one line along the shaft. shaft: [butt, point], k: 0..1 how far
func _gather(shaft: Array, k: float) -> void:
	var stage: Node3D = Vfx.stage
	var way: Vector3 = (shaft[1] - shaft[0]).normalized()
	var far: float = stage.far_big(shaft[1])
	var thin := 0.5 if own else 1.0
	if k > 0.02:
		var end: Vector3 = shaft[1] + way * (0.12 + 0.55 * k * far * thin)
		var behind: bool = p.is_local and not own # his own screen, the camera close behind him: no line that runs into it
		stage.cord(shaft[0] - way * (0.1 if behind else 0.3 + 0.9 * k * (thin if own else far)), end, (Vector2(0.05, 0.06) if own else Vector2.ONE * (0.13 if behind else 0.32)) * (0.45 + 0.85 * k) * far, Ink.BALI, 0.3 + 0.6 * k, Kit.GUST if own else Kit.BLADE, 0.6 * (1.0 - k), 0.0, 0.6)
	if k < 0.85 and _every("gather", 0.03):
		var on_it: Vector3 = (shaft[0] as Vector3).lerp(shaft[1], randf_range(0.75 if own else 0.35, 1.0))
		if not own or on_it.distance_to(stage.eye()) > 0.7:
			Vfx.play("bali_gather", on_it, {"way": way, "own": own})


## Where his dive would come down: on his own screen only.
func _aims(there: bool) -> void:
	var stage: Node3D = Vfx.stage
	var to := State.aim(p) if there and p.is_local else {}
	if not to.get("ok", false):
		if _aim:
			_aim.let_go(stage.clock, 0.05)
		_aim = null
		return
	if not _aim:
		_aim = stage.mark(Kit.POINTS, to.at, Vault.NEAR, 0.0, {"tint": Ink.BALI, "crew": Ink.BALI_LINEN, "fill": 0.0})
	_aim.at(Kit.flat(to.at, Vault.NEAR))


# ---- empty hands

func _wind_up(seen: State.Watch) -> void:
	if seen.what != "throw" or seen.phase != 1:
		return
	var way := _look()
	_gather(_shaft(way, Vector3(0.36, 0.13, -0.75), Vector3(0.30, p.hero.eye + 0.16, 0.10)), seen.wind)


func _spear(seen: State.Watch, there: bool, now: float, drawn: Transform3D) -> void:
	var stage: Node3D = Vfx.stage
	var out: bool = seen.empty and seen.spear_at.is_finite() and seen.spear != Spear.HAND
	var at := drawn.origin if out else seen.spear_at
	var way := -drawn.basis.z.normalized() if out else seen.spear_way
	if seen.thrown and there:
		_air = Vector3.INF
		Vfx.play("bali_throw", at if out and not own else _on_him("", Vector3(0.28, 0.05, -1.4), Vector3(0.28, p.hero.eye + 0.15, -1.1)), {"way": _look(), "side": side, "own": own, "feet": stage.floor_at(p.view.global_position, 1.5), "to": _far_end(now) if own else Vector3.ZERO, "from": _along(at, way) if own and out else at})
	if seen.spear == Spear.AIR and at.is_finite():
		_in_air(at, way)
	elif _air != Vector3.INF:
		_air = Vector3.INF
	if seen.sticks and at.is_finite():
		_sticks(seen, at, way)
	if seen.spear in [Spear.PERSON, Spear.WORLD, Spear.CART]:
		_whole = maxf(seen.spear_left, 0.1) if seen.sticks else maxf(_whole, seen.spear_left)
	if seen.spear == Spear.PERSON and seen.spear_in:
		_open_to_him(seen)
	if seen.gripped and at.is_finite():
		_gripped = seen.spear_in
		Vfx.play("bali_grip", at - way * 0.9, {"way": way})
	if seen.torn and there and _spear_was != Vector3.INF:
		Vfx.play("bali_torn", _spear_was, {"from": _bracer(), "tied": _spear_was - _spear_way * State.CORD_AT})
	if seen.spear == Spear.CORD and there and at.is_finite(): # it comes butt first, and leaves its line behind
		var butt := at - way * State.LONG
		var back := minf(4.5, at.distance_to(_spear_was) + 0.5) if _spear_was != Vector3.INF else 1.0
		var home := (_on_him("fist", Vector3(0.25, -0.25, -0.7), Vector3(0.3, 1.1, -0.4), [true]) - at).normalized()
		stage.cord(at - home * back, butt.lerp(at, 0.3), Vector2.ONE * 0.16 * stage.far_big(at) * (0.6 if own else 1.0), Ink.BALI, 0.4, Kit.BLADE, 0.0, 0.0, 0.5)
	if seen.home and there:
		var hand := _on_him("fist", Vector3(0.25, -0.28, -0.8), Vector3(0.28, 1.1, -0.5), [true])
		if is_instance_valid(_gripped) and _gripped.view:
			var chest: Vector3 = _spear_was if _spear_was != Vector3.INF else _gripped.view.global_position + Vector3(0, 1.1, 0)
			Vfx.play("bali_out", chest, {"way": ((_eye() if own or _asked("butt") == Vector3.INF else _asked("butt")) - chest).normalized(), "from": true, "own": own, "me": _is_me(_gripped), "to": hand})
		elif _last.get("by_hand", false) and _spear_was != Vector3.INF:
			Vfx.play("bali_out", _spear_was, {"way": -_spear_way, "from": false, "own": own, "me": false})
		else:
			Vfx.play("bali_home", hand, {"way": _look(), "own": own})
		_gripped = null
	_last["by_hand"] = seen.spear == Spear.GRIP
	if seen.spear in [Spear.PERSON, Spear.WORLD, Spear.CART, Spear.GRIP] and at.is_finite():
		_spear_was = at
		_spear_way = way
	if seen.spear == Spear.HAND:
		_spear_was = Vector3.INF
	if seen.empty and there and at.is_finite() and seen.spear != Spear.HAND:
		_cord(seen, at - way * State.CORD_AT)
		if seen.near:
			_take_it(at, way)


## Where the shaft with its point at `at` comes out from beside his eyes: the air it leaves behind begins there.
func _along(at: Vector3, way: Vector3) -> Vector3:
	var into: Transform3D = p.camera.global_transform.affine_inverse()
	var ahead: float = -(into.basis * way).z
	return at - way * clampf((-(into * at).z - 0.35) / maxf(ahead, 0.2), 0.0, State.LONG)


## Where a throw along his look ends.
func _far_end(now: float) -> Vector3:
	var end := _line(_eye(), _look(), State.THROW_REACH, now)
	var d := _somebody(_eye(), end.at, 0.2)
	return _eye() + _look() * d if d >= 0.0 else end.at


## A long clean stroke with whose it is under it; and it stays in the air a moment after the spear has gone by.
func _in_air(at: Vector3, way: Vector3) -> void:
	var stage: Node3D = Vfx.stage
	if _air == Vector3.INF:
		_air = at
		_last["left"] = at
		return
	var gone := _air.distance_to(at)
	var far: float = stage.far_big(at)
	var long := minf(8.0, gone)
	if own: # the streak of the throw lies before him already, see bali_throw
		return
	if long > 0.6:
		way = (at - _air).normalized() # it left from beside his head: the stroke runs back to there
		stage.cord(at - way * long, at + way * 0.15, Vector2.ONE * 0.62 * far, Ink.BALI, 0.7, Kit.BLADE, 0.0, 0.0, 0.1)
		var low := Vector3(0, -0.34 * far, 0)
		stage.cord(at + low - way * long * 0.85, at + low - way * 0.6, Vector2.ONE * 0.20 * far, side, 0.0, Kit.BLADE, 0.0, 0.0, 0.8)
	var left: Vector3 = _last.get("left", at)
	if left.distance_to(at) > 4.0:
		_last["left"] = at
		var by := Geometry3D.get_closest_point_to_segment(stage.eye(), left - way * 1.6, at + way * 40.0).distance_to(stage.eye()) # who has it coming at them keeps their view
		if by > 1.6:
			stage.strip(left - way * 1.6, at, Vector2(0.16, 0.24) * far, 0.45, Ink.BALI, 0.4, {"style": Kit.GUST})


func _sticks(seen: State.Watch, at: Vector3, way: Vector3) -> void:
	var stage: Node3D = Vfx.stage
	if _last.get("left") is Vector3 and at.distance_to(_last.left) > 1.0 and at.distance_to(_last.left) < 9.0:
		stage.strip(at - way * minf(5.0, at.distance_to(_eye()) * 0.7), at, Vector2.ONE * (0.40 if own else 0.62) * stage.far_big(at), 0.28, Ink.BALI, 0.7, {"style": Kit.BLADE})
	if seen.spear == Spear.PERSON and seen.spear_in:
		var q: Node = seen.spear_in
		Vfx.play("bali_spear_in", at, {"way": way, "feet": stage.floor_at(q.view.global_position, 1.5), "side": side, "own": own, "me": _is_me(q), "seconds": Throw.HOLDS / 60.0})
		return
	var hit := _ray(at - way * 0.6, at + way * 0.4)
	Vfx.play("bali_spear_wall", at, {"way": hit.normal if hit else -way, "came": way, "iron": seen.spear == Spear.CART})


## The cord from his bracer to the binding: thin and olive, it hangs with its weight, lies on the ground where it is long,
## draws tight before it tears the spear loose, and is straight as a rule while the spear flies.
func _cord(seen: State.Watch, to: Vector3) -> void:
	var stage: Node3D = Vfx.stage
	var from := _bracer()
	var long := from.distance_to(to)
	if long < 0.1:
		return
	var tight := 1.0
	var shiver := 0.0
	match seen.spear:
		Spear.AIR:
			tight = 0.80
		Spear.PERSON, Spear.WORLD, Spear.CART:
			tight = 1.0 - clampf(seen.spear_left / TIGHT, 0.0, 1.0)
			tight = maxf(tight * tight, 0.8 * exp(-seen.spear_since * 6.0))
			shiver = 0.02 * tight if seen.spear_left < TIGHT else 0.0
	var sag := minf(SAG + long * 0.05, long * 0.30) * (1.0 - tight)
	if stage.clock > _floor_at or _floor.size() != 3:
		_floor_at = stage.clock + 0.12
		_floor = []
		for i in 3:
			_floor.append(stage.floor_at(from.lerp(to, (i + 1) * 0.25), 6.0).y)
	var bright: bool = seen.near
	var warns := clampf((TIGHT - seen.spear_left) / 0.2, 0.0, 1.0) if seen.spear in [Spear.PERSON, Spear.WORLD, Spear.CART] else 0.0
	var color := Ink.BALI if bright else Ink.BALI_OLIVE.lerp(Ink.BALI, 0.85)
	color = color.lerp(Ink.BALI_LINEN.lerp(Ink.BALI, 0.35), warns)
	var eye: Vector3 = stage.eye()
	var thread := THREAD * (1.0 + 0.6 * warns)
	var wide := (0.022 if bright else 0.018) if own else 0.036
	var across := (to - from).cross(Vector3.UP).normalized()
	var last := from
	for i in range(1, CORD + 1):
		var u := i / float(CORD)
		var at := from.lerp(to, u) - Vector3(0, sag * 4.0 * u * (1.0 - u), 0)
		at += across * (sin(u * 9.0 + stage.clock * 2.0) * 0.05 * (1.0 - tight) * sin(PI * u) + shiver * sin(stage.clock * 90.0 + u * 14.0) * sin(PI * u))
		if i < CORD and _floor.size() == 3:
			at.y = maxf(at.y, _floor[clampi(roundi(u * 4.0) - 1, 0, 2)] + 0.03)
		var slim := Vector2.ONE * wide
		if own: # at his own wrist it is a cord and no ribbon
			slim *= Vector2(lerpf(0.32, 1.0, minf(1.0, (u - 1.0 / CORD) * long / 6.0)), lerpf(0.32, 1.0, minf(1.0, u * long / 6.0)))
		slim = slim.max(Vector2(last.distance_to(eye), at.distance_to(eye)) * thread)
		stage.cord(last, at, slim, color, 0.0, Kit.NEAR, 0.0, 0.0, 0.3)
		last = at


## E would take it back now: two short strokes close on the shaft, towards his hand. His own screen only.
func _take_it(at: Vector3, way: Vector3) -> void:
	var stage: Node3D = Vfx.stage
	var butt := at - way * State.LONG * 0.78
	var eye: Vector3 = stage.eye()
	var across := way.cross(eye - butt).normalized()
	var beat := fmod(stage.clock * 1.6, 1.0)
	var off := 0.20 - 0.10 * minf(1.0, beat * 2.0)
	for i in 2:
		var to := butt + across * off * 0.55 * (1.0 if i else -1.0) - way * 0.30 # two small blades that run back along it to his hand
		var foot := butt + across * off * 1.25 * (1.0 if i else -1.0) + way * 0.16
		var on_way := (to - foot).normalized()
		stage.cord(foot - on_way * 0.02, to + on_way * 0.03, Vector2(0.044, 0.010), INK, 0.0, Kit.NEAR)
		stage.cord(foot.move_toward(eye, 0.02), to.move_toward(eye, 0.02), Vector2(0.028, 0.002), Ink.BALI_LINEN if beat < 0.5 else Ink.BALI.lightened(0.12), 0.0, Kit.NEAR)


## Whoever has it in them takes more from him: a long blade stands over them, point down, and runs empty from its butt as
## the time does. It is read by everybody. In their own eyes the same blade stands at the left edge, over their health.
func _open_to_him(seen: State.Watch) -> void:
	var q: Node = seen.spear_in
	var share := clampf(seen.spear_left / _whole, 0.0, 1.0)
	var stage: Node3D = Vfx.stage
	if q.is_local:
		if q.camera and q.alive:
			var c: Transform3D = q.camera.global_transform
			var size: Vector2 = q.get_viewport().get_visible_rect().size
			var high := tan(deg_to_rad(q.camera.fov) * 0.5) * 0.6
			var tip := c * Vector3(-0.93 * high * size.x / size.y, -0.52 * high, -0.6)
			var butt := c * Vector3(-0.93 * high * size.x / size.y, -0.16 * high, -0.6)
			_sign(butt, tip, 0.030, share)
		return
	if not q.view.is_visible_in_tree():
		return
	var eye: Vector3 = stage.eye()
	var head: Vector3 = q.view.global_position + Vector3(0, q.hero.body_height, 0)
	var metres := eye.distance_to(head)
	var near := clampf(1.0 - 2.5 / maxf(metres, 0.1), 0.5, 1.0) # a little before them, so that no awning hides it
	var big := clampf(metres / 12.0, 0.6, 3.4) # the same on the screen from 12 metres on
	var jab := 0.10 * big * pow(maxf(0.0, sin(stage.clock * 5.2)), 8.0)
	var tip := head + Vector3(0, 0.50 + 0.034 * metres - jab, 0) # over the name and the health
	tip = eye + (tip - eye) * near
	_sign(tip + Vector3(0, 1.75 * big * near, 0), tip, 0.42 * big * near, share)


## A spear's blade from `butt` to `tip`: its outline whole, the green in it as long as there is time left.
func _sign(butt: Vector3, tip: Vector3, wide: float, share: float) -> void:
	var stage: Node3D = Vfx.stage
	var eye: Vector3 = stage.eye()
	var way := (tip - butt).normalized()
	var long := butt.distance_to(tip)
	var belly := tip - way * long * 0.30
	var back := eye.direction_to(tip) * 0.004 * eye.distance_to(tip)
	var rim := wide * 0.17
	var full := Ink.BALI.lightened(0.10)
	# ink outside, a linen edge, and an empty inside, one before the other
	for layer: Array in [[rim * 2.0, INK, 3.0], [rim, Ink.BALI_LINEN, 2.0], [0.0, INK.lerp(Ink.BALI_OLIVE, 0.35), 1.0]]:
		var more: float = layer[0]
		var deep: Vector3 = back * layer[2]
		stage.cord(butt - way * more * 0.5 + deep, belly + deep, Vector2(0.42, 1.0) * wide + Vector2.ONE * more, layer[1], 0.0, Kit.NEAR, 0.0, 0.0, 0.1)
		stage.cord(belly + deep, tip + way * more * 1.3 + deep, Vector2(wide + more, 0.06 * wide + more * 0.3), layer[1], 0.0, Kit.NEAR, 0.0, 0.0, 0.1)
	var top := tip - way * long * share
	if share > 0.30:
		stage.cord(top, belly, Vector2(lerpf(1.0, 0.42, (share - 0.30) / 0.70), 1.0) * wide, full, 0.0, Kit.NEAR, 0.0, 0.0, 0.1)
		stage.cord(belly, tip, Vector2(1.0, 0.06) * wide, full, 0.0, Kit.NEAR, 0.0, 0.0, 0.1)
	elif share > 0.02:
		stage.cord(top, tip, Vector2(share / 0.30, 0.06) * wide, Ink.BALI_LINEN, 0.0, Kit.NEAR, 0.0, 0.0, 0.1)
