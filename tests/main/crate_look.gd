extends Node
## The stage of the crate alone: pictures of every moment, in steps of its own time. Needs a window:
##   tests/motion/window.sh 60 <log> --audio-driver Dummy res://tests/main/crate_look.tscn -- --out=<folder> --prize=ines/outfit/winter,… [--only=01,end,…] [--size=1920x1080]

const Stage := preload("res://ui/crate/stage.gd")
## What happens before each picture: m x/y the hand goes there, r seconds pass, p a press
const MOMENTS := {"01": "r.5", "02": "m-.3/.5,r.4,p,r.05", "03": "r.3,m.3/-.5,r.3,p,r.07", "04": "r.45,p,r.10", "05": "r.45,p,r.3", "06": "r.25", "07": "r.13",
	"08": "r.14", "09": "r.4", "10": "p,r.25", "11": "r.12", "12": "r.2", "13": "r.3", "end": "r1.6"}
## With --steps=<seconds>: from the last pull on, a picture every 0.1 s for so long, t00 …; --each=<sixtieths>, --after=<sixtieths>
var args := {"out": "res://screens/crate", "size": "1920x1080", "prize": "ines/outfit/winter"}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(args.out))
	var stage := Stage.new()
	stage.size = Vector2i(int(args.size.get_slice("x", 0)), int(args.size.get_slice("x", 1)))
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(stage)
	stage.sound.connect(func(s: String) -> void: print("%.2f %s" % [stage.clock.now, s]))
	for prize: String in args.prize.split(","):
		await _all(stage, prize)
	get_tree().quit()


func _all(stage: Stage, prize: String) -> void:
	var t := Time.get_ticks_msec()
	stage.order(prize.split("/"))
	while not stage.ready_to_put():
		await get_tree().process_frame
	print("%s built in %d ms" % [prize, Time.get_ticks_msec() - t])
	stage.put()
	if args.has("steps"):
		for what: String in ["r.5", "p", "r.4", "p", "r.4", "p", "r.45", "p", "r2", "p"]:
			if what == "p":
				stage.box.press()
			else:
				for i in roundi(float(what.substr(1)) * 60.0):
					stage.run(1.0 / 60.0)
		var each := int(args.get("each", "6")) # sixtieths between two
		for i in int(args.get("after", "0")):
			stage.run(1.0 / 60.0)
		for n in int(float(args.steps) * 60.0 / each) + 1:
			if not args.has("dry"):
				for i in 2:
					await RenderingServer.frame_post_draw
				stage.get_texture().get_image().save_jpg(args.out + "/t%02d.jpg" % n, 0.9)
			for i in each:
				stage.run(1.0 / 60.0)
		return
	var only: PackedStringArray = args.get("only", "").split(",", false)
	for name: String in MOMENTS:
		for what: String in MOMENTS[name].split(","):
			match what[0]:
				"m": stage.hand = Vector2(float(what.substr(1).get_slice("/", 0)), float(what.get_slice("/", 1)))
				"p": stage.box.press()
				"r":
					for i in roundi(float(what.substr(1)) * 60.0):
						stage.run(1.0 / 60.0)
		if args.has("dry") or (only and not name in only):
			continue
		for i in 2:
			await RenderingServer.frame_post_draw
		var into: String = args.out + ("/" + prize.replace("/", "_") if args.prize.contains(",") else "")
		DirAccess.make_dir_recursive_absolute(into)
		stage.get_texture().get_image().save_jpg(into + "/%s.jpg" % name, 0.9)
