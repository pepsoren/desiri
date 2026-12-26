extends RefCounted
## A scripted average person, to measure the levels against: always the same, whatever level the bots around it have.
## Reacts in 250 ms, sees what a screen shows (about 52 degrees to each side), trails a moving target by 120 ms and is
## off by two to four degrees at first and one and a half once used to how they move. It walks and uses its
## abilities as the bots do, a little less attentive to its crew.

const Brain := preload("res://bots/brain.gd")
const Level := preload("res://bots/level.gd")

var _brain: Brain
var _level: RefCounted


func setup(brain: Brain, _seed: int) -> void:
	_brain = brain
	_level = Level.new()
	_level.name = "person"
	_level.reaction = 0.25
	_level.turn = 420.0
	_level.ease = 0.24
	_level.lag = 0.12
	_level.wander = 3.6
	_level.steady = 0.42
	_level.settle = 1.0
	_level.sight = 52.0
	_level.hearing = 1.0
	_level.notice = 1.0
	_level.wits = 0.7
	_level.team = 0.4
	_level.nerve = 0.35


func think(p: Node, c: RefCounted) -> void:
	_brain.level = _level # the crew gives everyone its own with every order
	_brain.think(p, c)
