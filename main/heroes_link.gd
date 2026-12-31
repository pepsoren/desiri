extends RefCounted
## The one door between the interface and the heroes: the list, and each ability's state.
## The table here is what the pick shows. What is played comes from heroes/list.gd and the player's kit:
## a hero in the table that list.gd does not hold yet is played with the basic gun.

const Player := preload("res://player/player.gd")
const Built := preload("res://heroes/list.gd")
const Kit := preload("res://abilities/kit.gd")
const Ability := preload("res://abilities/ability.gd")
const Binds := preload("res://player/binds.gd")

const ROLES := {"front": "Front line", "damage": "Damage", "flank": "Flank", "support": "Support"}
const SHOT_ICON := "ines-shot"

## Tests and screenshots: more placeholder heroes.
static var extra := 0
static var _list: Array = []
static var _padded := 0 # how many placeholders the list was made with


## Every hero, in the order of their index: {key, title, role, many, art, door, focus, abilities: [{title, slot, icon}]}.
## The keys are the player's own: Binds.key(hero.key, ability.slot).
## `focus` is where the figure stands in the picture and how tall it is: 1.0 is a splash that fills it. Names are HEROES.md's.
static func list() -> Array:
	if _list.is_empty() or _padded != extra:
		_padded = extra
		_list = [
			_hero("sunday", "Sunday", "front", Vector3(0.47, 0.5, 1.0), [["Clapper", Kit.WEAPON, "sunday-clapper"], ["Ring", Kit.ONE, "sunday-ring"], ["Drop", Kit.TWO, "sunday-drop"], ["Toll", Kit.ULTIMATE, "sunday-toll"]]),
			_hero("ines", "Ines", "damage", Vector3(0.42, 0.5, 1.0), [["Shot", Kit.WEAPON, "ines-shot"], ["Recall", Kit.ONE, "ines-recall"], ["Reel", Kit.TWO, "ines-reel"], ["Full Bore", Kit.ULTIMATE, "ines-bore"]]),
			_hero("koshen", "Koshen", "flank", Vector3(0.570, 0.5, 1.0), [["Claws", Kit.WEAPON, "koshen-claws"], ["Rubble", Kit.ALT, "koshen-rubble"], ["Dig", Kit.TWO, "koshen-dig"], ["Listen", Kit.ONE, "koshen-listen"], ["Cave-in", Kit.ULTIMATE, "koshen-cavein"]]),
			_hero("merjensy", "Merjensy", "support", Vector3(0.585, 0.5, 1.0), [["Beam", Kit.WEAPON, "merjensy-beam"], ["Lamp", Kit.TWO, "merjensy-lamp"], ["Overload", Kit.ONE, "merjensy-overload"], ["Every light", Kit.ULTIMATE, "merjensy-alllights"]]),
			_hero("morra", "Morra", "support", Vector3(0.50, 0.5, 1.0), [["Bolt", Kit.WEAPON, "morra-bolt"], ["Stake", Kit.ONE, "morra-stake"], ["Ride", Kit.TWO, "morra-ride"], ["Full cloth", Kit.ULTIMATE, "morra-fullsail"]]),
			_hero("moda", "Moda", "front", Vector3(0.47, 0.5, 1.0), [["Minigun", Kit.WEAPON, "moda-minigun"], ["Shotgun", Kit.ALT, "moda-shotgun"], ["Shield", Kit.ONE, "moda-shield"], ["Rally", Kit.ULTIMATE, "moda-rally"]]),
			_hero("reva", "Reva", "flank", Vector3(0.50, 0.5, 1.0), [["Blade", Kit.WEAPON, "reva-blade"], ["Dash", Kit.ALT, "reva-dash"], ["Rush", Kit.ONE, "reva-rush"], ["Unseen", Kit.ULTIMATE, "reva-unseen"]]),
			_hero("azza", "Azza", "damage", Vector3(0.64, 0.5, 1.0), [["Fireball", Kit.WEAPON, "azza-fireball"], ["Cold field", Kit.ALT, "azza-frost"], ["Drain", Kit.ONE, "azza-drain"], ["Blackfire", Kit.ULTIMATE, "azza-blackfire"]]),
			_hero("sella", "Sella", "damage", Vector3(0.50, 0.5, 1.0), [["Spore pod", Kit.WEAPON, "sella-pod"], ["Harvest", Kit.ALT, "sella-harvest"], ["Sling", Kit.ONE, "sella-sling"], ["Seed head", Kit.ULTIMATE, "sella-seed"]]),
			_hero("korda", "Korda", "damage", Vector3(0.49, 0.28, 1.0), [["Thread", Kit.WEAPON, "korda-thread"], ["Flip", Kit.ALT, "korda-flip"], ["Loop", Kit.ONE, "korda-loop"], ["Playback", Kit.TWO, "korda-playback"], ["Last reel", Kit.ULTIMATE, "korda-reel"]]),
			_hero("anka", "Anka", "front", Vector3(0.55, 0.28, 1.0), [["Hammer", Kit.WEAPON, "anka-hammer"], ["Magnet", Kit.ALT, "anka-magnet"], ["Charge", Kit.ONE, "anka-charge"], ["Restart", Kit.ULTIMATE, "anka-restart"]]),
			_hero("mender", "Jubal", "support", Vector3(0.605, 0.40, 1.0), [["Spit", Kit.WEAPON, "mender-spit"], ["Quill", Kit.ALT, "mender-quill"], ["Leap", Kit.ONE, "mender-leap"], ["Fetch", Kit.ULTIMATE, "mender-fetch"]]),
			_hero("bali", "Bali", "flank", Vector3(0.66, 0.45, 1.0), [["Thrust", Kit.WEAPON, "bali-thrust"], ["Leap thrust", Kit.ALT, "bali-leap"], ["Empty hands", Kit.ONE, "bali-hands"], ["Vault", Kit.ULTIMATE, "bali-vault"]]),
			_hero("lejen", "Lejen", "damage", Vector3(0.63, 0.40, 1.0), [["Pistol", Kit.WEAPON, "lejen-pistol"], ["Empty the gun", Kit.ALT, "lejen-empty"], ["The walk", Kit.ONE, "lejen-walk"], ["All hands", Kit.ULTIMATE, "lejen-hands"]]),
		]
		for i in extra:
			var h := _hero("new%d" % i, ["Frajo", "Ysa", "Reva", "Jiva", "Funda", "Anjo", "Sain", "Danja", "Shewta", "Lekchik", "Azna", "Undara", "Lasla", "Karyum", "Chezha"][i % 15], ["front", "damage", "flank", "support"][i % 4], Vector3.ZERO, [])
			h.art = ""
			_list.append(h)
	return _list


static func _hero(key: String, title: String, role: String, focus: Vector3, abilities: Array) -> Dictionary:
	var art := "res://ui/art/%s.webp" % key
	var door := "res://ui/art/door-%s.webp" % key # a tall one, where the wide one does not fit an arch
	return {"key": key, "title": title, "role": role, "many": false, "focus": focus, "art": art if ResourceLoader.exists(art) else "",
			"door": door if ResourceLoader.exists(door) else "",
			"abilities": abilities.map(func(a: Array) -> Dictionary: return {"title": a[0], "slot": a[1], "icon": a[2]})}


## The hero at `index`, empty if there is none.
static func hero(index: int) -> Dictionary:
	return list()[index] if index >= 0 and index < list().size() else {}


## Where `key` is in the list, -1 if nowhere.
static func find(key: String) -> int:
	for i in list().size():
		if list()[i].key == key:
			return i
	return -1


## The game's hero for the one at `index` here: the basic gun until that one is built.
static func game_index(index: int) -> int:
	return maxi(0, Built.find(hero(index).get("key", "")))


## Whose face the HUD shows: the hero `p` is playing, or the one picked while it is not built.
static func shown(p: Player, picked: int) -> int:
	var own := find(p.hero.key)
	return own if own >= 0 else picked


static func max_health(p: Player) -> int:
	return p.max_health()


## [rounds left, rounds in full], empty for a weapon that needs none.
static func ammo(p: Player) -> Array:
	var first: Ability = p.hero.abilities[Kit.WEAPON]
	if first and first.has_method("ammo"): # one that throws what it carries, as Sella does
		return first.ammo(p)
	return p.hero.rounds(p)


## What the player can press, attack first and ultimate last:
## {key, title, icon, slot, state: "ready" | "wait" | "use" | "blocked", left: seconds (0: show none),
##  fill: 0..1 of the doorway, ultimate}
static func abilities(p: Player) -> Array:
	var table: Array = hero(find(p.hero.key)).get("abilities", [])
	var out := []
	if p.hero.gun:
		var gun := _entry(table, p.hero.key, Kit.WEAPON, "Gun")
		if p.is_reloading():
			var left := maxf(0.0, (p.reload_end - p._tick) / 60.0)
			gun.merge({"state": "wait", "left": left, "fill": 1.0 - left * 60.0 / p.kit.mods.reload(p.hero.gun)}, true)
		gun.merge(p.hero.gun_door(p), true)
		out.append(gun)
	for slot: int in p.hero.used:
		var a: Ability = p.hero.abilities[slot]
		if a.passive or not a.keyed(p.kit):
			continue
		var s := _entry(table, p.hero.key, slot, a.title)
		s.merge(a.face(p), true)
		var other := a.beside(p)
		if other > 0.0:
			s.beside = other
		var filled: float = a.filling(p) if a.has_method("filling") else -1.0 # a bag being filled, as a reload
		if filled >= 0.0:
			s.merge({"state": "wait", "fill": filled}, true)
			out.append(s)
			continue
		var phase: int = p.kit.phase[slot]
		var left: int = p.kit.left[slot]
		s.ultimate = slot == Kit.ULTIMATE
		s.pips = a.pips(p)
		s.count = a.badge(p)
		if phase == Ability.Phase.WAITING:
			s.merge({"state": "wait", "left": left / 60.0, "fill": 1.0 - minf(1.0, float(left) / maxi(1, p.kit.mods.wait(a)))}, true)
		elif phase != Ability.Phase.READY:
			s.state = "use"
			if phase == Ability.Phase.ACTIVE and a.active > 0:
				s.merge({"left": left / 60.0, "fill": float(left) / p.kit.mods.active(a)}, true)
		elif p.kit.mods.cost(a) > p.kit.charge:
			s.merge({"state": "wait", "fill": float(p.kit.charge) / p.kit.mods.cost(a)}, true)
		elif not p.kit.can_use(slot) or not a.usable(p):
			s.state = "blocked"
		out.append(s)
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return Binds.order(p.hero.key, x.slot) < Binds.order(p.hero.key, y.slot))
	return out


static func _entry(table: Array, hero_key: String, slot: int, title: String) -> Dictionary:
	var found := {"title": title, "slot": slot, "icon": SHOT_ICON}
	for a: Dictionary in table:
		if a.slot == slot:
			found = a.duplicate()
	found.merge({"key": Binds.key(hero_key, slot), "state": "ready", "left": 0.0, "fill": 1.0, "ultimate": false, "pips": PackedFloat32Array(), "count": -1})
	return found
