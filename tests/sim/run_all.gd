extends SceneTree
## All sim and map tests. Use tests/sim/run.sh. Exit code 1 on any failure.

const Check := preload("res://tests/sim/check.gd")


func _initialize() -> void:
	_run()


func _run() -> void:
	var total := [0, 0]
	await process_frame
	for path in ["res://tests/sim/test_rules.gd", "res://tests/sim/test_hill.gd", "res://tests/sim/test_secrecy.gd", "res://tests/sim/test_picks.gd", "res://tests/sim/test_overtime.gd", "res://tests/map/test_map.gd"]:
		var only := OS.get_cmdline_user_args() # -- rules: just that one
		if only and not only[0] in path:
			continue
		var script: GDScript = load(path)
		if script == null or not script.can_instantiate():
			total[1] += 1
			printerr("could not load ", path)
			continue
		var check := Check.new()
		var started := Time.get_ticks_msec()
		var test: RefCounted = script.new()
		await test.run(check, self)
		print("%s: %d passed, %d failed (%.1f s)" % [path.get_file(), check.passed, check.failed,
			(Time.get_ticks_msec() - started) / 1000.0])
		total[0] += check.passed
		total[1] += check.failed
		if check.passed == 0:
			total[1] += 1
			printerr("no checks ran in ", path)
	print("TOTAL: %d passed, %d failed" % total)
	quit(1 if total[1] > 0 else 0)
