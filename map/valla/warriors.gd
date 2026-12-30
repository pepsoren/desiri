extends Node3D
## The warriors of Demba, high on the rocks of Valla, each on his own spear, and one who sits by a tree: an easter egg.
## Nobody can get to them and they matter to nothing. Only where he marked them, on one side of the map.
## On two feet the lower foot pushes and the upper one, hooked behind the shaft, pulls. Models: work/models/build/demba.py.
const Look := preload("res://desiri_look/look.gd")
const MEN := {
	"one": preload("res://map/valla/look/warrior_one.glb"), "two": preload("res://map/valla/look/warrior_two.glb"),
	"three": preload("res://map/valla/look/warrior_three.glb"), "sit": preload("res://map/valla/look/warrior_sit.glb"),
}
## Who, where his spear stands (the sitting one: the rim under his knees), which way he looks, how big. The far rock is
## scenery, further off than it looks, so the three on it are bigger.
const PLACES := [
	["one", Vector3(0.27, 19.5, 24.95), 8.0, 1.0],
	["two", Vector3(8.40, 14.6, 19.95), -12.0, 1.0],
	["three", Vector3(-45.6, 50.53, -56.35), 194.0, 1.5],
	["one", Vector3(-42.5, 50.53, -56.4), 200.0, 1.5],
	["two", Vector3(-39.8, 50.53, -58.6), 208.0, 1.5],
	["sit", Vector3(16.975, 14.6, -33.6), 225.0, 1.0],
]
const SWAY := 0.55 # degrees, about the ground: they stand all but still
const SWAY_TIME := 6.7
const BREATH := 0.006
const BREATH_TIME := 6.0

var _men: Array[Node3D] = []
var _turns: Array[Basis] = []
var _clock := 0.0


func _ready() -> void:
	name = "Warriors"
	var cloth := Look.make("surface", {"base": Color.WHITE, "paint": 1.6, "joints": 0.0, "shade": Look.BODY_SHADE,
		"shade_energy": Look.BODY_SHADE_ENERGY, "patch_scale": 0.3, "patch_amount": 0.08, "blot": 0.05, "edge_jitter": 0.04, "fog_scale": 0.55})
	for place: Array in PLACES:
		var man: Node3D = MEN[place[0]].instantiate()
		man.position = place[1]
		man.basis = Basis(Vector3.UP, deg_to_rad(place[2])).scaled(Vector3.ONE * float(place[3]))
		for mi: MeshInstance3D in man.find_children("*", "MeshInstance3D", true, false):
			mi.set_surface_override_material(0, cloth)
			mi.lod_bias = 2.0
		add_child(man)
		_men.append(man)
		_turns.append(man.basis)


func _process(dt: float) -> void:
	_clock += dt
	for i in _men.size():
		var t := _clock + i * 2.3
		if PLACES[i][0] == "sit":
			_men[i].basis = _turns[i].scaled_local(Vector3(1, 1.0 + BREATH * sin(t * TAU / BREATH_TIME), 1))
			continue
		var side := sin(t * TAU / SWAY_TIME) * (0.7 + 0.3 * sin(t * 0.37))
		var ahead := 0.5 * sin(t * TAU / (SWAY_TIME * 0.73) + 1.0)
		_men[i].basis = _turns[i] * Basis.from_euler(Vector3(deg_to_rad(SWAY * ahead), 0, deg_to_rad(SWAY * side)))
