extends Node
## Takes a terrain map from straight above, for the vote and the Map list: map/<key>/map.jpg, just what its plan calls the box. <key> comes after the file, else the hill.
##   tests/motion/window.sh 60 <log> res://tests/hill/top.tscn -- <file.jpg> [key]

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
	var key: String = OS.get_cmdline_user_args()[1] if OS.get_cmdline_user_args().size() > 1 else "hill"
	MapData.use(key)
	var map: Node3D = TerrainMap.new()
	map.terrain = MapData.ground(key)
	map.doors_open = true
	view.add_child(map)
	Look.set_air("fog_shape", Vector4(22.0, 0.0, 190.0, 0.0)) # no haze from up there
	Look.set_air("mist_shape", Vector4(0.0, 0.0, 14.0, 0.0))
	for node: Node in map.get_children():
		if node.get_script() == preload("res://map/blimps.gd"):
			(node as Node3D).hide() # they would lie over half of it
	for node: Node in map.find_children("*", "DirectionalLight3D", true, false):
		(node as DirectionalLight3D).directional_shadow_max_distance = 220.0
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = map.terrain.box.size.y # high; as wide as the picture makes it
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
