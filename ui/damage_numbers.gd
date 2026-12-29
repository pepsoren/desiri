extends Control
## What your hits took, rising from whoever you hit, and in green what your healing gave a friend. Those close
## together add up into one number.

const Look := preload("res://ui/look.gd")

const Mending := preload("res://ui/mending.gd")

const SECONDS := 0.9
const TOGETHER := 0.35 # seconds within which more of the same goes into the same number

var camera: Camera3D
var _numbers: Array = [] # {who, at, amount, age, since, side, heal}
var _side := 1.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func add(victim: Node, amount: int, heal := false) -> void:
	var at: Vector3 = victim.view.global_position + Vector3(0, victim.hero.body_height + 0.15, 0)
	for n: Dictionary in _numbers:
		if n.who == victim.id and n.heal == heal and n.since < TOGETHER:
			n.amount += amount
			n.since = 0.0
			n.age = minf(n.age, 0.12)
			n.at = at
			return
	_side = -_side
	_numbers.append({"who": victim.id, "at": at, "amount": amount, "age": 0.0, "since": 0.0, "side": _side, "heal": heal})


func clear() -> void:
	_numbers.clear()
	queue_redraw()


func _process(dt: float) -> void:
	if _numbers.is_empty():
		return
	for n: Dictionary in _numbers:
		n.age += dt
		n.since += dt
	_numbers = _numbers.filter(func(n: Dictionary) -> bool: return n.age < SECONDS)
	queue_redraw()


func _draw() -> void:
	if not camera or not camera.is_inside_tree():
		return
	for n: Dictionary in _numbers:
		if camera.is_position_behind(n.at):
			continue
		var up: float = 1.0 - pow(1.0 - minf(n.age / SECONDS, 1.0), 2.0)
		var at := camera.unproject_position(n.at) + Vector2(n.side * (22.0 + 16.0 * up), -40.0 * up - (30.0 if n.heal else 0.0)) # clear of their health, which the healer is watching
		var alpha := clampf((SECONDS - n.age) / 0.25, 0.0, 1.0)
		var grow := 1.0 + 0.35 * clampf(1.0 - n.since / 0.1, 0.0, 1.0)
		var words := ("+%d" if n.heal else "%d") % n.amount
		Look.num(self, at, words, roundi((30 if n.amount < 60 else 38) * grow), Color(Mending.HEAL if n.heal else Look.BONE, alpha), 0)
