extends RefCounted
## Which game this is. Two machines play together only if they have the same key: it is made from every
## file that both sides must agree on. A build carries it in version.cfg (tools/stamp.gd writes that);
## run from the source it is worked out at the start.

const FILE := "res://version.cfg"
const SHARED := ["res://net", "res://sim", "res://abilities", "res://heroes", "res://player", "res://main", "res://map", "res://addons/netfox"]

static var _number := ""
static var _key := PackedByteArray()


## For people: "0.1.243", or "dev".
static func number() -> String:
	_read()
	return _number


## Eight bytes, for machines.
static func key() -> PackedByteArray:
	_read()
	return _key


static func _read() -> void:
	if _key:
		return
	var file := ConfigFile.new()
	if not OS.has_feature("editor") and file.load(FILE) == OK:
		_number = str(file.get_value("version", "number", ""))
		_key = str(file.get_value("version", "key", "")).hex_decode()
	if _key.size() != 8:
		_number = "dev"
		_key = work_out()


static func work_out() -> PackedByteArray:
	var files := ["res://project.godot"]
	for folder: String in SHARED:
		_collect(folder, files)
	files.sort()
	var all := HashingContext.new()
	all.start(HashingContext.HASH_SHA256)
	for path: String in files:
		all.update((path + "\n").to_utf8_buffer())
		var bytes := FileAccess.get_file_as_bytes(path)
		if bytes:
			all.update(bytes)
	return all.finish().slice(0, 8)


static func _collect(folder: String, into: Array) -> void:
	for name in DirAccess.get_files_at(folder):
		if name.get_extension() in ["gd", "tscn", "json", "bin"] and name not in ["look.gd"]:
			into.append(folder + "/" + name)
	for name in DirAccess.get_directories_at(folder):
		_collect(folder + "/" + name, into)
