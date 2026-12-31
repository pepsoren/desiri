extends RefCounted
## A crew must learn nothing about the other crew's vote or route until that crew holds the cart.

const DT := 0.25
const KEYS := ["phase", "time_left", "round", "scores", "doors_open", "my_votes", "my_route",
	"enemy_route", "holder", "holder_route", "first_captor", "capture_crew", "capture", "steal",
	"cart_pos", "cart_xform", "cart_moving", "fought", "at_cart", "path_crew", "progress", "overtime", "grace", "tunnels_open",
	"enemy_tunnels_open", "result", "match_winner"]


func run(c: RefCounted, _tree: SceneTree) -> void:
	c.group = "secrecy"
	var phases := {}
	var steals := 0
	var compared := 0
	for seed_value in 60:
		var me: int = seed_value % 2
		var enemy := 1 - me
		var script := RandomNumberGenerator.new()
		script.seed = seed_value + 1000
		# Two games that differ only in what the enemy votes.
		var a := RoundRules.new(seed_value)
		var b := RoundRules.new(seed_value)
		if seed_value % 3 == 0: # near the end of a match, so match end happens too
			a.scores = [4, 4]
			b.scores = [4, 4]
		var held := false
		var same := true
		var goals := [0, 0]
		for tick in 2400:
			if tick % 24 == 0:
				goals = [script.randi_range(0, 3), script.randi_range(0, 3)]
			var players := []
			for crew in 2:
				var pos := Vector3(60, 0, 20)
				if goals[crew] == 1:
					pos = Vector3(0, 0.4, 0)
				elif goals[crew] >= 2:
					pos = a.cart_pos
				for i in 2:
					players.append({"id": crew * 10 + i, "crew": crew, "pos": pos,
						"alive": script.randf() > 0.1, "bot": i == 1})
			if a.phase == RoundRules.Phase.VOTE and tick % 4 == 0:
				var mine := script.randi_range(0, 2)
				var id := me * 10
				a.cast_vote(id, me, mine)
				b.cast_vote(id, me, mine)
				var theirs := script.randi_range(0, 2)
				a.cast_vote(enemy * 10, enemy, theirs)
				b.cast_vote(enemy * 10, enemy, (theirs + 1 + script.randi_range(0, 1)) % 3)
			a.step(DT, players)
			b.step(DT, players)
			if a.phase == RoundRules.Phase.VOTE:
				held = false
			if a.holder == enemy:
				held = true
			for e in a.take_events():
				if e.type == "stolen":
					steals += 1
				c.that(not e.has("route") and not e.has("routes"), "event %s carries no route" % e.type)
			b.take_events()
			for crew in 2:
				var s := a.public_state(crew)
				phases[s.phase] = true
				for key: String in s:
					if key not in KEYS:
						c.that(false, "unexpected key %s" % key)
				for id: int in s.my_votes:
					if id / 10 != crew:
						c.that(false, "crew %d sees vote of %d" % [crew, id])
			var mine_view := a.public_state(me)
			if not held:
				c.that(mine_view.enemy_route == -1, "seed %d: enemy route shown before they held it" % seed_value)
				if same:
					same = mine_view == b.public_state(me)
					c.that(same, "seed %d tick %d: the enemy's vote changed what crew %d sees" % [seed_value, tick, me])
					compared += 1
			else:
				c.that(mine_view.enemy_route == a.routes[enemy], "enemy route shown once held")
				# from here the two games may honestly differ, until the next round
				b = null
				b = _copy_after(a)
				same = false
			if a.phase == RoundRules.Phase.VOTE and b.phase != RoundRules.Phase.VOTE:
				b = _copy_after(a)
			if a.phase == RoundRules.Phase.VOTE and tick % 4 == 3 and not same:
				same = a.public_state(me) == b.public_state(me)
	c.that(phases.size() == 4, "all four phases seen: %s" % [phases.keys()])
	c.that(steals > 20, "steals happened: %d" % steals)
	c.that(compared > 20000, "compared %d states" % compared)


## A full copy of a game, random streams included.
func _copy_after(a: RoundRules) -> RoundRules:
	var b := RoundRules.new(0)
	for p: Dictionary in a.get_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			var v: Variant = a.get(p.name)
			if p.name == "_rng":
				var rngs: Array[RandomNumberGenerator] = []
				for r: RandomNumberGenerator in v:
					var n := RandomNumberGenerator.new()
					n.seed = r.seed
					n.state = r.state
					rngs.append(n)
				b.set(p.name, rngs)
			elif v is Array or v is Dictionary:
				b.set(p.name, v.duplicate(true))
			else:
				b.set(p.name, v)
	return b
