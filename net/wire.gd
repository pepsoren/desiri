extends RefCounted
## Packs commands and snapshots into bytes. Everything read here may come from a cheater.

const Command := preload("res://net/command.gd")

const POS_STEP := 1.0 / 128.0 # metres; reaches 256 m from the middle
const TURN := TAU / 65536.0
const HALF_TURN := PI / 65534.0
const VIEW_STEP := 1.0 / 128.0 # ticks

const MAX_COMMANDS := 8 # in one packet: the new one and the ones the server has not confirmed
const PLAYER_BYTES := 14
const OWN_BYTES := 42 # then the pull if there is one, then whatever the abilities need, see Kit.save()
const PULL_BYTES := 21

const ALIVE := 1
const PROTECTED := 2
const RELOADING := 4
const GROUNDED := 8


## Rounds a command to what will arrive, so both sides simulate the same numbers.
static func round_command(c: Command) -> void:
	c.yaw = (roundi(c.yaw / TURN) & 0xFFFF) * TURN
	c.pitch = roundi(clampf(c.pitch, -PI / 2, PI / 2) / HALF_TURN) * HALF_TURN
	c.view = c.tick - clampi(roundi((c.tick - c.view) / VIEW_STEP), -32768, 32767) * VIEW_STEP
	c.frac = roundi(clampf(c.frac, 0, 1) * 255.0) / 255.0


static func round_pos(p: Vector3) -> Vector3:
	return (p / POS_STEP).round() * POS_STEP


## Oldest first, consecutive or not.
static func write_commands(commands: Array) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(5 + commands.size() * 10)
	b.encode_u32(0, commands[-1].tick)
	b[4] = commands.size()
	var o := 5
	for c: Command in commands:
		b[o] = mini(commands[-1].tick - c.tick, 255)
		b[o + 1] = c.buttons & 127 | (Command.MORE if c.buttons > 255 else 0)
		b.encode_u16(o + 2, roundi(c.yaw / TURN) & 0xFFFF)
		b.encode_s16(o + 4, roundi(c.pitch / HALF_TURN))
		o += 6
		if c.buttons > 255:
			b[o] = c.buttons >> 8
			o += 1
		if c.held(Command.FIRE | Command.LOOKING):
			b.encode_s16(o, roundi((c.tick - c.view) / VIEW_STEP))
			b[o + 2] = roundi(c.frac * 255.0)
			o += 3
	b.resize(o)
	return b


## Empty if the packet makes no sense.
static func read_commands(b: PackedByteArray) -> Array:
	var out := []
	if b.size() < 5 or b[4] > MAX_COMMANDS:
		return out
	var last := b.decode_u32(0)
	var o := 5
	for i in b[4]:
		if o + 6 > b.size():
			return []
		var c := Command.new()
		c.tick = last - b[o]
		c.buttons = b[o + 1] & 127
		c.view = c.tick
		var more := b[o + 1] & Command.MORE != 0
		c.yaw = b.decode_u16(o + 2) * TURN
		c.pitch = clampf(b.decode_s16(o + 4) * HALF_TURN, -PI / 2, PI / 2)
		o += 6
		if more:
			if o + 1 > b.size():
				return []
			c.buttons |= b[o] << 8 & (Command.ABILITIES | Command.LOOKING)
			o += 1
		if c.held(Command.FIRE | Command.LOOKING):
			if o + 3 > b.size():
				return []
			c.view = c.tick - b.decode_s16(o) * VIEW_STEP
			c.frac = b[o + 2] / 255.0
			o += 3
		out.append(c)
	return out


## The part every client gets: tick, count, then each player.
static func write_players(tick: int, players: Array) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(5 + players.size() * PLAYER_BYTES)
	b.encode_u32(0, tick)
	b[4] = players.size()
	var o := 5
	for p in players:
		b[o] = p.slot
		b[o + 1] = (ALIVE if p.alive else 0) | (PROTECTED if p.protected else 0) \
				| (RELOADING if p.is_reloading() else 0) | (GROUNDED if p.grounded else 0) | ((p.life & 15) << 4)
		b.encode_s16(o + 2, clampi(roundi(p.global_position.x / POS_STEP), -32768, 32767))
		b.encode_s16(o + 4, clampi(roundi(p.global_position.y / POS_STEP), -32768, 32767))
		b.encode_s16(o + 6, clampi(roundi(p.global_position.z / POS_STEP), -32768, 32767))
		b.encode_u16(o + 8, roundi(p.yaw / TURN) & 0xFFFF)
		b.encode_s8(o + 10, clampi(roundi(p.pitch / (PI / 2) * 127.0), -127, 127))
		b[o + 11] = clampi(ceili(float(p.health) / p.hero.health_step), 0, 255)
		b[o + 12] = p.kit.act()
		b[o + 13] = p.kit.shown()
		o += PLAYER_BYTES
	return b


## The part only its owner gets: the exact state after command `ack`, to check the prediction against.
static func write_own(ack: int, state: Array) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(OWN_BYTES)
	b.encode_s32(0, ack)
	for i in 3:
		b.encode_float(4 + i * 4, state[0][i])
		b.encode_float(16 + i * 4, state[1][i])
	b[28] = int(state[2])
	b[29] = state[3]
	b.encode_s32(30, state[4])
	b.encode_s32(34, state[5])
	b[38] = int(state[6])
	b[39] = state[7]
	b[40] = 255 if state[9] < 0 else clampi(state[9] - ack, 0, 254)
	var to: Vector3 = state[10][0]
	b[41] = int(to != Vector3.INF) | int(state[11]) << 1 | int(state[12]) << 2 # being pulled, the jump key, thrown
	if b[41] & 1:
		b.resize(OWN_BYTES + PULL_BYTES)
		for i in 3:
			b.encode_float(OWN_BYTES + i * 4, to[i])
		b.encode_double(OWN_BYTES + 12, state[10][1])
		b[OWN_BYTES + 20] = state[10][2] + 1
	b.append_array(state[8])
	return b


static func read_own(b: PackedByteArray, o: int) -> Array:
	var p := Vector3(b.decode_float(o + 4), b.decode_float(o + 8), b.decode_float(o + 12))
	var v := Vector3(b.decode_float(o + 16), b.decode_float(o + 20), b.decode_float(o + 24))
	var ack := b.decode_s32(o)
	var safe := b[o + 40]
	var pull := [Vector3.INF, 0.0, -1]
	var kit := o + OWN_BYTES
	if b[o + 41] & 1 and b.size() >= kit + PULL_BYTES:
		pull = [Vector3(b.decode_float(kit), b.decode_float(kit + 4), b.decode_float(kit + 8)), b.decode_double(kit + 12), b[kit + 20] - 1]
		kit += PULL_BYTES
	return [p, v, b[o + 28] != 0, b[o + 29], b.decode_s32(o + 30), b.decode_s32(o + 34), b[o + 38] != 0, b[o + 39], b.slice(kit),
			-1 if safe == 255 else ack + safe if safe > 0 else 0, pull, b[o + 41] & 2 != 0, b[o + 41] & 4 != 0]
