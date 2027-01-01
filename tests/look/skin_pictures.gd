extends Node
## The little pictures of champ select, out of the real models: ui/champ/<hero>-<outfit|weapon>-<skin|own>.webp.
## One for every hero's own look and one for every skin of main/skins.gd. Run it again when a model or a skin
## is new; it needs a window:
##   tests/motion/window.sh 200 <log> --audio-driver Dummy res://tests/look/skin_pictures.tscn [-- --heroes=ines,anka]

const FigureStage := preload("res://ui/figure_stage.gd")
const Skins := preload("res://main/skins.gd")
const Heroes := preload("res://main/heroes_link.gd")
const Figure := preload("res://desiri_look/figure.gd")
const Desiri := preload("res://desiri_look/look.gd")

const OUT := "res://ui/champ/"
const TILE := Vector2i(184, 212) # twice what it is shown at
const SHOT := Vector2i(800, 960)
## What is in their hands, for those it can be shown by itself; the others show a sign instead (ui/champ_select.gd).
const THINGS := {"anka": "hammer", "azza": "staff", "bali": "spear", "ines": "gun", "lejen": "gun",
	"merjensy": "lamp", "reva": "blade", "sella": "pod", "sunday": "bell"}
## How a long one lies in the tile: how wide or high it is drawn, where its middle or its top is, how far turned.
const LAID := {
	"ines": {wide = 420.0, middle = Vector2(160, 42), turn = -45.0},
	"lejen": {wide = 300.0, middle = Vector2(107, 110), turn = -18.0},
	"anka": {high = 540.0, top = 12.0},
	"azza": {high = 600.0, top = 12.0},
	"bali": {high = 660.0, top = 12.0, turn = 8.0},
}

var _stage: SubViewport
var _camera: Camera3D
var _flat := SubViewport.new() # where a thing is laid into its tile
var _on := Sprite2D.new()


func _ready() -> void:
	var only := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--heroes="):
			only = a.trim_prefix("--heroes=").split(",", false)
	AudioServer.set_bus_mute(0, true)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_stage = FigureStage.stage(SHOT, 26.0, Vector3(0, 1.12, 5.6), Viewport.MSAA_4X)
	_stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_stage)
	_camera = _stage.get_meta("camera")
	_flat.size = TILE
	_flat.transparent_bg = true
	_flat.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_on.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_flat.add_child(_on)
	add_child(_flat)
	for hero: Dictionary in Heroes.list():
		var key: String = hero.key
		if only and not key in only:
			continue
		for skin: Array in [[""]] + Skins.of(key, Skins.OUTFIT):
			await _outfit(key, skin[0])
		if THINGS.has(key):
			for skin: Array in [[""]] + Skins.of(key, Skins.WEAPON):
					await _weapon(key, skin[0])
	get_tree().quit()


## Head to hips, as they stand.
func _outfit(key: String, skin: String) -> void:
	_camera.position = FigureStage.STAGE + Vector3(0, 1.12, 5.6)
	_camera.rotation = Vector3.ZERO
	var one := FigureStage.figure(key, {Skins.OUTFIT: skin, Skins.WEAPON: ""}, Desiri.FRIEND, _stage)
	if one.is_empty():
		return
	one[0].view.rotation.y = PI + 0.38
	for i in 50:
		one[1].show_act(-1, 0, 0.0, 1.0 / 60.0)
		await get_tree().process_frame
	var image := await _shot(_stage)
	var used := image.get_used_rect()
	var s := TILE.y * 0.92 / (used.size.y * 0.5)
	image.resize(roundi(SHOT.x * s), roundi(SHOT.y * s), Image.INTERPOLATE_LANCZOS)
	var tile := Image.create_empty(TILE.x, TILE.y, false, image.get_format())
	var at := Vector2i(roundi(TILE.x / 2.0 - SHOT.x / 2.0 * s), roundi(TILE.y * 0.08 - used.position.y * s))
	tile.blit_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), at)
	_keep(tile, key, Skins.OUTFIT, skin)
	one[0].queue_free()
	await get_tree().process_frame


## The thing from its side.
func _weapon(key: String, skin: String) -> void:
	var file := "res://art/%s_%s%s.glb" % [key, skin + "_" if skin else "", THINGS[key]]
	if not ResourceLoader.exists(file):
		return
	var node: Node3D = Figure.thing(key, file, Desiri.FRIEND)
	node.position = FigureStage.STAGE
	_stage.add_child(node)
	var box := AABB()
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var its: AABB = mi.global_transform * mi.get_aabb()
		box = its if not box.has_volume() else box.merge(its)
	var long := maxf(box.size.z, maxf(box.size.x, box.size.y))
	var mid := box.get_center()
	_camera.position = mid + Vector3(1, 0.12, 0.0).normalized() * long * 2.9
	_camera.look_at(mid)
	var image := await _shot(_stage)
	node.queue_free()
	image = image.get_region(image.get_used_rect())
	image.generate_mipmaps()
	var size := Vector2(image.get_size())
	var laid: Dictionary = LAID.get(key, {})
	var scale := minf(152.0 / size.x, 180.0 / size.y)
	var at := Vector2(TILE) / 2.0
	if laid.has("wide"):
		scale = laid.wide / size.x
		at = laid.middle
	elif laid.has("high"):
		scale = laid.high / size.y
		at = Vector2(TILE.x / 2.0, laid.top + laid.high / 2.0)
	_on.texture = ImageTexture.create_from_image(image)
	_on.position = at
	_on.scale = Vector2(scale, scale)
	_on.rotation = deg_to_rad(laid.get("turn", 0.0))
	_keep(await _shot(_flat), key, Skins.WEAPON, skin)


func _shot(of: SubViewport) -> Image:
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	return of.get_texture().get_image()


func _keep(image: Image, key: String, part: String, skin: String) -> void:
	var path := OUT + "%s-%s-%s.webp" % [key, part, skin if skin else "own"]
	image.save_webp(ProjectSettings.globalize_path(path), true, 0.9)
	print("written ", path)
