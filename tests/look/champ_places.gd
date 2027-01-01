extends Node3D
## The places behind champ select: one spot on every map, photographed as the game draws it. The blur and the
## shade over it are put on by tests/look/champ_places.sh, which runs this and writes ui/champ/<map>.webp.
##   tests/motion/window.sh 60 <log> --audio-driver Dummy res://tests/look/champ_places.tscn -- --map=ring --out=<file.png>
##   [--eye=x,y,z --at=x,y,z --fov=50] to try another spot
const Terrain := preload("res://map/terrain_map.gd")
## map -> [eye, at, fov]
const SPOTS := {
	"hill": [Vector3(-7.2, 2.6, 6.4), Vector3(0.0, 2.6, 0.0), 58.0],
	"ring": [Vector3(-3.6, 2.6, -8.4), Vector3(0.0, 2.6, 0.0), 58.0],
	"valla": [Vector3(-7.4, 2.6, 6.6), Vector3(0.0, 2.8, 0.0), 58.0],
	"city": [Vector3(-1.6, 2.4, 9.0), Vector3(0.0, 2.4, 0.0), 58.0],
}

var _wait := 30
var _args := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		_args[kv[0]] = kv[1]
	var key: String = _args.get("map", "hill")
	MapData.use(key)
	var map: Node3D
	if key == "city":
		map = load("res://map/map.tscn").instantiate()
	else:
		map = Terrain.new()
		map.terrain = MapData.ground(key)
	add_child(map)
	map.doors_open = true
	var spot: Array = SPOTS[key]
	var camera := Camera3D.new()
	camera.fov = float(_args.get("fov", spot[2]))
	camera.far = 1200
	add_child(camera)
	camera.look_at_from_position(_point("eye", spot[0]), _point("at", spot[1]))
	camera.current = true
	get_viewport().msaa_3d = Viewport.MSAA_4X


func _point(name: String, usual: Vector3) -> Vector3:
	if not _args.has(name):
		return usual
	var n: PackedFloat64Array = (_args[name] as String).split_floats(",")
	return Vector3(n[0], n[1], n[2])


func _process(_delta: float) -> void:
	_wait -= 1
	if _wait == 0:
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		image.save_png(_args.out)
		print("written ", _args.out)
		get_tree().quit()
