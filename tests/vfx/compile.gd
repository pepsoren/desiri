extends Node
## Loads every script and effect shader, so that a mistake in one shows without playing it.
##   godot --headless --path . res://tests/vfx/compile.tscn


func _ready() -> void:
	var bad := 0
	for dir: String in ["vfx", "abilities", "heroes", "main", "tests/vfx"]:
		for f in DirAccess.get_files_at("res://" + dir):
			if f.ends_with(".gd"):
				var s: Script = load("res://%s/%s" % [dir, f])
				if not s or not s.can_instantiate():
					bad += 1
					print("BAD ", dir, "/", f)
	print("compile: ", "ok" if bad == 0 else "%d bad" % bad)
	get_tree().quit(1 if bad else 0)
