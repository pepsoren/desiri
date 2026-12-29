extends Control
## Healing somebody else gives you: to the right of the middle the small round face of whoever it is, and what you got
## rising from it in green. Nothing round the screen: an outline was tried and did not look right (29 December 2026,
## after how Paladins does it). The other side of it, the numbers over the one you heal, is in ui/damage_numbers.gd.
## Told by net/server_side.gd as "healed": see abilities/healing.gd.

const Look := preload("res://ui/look.gd")
const Faces := preload("res://ui/faces.gd")

const HEAL := Color("7dffa6") ## Healing's green, everywhere.
const HOLDS := 0.75 # seconds the face stays after the last word of it: a little more than from one to the next
const RISES := 1.1 # seconds a number takes on its way up
const PLACE := Vector2(560, -70) # from the middle, in pixels of 1080p
const FACE := 62.0 # across
const EVERY := 104.0 # from one face down to the next

var numbers := true ## Whether the player wants numbers at all.
var big := 1.0 ## HUD size.
var _from: Array = [] # {id, hero, left, shown}, whoever began first stands on top
var _up: Array = [] # {id, amount, age, side}
var _side := 1.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


## `amount` 0: it has only begun.
func add(id: int, hero: Dictionary, amount: int) -> void:
	var from: Array = _from.filter(func(f: Dictionary) -> bool: return f.id == id)
	if from:
		from[0].left = HOLDS
		from[0].hero = hero
	else:
		_from.append({"id": id, "hero": hero, "left": HOLDS, "shown": 0.0})
	if amount > 0:
		_side = -_side
		_up.append({"id": id, "amount": amount, "age": 0.0, "side": _side})


func clear() -> void:
	_from.clear()
	_up.clear()
	queue_redraw()


func _process(dt: float) -> void:
	if _from.is_empty():
		return
	for f: Dictionary in _from:
		f.left -= dt
		f.shown = move_toward(f.shown, 1.0 if f.left > 0.0 else 0.0, dt * (7.0 if f.left > 0.0 else 3.0))
	for n: Dictionary in _up:
		n.age += dt
	_up = _up.filter(func(n: Dictionary) -> bool: return n.age < RISES)
	_from = _from.filter(func(f: Dictionary) -> bool: return f.left > 0.0 or f.shown > 0.0 or _up.any(func(n: Dictionary) -> bool: return n.id == f.id))
	queue_redraw()


func _draw() -> void:
	draw_set_transform(size / 2.0, 0.0, Vector2(big, big))
	for i in _from.size():
		var f: Dictionary = _from[i]
		var at := PLACE + Vector2(0, i * EVERY)
		var k := smoothstep(0.0, 1.0, f.shown)
		var r := FACE / 2.0 * (0.8 + 0.2 * k)
		draw_circle(at, r + 3.5, Color(Look.TEAL, 0.9 * k), true, -1.0, true)
		Faces.round_one(self, f.hero, at, r, Color(1, 1, 1, k))
		draw_arc(at, r + 1.5, 0, TAU, 48, Color(HEAL, k), 3.5, true)
		if not numbers:
			continue
		for n: Dictionary in _up:
			if n.id != f.id:
				continue
			var up := 1.0 - pow(1.0 - n.age / RISES, 2.0)
			var alpha := clampf((RISES - n.age) / 0.35, 0.0, 1.0) * clampf(n.age / 0.06, 0.0, 1.0)
			Look.num(self, at + Vector2(-FACE / 2.0 - 40.0 + n.side * 10.0, 6.0 - 64.0 * up), "+%d" % n.amount, 36, Color(HEAL, alpha), 0)
