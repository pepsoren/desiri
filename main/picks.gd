extends Node
## The hero pick over the network, at Main/Game/Picks on every machine. The server holds sim/pick_rules.gd
## and sends each person what their crew may know; clients only ask.

const Rules := preload("res://sim/pick_rules.gd")
const Heroes := preload("res://main/heroes_link.gd")
const Skins := preload("res://main/skins.gd")

signal changed ## `view` is new.
signal decided(id: int, hero: int) ## Server: put this hero on that player.

var game: Node
var rules: Rules ## Server only.
var view := {} ## id -> [hero, locked, until, outfit, weapon], what this machine's crew knows.

var _sent := {} # peer -> the view last sent
var _published := -1 # the rules' revision the views were made from


func reset() -> void:
	rules = null
	_sent = {}
	_published = -1
	if view:
		view = {}
		changed.emit()


func start(seed_value: int) -> void:
	reset()
	var all := Heroes.list()
	rules = Rules.new(all.size(), int(Tuning.LATE_PICK_TIME * Rules.TICKS), seed_value)
	rules.roles = all.map(func(h: Dictionary) -> String: return h.role)
	for i in all.size():
		if all[i].many:
			rules.many[i] = true
	rules.skin_there = func(hero: int, part: String, skin: String) -> bool: return Skins.exists(Heroes.hero(hero).get("key", ""), part, skin)
	rules.decided.connect(func(id: int, hero: int) -> void: decided.emit(id, hero))


func add(id: int, crew: int, bot: bool) -> void:
	if rules:
		_follow()
		rules.add(id, crew, bot, game.now, game.LOAD_PATIENCE if not bot and game.still_loading(id) else 0)


func remove(id: int) -> void:
	if rules:
		rules.remove(id)


## Server, every tick, after the round has stepped.
func step() -> void:
	if not rules:
		return
	_follow()
	rules.step(game.now)
	_publish()


## It opens and closes with the round's choosing.
func _follow() -> void:
	var voting: bool = game.rules.choosing()
	if voting and not rules.open:
		rules.open_vote(game.now, game.rules.round_number > 1)
	elif not voting and rules.open:
		rules.close()
		# those locked during the vote were decided when nobody could wear it yet
		for id: int in rules.picks:
			decided.emit(id, rules.picks[id].hero)


## Whoever sits at this machine looks at a hero, or with `lock` takes it.
func ask(hero: int, lock: bool) -> void:
	if rules:
		if Session.local:
			_take(Session.local.id, hero, lock)
	elif Session.client and Session.local:
		_ask.rpc_id(1, hero, lock)


## What this machine's player wants to wear as the hero they look at or have: skins of main/skins.gd, "" for none.
## Whether they have won them is their own machine's business.
func dress(outfit: String, weapon: String) -> void:
	if rules:
		if Session.local:
			_put_on(Session.local.id, outfit, weapon)
	elif Session.client and Session.local:
		_dress.rpc_id(1, outfit, weapon)


func _put_on(id: int, outfit: String, weapon: String) -> void:
	_follow()
	if rules.dress(id, outfit, weapon, game.now):
		_publish()


func _take(id: int, hero: int, lock: bool) -> void:
	_follow()
	if rules.request(id, hero, lock, game.now):
		_publish()


func _publish() -> void:
	if _published == rules.revision:
		return
	_published = rules.revision
	if Session.local:
		_apply(rules.view(Session.local.crew))
	for id: int in game._people():
		var v := rules.view(Session.players[id].crew)
		if _sent.get(id) != v:
			_sent[id] = v
			_show.rpc_id(id, v)


func _apply(v: Dictionary) -> void:
	if v != view:
		view = v
		changed.emit()


@rpc("any_peer", "call_remote", "reliable")
func _ask(hero: int, lock: bool) -> void:
	var id := multiplayer.get_remote_sender_id()
	if Session.allow() and rules and Session.players.has(id):
		_take(id, hero, lock)


@rpc("any_peer", "call_remote", "reliable")
func _dress(outfit: String, weapon: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if Session.allow() and rules and Session.players.has(id):
		_put_on(id, outfit, weapon)


@rpc("authority", "call_remote", "reliable")
func _show(v: Dictionary) -> void:
	if game.keep_record:
		game.record.append(["picks", v])
	_apply(v)


# ---- asked by the interface

## The hero `id` has or is looking at, -1 unknown.
func hero_of(id: int) -> int:
	return view.get(id, [-1])[0]


func locked(id: int) -> bool:
	return view.get(id, [-1, false])[1]


## The skin `id` wears for "outfit" or "weapon", "" for none.
func skin_of(id: int, part: String) -> String:
	var row: Array = view.get(id, [])
	var skin: Variant = row[3 if part == Skins.OUTFIT else 4] if row.size() > 4 else ""
	return skin if skin is String else "" # the server may be a stranger's computer


## The files of the skins in this match, beside the heroes' own.
func scenes() -> Array[String]:
	var out: Array[String] = []
	for id: int in view:
		for path in Skins.scenes(Heroes.hero(hero_of(id)).get("key", ""), {Skins.OUTFIT: skin_of(id, Skins.OUTFIT), Skins.WEAPON: skin_of(id, Skins.WEAPON)}):
			if not path in out:
				out.append(path)
	return out


## The crew mate (or anyone, after the vote) of `crew` who has `hero` locked, 0 nobody.
func holder(crew: int, hero: int) -> int:
	for id: int in view:
		if view[id][0] == hero and view[id][1] and game.roster.get(id, {}).get("crew", -1) == crew:
			return id
	return 0


## Seconds this machine's player still has to choose outside the vote, 0 for none.
func late_left() -> float:
	var me: Node = Session.local
	if not me or not view.has(me.id) or view[me.id][1]:
		return 0.0
	return maxf(0.0, (view[me.id][2] - game.state.get("tick", 0)) / float(Rules.TICKS))
