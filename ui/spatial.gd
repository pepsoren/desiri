extends RefCounted
## Where a sound is, for ui/sound.gd's pool of AudioStreamPlayer3D: level by distance, the time between
## the ears, behind/below, walls and corners, and how much room is in it. Plain Godot, no extension.
## Each world voice gets its own bus: low-pass (distance, walls) -> high shelf (behind, below) -> delay (ears).

const PAN := 0.75 ## effective: 6.4 dB between the ears at 45 degrees, 12 dB at 90 (before: 2.9 and 4.4)
const EAR_R := 0.0875 ## metres; with 343 m/s this gives at most 0.66 ms between the ears
const ITD_STEP := 0.045 ## ms a frame, so that turning does not click
const REAR_SHELF := -10.0 ## dB above REAR_HZ, straight behind
const REAR_DB := -2.0
const REAR_HZ := 3500.0
const BELOW_SHELF := -5.0
const WALL_DB := -8.0 ## all rays blocked
const WALL_HZ := 1200.0
const CORNER_DB := -5.0 ## no line, but a short way round
const CORNER_HZ := 2500.0

## kind -> [full level up to (m), silent at (m), dB lost per doubling of the distance]
const CURVES := {
	"hush": [1.5, 16.0, 6.0], "step": [2.5, 32.0, 5.0], "hit": [4.0, 42.0, 5.0], "act": [7.0, 48.0, 4.5],
	"gun": [6.0, 110.0, 4.5], "warn": [10.0, 65.0, 4.0], "big": [10.0, 90.0, 4.5], "fall": [8.0, 80.0, 4.0], "ult": [11.0, 400.0, 6.2],
	"cart": [5.0, 36.0, 5.0], "point": [9.0, 55.0, 4.0], "beam": [5.0, 45.0, 5.0], "hum": [1.5, 10.0, 6.0], "sail": [6.0, 32.0, 5.0], "motor": [4.0, 34.0, 5.0], "blade": [3.5, 34.0, 5.5], "orb": [7.0, 60.0, 4.5], # the loops
}
## Reverb, by where the listener stands: [room_size, damping, predelay ms, hipass, wet near, mid, far]
const ROOMS := {
	"street": [0.72, 0.6, 60.0, 0.25, 0.10, 0.17, 0.30],
	"hall": [0.82, 0.45, 35.0, 0.15, 0.14, 0.22, 0.34],
	"tunnel": [0.35, 0.25, 15.0, 0.1, 0.16, 0.22, 0.28],
}
const AIR := ["AirNear", "AirMid", "AirFar"]
## bus -> [where it sends, which of the three wets]. AirHeavy: warnings and big things. AirOwn: what you do.
const AIRS := {"AirNear": ["Crowd", 0], "AirMid": ["Crowd", 1], "AirFar": ["Crowd", 2], "AirHeavy": ["Heavy", 1], "AirOwn": ["Mine", 0]}

const MATE_SHELF := -5.0 ## your own crew sounds duller as well as softer: never mistaken for an enemy

var speakers := false ## no time between the ears: that is for headphones
var _room := ""


## Once, after the buses "Crowd" and "Heavy" exist.
func setup() -> void:
	for name: String in AIRS:
		if AudioServer.get_bus_index(name) < 0:
			var i := _add_bus(name, AIRS[name][0])
			var r := AudioEffectReverb.new()
			r.predelay_feedback = 0.0
			AudioServer.add_bus_effect(i, r)
	room("street")


func _add_bus(name: String, send: String) -> int:
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, name)
	AudioServer.set_bus_send(i, send)
	return i


## For each world voice, once. `n` is its number in the pool.
func setup_voice(v: AudioStreamPlayer3D, n: int) -> void:
	var name := "V%d" % n
	if AudioServer.get_bus_index(name) < 0:
		var i := _add_bus(name, "AirNear")
		var low := AudioEffectLowPassFilter.new()
		low.resonance = 0.6
		AudioServer.add_bus_effect(i, low)
		var shelf := AudioEffectHighShelfFilter.new()
		shelf.cutoff_hz = REAR_HZ
		AudioServer.add_bus_effect(i, shelf)
		var ears := AudioEffectDelay.new()
		ears.dry = 0.0
		ears.feedback_active = false
		ears.tap1_pan = -1.0 # left channel only
		ears.tap2_pan = 1.0 # right channel only
		ears.tap1_level_db = 0.0
		ears.tap2_level_db = 0.0
		ears.tap1_delay_ms = 0.0
		ears.tap2_delay_ms = 0.0
		AudioServer.add_bus_effect(i, ears)
	v.bus = name
	v.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED # the curve is ours: volume_db is the gain
	v.max_distance = 0.0
	v.max_db = -0.1
	v.attenuation_filter_db = -1000000.0 # makes the engine's filter gain exactly 0: it is skipped, attacks stay whole
	v.panning_strength = PAN / float(ProjectSettings.get_setting("audio/general/3d_panning_strength", 0.5))
	v.set_meta("bus_name", name)
	v.set_meta("off", 0.0)


static func curve_db(kind: String, metres: float) -> float:
	var c: Array = CURVES[kind]
	if metres >= c[1]:
		return -80.0
	var db: float = -c[2] * maxf(0.0, log(metres / c[0]) / log(2.0))
	var tail: float = clampf((metres - 0.7 * c[1]) / (0.3 * c[1]), 0.0, 1.0)
	return db + linear_to_db(maxf(0.0001, 1.0 - tail))


## Call right after stream, pitch and volume_db (the sound's own level) are set, before play().
## `occ` 0..1 from occlusion(); `corner` true if `at` is already the corner the sound comes round.
func start(v: AudioStreamPlayer3D, ear: Transform3D, at: Vector3, kind: String, occ := 0.0, corner := false, path_m := -1.0,
		heavy := false) -> void:
	v.global_position = at
	v.set_meta("kind", kind)
	v.set_meta("occ", occ)
	v.set_meta("corner", corner)
	v.set_meta("path", path_m)
	v.set_meta("off", 0.0)
	var metres := path_m if path_m > 0.0 else ear.origin.distance_to(at)
	var air := 0 if metres < 10.0 else 1 if metres < 25.0 else 2
	if occ > 0.6 or corner:
		air = mini(2, air + 1)
	var bus := AudioServer.get_bus_index(v.get_meta("bus_name"))
	AudioServer.set_bus_send(bus, "AirHeavy" if heavy else AIR[air])
	_apply(v, ear, true)


## For loops whose own code sets their level: use this instead of writing volume_db.
static func set_level(v: AudioStreamPlayer3D, db: float) -> void:
	v.volume_db = db + float(v.get_meta("off", 0.0))


## Every frame for every playing world voice: the listener turns and moves.
func update(v: AudioStreamPlayer3D, ear: Transform3D) -> void:
	_apply(v, ear, false)


func _apply(v: AudioStreamPlayer3D, ear: Transform3D, now: bool) -> void:
	var bus := AudioServer.get_bus_index(v.get_meta("bus_name"))
	var at := v.global_position
	var local := ear.basis.orthonormalized().inverse() * (at - ear.origin)
	var metres: float = v.get_meta("path") if v.get_meta("path") > 0.0 else local.length()
	var kind: String = v.get_meta("kind")
	var occ: float = v.get_meta("occ")
	var corner: bool = v.get_meta("corner")
	var flat := maxf(0.01, Vector2(local.x, local.z).length())
	var rear := clampf(local.z / flat * 1.4, 0.0, 1.0) # +z is behind
	var below := clampf((ear.origin.y - at.y - 1.8) / 3.0, 0.0, 1.0)

	var off := curve_db(kind, metres) + REAR_DB * rear + (CORNER_DB if corner else WALL_DB * occ)
	v.volume_db += off - float(v.get_meta("off")) # a delta, so that sound.gd's fade keeps working
	v.set_meta("off", off)

	var near: float = CURVES[kind][0]
	var hz := 20000.0 * pow(0.6, maxf(0.0, log(metres / near) / log(2.0))) # air
	hz = maxf(hz, 2200.0)
	if corner:
		hz = minf(hz, CORNER_HZ)
	elif occ > 0.0:
		hz = minf(hz, 20000.0 * pow(WALL_HZ / 20000.0, occ))
	var low: AudioEffectLowPassFilter = AudioServer.get_bus_effect(bus, 0)
	low.cutoff_hz = hz
	AudioServer.set_bus_effect_enabled(bus, 0, hz < 18000.0)

	var shelf_db := REAR_SHELF * rear + BELOW_SHELF * below + (MATE_SHELF if v.get_meta("mate", false) else 0.0)
	var shelf: AudioEffectHighShelfFilter = AudioServer.get_bus_effect(bus, 1)
	shelf.gain = pow(10.0, shelf_db / 40.0) # Godot squares it above the cutoff
	AudioServer.set_bus_effect_enabled(bus, 1, shelf_db < -0.3)

	var side := clampf(local.x / maxf(0.01, local.length()), -1.0, 1.0)
	var itd := EAR_R / 343.0 * (asin(side) + side) * 1000.0 # ms, + is to the right
	var ears: AudioEffectDelay = AudioServer.get_bus_effect(bus, 2)
	var was := ears.tap1_delay_ms - ears.tap2_delay_ms
	if speakers:
		itd = 0.0
	if not now:
		itd = move_toward(was, itd, ITD_STEP)
	ears.tap1_delay_ms = maxf(0.0, itd) # source right: the left ear hears it later
	ears.tap2_delay_ms = maxf(0.0, -itd)


## 0 (in the open) to 1 (nothing gets through directly). Six rays, two of them down the middle.
static func occlusion(space: PhysicsDirectSpaceState3D, ear: Vector3, at: Vector3, mask := 1) -> float:
	var mid := at + Vector3(0, 0.4, 0)
	var side := (mid - ear).cross(Vector3.UP).normalized()
	var hit := 0.0
	var spots := [mid, mid, mid + side * 0.9, mid - side * 0.9, mid + Vector3(0, 1.2, 0), mid + Vector3(0, -0.3, 0)]
	for to: Vector3 in spots:
		var ray := PhysicsRayQueryParameters3D.create(ear, to.move_toward(ear, 0.5), mask)
		hit += 0.0 if space.intersect_ray(ray).is_empty() else 1.0
	return hit / spots.size()


## When nothing is in the line: the way round, from bots/nav.gd's path(). Returns [apparent place, metres],
## or [] if the way is too long to hear it along. `feet_*` are floor points.
static func round_corner(nav: RefCounted, space: PhysicsDirectSpaceState3D, ear: Vector3, feet_ear: Vector3, feet_at: Vector3, at: Vector3, mask := 1) -> Array:
	var straight := ear.distance_to(at)
	var path: PackedVector3Array = nav.path(feet_ear, feet_at)
	var metres := 0.0
	var prev := feet_ear
	var seen := Vector3.INF # the farthest point of the way that the ear has a line to
	var open := true
	for p in path:
		metres += prev.distance_to(p)
		prev = p
		if open:
			var up := p + Vector3(0, 1.3, 0)
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(ear, up, mask)).is_empty():
				seen = up
			else:
				open = false
	if seen == Vector3.INF or metres > straight * 1.8 + 8.0:
		return []
	return [ear + (seen - ear).normalized() * maxf(1.0, minf(straight, metres)), metres]


## The reverb of the place the listener is in: "street", "hall" or "tunnel".
func room(name: String) -> void:
	if name == _room:
		return
	_room = name
	var r: Array = ROOMS[name]
	for bus: String in AIRS:
		var fx: AudioEffectReverb = AudioServer.get_bus_effect(AudioServer.get_bus_index(bus), 0)
		fx.room_size = r[0]
		fx.damping = r[1]
		fx.predelay_msec = r[2]
		fx.hipass = r[3]
		fx.wet = r[4 + AIRS[bus][1]]
		fx.dry = 1.0
