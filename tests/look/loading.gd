extends Node
## Pictures of the loading screen, one for every place: --out=<folder> [--wide=2560x1080]

const Loading := preload("res://ui/loading.gd")
const Places := preload("res://ui/places.gd")


class Game extends Node:
	var loading_here := false
	var state := {}


func _ready() -> void:
	var opts := {}
	for a in OS.get_cmdline_user_args():
		opts[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var size := Vector2i(1920, 1080)
	if opts.has("--wide"):
		size = Vector2i(int(opts["--wide"].get_slice("x", 0)), int(opts["--wide"].get_slice("x", 1)))
	var glass := SubViewport.new()
	glass.size = size
	glass.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(glass)
	var game := Game.new()
	add_child(game)
	for i in Places.ALL.size():
		var screen := Loading.new()
		screen.game = game
		glass.add_child(screen)
		screen.size = size
		Places._left = [Places.ALL[i]]
		MapData.key = ["hill", "city"][i % 2]
		screen.begin()
		screen._shown = 0.2 + 0.07 * i
		screen._cancel.release_focus.call_deferred()
		for f in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		glass.get_texture().get_image().save_png("%s/%s.png" % [opts["--out"], Places.ALL[i].key])
		screen.queue_free()
	print("written")
	get_tree().quit()
