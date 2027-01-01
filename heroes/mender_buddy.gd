extends Node3D
## Pinto on his own, away from Jubal: running to where he was sent, jumping in, going off and coming back.
## abilities/mender_view.gd makes one for every run and calls follow() once a drawn frame.

const Fetch := preload("res://abilities/mender_fetch.gd")
const Ground := preload("res://abilities/ground.gd")
const Creature := preload("res://heroes/mender_creature.gd")
const Desiri := preload("res://desiri_look/look.gd")
const Look := preload("res://desiri_look/look.gd")

const STRIDE := 3.6 # metres he covers in one
const SPLAYED := 0.30 # seconds he stays where he went off
const UP := 0.20 # and takes to be back on the shoulder
const BLIND := 1.25 # metres over the ground he leaves from, off an arm
const AHEAD := 1.9 # and in front of who sent him
const DOWN := 0.34 # seconds until he is on the ground

var run: RefCounted ## the Thing, see abilities/mender_fetch.gd

var pinto := Creature.new()
var _clock := 0.0
var _last := -1.0
var _far := 0.0 # metres run
var _was := Vector3.INF
var _floor := INF
var _yaw := 0.0
var _rim_for: Node


func _ready() -> void:
	top_level = true
	pinto.player = _owner()
	add_child(pinto)
	add_child(Look.under(0.6))


func _owner() -> Node:
	return Session.by_slot(run.owner)


func follow(now: float) -> void:
	var p := _owner()
	if p and p != _rim_for:
		_rim_for = p
		pinto.set_rim(Desiri.rim(p.friendly))
	var dt := clampf((now - _last) / 60.0, 0.0, 0.1) if _last >= 0.0 else 0.0
	_last = now
	_clock += dt
	if now < run.lands:
		_out(now, dt)
	else:
		_home(now, dt, p)


## There: off the arm onto the ground, at a gallop, and the last bit in one jump.
func _out(now: float, dt: float) -> void:
	var here := Fetch.place(run, now)
	var at: Vector3 = here.at
	var way: Vector3 = run.pos - Fetch.start(run)
	if Vector2(way.x, way.z).length() > 0.1:
		_yaw = atan2(-way.x, -way.z)
	var since: float = (now - run.born) / 60.0
	var left: float = (run.lands - now) / 60.0
	var off := clampf(1.0 - since / DOWN, 0.0, 1.0)
	if left > 0.0 and way.length() > 0.5: # he left it with a jump that carries him a little way
		at += Vector3(way.x, 0, way.z).limit_length(1.0) * minf(AHEAD, way.length() * 0.5) * smoothstep(0.0, 0.8, minf(1.0, left / 0.8)) * maxf(0.0, 1.0 - since / 0.8)
	var leap: float = Fetch.LEAP / 60.0
	var on := _ground(at, dt)
	var high: float = maxf(here.up, BLIND * (1.0 - (1.0 - off) * (1.0 - off)) if left > leap else 0.0)
	_place(Vector3(at.x, on + high, at.z), dt)
	var pose: Creature.Pose
	if left < leap:
		var k := 1.0 - left / leap
		pose = pinto.leaping(smoothstep(0.35, 0.95, k), _clock)
	else:
		pose = pinto.running(_far / STRIDE)
		if off > 0.0:
			pose = pose.lerped(pinto.leaping(0.0, _clock), smoothstep(0.0, 0.4, off))
	pinto.apply(pose, dt)


## Bare of quills, splayed out for a moment, then back to him as fast as he can and up.
func _home(now: float, dt: float, p: Node) -> void:
	var since: float = (now - run.lands) / 60.0
	var whole: float = maxf(0.5, (run.gone - run.lands) / 60.0)
	pinto.there = 0.0
	var at: Vector3 = run.pos
	if since < SPLAYED or not p or not is_instance_valid(p):
		_place(Vector3(at.x, _ground(at, dt), at.z), dt)
		var k := smoothstep(SPLAYED * 0.45, SPLAYED, since)
		pinto.apply(pinto.burst(_clock).lerped(pinto.standing(_clock, 0.10), k), dt)
		return
	var to: Vector3 = p.view.global_position
	var s := clampf((since - SPLAYED) / (whole - SPLAYED), 0.0, 1.0)
	var e := s * s * (3.0 - 2.0 * s) * 0.6 + s * 0.4
	var spot := at.lerp(to, e)
	var way := to - at
	if Vector2(way.x, way.z).length() > 0.5:
		_yaw = lerp_angle(_yaw, atan2(-way.x, -way.z), 1.0 - exp(-14.0 * dt))
	var up := smoothstep(0.0, UP, since - (whole - UP))
	var on := _ground(spot, dt)
	_place(Vector3(spot.x, lerpf(on, to.y + 1.15, up) + 0.25 * sin(up * PI), spot.z), dt)
	var pose := pinto.running(_far / STRIDE)
	if up > 0.0:
		pose = pose.lerped(pinto.leaping(0.0, _clock), up)
	pinto.apply(pose, dt)


func _place(at: Vector3, _dt: float) -> void:
	if _was != Vector3.INF:
		_far += minf(1.0, Vector2(at.x - _was.x, at.z - _was.z).length())
	_was = at
	global_transform = Transform3D(Basis(Vector3.UP, _yaw), at)


## The floor under him: the straight line he runs along goes through every rise.
func _ground(at: Vector3, dt: float) -> float:
	var hit := Ground.ray(get_world_3d().direct_space_state, at + Vector3(0, 1.4, 0), at - Vector3(0, 3.0, 0), true)
	var y: float = hit.position.y if hit else at.y
	_floor = y if _floor == INF or absf(y - _floor) > 2.0 else lerpf(_floor, y, 1.0 - exp(-22.0 * dt))
	return _floor


func mouth() -> Vector3:
	return pinto.mouth()
