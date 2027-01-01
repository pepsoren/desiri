extends Node3D
## A hero's modelled figure: stands, runs, looks up and down and reaches, from how its player moves.
## With `own` it is only the arms, for the player's own view: then hang it under the head.
## What the hero does with it (weapons, abilities) is up to heroes/<key>_look.gd.

const Look := preload("res://desiri_look/look.gd")
const Mover := preload("res://motion/mover.gd")
const Hands := preload("res://motion/own.gd")
const Skins := preload("res://main/skins.gd")
const BODY := {
	"sunday": "res://art/sunday_rigged.glb", "ines": "res://art/ines_rigged.glb", "koshen": "res://art/koshen_rigged.glb",
	"merjensy": "res://art/merjensy_rigged.glb", "morra": "res://art/morra_rigged.glb",
	"moda": "res://art/moda_rigged.glb",
	"reva": "res://art/reva_rigged.glb", "azza": "res://art/azza_rigged.glb", "sella": "res://art/sella_rigged.glb",
	"korda": "res://art/korda_rigged.glb", "korda_far": "res://art/korda_torn_rigged.glb", # two sides of one tape
	"anka": "res://art/anka_rigged.glb", "mender": "res://art/mender_rigged.glb", "bali": "res://art/bali_rigged.glb",
	"lejen": "res://art/lejen_rigged.glb", "lejen_third": "res://art/lejen_third_rigged.glb", # the second only as an arm, for his own eyes
}
const CARRIED := { ## What of a hero's weapon hangs on their body, by its bones: it goes with the weapon's skin.
	"merjensy": ["lamp_a", "lamp_b", "lamp_c"], "sunday": ["bell"], "koshen": ["sign"],
}
const LIGHT := {"glow_wick": Color("8dffb0"), "glow_charge": Color("c8ebfc")} # Merjensy's lanterns burn green: amber is the cart's
const OWN_SHADE := Color("7d79a4")

var key := ""
var own := false
var player: Node ## whose figure it is, if anyone's. Set it first: what they wear is read as it is added.
var mover: Mover ## moves the whole figure
var hands: Hands ## or, of the player's own, the arms
var skeleton: Skeleton3D
var glows: Array[ShaderMaterial] = [] # this figure's own, so an ability can light them up
var _clips: AnimationPlayer
var _meshes: Array[MeshInstance3D] = []
var _marks := {}

static var _paints := {}


## The file `path` stands for when it is `of`'s: what they wear decides, see main/skins.gd.
static func worn(path: String, of: Object, part := Skins.WEAPON) -> String:
	return Skins.file(path, part, Skins.worn(of))


static func make(hero: String, for_own := false) -> Node3D:
	var f: Node3D = load("res://desiri_look/figure.gd").new()
	f.key = hero
	f.own = for_own
	return f


func _init() -> void:
	name = "Figure"


func _ready() -> void:
	var path: String = BODY[key].replace("_rigged", "_arms") if own else BODY[key]
	var body: Node3D = load(worn(path, player, Skins.OUTFIT)).instantiate()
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
	if CARRIED.has(key) and not own:
		_carry(worn(path, player, Skins.OUTFIT), worn(path, player))
	if key == "sella" and not own:
		_grow_coral()
	if key.begins_with("lejen"):
		skeleton.set_meta("little", (load("res://heroes/lejen_grips.gd") as GDScript).little(key != "lejen"))
	if own:
		hands = Hands.new(self, key.trim_suffix("_third"))
		hands.learn(clip("ready"))
	else:
		add_child(Look.under(1.05 if key in ["sunday", "moda", "koshen", "anka"] else 0.75))
		mover = Mover.new(self, key)
		mover.learn_fists(clip("ready"), clip("idle"))
	set_rim(Look.FRIEND)


## The weapon on the body out of the file of its own skin, where the outfit is another's.
func _carry(outfit: String, weapon: String) -> void:
	if outfit == weapon:
		return
	for mi in _meshes:
		mi.mesh = _cut(mi, CARRIED[key], false)
	var other: Node3D = load(weapon).instantiate()
	for mi: MeshInstance3D in other.find_children("*", "MeshInstance3D", true, false):
		mi.mesh = _cut(mi, CARRIED[key], true)
		mi.owner = null
		mi.get_parent().remove_child(mi)
		skeleton.add_child(mi)
		mi.skeleton = NodePath("..")
		mi.set_instance_shader_parameter("figure", 1.0)
		_meshes.append(mi)
	other.free()


static var _cuts := {} # [a model's mesh, whether it is the part on the bones] -> the mesh


## Of the mesh only what hangs on `bones`, or only the rest.
static func _cut(mi: MeshInstance3D, bones: Array, on: bool) -> ArrayMesh:
	var id := [mi.mesh, on]
	if _cuts.has(id):
		return _cuts[id]
	var binds := {}
	var sk := mi.get_node(mi.skeleton) as Skeleton3D
	for i in mi.skin.get_bind_count():
		var bone := mi.skin.get_bind_bone(i)
		if (str(mi.skin.get_bind_name(i)) if bone < 0 else sk.get_bone_name(bone)) in bones:
			binds[i] = true
	var mesh := ArrayMesh.new()
	for s in mi.mesh.get_surface_count():
		var arrays := mi.mesh.surface_get_arrays(s)
		var of: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var per := of.size() / (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var all: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var kept := PackedInt32Array()
		for i in range(0, all.size(), 3):
			var share := 0.0
			for k in per:
				if binds.has(of[all[i] * per + k]):
					share += weights[all[i] * per + k]
			if (share > 0.5) == on:
				kept.append_array([all[i], all[i + 1], all[i + 2]])
		if kept.is_empty():
			continue
		arrays[Mesh.ARRAY_INDEX] = kept
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
				(mi.mesh as ArrayMesh).surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mi.mesh.surface_get_material(s))
	_cuts[id] = mesh
	return mesh


static var _coral := {} # the model's mesh -> [mesh, skin] with the coral on a bone of its own


## Sella's coral sways a little late, and her model has no bone for it: one is added here, in the game only.
## Whatever of her head stands above her skull is handed over to it, more the further up it is.
func _grow_coral() -> void:
	const SKULL := 1.09 # metres: below this it is her head
	const FREE := 0.14 # and this much further up it is all coral
	var head := skeleton.find_bone("head")
	var bone := skeleton.add_bone("coral")
	skeleton.set_bone_parent(bone, head)
	var stands := Transform3D(Basis.IDENTITY, Vector3(0, SKULL + 0.02, 0))
	skeleton.set_bone_rest(bone, skeleton.get_bone_global_rest(head).affine_inverse() * stands)
	skeleton.reset_bone_pose(bone)
	for mi in _meshes:
		if not mi.skin:
			continue
		if not _coral.has(mi.mesh):
			var skin := mi.skin.duplicate() as Skin
			var of_head := -1
			for i in skin.get_bind_count():
				if skin.get_bind_name(i) == &"head" or skin.get_bind_bone(i) == head:
					of_head = i
			skin.add_named_bind("coral", stands.affine_inverse())
			var its := skin.get_bind_count() - 1
			var mesh := ArrayMesh.new()
			for surface in mi.mesh.get_surface_count():
				var arrays := mi.mesh.surface_get_arrays(surface)
				var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
				var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
				var per := bones.size() / at.size()
				for v in at.size():
					var up := clampf((at[v].y - SKULL) / FREE, 0.0, 1.0)
					if up <= 0.0:
						continue
					var held := -1
					var spare := v * per
					for k in per:
						if bones[v * per + k] == of_head and weights[v * per + k] > 0.0:
							held = v * per + k
						elif weights[v * per + k] < weights[spare]:
							spare = v * per + k
					if held < 0 or spare == held:
						continue
					var share := weights[held] * up
					weights[held] -= share
					weights[spare] += share # it was as good as nothing
					bones[spare] = its
				arrays[Mesh.ARRAY_BONES] = bones
				arrays[Mesh.ARRAY_WEIGHTS] = weights
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
						(mi.mesh as ArrayMesh).surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
				mesh.surface_set_material(surface, mi.mesh.surface_get_material(surface))
			_coral[mi.mesh] = [mesh, skin]
		var made: Array = _coral[mi.mesh]
		mi.mesh = made[0]
		mi.skin = made[1]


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
	var thing: Node3D = load(worn(path, player)).instantiate()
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


## A thing of a hero's on its own in the world, painted like them and as `of` wears it. Glowing parts are listed
## under "glows".
static func thing(hero: String, path: String, rim: Color, for_own := false, of: Object = null) -> Node3D:
	var node: Node3D = load(worn(path, of)).instantiate()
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
