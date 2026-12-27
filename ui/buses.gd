extends RefCounted
## Adds a sound bus while the game runs. Never AudioServer.add_bus(): in Godot 4.7 it grows the list without
## stopping the sound thread that is reading it, and now and then the game crashed on starting. Setting
## bus_count does the same under the lock.


static func add(name: String, send: String) -> int:
	AudioServer.bus_count += 1
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, name)
	AudioServer.set_bus_send(i, send)
	return i
