extends RefCounted
## Puts the window where the settings want it. main/start.gd does it first of all, ui/apply.gd whenever they change.

const MODES := {"windowed": DisplayServer.WINDOW_MODE_WINDOWED, "borderless": DisplayServer.WINDOW_MODE_FULLSCREEN,
		"fullscreen": DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN}


static func mode(wanted: String) -> void:
	if DisplayServer.get_name() != "headless" and DisplayServer.window_get_mode() != MODES[wanted]:
		DisplayServer.window_set_mode(MODES[wanted])


static func screen(wanted: int) -> void:
	var at := mini(wanted, DisplayServer.get_screen_count() - 1)
	if DisplayServer.get_name() != "headless" and at >= 0 and DisplayServer.window_get_current_screen() != at:
		DisplayServer.window_set_current_screen(at)
