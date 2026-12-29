extends "res://main/lobby.gd"
## The lobby, with people who sit in it without a machine behind them. gather() is counted.

var gathered := 0


func gather() -> void:
	gathered += 1
	super()
	changed.emit()


## `others` are [name, crew, hero]. This machine's player leads unless `led_by` says somebody else.
func fill(my_hero: String, others: Array, led_by := 1) -> void:
	on = true
	var mine: String = game.my_name
	people = {1: {"name": mine, "crew": 0, "hero": my_hero}}
	for i in others.size():
		people[i + 2] = {"name": others[i][0], "crew": others[i][1], "hero": others[i][2]}
	leader = led_by
	if map == "":
		map = "hill"
		bots = "usual"
	changed.emit()
