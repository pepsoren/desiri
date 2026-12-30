extends RefCounted
## How good the bots are. One setting of whoever hosts: `--bots=easy`, or Game.bot_level from the menu.
## NAMES is what a list in the settings shows, in that order.

const NAMES := ["easy", "normal", "hard"]
const USUAL := "normal"

var name := USUAL
# Eyes and hands
var reaction := 0.42 # seconds from seeing somebody to shooting at them
var pace := 1.0 # how long a movement of the hand takes, times the usual (hand.gd)
var care := 1.0 # how far off it lands, times the usual
var lag := 0.095 # seconds by which their picture of a moving target trails
var wander := 3.2 # degrees off at first
var steady := 0.36 # share of that left once they have followed someone for `settle`
var settle := 1.3 # seconds
var judge := 0.42 # how wrong they usually are, as a share, about how far somebody who moves will get
var sight := 95.0 # degrees to each side in which they notice somebody
var hearing := 1.0 # share of the distances at which things can be heard
# Head
var notice := 1.0 # times the usual moment before a marker or a line on the floor sinks in
var wits := 0.8 # share of the good moments for an ability that they see
var team := 0.8 # 0 to 1: shoot the same one, wait for each other, fall back together
var nerve := 0.4 # share of health at which they step out of a fight


static func is_name(text: String) -> bool:
	return text in NAMES


static func of(what: String) -> RefCounted:
	var l: RefCounted = new()
	match what:
		"easy":
			l.name = "easy"
			l.reaction = 0.58
			l.pace = 1.25
			l.care = 1.4
			l.lag = 0.14
			l.wander = 5.3
			l.steady = 0.49
			l.settle = 1.8
			l.judge = 0.56
			l.sight = 75.0
			l.hearing = 0.7
			l.notice = 1.6
			l.wits = 0.52
			l.team = 0.35
			l.nerve = 0.3
		"hard":
			l.name = "hard"
			l.reaction = 0.28
			l.pace = 0.84
			l.care = 0.75
			l.lag = 0.04
			l.wander = 2.4
			l.steady = 0.24
			l.settle = 0.8
			l.judge = 0.27
			l.sight = 105.0
			l.hearing = 1.2
			l.notice = 0.7
			l.wits = 1.0
			l.team = 1.0
			l.nerve = 0.45
	return l
