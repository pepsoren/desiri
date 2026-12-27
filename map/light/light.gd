extends Resource
## The light that goes round a map, for a grid of points: made by tools/light/bake.gd, read by the shaders (see round_light in common.gdshaderinc).

@export var from := Vector3.ZERO ## the corner of the grid
@export var size := Vector3.ONE ## metres
@export var points := Vector3i.ONE
@export var much := PackedByteArray() ## colour as its square root, and how much sun gets there
@export var way := PackedByteArray() ## where most of it comes from


func texture(bytes: PackedByteArray) -> ImageTexture3D:
	var slices: Array[Image] = []
	var one := points.x * points.y * 4
	for z in points.z:
		slices.append(Image.create_from_data(points.x, points.y, false, Image.FORMAT_RGBA8, bytes.slice(z * one, (z + 1) * one)))
	var t := ImageTexture3D.new()
	t.create(Image.FORMAT_RGBA8, points.x, points.y, points.z, false, slices)
	return t
