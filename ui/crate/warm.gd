extends Node
## Opens one crate in a picture a few dots wide that nobody sees, without a sound: the card builds each shader the
## first time it draws with it, and the files are read. Once a run.

const Stage := preload("res://ui/crate/stage.gd")
const STEP := 1.0 / 30.0
const AT_ONCE := 3 ## steps a frame

static var done := false

var prize := []
var _stage: Stage


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		done = true
	if done or prize.is_empty():
		queue_free()
		return
	_stage = Stage.new()
	_stage.size = Vector2i(96, 54)
	add_child(_stage)
	_stage.order(prize)


func _process(_dt: float) -> void:
	if not _stage:
		return
	if not _stage.box:
		if _stage.ready_to_put():
			_stage.put()
			_stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		return
	for i in AT_ONCE:
		_stage.step(STEP)
	_stage.show_now()
	_stage.box.press()
	if _stage.done:
		done = true
		queue_free()


func _exit_tree() -> void:
	if _stage:
		_stage.forget()
