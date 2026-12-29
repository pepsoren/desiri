extends Node
## Stands in for the `Meet` autoload (net/meet.gd, see BUILD.md) in tests and pictures: nothing is sent anywhere.
## `answer` is what join() says after `takes` seconds; `calls` keeps what was asked.

signal changed

enum State {OFF, LOOKING, THERE, AWAY}

var state := State.THERE
var looking := false
var games: Array = []
var playing := 12
var code := ""
var listed := true
var way := ""
var answer := ""
var takes := 0.0
var calls := []
var _trip := 0


## The five games of the drawing.
func fill() -> void:
	games = []
	for g: Array in [["KTMR", "Rune", "hill", 4, 3, false], ["LNAA", "Lena", "city", 2, 1, false],
			["TBIQ", "Tobi", "hill", 5, 3, true], ["NRZB", "Noor", "city", 4, 4, true], ["SMWE", "Sam", "hill", 1, 0, false]]:
		var game := {"code": g[0], "host": g[1], "map": g[2], "bots": "usual", "people": g[3] + g[4], "places": 10,
				"playing": g[5], "old": false, "crews": [g[3], g[4]]}
		if g[5]:
			game.score = [2, 1] if g[1] == "Tobi" else [0, 0]
		games.append(game)
	changed.emit()


func host(on_list: bool, quiet := false) -> Error:
	calls.append(["host", on_list, quiet])
	return OK


func join(with: String) -> String:
	calls.append(["join", with])
	_trip += 1
	var mine := _trip
	if takes > 0:
		await get_tree().create_timer(takes).timeout
	return answer if mine == _trip else "Stopped"


func stop_joining() -> void:
	_trip += 1
	calls.append(["cancel"])


func invite_code() -> String:
	return "desiri1:" + code if code else ""
