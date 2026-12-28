extends "res://abilities/ability.gd"
## Anka's ultimate, Restart: her mechanical heart can be started again. Alive the key only clicks. Just killed she has
## four seconds for it; pressed, she lies for two more, where nobody can hurt or stop her, and stands up with a blast
## round her, magnet and charge ready again. The one who killed her keeps the kill: to the round she was dead and has another life.
##
## The server alone gives her the four seconds (Kit.memory LEFT, in on_owner_died) and takes them away, so a machine
## that presses without them has pressed nothing. From there it is her predicted state like any wind-up: charge goes as
## it ends, and with it Player.alive and life change on both machines on the same command.

const State := preload("res://abilities/anka_state.gd")
const Kit := preload("res://abilities/kit.gd")
const Burst := preload("res://abilities/azza_burst.gd")
const Ground := preload("res://abilities/ground.gd")
const Magnet := preload("res://abilities/anka_magnet.gd")
const Wire := preload("res://net/wire.gd")

const COST := 150.0 # seconds
const HEALTH := 240
const DAMAGE := 50
const EDGE := 25
const WIDE := 6.0 # metres
const PUSH := 4.0
const UNDER := 6.0 # metres below her at which there still has to be a floor to stand on
const HEART := 1.2 # metres over her feet


func _init() -> void:
	title = "Restart"
	windup = State.RESTART
	no_return = State.RESTART + 1 # nothing stops it
	cost = seconds(COST)
	refusal = ""
	dull = "anka_click"
	sound = "anka_restart"
	sound_everywhere = true


func can_start(_p: Node, _c: RefCounted) -> bool:
	return false # alive


func rises(kit: RefCounted) -> bool:
	return kit.phase[slot] == Phase.WINDUP


static func can_press(kit: RefCounted) -> bool:
	return kit.memory[State.LEFT] > 0


func when_down(p: Node, c: RefCounted) -> void:
	if p.kit.phase[slot] == Phase.WINDUP or p.kit.memory[State.LEFT] <= 0:
		return
	p.kit.memory[State.LEFT] -= 1
	if c.held(Kit.BUTTONS[slot]):
		p.kit.memory[State.LEFT] = 0
		p.kit.phase[slot] = Phase.WINDUP
		p.kit.left[slot] = windup
		p.kit.moments.append([slot, Moment.START])


## Up: the same person where they fell, another life.
func predicted(p: Node, c: RefCounted, moment: Moment) -> void:
	if moment != Moment.LAND:
		return
	var down := Ground.ray(p.get_world_3d().direct_space_state, p.global_position + Vector3(0, 0.3, 0), p.global_position - Vector3(0, UNDER, 0))
	if down:
		p.global_position = Wire.round_pos(down.position) + Vector3(0, 0.01, 0)
	p.velocity = Vector3.ZERO
	p.grounded = down.size() > 0
	p.alive = true
	p.life = (p.life + 1) % 16
	p.yaw = c.yaw
	p.pitch = c.pitch
	p.safe_until = 0
	p.from_room = false
	p.ammo = 0
	p.reload_end = -1
	for other: int in [Kit.ALT, Kit.ONE]: # and with both of her hands' work ready again
		p.kit.phase[other] = Phase.READY
		p.kit.left[other] = 0
	p._agree()


func after_move(p: Node, _c: RefCounted) -> void:
	p.kit.memory[State.LEFT] = 0 # alive, however that came about


func on_death(kit: RefCounted) -> void:
	kit.memory[State.LEFT] = 0


## Just killed and charged: the four seconds. Not when she fell off the map, nor outside of play.
func on_owner_died(server: RefCounted, p: Node) -> void:
	if not server.charging or p.kit.charge < p.kit.mods.cost(self) or p.global_position.y < MapData.low():
		return
	if not Ground.ray(p.get_world_3d().direct_space_state, p.global_position + Vector3(0, 0.3, 0), p.global_position - Vector3(0, UNDER, 0)):
		return
	p.kit.memory[State.LEFT] = State.WINDOW


## The round is over: so is this.
func serve(server: RefCounted, p: Node) -> void:
	if server.charging or p.alive:
		return
	p.kit.memory[State.LEFT] = 0
	if p.kit.phase[slot] == Phase.WINDUP:
		p.kit.phase[slot] = Phase.READY
		p.kit.left[slot] = 0


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, _eye: Vector3) -> void:
	var now: int = server.now()
	if moment == Moment.START:
		server.tell_back(p, now + State.RESTART)
		server.tell("anka_restart", [p.slot, p.global_position])
		server.acted.emit({ability = "restart", player = p.id, tick = c.tick})
	elif moment == Moment.LAND:
		server.stand_up(p, HEALTH + p.kit.mods.card("second_wind"))
		var at: Vector3 = p.global_position + Vector3(0, HEART, 0)
		var got := Burst.burst(server, p, at, WIDE, func(far: float, _direct: bool) -> int: return roundi(lerpf(DAMAGE, EDGE, clampf(far / WIDE, 0.0, 1.0))),
				null, now, now - 1.0, now)
		for id: int in got.hit:
			Magnet.push(p.global_position, server.session().players[id], PUSH)
		server.tell("anka_rise", [p.slot, p.global_position, got.hit.size()])
		server.acted.emit({ability = "rise", player = p.id, tick = c.tick, hit = got.hit, objects = got.objects})


func other_sounds() -> PackedStringArray:
	return ["anka_click", "anka_beat", "anka_restart", "anka_rise", "anka_ready"]
