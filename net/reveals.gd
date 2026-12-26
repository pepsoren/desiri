extends RefCounted
## Seen through walls. The server says who may see whom, or which spot, and for how long:
## show(crew, target_slot, kind, ticks), again for as long as it lasts. Only that crew is sent it, and
## whoever is seen is told that they are. Nothing else is ever sent: positions of people come in the
## snapshots as always, so an OUTLINE names a slot only; a RIPPLE is a spot and names nobody.

const Wire := preload("res://net/wire.gd")

const OUTLINE := 0 # a person, outlined (a lamp's light, Every light)
const RIPPLE := 1 # a spot where somebody moved (Listen)
const HEARD := 3 # nobody is shown anything: it only tells somebody that they are listened for
const SEEN := 2 # on the wire only: tells the person that they are seen, and by what kind
const EVERY := 3 # ticks between packets
const ENTRY := 4 # bytes; a ripple has 6 more for the spot

var _session: Node
# server: [crew, kind, slot] -> {until, spot, sent}
var _shown := {}
var _told := {} # server: [slot, kind] -> until, see tell()
var _told_news := false
var _count := 0 # names ripples without saying whose they are
# this machine: [kind, slot] -> {until, spot}, kind SEEN with the kind that sees us as slot
var _here := {}


func _init(session: Node) -> void:
	_session = session


func clear() -> void:
	_shown.clear()
	_told.clear()
	_here.clear()


func _now() -> int:
	return _session.server.now() if _session.server else NetworkTime.tick


# ---- server

## `crew` may see the player in `target_slot` for `ticks` more ticks. With RIPPLE they are sent the spot
## where that player stands now, not who it is.
func show(crew: int, target_slot: int, kind: int, ticks: int) -> void:
	var p: Node = _session.by_slot(target_slot)
	if not p or p.crew == crew:
		return
	var key := [crew, kind, target_slot]
	var now := _now()
	if not _shown.has(key) or _shown[key].until <= now:
		_shown[key] = {"until": now, "spot": Vector3.ZERO, "news": true}
	var e: Dictionary = _shown[key]
	e.until = maxi(e.until, now + mini(ticks, 255))
	if kind == RIPPLE:
		e.spot = p.global_position
		e.news = true
		_count = (_count + 1) % 256
		e.count = _count


## Tells one player that they are being seen or listened for, by whom is not said.
func tell(target_slot: int, kind: int, ticks: int) -> void:
	_told[[target_slot, kind]] = _now() + mini(ticks, 255)
	_told_news = true


## The ripples `crew` can see now, for its bots: [[spot]].
func said(crew: int, now: int) -> Array:
	var out := []
	for key: Array in _shown:
		if key[0] == crew and key[1] == RIPPLE and _shown[key].until > now:
			out.append([_shown[key].spot])
	return out


## Whether `crew` may see that player at this moment. For rules and bots on the server.
func shows(crew: int, target_slot: int, kind := OUTLINE) -> bool:
	var e: Variant = _shown.get([crew, kind, target_slot])
	return e != null and e.until > _now()


## Sends each machine what its crew may know. Called once a tick.
func send() -> void:
	var now := _now()
	var news := _told_news
	_told_news = false
	for key: Array in _told.keys():
		if _told[key] <= now:
			_told.erase(key)
	for key: Array in _shown.keys():
		var e: Dictionary = _shown[key]
		if e.until <= now:
			_shown.erase(key)
		elif e.news:
			e.news = false
			news = true
	if _shown.is_empty() and _told.is_empty() or not news and now % EVERY != 0:
		return
	for p: Node in _session.players.values():
		if p.id < 1 or p.id > 1 and not _session.multiplayer.get_peers().has(p.id):
			continue
		var b := packet(p.crew, p.slot, now)
		if b[0] == 0:
			continue
		if p.id > 1:
			_session.seen.rpc_id(p.id, b)
		else:
			read(b)


## The bytes for one player: the count, then what their crew sees, then what sees them.
func packet(crew: int, slot: int, now: int) -> PackedByteArray:
	var b := PackedByteArray([0])
	var seen := {} # kind -> ticks
	for key: Array in _told:
		if key[0] == slot:
			seen[key[1]] = clampi(_told[key] - now, 0, 255)
	for key: Array in _shown:
		var e: Dictionary = _shown[key]
		var left: int = mini(255, e.until - now)
		if key[2] == slot and key[1] == OUTLINE:
			seen[key[1]] = maxi(seen.get(key[1], 0), left)
		if key[0] != crew or b[0] == 254:
			continue
		var o := b.size()
		b[0] += 1
		b.resize(o + ENTRY + (6 if key[1] == RIPPLE else 0))
		b[o] = key[1]
		b[o + 1] = key[2] if key[1] == OUTLINE else 255
		b[o + 2] = left
		b[o + 3] = 0
		if key[1] == RIPPLE:
			b[o + 3] = e.count # only tells ripples apart
			for i in 3:
				b.encode_s16(o + 4 + i * 2, clampi(roundi(e.spot[i] / Wire.POS_STEP), -32768, 32767))
	for kind: int in seen:
		b[0] += 1
		b.append_array(PackedByteArray([SEEN, kind, seen[kind], 0]))
	return b


# ---- every machine

func read(b: PackedByteArray) -> void:
	if b.is_empty():
		return
	var now := _now()
	var o := 1
	for i in b[0]:
		if o + ENTRY > b.size():
			return
		var kind := b[o]
		var who := b[o + 1]
		var until := now + b[o + 2]
		var spot := Vector3.ZERO
		if kind == RIPPLE:
			if o + ENTRY + 6 > b.size():
				return
			who = b[o + 3]
			spot = Vector3(b.decode_s16(o + 4), b.decode_s16(o + 6), b.decode_s16(o + 8)) * Wire.POS_STEP
			o += 6
		o += ENTRY
		if kind == SEEN:
			who = b[o - ENTRY + 1]
		if not _live([kind, who]) and _session.has_signal("told"): # news on this screen
			if kind == RIPPLE:
				_session.told.emit("reveal", [RIPPLE, -1, spot, until - now])
			elif kind == SEEN and who == HEARD:
				_session.told.emit("seen", [HEARD, until - now])
		var from: int = _here[[kind, who]].from if _live([kind, who]) else now
		_here[[kind, who]] = {"until": until, "spot": spot, "from": from}


func _live(key: Array) -> bool:
	return _here.has(key) and _here[key].until > _now()


## On this machine: is that player outlined for us?
func outlined(slot: int) -> bool:
	return _live([OUTLINE, slot])


## The ripples showing here: [{at, from: tick, until: tick}].
func showing() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for key: Array in _here:
		if key[0] == RIPPLE and _live(key):
			out.append({at = _here[key].spot, from = _here[key].from, until = _here[key].until})
	return out


## Whether somebody is listening for whoever sits here.
func heard() -> bool:
	return seen_me(HEARD)


## Whether someone sees this machine's own player by that kind.
func seen_me(kind := OUTLINE) -> bool:
	return _live([SEEN, kind])
