extends Node
## Stands in for the `Social` autoload (net/social.gd, see BUILD.md) in tests and pictures. `calls` keeps what was asked.

signal changed
signal said(text: String, ok: bool)

var on := true
var me := {"id": "me", "name": "the designer", "avatar": ""}
var friends: Array = []
var notes: Array = []
var can_add := true
var calls := []


## The people of the drawing: two invitations, three online, some away. The keys are the real ones (BUILD.md), and
## the pictures are square files on disk, read as Grapple's are.
func fill() -> void:
	can_add = true
	notes = [{"id": "n1", "kind": "game", "name": "Mika", "avatar": art("bali")},
			{"id": "n2", "kind": "friend", "name": "Pia", "avatar": art("morra")}]
	friends = [_one("tobi", "Tobi", true, "korda", true, ""), _one("noor", "Noor", true, "azza", true, ""),
			_one("kai", "Kai", true, "koshen", false, "Rocket League"), _one("sam", "Sam", true, "morra", false, "")]
	for one: Array in [["Ada", "sunday"], ["Bo", "koshen"], ["Cy", "bali"], ["Dex", "azza"]]:
		friends.append(_one(str(one[0]).to_lower(), one[0], false, one[1], false, ""))
	changed.emit()


## As it is at first: some without a picture, one with a picture of their own, and nobody to be added from here.
func plain() -> void:
	fill()
	can_add = false
	notes[0].avatar = ""
	friends[0].avatar = ""
	friends[1].avatar = square("own", "res://map/hill/map.jpg")
	friends[3].avatar = ""
	friends[5].avatar = ""
	changed.emit()


## A hero's face stands in for a friend's picture from Grapple.
static func art(key: String) -> String:
	return square(key, "res://ui/art/icon-%s.webp" % key)


## The middle square of `from` as a file of its own, under .godot where tests may leave things.
static func square(called: String, from: String) -> String:
	var path := ProjectSettings.globalize_path("res://.godot/stand-in/%s.png" % called)
	if not FileAccess.file_exists(path):
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		var whole: Image = load(from).get_image()
		whole.decompress()
		var side := mini(whole.get_width(), whole.get_height())
		var cut := whole.get_region(Rect2i((whole.get_size() - Vector2i(side, side)) / 2, Vector2i(side, side)))
		cut.resize(184, 184, Image.INTERPOLATE_LANCZOS)
		cut.save_png(path)
	return path


func _one(id: String, called: String, online: bool, hero: String, playing: bool, doing: String) -> Dictionary:
	return {"id": id, "name": called, "avatar": art(hero), "online": online, "playing": playing, "doing": doing,
			"asked": false}


func open(yes: bool) -> void:
	calls.append(["open", yes])


func invite(friend_id: String) -> void:
	calls.append(["invite", friend_id])
	for friend: Dictionary in friends:
		if friend.id == friend_id:
			friend.asked = true
	changed.emit()


func answer(note_id: String, yes: bool) -> void:
	calls.append(["answer", note_id, yes])
	notes = notes.filter(func(n: Dictionary) -> bool: return n.id != note_id)
	changed.emit()


func add(called: String) -> void:
	calls.append(["add", called])
	said.emit("Sent", true)
