extends RefCounted
## Who matters to your ears just now. Ten people make far more noise than anyone can follow, so whoever is a
## danger to you comes forward, one or two others stay plain, and the rest and your own crew step back.
## Danger is being aimed at and shot at, a big ability winding up near you, and only then being close.

const Player := preload("res://player/player.gd")
const Kit := preload("res://abilities/kit.gd")

enum {FIRST, NEXT, REST, MATE}

const EVERY := 0.1 # seconds between looks
const FADES := 3.0 # seconds until half of what they did to you is forgotten
const LEAST := 14.0 # nobody comes forward for less
const REACH := 45.0 # metres: from there on being near counts nothing
const KEEPS := 8.0 # who is first stays so until somebody beats them by this much

var _did := {} # slot -> what they have done to you lately
var _rank := {} # slot -> FIRST ...
var _first := -1
var _clock := 0.0


## That player's shot came by, or hit you.
func shot_at(slot: int, hit := false) -> void:
	_did[slot] = minf(_did.get(slot, 0.0) + (30.0 if hit else 14.0), 70.0)


## Who it was that hurt you, most likely: whoever shot at you last, or whoever stands before you. Null if nobody comes to mind.
func culprit(me: Player) -> Player:
	var best: Player
	var most := 12.0
	for p: Player in Session.players.values():
		if p.crew != me.crew and p.alive:
			var s: float = _did.get(p.slot, 0.0) + maxf(0.0, 30.0 - 4.0 * p.view.global_position.distance_to(me.global_position))
			if s > most:
				most = s
				best = p
	return best


func rank(slot: int) -> int:
	return _rank.get(slot, REST)


func forget() -> void:
	_did.clear()
	_rank.clear()
	_first = -1


func step(dt: float) -> void:
	_clock += dt
	if _clock < EVERY:
		return
	var fade := pow(0.5, _clock / FADES)
	_clock = 0.0
	for slot: int in _did:
		_did[slot] *= fade
	_rank.clear()
	var me: Player = Session.local
	if not me:
		return
	var scores := []
	for p: Player in Session.players.values():
		if p == me:
			continue
		if p.crew == me.crew:
			_rank[p.slot] = MATE
			continue
		var s := _score(p, me) if p.alive else 0.0
		if p.slot == _first:
			s += KEEPS
		_rank[p.slot] = REST
		if s >= LEAST:
			scores.append([s, p.slot])
	scores.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	_first = scores[0][1] if scores else -1
	for i in mini(3, scores.size()):
		_rank[scores[i][1]] = FIRST if i == 0 else NEXT


func _score(p: Player, me: Player) -> float:
	var to: Vector3 = me.center() - (p.view.global_position + Vector3(0, p.hero.eye, 0))
	var metres := maxf(to.length(), 0.5)
	var s: float = _did.get(p.slot, 0.0) + 30.0 * clampf(1.0 - metres / REACH, 0.0, 1.0)
	var off := rad_to_deg((Basis.from_euler(Vector3(p.track.pitch, p.track.yaw, 0)) * Vector3.FORWARD).angle_to(to / metres))
	if metres < REACH:
		s += 25.0 * clampf(1.0 - off / 25.0, 0.0, 1.0)
	var doing: int = (p.track.act & Kit.ACT_SLOT) - 1
	if doing > Kit.WEAPON and metres < 25.0:
		s += 15.0
	return s
