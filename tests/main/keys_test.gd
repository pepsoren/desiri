extends Node
## A person at the keyboard, for every hero: real keys and mouse buttons reach the right ability, and every
## text on screen names the same key.

const MAIN := preload("res://main/main.tscn")
const Heroes := preload("res://main/heroes_link.gd")
const Built := preload("res://heroes/list.gd")
const Binds := preload("res://player/binds.gd")
const Kit := preload("res://abilities/kit.gd")
const Minigun := preload("res://abilities/moda_minigun.gd")

## hero -> [what is pressed, the slot it must reach], in the order on the HUD.
const WANT := {
	"sunday": [["M:1", Kit.WEAPON], ["M:2", Kit.ONE], ["K:81", Kit.TWO], ["K:69", Kit.ULTIMATE]],
	"ines": [["M:1", Kit.WEAPON], ["M:2", Kit.ONE], ["K:81", Kit.TWO], ["K:69", Kit.ULTIMATE]],
	"koshen": [["M:1", Kit.WEAPON], ["M:2", Kit.ALT], ["K:81", Kit.TWO], ["K:70", Kit.ONE], ["K:69", Kit.ULTIMATE]],
	"merjensy": [["M:1", Kit.WEAPON], ["M:2", Kit.TWO], ["K:81", Kit.ONE], ["K:69", Kit.ULTIMATE]],
	"morra": [["M:1", Kit.WEAPON], ["M:2", Kit.ONE], ["K:81", Kit.TWO], ["K:69", Kit.ULTIMATE]],
	"moda": [["M:1", Kit.WEAPON], ["M:2", Kit.ALT], ["K:81", Kit.ONE], ["K:69", Kit.ULTIMATE]],
	"reva": [["M:1", Kit.WEAPON], ["M:2", Kit.ALT], ["K:81", Kit.ONE], ["K:69", Kit.ULTIMATE]],
}
const SHOWN := {"M:1": "LMB", "M:2": "RMB", "K:81": "Q", "K:69": "E", "K:70": "F"}

var main: Node3D
var failed := 0


func check(ok: bool, what: String) -> void:
	failed += int(not ok)
	print(("  ok    " if ok else "  FAIL  ") + what)


func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func send(written: String, pressed: bool) -> void:
	var e := Binds.event(written)
	e.pressed = pressed
	if e is InputEventMouseButton:
		e.position = Vector2(get_viewport().get_visible_rect().size / 2.0)
		e.global_position = e.position
		e.button_mask = (1 << (e.button_index - 1)) if pressed else 0
	else:
		e.keycode = e.physical_keycode
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _ready() -> void:
	get_tree().create_timer(90).timeout.connect(func() -> void: get_tree().quit(1))
	Engine.max_fps = 120
	main = MAIN.instantiate()
	main.options = {"map": "city", "name": "Tester", "scripted": "1"}
	add_child(main)
	await ticks(10)
	main.game.bot_count = 0
	main.ui.play(8702)
	await ticks(20)
	main.game.rules.time_left = 0.05
	await ticks(30)
	var me: Node = Session.local
	check(me != null and main.game.state.phase == RoundRules.Phase.PLAY, "in play")
	me.place(Vector3(-30, 0.1, 8), 0.0)
	await ticks(30)
	for hero: String in WANT:
		Session.set_hero(me, Built.find(hero))
		await ticks(5)
		var labels := Heroes.abilities(me).map(func(a: Dictionary) -> String: return a.key)
		check(labels == WANT[hero].map(func(w: Array) -> String: return SHOWN[w[0]]), "%s: the HUD names %s" % [hero, labels])
		var table: Array = Heroes.hero(Heroes.find(hero)).abilities
		var picked := table.map(func(a: Dictionary) -> String: return Binds.key(hero, a.slot))
		check(picked == labels, "%s: the pick screen names the same (%s)" % [hero, picked])
		for w: Array in WANT[hero]:
			await _press(me, hero, w[0], w[1])
	Session.leave()
	await ticks(5)
	print("keys: %s" % ("all passed" if not failed else "%d failed" % failed))
	get_tree().quit(1 if failed else 0)


## One press and release: that slot starts (or says why not) and no other does.
func _press(me: Node, hero: String, written: String, slot: int) -> void:
	me.kit.reset()
	Session.things.clear(-1, main.game.now)
	me.kit.charge = me.hero.charge
	me.ammo = me.hero.gun.mag if me.hero.gun else 0
	me.next_fire = 0
	me.look = Vector2(0.0, -0.35)
	await ticks(20)
	var refused: int = me.kit.refused_tick
	var ammo: int = me.ammo
	var reached := {}
	send(written, true)
	for i in 4:
		await ticks(1)
		_note(me, reached, refused, ammo)
	send(written, false)
	for i in 4:
		await ticks(1)
		_note(me, reached, refused, ammo)
	check(reached.keys() == [slot], "%s: %s presses slot %d (reached %s)" % [hero, SHOWN[written], slot, reached.keys()])


func _note(me: Node, reached: Dictionary, refused: int, ammo: int) -> void:
	for slot: int in me.hero.used:
		if not me.hero.abilities[slot].passive and me.kit.phase[slot] != Kit.Phase.READY:
			reached[slot] = true
	if me.hero.key == "moda" and me.kit.memory[Minigun.SPIN] > 0: # held: the gun fires it, the slot stays ready
		reached[Kit.WEAPON] = true
	if me.kit.refused_tick > refused:
		reached[me.kit.refused_slot] = true
	if me.hero.gun and me.ammo < ammo:
		reached[Kit.WEAPON] = true
