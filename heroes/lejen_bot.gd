extends RefCounted
## What a bot does as Lejen: shoots from the middle distance, empties the gun into whoever comes close, walks into a
## fight it means to win (or when it is being held or slowed), and takes all hands when two are in sight, or one that
## matters. With all hands out it clicks, and walks with them if it can.

const Command := preload("res://net/command.gd")
const Kit := preload("res://abilities/kit.gd")
const Player := preload("res://player/player.gd")
const State := preload("res://abilities/lejen_state.gd")

const CLOSE := 6.5 # metres: Empty the gun
const WALK_FROM := 20.0 # metres to who it walks at
const HANDS_FROM := 24.0
const THINK := 8 # ticks between ideas
const CLICK := 5 # ticks down, and as many up

var suits := Vector3(6, 13, 26) # metres to an enemy: at least, best, at most


## After the brain has filled in its own idea of the command. Returns the move.
func step(p: Player, c: Command, brain: RefCounted, move: Vector3) -> Vector3:
	var target: Player = brain._target
	var fresh: bool = target != null and target.alive and c.tick - brain._last_seen < 30
	var far := target.global_position.distance_to(p.global_position) if fresh else INF
	if State.all_hands(p.kit):
		if c.tick / CLICK % 2 == 1:
			c.buttons &= ~Command.FIRE
	elif fresh and far <= CLOSE and p.ammo >= 3 and p.kit.can_use(Kit.ALT) and c.buttons & Command.FIRE:
		c.buttons |= Command.ALT
	if (c.tick + p.slot) % THINK == 0 and brain.awake():
		_think(p, c, brain, far)
	return move


func _think(p: Player, c: Command, brain: RefCounted, far: float) -> void:
	var seen := 0
	for q: Player in Session.players.values():
		if q.crew != p.crew and q.alive and not q.protected and brain.knows(q, 60) \
				and q.global_position.distance_to(p.global_position) < HANDS_FROM and brain._sees(p, q):
			seen += 1
	if p.kit.can_use(Kit.ULTIMATE) and far < HANDS_FROM and seen >= (1 if brain.big(p.global_position) else 2) and p.health > p.hero.health * 0.4:
		c.buttons |= Command.ULTIMATE
		brain.call_big(p.global_position)
		return
	if not p.kit.can_use(Kit.ONE):
		return
	var stuck: bool = p.kit.status[Kit.HELD] > 20 or p.kit.status[Kit.SLOW] > 40
	var in_it: bool = far < WALK_FROM and c.tick - brain._hurt_at < 60
	if stuck and seen > 0 or in_it and p.health > p.hero.health * 0.3 or State.all_hands(p.kit) and far < HANDS_FROM:
		c.buttons |= Command.ABILITY_1
