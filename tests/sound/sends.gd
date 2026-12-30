extends SceneTree
## Changing where a sound bus sends, as every sound in the world does when it starts, against the thread that mixes.
## Godot does that without a lock: `-- bare` shows the crash of 29 December within seconds; without it Buses.send() is used.
##   godot --headless --path . -s res://tests/sound/sends.gd [-- bare]

const Buses := preload("res://ui/buses.gd")
const SECONDS := 20


func _init() -> void:
	var bare := "bare" in OS.get_cmdline_user_args()
	var ways := ["AirNear", "AirMid", "AirFar"]
	for name: String in ways:
		Buses.add(name, "Master")
	var from := AudioServer.bus_count
	for i in 40:
		Buses.add("V%d" % i, "AirNear")
	var until := Time.get_ticks_msec() + SECONDS * 1000
	var n := 0
	var worst := 0
	while Time.get_ticks_msec() < until:
		var t := Time.get_ticks_usec()
		n += 1
		if bare:
			AudioServer.set_bus_send(from + n % 40, ways[(n + n / 40) % 3])
		else:
			Buses.send(from + n % 40, ways[(n + n / 40) % 3])
		worst = maxi(worst, Time.get_ticks_usec() - t)
	print("  ok    %d changes of a sound's way while it was mixed, %d us at worst" % [n, worst])
	print("1 passed, 0 failed")
	quit()
