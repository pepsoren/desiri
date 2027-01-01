extends Node
## The shop and the cards over the network, at Main/Game/Shop on every machine. The server holds
## sim/shop_rules.gd, decides who may buy and tells each player's kit what it owns; clients only ask.
## Nobody is told what the other crew buys before play starts, and never how much scrap they have.

const Rules := preload("res://sim/shop_rules.gd")
const Items := preload("res://abilities/items.gd")
const Cards := preload("res://abilities/cards.gd")
const Player := preload("res://player/player.gd")
const Heroes := preload("res://main/heroes_link.gd")
const Presets := preload("res://ui/presets.gd")

const SCRAP_EVERY := 30 # ticks between news of scrap alone
const BOTS_EVERY := 30
const LATE := 600 # ticks after someone came in within which their own cards still count
const SLOWEST := 30 # ticks of round trip that are waited for before a purchase counts

signal changed ## `view` is new.
signal bought ## Whoever sits here owns something else.

var game: Node
var rules: Rules ## Server only.
## id -> [scrap (-1 unknown), items, cards, can undo, what each slot would sell for ([] for others)]: what this
## machine may know.
var view := {}
var sets := {} ## hero key -> points: this machine's own cards, those of the preset in use.
var presets := Presets.new()
var file := "user://presets.json" ## "" for scripted runs: nothing is read or written.

var _round_rules: RoundRules
var _server: RefCounted
var _worn := {} # id -> {hero, cards, posted, since}
var _known := {} # id -> [items, cards] as everyone may know them
var _sent := {} # peer -> the view last sent
var _was := -1 # phase


func _ready() -> void:
	game.happened.connect(_on_event)
	Session.player_added.connect(func(p: Player) -> void:
		if p.is_local and Session.client:
			_sets.rpc_id(1, sets))
	Session.cleared.connect(func() -> void:
		reset()
		presets.forget_used()
		read_sets())


func reset() -> void:
	rules = null
	_round_rules = null
	_server = null
	_worn = {}
	_known = {}
	_sent = {}
	_was = -1
	if view:
		view = {}
		changed.emit()


# ---- the server's tick

## After the round has stepped.
func step() -> void:
	if not game.rules or not Session.server:
		return
	if _round_rules != game.rules:
		reset()
		_round_rules = game.rules
		rules = Rules.new()
	if _server != Session.server:
		_server = Session.server
		_server.deeds.earned.connect(func(id: int, kind: String, amount: float) -> void: _pay(id, kind, amount))
		_server.healed.connect(func(i: Dictionary) -> void: _pay(i.healer, "healed", i.amount))
	_members()
	var phase: int = game.rules.phase
	if phase == RoundRules.Phase.PLAY:
		_trickle()
	for p: Player in Session.players.values():
		if not may_buy(p, phase):
			rules.leave(p.id)
		elif p.id < 0 and game.bot_heroes and (game.now + p.slot) % BOTS_EVERY == 0 and _chosen(p, phase):
			rules.bot_buys(p.id, _hero_of(p), _foes(p.crew), phase == RoundRules.Phase.PLAY)
		_dress(p, phase)
	_was = phase
	_publish()


func _pay(id: int, kind: String, amount: float) -> void:
	if rules and game.rules and game.rules.phase == RoundRules.Phase.PLAY:
		rules.pay(id, kind, amount)


func _members() -> void:
	for id: int in rules.purses.keys():
		if not Session.players.has(id):
			rules.remove(id)
			_worn.erase(id)
			_known.erase(id)
	for p: Player in Session.players.values():
		if not rules.purses.has(p.id):
			rules.add(p.id, p.crew, p.id < 0)
			_worn[p.id] = {"hero": "", "cards": Cards.ready_made(""), "posted": [], "since": game.now, "heard": false,
					"late": not _before_a_match()}
			if p.is_local:
				for hero: String in sets:
					rules.set_cards(p.id, hero, sets[hero])


## Nobody has been out yet in this match.
func _before_a_match() -> bool:
	return RoundRules.is_shut(game.rules.phase) and game.rules.round_number == 1


func _trickle() -> void:
	var r: RoundRules = game.rules
	for p: Player in Session.players.values():
		var amount := Rules.TRICKLE
		if p.alive and at_work(r, p.global_position):
			amount += Rules.PRESENCE
			var warmth: float = p.kit.mods.warmth() # Thermos, fight or no fight
			if warmth > 0.0 and _server:
				_server.heal(p, warmth / 60.0 * p.kit.mods.healed(game.now))
		rules.give(p.id, amount / 60.0)
		if p.kit.stopped > 0.0:
			if p.hero.charge_per_stopped > 0.0:
				rules.pay(p.id, "stopped", p.kit.stopped / p.hero.charge_per_stopped)
				if _server:
					_server.kept.emit(p.id, p.kit.stopped / p.hero.charge_per_stopped)
			p.kit.stopped = 0.0


static func at_work(r: RoundRules, at: Vector3) -> bool:
	if r.holder < 0:
		return MapData.on_point(at)
	return Vector2(at.x - r.cart_pos.x, at.z - r.cart_pos.z).length() <= Tuning.CART_REACH


func _on_event(e: Dictionary) -> void:
	if e.type == "match_start":
		_offer_again.call_deferred() # once the new match stands
	if not rules:
		return
	match e.type:
		"match_start":
			rules.new_match()
			for worn: Dictionary in _worn.values():
				worn.late = false
		"captured", "stolen":
			rules.pay_crew(e.crew, Rules.OBJECTIVE)
		"round_end":
			for crew in 2:
				rules.pay_crew(crew, Rules.ROUND_WON if e.winner == crew else Rules.ROUND_LOST)


## A new match: what was changed here while the loadout was shut was not heard, so say it all again.
func _offer_again() -> void:
	if Session.client and Session.local:
		_sets.rpc_id(1, sets)
	elif rules and Session.local:
		for hero: String in sets:
			_take_set(Session.local, hero, sets[hero])


## While everyone is home, while dead, and in a room of their own.
static func may_buy(p: Player, phase: int) -> bool:
	if phase == RoundRules.Phase.VOTE:
		return true
	if phase != RoundRules.Phase.PLAY:
		return false
	return not p.alive or at_home(p)


static func at_home(p: Player) -> bool:
	var at := p.global_position
	return MapData.in_own_room(p.crew, at) or MapData.base_of(at) == p.crew


## The hero someone plays, or during the vote the one they are looking at.
func _hero_of(p: Player) -> String:
	if game.rules.choosing() and game.picks.rules and game.picks.rules.picks.has(p.id):
		return Heroes.hero(game.picks.rules.picks[p.id].hero).get("key", p.hero.key)
	return p.hero.key


## Whether a bot's hero is settled: what is bought for the one it was only looking at would be wasted.
func _chosen(p: Player, phase: int) -> bool:
	return not game.rules.choosing() or not game.picks.rules or game.picks.rules.picks.get(p.id, {}).get("locked", true)


## The hero keys of the other crew, as they play them now.
func _foes(crew: int) -> Array:
	var out := []
	for q: Player in Session.players.values():
		if q.crew != crew:
			out.append(q.hero.key)
	return out


## Tells their kit what they own, on their own machine too, from a command in the near future on.
func _dress(p: Player, phase: int) -> void:
	var worn: Dictionary = _worn[p.id]
	var starts := _was == RoundRules.Phase.VOTE and phase == RoundRules.Phase.PLAY
	if worn.hero != p.hero.key or starts:
		worn.hero = p.hero.key
		worn.cards = rules.cards(p.id, p.hero.key) if p.id > 0 or game.bot_heroes else PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0])
	var now := [p.hero.key, rules.purses[p.id].items.duplicate(), worn.cards]
	if now == worn.posted or worn.posted.is_empty() and p.kit.mods.items == now[1] and p.kit.mods.cards == now[2]:
		return
	worn.posted = now
	# far enough ahead that their own machine hears of it before it gets there, and never before the last one
	var from: int = maxi(game.now + Session.things.notice + mini(SLOWEST, ceili(_server.round_trip(p))), worn.get("from", 0) + 1)
	worn.from = from
	p.kit.mods.plan(from, now[1], now[2])
	if p.id > 1 and p.id in multiplayer.get_peers():
		_plan.rpc_id(p.id, from, now[1], now[2])
	if p.is_local:
		bought.emit()


## Cards are chosen before a match's doors first open, and are fixed from then on. Somebody who comes later
## has until they lock a hero, and their first message counts even if it arrives after that.
func _loadout_open(p: Player) -> bool:
	if not _worn.has(p.id):
		return false
	if _before_a_match():
		return true
	var worn: Dictionary = _worn[p.id]
	if not worn.late:
		return false
	var pick: Dictionary = game.picks.rules.picks.get(p.id, {}) if game.picks.rules else {}
	return not pick.get("locked", true) or not worn.heard


## Their own points for a hero.
func _take_set(p: Player, hero: String, points: PackedByteArray) -> void:
	if _loadout_open(p) and rules.set_cards(p.id, hero, points) and hero == p.hero.key:
		_worn[p.id].cards = points.duplicate()


# ---- telling

func _view_for(crew: int, id: int) -> Dictionary:
	var out := {}
	for p: Player in Session.players.values():
		var purse: Rules.Purse = rules.purses[p.id]
		if p.crew == crew:
			var back := []
			if p.id == id:
				for slot in Items.SLOTS:
					back.append(rules.refund(p.id, slot))
			out[p.id] = [int(purse.scrap), purse.items.duplicate(), _worn[p.id].cards, p.id == id and not purse.done.is_empty(), back]
		else:
			var known: Array = _known.get(p.id, [Items.none(), Cards.ready_made("")])
			out[p.id] = [-1, known[0], known[1], false, []]
	return out


func _publish() -> void:
	if not RoundRules.is_shut(game.rules.phase):
		for id: int in Session.players:
			_known[id] = [rules.purses[id].items.duplicate(), _worn[id].cards]
	var scrap_too: bool = game.now % SCRAP_EVERY == 0
	if Session.local:
		_apply(_view_for(Session.local.crew, Session.local.id))
	for id: int in _sent.keys():
		if not Session.players.has(id):
			_sent.erase(id)
	for id: int in game._people():
		var v := _view_for(Session.players[id].crew, id)
		if _sent.has(id) and (_sent[id] == v or not scrap_too and _owned(_sent[id]) == _owned(v)):
			continue
		_sent[id] = v
		_show.rpc_id(id, v)


static func _owned(v: Dictionary) -> Array:
	var out := []
	for id: int in v:
		out.append([id, v[id].slice(1)])
	return out


func _apply(v: Dictionary) -> void:
	if v == view:
		return
	view = v
	if Session.client: # others' kits are only drawn here, but their bells and lamps are as strong as they say
		for id: int in v:
			var p: Player = Session.players.get(id)
			if p and not p.is_local:
				p.kit.mods.own(v[id][1], v[id][2])
	changed.emit()


@rpc("authority", "call_remote", "reliable")
func _show(v: Dictionary) -> void:
	if game.keep_record:
		game.record.append(["shop", v])
	_apply(v)


@rpc("authority", "call_remote", "reliable")
func _plan(from: int, items: PackedByteArray, cards: PackedByteArray) -> void:
	if Session.local:
		Session.local.kit.mods.plan(from, items, cards)
		bought.emit()


# ---- asking

func buy(index: int) -> void:
	if rules:
		if Session.local:
			_buy_for(Session.local, index)
	elif Session.client and Session.local:
		_buy.rpc_id(1, index)


func sell(slot: int) -> void:
	if rules:
		if Session.local:
			_sell_for(Session.local, slot)
	elif Session.client and Session.local:
		_sell.rpc_id(1, slot)


func undo() -> void:
	if rules:
		if Session.local:
			_undo_for(Session.local)
	elif Session.client and Session.local:
		_undo.rpc_id(1)


## This machine's own points for a hero, kept in the preset in use.
func choose_cards(hero: String, points: PackedByteArray) -> void:
	if not presets.set_points(hero, presets.current(hero), points):
		return
	presets.save()
	_changed(hero)


## Plays this preset for the hero from now on, until the match is over.
func use_preset(hero: String, index: int) -> void:
	presets.use(hero, index)
	_changed(hero)


## A preset was made, changed or marked somewhere else (the heroes page).
func refresh(hero: String) -> void:
	presets.save()
	_changed(hero)


func _changed(hero: String) -> void:
	sets[hero] = presets.points(hero)
	if rules:
		if Session.local:
			_take_set(Session.local, hero, sets[hero])
	elif Session.client and Session.local:
		_sets.rpc_id(1, {hero: sets[hero]})


func _buy_for(p: Player, index: int) -> void:
	if may_buy(p, game.rules.phase) and rules.buy(p.id, index):
		_dress(p, game.rules.phase)
		_publish()


func _sell_for(p: Player, slot: int) -> void:
	if may_buy(p, game.rules.phase) and rules.sell(p.id, slot):
		_dress(p, game.rules.phase)
		_publish()


func _undo_for(p: Player) -> void:
	if may_buy(p, game.rules.phase) and rules.undo(p.id):
		_dress(p, game.rules.phase)
		_publish()


func _asker() -> Player:
	return Session.players.get(multiplayer.get_remote_sender_id()) if rules and Session.server else null


@rpc("any_peer", "call_remote", "reliable")
func _buy(index: int) -> void:
	var p := _asker() if Session.allow() else null
	if p:
		_buy_for(p, index)


@rpc("any_peer", "call_remote", "reliable")
func _sell(slot: int) -> void:
	var p := _asker() if Session.allow() else null
	if p:
		_sell_for(p, slot)


@rpc("any_peer", "call_remote", "reliable")
func _undo() -> void:
	var p := _asker() if Session.allow() else null
	if p:
		_undo_for(p)


@rpc("any_peer", "call_remote", "reliable")
func _sets(theirs: Dictionary) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not Session.allow() or not rules or theirs.size() > Cards.ALL.size():
		return
	if Session.players.has(id) and not rules.purses.has(id): # they came in since the last tick
		_members()
	var p: Player = Session.players.get(id)
	if not p:
		return
	for hero: Variant in theirs:
		if hero is String and theirs[hero] is PackedByteArray:
			_take_set(p, hero, theirs[hero])
	if _worn.has(id):
		_worn[id].heard = true


# ---- asked by the interface

## The view's entry of anyone this machine knows about, [] otherwise.
func of(id: int) -> Array:
	return view.get(id, [])


## Whether whoever sits here may buy now, by what this machine sees.
func open() -> bool:
	var me: Player = Session.local
	return me != null and not game.state.is_empty() and view.has(me.id) and may_buy(me, game.state.phase)


## This machine's points for a hero.
func mine(hero: String) -> PackedByteArray:
	return sets[hero].duplicate() if sets.has(hero) else Cards.ready_made(hero)


# ---- the file

func load_file() -> void:
	presets.path = file
	presets.old_path = "" if file == "" else file.get_base_dir().path_join("cards.json")
	presets.load_file()
	read_sets()


func read_sets() -> void:
	sets = {}
	for hero: String in presets.heroes():
		sets[hero] = presets.points(hero)
