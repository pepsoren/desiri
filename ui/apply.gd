extends Node
## Puts the settings into effect: the window and the renderer, the lights of the map, the sound buses,
## and the values other parts of the game read (ui/feel.gd). apply(key) for one, all() at the start.

signal recolor ## The enemy colour changed: ui.gd repaints what wears it.

const Settings := preload("res://ui/settings.gd")
const Buses := preload("res://ui/buses.gd")
const Feel := preload("res://ui/feel.gd")
const Look := preload("res://ui/look.gd")
const Player := preload("res://player/player.gd")
const Vfx := preload("res://vfx/vfx.gd")

## The first-person hands were made at this vertical view field: they are kept looking as they did there.
const HANDS_VIEW := 80.0
const AWAY_FPS := 60
## A frame this slow (s), this many times in a row, is a window that is not being shown.
const STALL := 0.25
const STALLS := 3
const BUSES := {"volume": "Master", "effects_volume": "Effects", "interface_volume": "Interface", "announcer_volume": "Announcer", "voices_volume": "Voices"}
const WINDOW := {"windowed": DisplayServer.WINDOW_MODE_WINDOWED, "borderless": DisplayServer.WINDOW_MODE_FULLSCREEN,
		"fullscreen": DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN}
const VSYNC := {"off": DisplayServer.VSYNC_DISABLED, "on": DisplayServer.VSYNC_ENABLED, "adaptive": DisplayServer.VSYNC_ADAPTIVE}
const UPSCALERS := {"bilinear": Viewport.SCALING_3D_MODE_BILINEAR, "fsr1": Viewport.SCALING_3D_MODE_FSR, "fsr2": Viewport.SCALING_3D_MODE_FSR2}
const MSAA := {"msaa2": Viewport.MSAA_2X, "msaa4": Viewport.MSAA_4X}
## directional atlas, other lights' atlas, how soft, how far the sun throws, its splits
const SHADOWS := {
	"low": [1024, 1024, RenderingServer.SHADOW_QUALITY_HARD, 40.0, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS],
	"medium": [2048, 1024, RenderingServer.SHADOW_QUALITY_SOFT_LOW, 55.0, DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS],
	"high": [4096, 2048, RenderingServer.SHADOW_QUALITY_SOFT_HIGH, 70.0, DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS],
}
const PARTICLES := {"low": 0.35, "medium": 0.7, "high": 1.0}
## Daltonising: what the eye would miss of a colour is moved into what it can see.
const DALTON := "shader_type canvas_item;
uniform sampler2D behind : hint_screen_texture, filter_nearest;
uniform int kind = 0;
void fragment() {
	vec3 c = texture(behind, SCREEN_UV).rgb;
	vec3 lms = vec3(dot(c, vec3(17.8824, 43.5161, 4.11935)), dot(c, vec3(3.45565, 27.1554, 3.86714)), dot(c, vec3(0.0299566, 0.184309, 1.46709)));
	vec3 seen = lms;
	if (kind == 1) { seen.y = 0.494207 * lms.x + 1.24827 * lms.z; }
	else if (kind == 2) { seen.x = 2.02344 * lms.y - 2.52581 * lms.z; }
	else { seen.z = -0.395913 * lms.x + 0.801109 * lms.y; }
	vec3 back = vec3(dot(seen, vec3(0.0809444479, -0.130504409, 0.116721066)), dot(seen, vec3(-0.0102485335, 0.0540193266, -0.113614708)),
			dot(seen, vec3(-0.000365296938, -0.00412161469, 0.693511405)));
	vec3 lost = c - back;
	vec3 moved = kind == 3 ? vec3(lost.r + 0.7 * lost.b, lost.g + 0.7 * lost.b, 0.0) : vec3(0.0, 0.7 * lost.r + lost.g, 0.7 * lost.r + lost.b);
	COLOR = vec4(clamp(c + moved, 0.0, 1.0), 1.0);
}"
const KINDS := {"deuteranopia": 1, "protanopia": 2, "tritanopia": 3}

var settings: Settings
var game: Node
var ui: CanvasLayer

var _filter := CanvasLayer.new()
var _filter_paint := ShaderMaterial.new()
var _away := false
var _focused := true
var _hidden := false # found out by the frames: not every desktop says so
var _stalls := 0
var _frame_at := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make_buses()
	var shader := Shader.new()
	shader.code = DALTON
	_filter_paint.shader = shader
	_filter.layer = 90 # over everything, the menu too
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_filter.add_child(copy)
	var sheet := ColorRect.new()
	sheet.material = _filter_paint
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_filter.add_child(sheet)
	_filter.visible = false
	add_child(_filter)
	get_tree().node_added.connect(_on_node)


func all() -> void:
	for section: String in Settings.SECTIONS:
		for key: String in Settings.SECTIONS[section]:
			# a scripted run keeps the window, the screen and the frame rate it was started with
			if settings.keep or not key in ["window", "screen", "fps_cap", "vsync"]:
				apply(key)


func apply(key: String) -> void:
	var viewport := get_tree().root
	var screen := DisplayServer.get_name() != "headless"
	match key:
		"window":
			if screen and DisplayServer.window_get_mode() != WINDOW[settings.window]:
				DisplayServer.window_set_mode(WINDOW[settings.window])
		"screen":
			var at := mini(settings.screen, DisplayServer.get_screen_count() - 1)
			if screen and at >= 0 and DisplayServer.window_get_current_screen() != at:
				DisplayServer.window_set_current_screen(at)
		"fps_cap", "vsync":
			_frames()
		"render_scale":
			viewport.scaling_3d_scale = settings.render_scale
		"upscaler":
			viewport.scaling_3d_mode = UPSCALERS[settings.upscaler] if upscales() else Viewport.SCALING_3D_MODE_BILINEAR
			apply("aa")
		"aa":
			# FSR 2 smooths edges by itself; anything on top only smears
			var own: bool = viewport.scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR2
			viewport.msaa_3d = MSAA.get(settings.aa, Viewport.MSAA_DISABLED) if not own else Viewport.MSAA_DISABLED
			viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if settings.aa == "fxaa" and not own \
					else (Viewport.SCREEN_SPACE_AA_SMAA if settings.aa == "smaa" and not own else Viewport.SCREEN_SPACE_AA_DISABLED)
			viewport.use_taa = settings.aa == "taa" and not own
		"shadows":
			var level: Array = SHADOWS.get(settings.shadows, [])
			if level:
				RenderingServer.directional_shadow_atlas_set_size(level[0], true)
				viewport.positional_shadow_atlas_size = level[1]
				RenderingServer.directional_soft_shadow_filter_set_quality(level[2])
				RenderingServer.positional_soft_shadow_filter_set_quality(level[2])
			for light: Node in viewport.find_children("*", "Light3D", true, false):
				_light(light)
		"effects":
			Vfx.share = PARTICLES[settings.effects] # pieces thrown; "low" also does without flashes of light
			RenderingServer.environment_glow_set_use_bicubic_upscale(settings.effects == "high")
			for node: Node in viewport.find_children("*", "WorldEnvironment", true, false):
				_environment(node)
			for node: Node in viewport.find_children("*", "GPUParticles3D", true, false):
				node.amount_ratio = PARTICLES[settings.effects]
		"brightness":
			for node: Node in viewport.find_children("*", "WorldEnvironment", true, false):
				_environment(node)
		"view":
			if Session.local:
				look_through(Session.local)
		"volume", "effects_volume", "interface_volume", "announcer_volume", "voices_volume":
			var bus := AudioServer.get_bus_index(BUSES[key])
			if bus < 0: # nothing to hear on a server
				return
			var level: float = settings.get(key)
			AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(level, 0.0001)))
			if key != "volume":
				AudioServer.set_bus_mute(bus, level <= 0.0)
			else:
				_mind_focus()
		"ears":
			if ui and ui.sound:
				ui.sound.spatial.speakers = settings.ears == "speakers"
		"device":
			var wanted := settings.device if settings.device in AudioServer.get_output_device_list() else "Default"
			if AudioServer.output_device != wanted:
				AudioServer.output_device = wanted
		"mute_unfocused":
			_mind_focus()
		"enemy":
			Look.set_foe(settings.enemy)
			recolor.emit()
		"colours":
			_filter.visible = KINDS.has(settings.colours)
			_filter_paint.set_shader_parameter("kind", KINDS.get(settings.colours, 0))
		"shake":
			Feel.shake = settings.shake
		"pad_vibration":
			Feel.vibration = settings.pad_vibration
		"pad_signs":
			if ui and ui.pad:
				ui.pad.name_again()
		"reduce_flashes":
			Feel.calm = settings.reduce_flashes
		"map":
			if game:
				game.map_wanted = settings.map # from the next match started here
		"bots":
			if game:
				game.set("bot_level", settings.bots) # the bots read it where they have it


## Whether the renderer can use FSR at all.
static func upscales() -> bool:
	return DisplayServer.get_name() == "headless" or RenderingServer.get_rendering_device() != null


# ---- the player's eye

## Vertical degrees for a sideways field of view at 16:9. Wider screens then see more, narrower less.
static func vertical(sideways: float) -> float:
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(sideways) / 2.0) * 9.0 / 16.0))


## The view field of the player at this machine. The hands under the head are squeezed with it, so they
## are drawn as they always were: a narrow view does not blow them up.
func look_through(p: Player) -> void:
	p.camera.fov = vertical(settings.view)
	var squeeze := tan(deg_to_rad(p.camera.fov) / 2.0) / tan(deg_to_rad(HANDS_VIEW) / 2.0)
	p.head.scale = Vector3(squeeze, squeeze, 1.0) # the camera takes no scale from its parent


# ---- frames

## The player's own V-sync holds, also while hosting. Only a window nobody is looking at (no focus, or
## minimised) runs without it: a hidden window under V-sync can stop drawing altogether, which on a
## host would freeze everyone who joined. It is then held to 60 so it costs next to nothing.
static func frame_plan(vsync: String, cap: int, away: bool) -> Array:
	if away and vsync != "off":
		return ["off", mini(cap, AWAY_FPS) if cap > 0 else AWAY_FPS]
	return [vsync, cap]


func _frames() -> void:
	var plan := frame_plan(settings.vsync, settings.fps_cap, _away)
	Engine.max_fps = plan[1]
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(VSYNC[plan[0]])


static func _looked_away() -> bool:
	return DisplayServer.get_name() != "headless" and (not DisplayServer.window_is_focused()
			or DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_MINIMIZED)


## Asked every frame as well as told: a window that opened in the background never hears it lost anything.
## Some desktops even call such a window focused and only hold its frames back, so those are watched too.
func _process(_dt: float) -> void:
	var now := Time.get_ticks_usec()
	_stalls = _stalls + 1 if now - _frame_at > STALL * 1000000.0 else 0
	_frame_at = now
	if settings and settings.keep:
		_hidden = _hidden or _stalls >= STALLS
		_set_away(_hidden or _looked_away())


## Whoever moves or types at it can see it.
func _input(_event: InputEvent) -> void:
	_hidden = false


func _set_away(away: bool) -> void:
	if away != _away:
		_away = away
		_frames()


# ---- sound

func _make_buses() -> void:
	for bus: String in ["Effects", "Interface"]:
		if AudioServer.get_bus_index(bus) < 0:
			Buses.add(bus, "Master")


func _mind_focus() -> void:
	AudioServer.set_bus_mute(0, settings.volume <= 0.0 or settings.mute_unfocused and not _focused)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_WM_MOUSE_ENTER:
		_hidden = false
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focused = what == NOTIFICATION_APPLICATION_FOCUS_IN
		if settings:
			_mind_focus()
			if settings.keep: # at once: by the next frame the window may already be gone from sight
				_set_away(not _focused)


# ---- things that appear later

func _on_node(node: Node) -> void:
	if not settings:
		return
	if node is Light3D:
		_light.call_deferred(node) # after whoever made it has set it up
	elif node is WorldEnvironment:
		_environment.call_deferred(node)
	elif node is GPUParticles3D:
		node.set_deferred("amount_ratio", PARTICLES[settings.effects])


func _light(light: Variant) -> void:
	if not is_instance_valid(light):
		return
	if not light.has_meta("casts"):
		light.set_meta("casts", light.shadow_enabled)
		if light is DirectionalLight3D:
			light.set_meta("reach", light.directional_shadow_max_distance)
	light.shadow_enabled = light.get_meta("casts") and settings.shadows != "off"
	if light is DirectionalLight3D and SHADOWS.has(settings.shadows):
		var level: Array = SHADOWS[settings.shadows]
		light.directional_shadow_max_distance = minf(level[3], light.get_meta("reach"))
		light.directional_shadow_mode = level[4]
	if light.has_meta("light"):
		light.get_meta("light").call()


func _environment(holder: Variant) -> void:
	if not is_instance_valid(holder) or not holder.environment:
		return
	var env: Environment = holder.environment
	if not env.has_meta("glows"):
		env.set_meta("glows", env.glow_enabled)
		env.set_meta("levels", range(7).map(func(i: int) -> float: return env.get_glow_level(i)))
	env.glow_enabled = env.get_meta("glows") and settings.effects != "low"
	for i in 7: # medium keeps only the close halo
		env.set_glow_level(i, env.get_meta("levels")[i] if settings.effects == "high" or i < 2 else 0.0)
	env.adjustment_enabled = true
	env.adjustment_brightness = settings.brightness
