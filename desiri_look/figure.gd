extends Node3D
## A hero's modelled figure: stands, runs, looks up and down and reaches, from how its player moves.
## With `own` it is only the arms, for the player's own view: then hang it under the head.
## What the hero does with it (weapons, abilities) is up to heroes/<key>_look.gd.

const Look := preload("res://desiri_look/look.gd")
const Mover := preload("res://motion/mover.gd")
const Hands := preload("res://motion/own.gd")
const BODY := {
	"sunday": "res://art/sunday_rigged.glb", "ines": "res://art/ines_rigged.glb", "koshen": "res://art/koshen_rigged.glb",
	"merjensy": "res://art/merjensy_rigged.glb", "morra": "res://art/morra_rigged.glb",
	"moda": "res://art/moda_rigged.glb",
	"reva": "res://art/reva_rigged.glb",
}
const LIGHT := {"glow_wick": Color("8dffb0"), "glow_charge": Color("c8ebfc")} # Merjensy's lanterns burn green: amber is the cart's
const OWN_SHADE := Color("7d79a4")

var key := ""
var own := false
var player: Node ## whose figure it is, if anyone's
var mover: Mover ## moves the whole figure
var hands: Hands ## or, of the player's own, the arms
var skeleton: Skeleton3D
var glows: Array[ShaderMaterial] = [] # this figure's own, so an ability can light them up
var _clips: AnimationPlayer
var _meshes: Array[MeshInstance3D] = []
var _marks := {}

static var _paints := {}


static func make(hero: String, for_own := false) -> Node3D:
	var f: Node3D = load("res://desiri_look/figure.gd").new()
	f.key = hero
	f.own = for_own
	return f


func _init() -> void:
	name = "Figure"


func _ready() -> void:
	var path: String = BODY[key]
	var body: Node3D = load(path.replace("_rigged", "_arms") if own else path).instantiate()
	add_child(body)
	skeleton = body.find_children("*", "Skeleton3D", true, false)[0]
	_clips = body.find_children("*", "AnimationPlayer", true, false)[0] # only read: motion/ moves the bones
	_clips.active = false
	for mi: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		_meshes.append(mi)
		if own:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.extra_cull_margin = 4.0
		else:
			mi.set_instance_shader_parameter("figure", 1.0)
	if own:
		hands = Hands.new(self, key)
		hands.learn(clip("ready"))
	else:
		mover = Mover.new(self, key)
		mover.learn_fists(clip("ready"), clip("idle"))
	set_rim(Look.FRIEND)


## A clip of the model: "idle", "run" or "ready".
func clip(called: String) -> Animation:
	return _clips.get_animation(called)


## The line round the figure, in the colour of its crew as the viewer sees it. Own arms have none.
func set_rim(color: Color) -> void:
	glows.clear()
	for mi in _meshes:
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s) as BaseMaterial3D
			if m.resource_name.begins_with("glow"):
				var g := Look.glow(LIGHT.get(m.resource_name.get_slice(".", 0), m.albedo_color), 0.8 if m.resource_name.begins_with("glow_pane") else 1.7)
				g.set_meta("energy", g.get_shader_parameter("energy"))
				g.set_meta("part", m.resource_name.get_slice(".", 0))
				glows.append(g)
				mi.set_surface_override_material(s, g)
			else:
				mi.set_surface_override_material(s, paint(key, m.albedo_color, color, own))


## One material per hero, colour and viewer: flat colour, hard shadow, the rim.
static func paint(hero: String, base: Color, rim: Color, for_own := false) -> ShaderMaterial:
	var id := [hero, base, rim, for_own]
	if _paints.has(id):
		return _paints[id]
	var m := Look.own(base, OWN_SHADE) if for_own else Look.other(base, rim)
	m.set_shader_parameter("patch_amount", 0.05)
	m.set_shader_parameter("blot", 0.03)
	m.set_shader_parameter("edge_jitter", 0.05)
	m.set_shader_parameter("lamp_most", 0.20)
	if hero == "moda": # his barrels get red-hot, see heroes/moda_body.gd
		m.shader = load("res://desiri_look/shaders/surface_heat%s.gdshader" % ("" if for_own else "_other"))
	if hero == "koshen":
		m.set_shader_parameter("shade", Color("a8949c"))
		m.set_shader_parameter("shade_energy", 0.8)
	_paints[id] = m
	return m


## A place on a bone that follows it: handR, handL, weapon, head, bell, ...
func mark(bone: String) -> Node3D:
	if not _marks.has(bone):
		_marks[bone] = (hands.rig if own else mover.rig).mark(bone)
	return _marks[bone]


## Puts a weapon in the hands: it goes where the "weapon" bone goes, forward is -z.
func hold(path: String) -> Node3D:
	var thing: Node3D = load(path).instantiate()
	mark("weapon").add_child(thing)
	thing.transform = Transform3D(skeleton.get_bone_global_rest(skeleton.find_bone("weapon")).basis.inverse(), Vector3.ZERO)
	for mi: MeshInstance3D in thing.find_children("*", "MeshInstance3D", true, false):
		_meshes.append(mi)
		if own:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.extra_cull_margin = 4.0
		else:
			mi.set_instance_shader_parameter("figure", 1.0)
	return thing


## A thing of a hero's on its own in the world, painted like them. Glowing parts are listed under "glows".
static func thing(hero: String, path: String, rim: Color, for_own := false) -> Node3D:
	var node: Node3D = load(path).instantiate()
	rim_thing(hero, node, rim, for_own)
	return node


static func rim_thing(hero: String, node: Node3D, rim: Color, for_own := false) -> void:
	var lit: Array[ShaderMaterial] = []
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if for_own:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s) as BaseMaterial3D
			if m == null: # something hung on it that brings its own paint
				continue
			if m.resource_name.begins_with("glow"):
				var g := Look.glow(LIGHT.get(m.resource_name.get_slice(".", 0), m.albedo_color), 0.8 if m.resource_name.begins_with("glow_pane") else 1.7)
				g.set_meta("energy", g.get_shader_parameter("energy"))
				g.set_meta("part", m.resource_name.get_slice(".", 0))
				lit.append(g)
				mi.set_surface_override_material(s, g)
			else:
				mi.set_surface_override_material(s, paint(hero, m.albedo_color, rim, for_own))
	node.set_meta("glows", lit)


## Brightness of the glowing parts, 1 as painted.
func set_glow(times: float) -> void:
	for g in glows:
		g.set_shader_parameter("energy", float(g.get_meta("energy")) * times)
