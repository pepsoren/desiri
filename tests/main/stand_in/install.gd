extends RefCounted
## Puts the stand-ins where the game looks: `Meet` and `Social` under the root in place of the autoloads, and the
## stand-in lobby in the Game. Call before `main` enters the tree, a frame after your own _ready. Returns [meet, social] (social null without it).

const Meet := preload("res://tests/main/stand_in/meet.gd")
const Social := preload("res://tests/main/stand_in/social.gd")
const Lobby := preload("res://tests/main/stand_in/lobby.gd")


static func into(root: Node, main: Node, with_social := true) -> Array:
	var out := []
	for one: Array in [["Meet", Meet], ["Social", Social if with_social else null]]:
		var real := root.get_node_or_null(str(one[0]))
		if real:
			real.name = str(one[0]) + "Away"
		var stand: Node = one[1].new() if one[1] else null
		if stand:
			stand.name = one[0]
			root.add_child(stand)
		out.append(stand)
	main.child_entered_tree.connect(func(child: Node) -> void:
		if child.name == "Game":
			child.lobby.free()
			child.lobby = Lobby.new())
	return out
