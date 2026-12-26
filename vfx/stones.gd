extends MultiMeshInstance3D
## A heap of real stones (desiri_look/rock.gd) drawn in one call, each put where you like every frame.

const Rock := preload("res://desiri_look/rock.gd")
const Desiri := preload("res://desiri_look/look.gd")

static var _shapes: Array[Mesh] = []
static var _paints := {}

var sizes := PackedFloat32Array()
var turns: Array[Basis] = []


## Made once: finding the hull of a stone takes a while.
static func shape(i: int) -> Mesh:
	if _shapes.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		for k in 3:
			_shapes.append(Rock._stone(rng, 0.5))
	return _shapes[i % 3]


static func paint(i := 0) -> ShaderMaterial:
	if not _paints.has(i):
		_paints[i] = Desiri.other(Rock.STONE[i % 3], Color.BLACK)
		_paints[i].next_pass = null
	return _paints[i]


func _init(n: int, small: float, large: float, seed_ := 1) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = shape(seed_)
	multimesh.instance_count = n
	material_override = paint(seed_ % 3)
	for i in n:
		sizes.append(rng.randf_range(small, large))
		turns.append(Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU) * Basis.from_scale(Vector3(1.0, rng.randf_range(0.6, 1.0), rng.randf_range(0.7, 1.2))))
		put(i, Vector3.ZERO, 0.0)


func put(i: int, at: Vector3, share := 1.0, turned := Basis.IDENTITY) -> void:
	multimesh.set_instance_transform(i, Transform3D((turned * turns[i]).scaled(Vector3.ONE * maxf(0.001, sizes[i] * share)), at))
