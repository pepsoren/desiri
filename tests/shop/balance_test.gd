extends "res://tests/main/bots_test.gd"
## Whole bot matches that watch the shop: who earns what, who affords what, and whether items win.
## --gear: "both" (as in the game), "none", "one" (only one crew buys and plays cards), "cards" (only one crew
## has cards), "full" (one crew has four things at level 3 and its cards, the other nothing at all: more than a
## match ever pays), "paid" (the same, but the eight levels a match does pay)
## --only=KEY: one crew owns that single item at level 3, the other nothing. --crew=0|1: which crew that is.

const Items := preload("res://abilities/items.gd")
const Cards := preload("res://abilities/cards.gd")
const Rules := preload("res://sim/shop_rules.gd")

var gear := {rounds = [], owned = {}, matches = [], deaths = [0, 0], damage = [0.0, 0.0], salted = 0.0}
var _round_from := {}
var _first := true # the first round of a match
var _began := [0, 0] # levels each crew owned as the round began
var _heard: RefCounted


func _ready() -> void:
	args.merge({gear = "both", only = "", crew = "0"})
	super()


func _physics_process(dt: float) -> void:
	if _ready_to_run and matches < int(args.matches):
		_fit_out()
	super(dt)


func _other(p: Player) -> bool:
	return p.crew != int(args.crew)


## Before every sixty ticks: puts the owned things as this run wants them.
func _fit_out() -> void:
	var rules = game.shop.rules
	if not rules:
		return
	if _heard != Session.server:
		_heard = Session.server
		_heard.deeds.earned.connect(func(id: int, kind: String, amount: float) -> void:
			if kind == "damage":
				gear.damage[Session.players[id].crew] += amount)
	if game.rules and game.rules.phase == RoundRules.Phase.VOTE:
		_began = [0, 0]
		for p: Player in Session.players.values():
			for has: int in rules.purses[p.id].items if rules.purses.has(p.id) else []:
				_began[p.crew] += Items.level_of(has)
	for p: Player in Session.players.values():
		var purse = rules.purses.get(p.id)
		if not purse:
			continue
		var bare: bool = args.gear == "none" or args.only != "" or args.gear in ["one", "full", "paid", "cards"] and _other(p)
		if bare:
			for hero: String in Cards.ALL:
				purse.sets[hero] = PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0])
			purse.items = Items.none()
			purse.scrap = 0.0
		if args.only and not _other(p):
			purse.items = Items.none()
			purse.items[0] = Items.code(Items.find(args.only), 3)
			purse.scrap = 0.0
		elif args.gear in ["full", "paid"] and not _other(p):
			purse.items = _set_for(p, args.gear == "full")
			purse.scrap = 0.0
		elif args.gear == "cards":
			purse.items = Items.none()
			purse.scrap = 0.0


## What their build buys first: the first eight levels of it, or its first four things at level 3.
func _set_for(p: Player, full: bool) -> PackedByteArray:
	var foes := []
	for q: Player in Session.players.values():
		if q.crew != p.crew:
			foes.append(q.hero.key)
	var owned := Items.none()
	for step in 40:
		var index := Rules.advice(owned, p.hero.key, foes)
		if index < 0 or not full and Items.levels(owned) >= 8:
			break
		var slot := Rules.slot_for(owned, index)
		owned[slot] = Items.code(index, 3 if full else Items.level_of(owned[slot]) + 1)
	return owned


func _on_death(victim: int, killer: int) -> void:
	super(victim, killer)
	if Session.players.has(victim):
		gear.deaths[Session.players[victim].crew] += 1
	stats.gear = gear


func _on_event(e: Dictionary) -> void:
	super(e)
	var rules = game.shop.rules
	if not rules:
		return
	if e.type == "round_end":
		var line := []
		for id: int in rules.purses:
			var purse = rules.purses[id]
			var p: Player = Session.players[id]
			var levels := 0
			levels = Items.levels(purse.items)
			line.append([p.hero.key, p.crew, roundi(purse.earned - _round_from.get(id, 0.0)), levels, roundi(purse.earned)])
			_round_from[id] = purse.earned
		gear.rounds.append({winner = e.winner, players = line, began = _began.duplicate(), first = _first})
		_first = false
	elif e.type == "match_end":
		_first = true
		_round_from.clear()
		var sums := [0, 0]
		for id: int in rules.purses:
			for has: int in rules.purses[id].items:
				var at := Items.item(has)
				if at:
					gear.owned[at.key] = gear.owned.get(at.key, 0) + Items.level_of(has)
					sums[Session.players[id].crew] += Items.level_of(has)
		gear.matches.append({winner = e.winner, levels = sums})
	stats.gear = gear
