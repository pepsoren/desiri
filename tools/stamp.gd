extends SceneTree
## Writes version.cfg for a build: godot --headless --path . --script res://tools/stamp.gd -- 0.1.243

const Version := preload("res://net/version.gd")


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var file := ConfigFile.new()
	file.set_value("version", "number", args[0] if args else "dev")
	file.set_value("version", "key", Version.work_out().hex_encode())
	file.save(Version.FILE)
	print("stamped ", args, " ", Version.work_out().hex_encode())
	quit()
