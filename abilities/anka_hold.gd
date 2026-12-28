extends RefCounted
## Anka's charge as the two who are in it see it. Everyone else is drawn a moment in the past: at 200 ms she would run
## four metres ahead of the one she carries on her own screen, and they four metres ahead of her on theirs. So on these
## two screens the other one is drawn where they are together, and stays there until the past has caught up.
## Only a picture: nothing is decided or sent here.

const State := preload("res://abilities/anka_state.gd")
const Kit := preload("res://abilities/kit.gd")
const Phase := preload("res://abilities/ability.gd").Phase

const INTO := 0.12 # seconds to come together
const UNSAID := 0.12 # seconds beyond the round trip after which the server has not taken who she thought she had
const LONGEST := 0.6 # seconds one may stand there waiting for the past
const BACK := 14.0 # as fast as Player._smooth


class Pair:
	var on := false
	var said := false # the server knows of it
	var since := 0.0
	var let_go := 0.0
	var at := Vector3.INF # where they were drawn last
	var way := Vector3.ZERO
	var off := Vector3.ZERO # after it: what is left between the picture and the past
	var drawn := 0.0
	var life := -1


static var _pairs := {} # id of the one drawn -> Pair
static var _met := false # this charge has met somebody on her own screen


## Where to draw `q`, whom the server had at `was`, on the screen of `me`. `by` is the charge itself.
static func place(by: RefCounted, me: Node, q: Node, was: Vector3) -> Vector3:
	var now := Time.get_ticks_usec() * 0.000001
	var pair: Pair = _pairs.get(q.id)
	var together := Vector3.INF
	var way := Vector3.ZERO
	if me.alive and q.track.alive and q.crew != me.crew:
		if me.hero.carrier:
			way = State.way_of(me.kit)
			if _carries(by, me, q, was, way, pair, now):
				together = me.view.global_position + way * by.GAP
		if q.hero.carrier and together == Vector3.INF and me.pulled() and q.track.act & Kit.ACT_WHAT == (Kit.ONE + 1 | Phase.ACTIVE << 3) \
				and State.ranked(q, q.track.shown & State.LOW) == me:
			way = Basis(Vector3.UP, q.track.yaw) * Vector3.FORWARD
			together = me.view.global_position - way * by.GAP
	if together == Vector3.INF and not pair:
		return was
	if not pair or pair.life != q.track.life:
		if together == Vector3.INF:
			_pairs.erase(q.id)
			return was
		pair = Pair.new()
		pair.life = q.track.life
		_pairs[q.id] = pair
	var dt := clampf(now - pair.drawn, 0.0, 0.1)
	pair.drawn = now
	if together != Vector3.INF:
		if not pair.on:
			pair.on = true
			pair.since = now
			pair.said = false
		pair.way = way
		pair.at = was.lerp(together, smoothstep(0.0, 1.0, (now - pair.since) / INTO))
		pair.let_go = now
		return pair.at
	if pair.on:
		if now - pair.let_go < LONGEST and (was - pair.at).dot(pair.way) < 0.0 and (was - pair.at).length() < 7.0:
			return pair.at # they are still on their way here
		pair.on = false
		pair.off = pair.at - was
	pair.off *= exp(-BACK * dt)
	if pair.off.length() < 0.01 or pair.off.length() > 5.0:
		_pairs.erase(q.id)
		return was
	return was + pair.off


## Seconds there and back, 0 for whoever sits at the server.
static func _round_trip() -> float:
	return NetworkTimeSynchronizer.rtt if Session.client else 0.0


## Her own screen: from the moment she touches them there, unless the server says otherwise.
static func _carries(by: RefCounted, me: Node, q: Node, was: Vector3, way: Vector3, pair: Pair, now: float) -> bool:
	if me.kit.phase[Kit.ONE] != Phase.ACTIVE:
		_met = false
		return false
	var said: int = me.kit.memory[State.CARRIED]
	if pair and pair.on and pair.let_go > 0.0 and pair.life == q.track.life:
		if said == q.slot + 1:
			pair.said = true
			return true
		return said == 0 and not pair.said and now - pair.since < _round_trip() + UNSAID and now - pair.let_go < 0.1
	if said:
		return said == q.slot + 1
	if _met or q.protected or not q.view.visible or not by.touches(me, q, me.view.global_position, was, way):
		return false
	_met = true
	return true
