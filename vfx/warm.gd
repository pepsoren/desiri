extends Node3D
## Draws one of everything, a hair's breadth small, during the first frames behind the menu: the card builds each
## shader the first time it draws with it, and that must not happen in a fight.

const Vfx := preload("res://vfx/vfx.gd")
const Kit := preload("res://vfx/kit.gd")
const Stones := preload("res://vfx/stones.gd")
const Reveals := preload("res://abilities/reveals_view.gd")
const Figure := preload("res://desiri_look/figure.gd")
const Lamps := preload("res://heroes/merjensy_look.gd")
const Glow := preload("res://vfx/lamp.gd")
const Bell := preload("res://desiri_look/bell.gd")
const Desiri := preload("res://desiri_look/look.gd")
const Parts := preload("res://abilities/parts.gd")
const FRAMES := 8

static var _keep := [] # models only one hero uses, so that they stay read in until the first one is put down

var _left := FRAMES
var _small := Node3D.new()
var _rest := []


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		queue_free()
		return
	add_child(_small)
	_small.scale = Vector3.ONE * 0.0004
	var stage: Kit = Vfx.stage
	var quad := QuadMesh.new()
	for shader: String in ["dome", "skin", "field", "cart_ring"]:
		_show(quad, stage.material(shader))
	_show(quad, Desiri.own(Color.WHITE))
	# a lamp's light is a shape of its own, and the card wants each shader again for each kind of shape
	var around := PackedVector3Array()
	for i in 8:
		around.append(Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 8.0))
	var glow := Glow.new(_small, Color.WHITE)
	glow.light(around, 1.0)
	glow.threaten(around)
	for m: MeshInstance3D in [glow._pool, glow._rim, glow._warn, glow._fence]:
		m.show()
	_show(quad, Reveals.paint())
	for i in 3:
		_show(Stones.shape(i), Stones.paint(i))
	# what heroes put down: its model, its paints and the letters over it are read in the first time one is made
	if not _keep:
		_keep = [load(Lamps.Body.LANTERN), Lamps]
	Lamps._lantern(_small, Desiri.FRIEND)
	Bell.make(_small, 1.0, 2.6, Desiri.FRIEND)
	Parts.box(_small, Vector3.ONE, Vector3.ZERO, Parts.light(Color.WHITE))
	Parts.box(_small, Vector3.ONE, Vector3.ZERO, Parts.paint(Color.WHITE))
	Parts.box(_small, Vector3.ONE, Vector3.ZERO, Parts.clear(Color.WHITE, 0.5))
	Desiri.dress(Parts.box(_small, Vector3.ONE, Vector3.ZERO, Parts.paint(Color.WHITE)), true) # a plain body's rim
	Parts.box(_small, Vector3.ONE, Vector3.ZERO, Desiri.glow(Color.WHITE))
	var mark := Label3D.new()
	mark.text = "!"
	mark.font_size = 96
	mark.outline_size = 28
	mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_small.add_child(mark)
	# people are bent by bones, which is another build of the same shaders
	var body: Node3D = load(Figure.BODY.values()[0]).instantiate()
	_small.add_child(body)
	var over := [stage.material("skin"), Reveals.paint(), stage.material("lejen_edge"), stage.material("lejen_shade")]
	var echo := ShaderMaterial.new() # Korda's echo wears a body
	echo.shader = load("res://vfx/shaders/korda_echo.gdshader")
	over.append(echo)
	for m: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		_rest.append([m, over])


func _show(mesh: Mesh, paint: Material) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = paint
	_small.add_child(m)


func _process(_dt: float) -> void:
	var c := get_viewport().get_camera_3d()
	if not c:
		return
	global_position = c.global_position - c.global_basis.z * 2.0
	if _left == FRAMES:
		var stage: Kit = Vfx.stage
		for form: String in stage._forms:
			stage.sheet(form, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), global_position), 0.1, {})
		stage.mark(Kit.AREA, global_position, 0.01, 0.1, {})
		stage.still(Kit.SPLAT, global_position, 0.001, Color.WHITE, 1.0, 0.0, 0.0, true)
		stage.scrap(Kit.PLATE, global_position, Vector3.ZERO, 0.001, 0.1, Color.WHITE, 0.0)
		stage.stuck(Kit.PLATE, global_position, Quaternion.IDENTITY, 0.001, Color.WHITE)
	for r: Array in _rest: # one coat after the other
		r[0].material_overlay = r[1][_left % r[1].size()]
	_left -= 1
	if _left <= 0:
		queue_free()
