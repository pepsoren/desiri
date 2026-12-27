extends Node
## Takes the hill from straight above, for the vote and the Map list (map/hill/map.jpg: x -90..90, z -56..56).
##   tests/motion/window.sh 60 <log> res://tests/hill/top.tscn -- <file.jpg>

const Look := preload("res://desiri_look/look.gd")
const TerrainMap := preload("res://map/terrain_map.gd")
const SIZE := Vector2i(1440, 896)


func _ready() -> void:
	_run()


func _run() -> void:
	var view := SubViewport.new()
	view.size = SIZE
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	MapData.use("hill")
	var map: Node3D = TerrainMap.new()
	map.terrain = MapData.ground("hill")
	map.doors_open = true
	view.add_child(map)
	Look.set_air("fog_shape", Vector4(22.0, 0.0, 190.0, 0.0)) # no haze from up there
	Look.set_air("mist_shape", Vector4(0.0, 0.0, 14.0, 0.0))
	for node: Node in map.find_children("*", "DirectionalLight3D", true, false):
		(node as DirectionalLight3D).directional_shadow_max_distance = 220.0
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 112.0 # high; as wide as the picture makes it: 180
	camera.far = 200.0
	view.add_child(camera)
	camera.position = Vector3(0, 80, 0)
	camera.rotation_degrees = Vector3(-90, 0, 0)
	camera.current = true
	for i in 40:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_jpg(OS.get_cmdline_user_args()[0], 0.9)
	print("saved")
	get_tree().quit()
