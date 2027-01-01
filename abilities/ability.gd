extends RefCounted
## One ability: its timing and what it does. Heroes make one of these per slot and set the numbers.
##
## Phases: READY -> WINDUP -> ACTIVE -> RECOVER -> WAITING -> READY. A phase of 0 ticks is skipped.
## Everything that runs inside Player.step() (can_start, over, on_step, touch, takes) also runs as a guess on
## the owner's machine and again in reconciliation, so it may only use the player's own state, the command,
## the fixed map and Things. on_server() is where the server alone decides what happened to others.

enum Phase { READY, WINDUP, ACTIVE, RECOVER, WAITING }
enum Moment { START, LAND, END, BREAK, BEAT } ## LAND: the wind-up is over. BREAK: it was cut off. BEAT: see beats()

const TICKS := 60

var slot := 0 # set by Hero
var title := "" # its name. The key is the player's, see player/binds.gd
var windup := 0 # ticks
var sound_at_once := false # no wind-up, and its sound is heard as it begins (else sounds() says when)
var active := 0 # ticks at most; over() can end it sooner
var recover := 0 # ticks before anything else can start
var wait := 0 # ticks from the end until it is ready again, also after it was cut off
var on_release := false # starts when the key is let go; held, it shows where it will go
var free_hands := false # other things can be done while it is active
var not_while: Array[int] = [] # slots whose ACTIVE phase keeps this one from starting
var no_return := 0 # with this many ticks of wind-up left, death or a stagger no longer stops it
var needs_view := false # LAND is judged against the picture the player had: send it along
var cost := 0 # ultimate charge, in ticks of play
var passive := false # no key starts it: it only lives in serve() and its Thing
var weapon := false # counts as a weapon, like slot 0: no stagger takes it away, other keys may drop it
var attacks := false # using it is fighting, whether it hits or not: no health comes back by itself for a while
var shield := 0.0 # metres: while active, enemy shots from further out stop here
var catches := false # held up, it takes the other crew's ranged basic attacks out of the air: see catching()
var takes_along := false # while active it takes one of the other crew along with its user: see carrying()
var breaks := false # a weapon whose wind-up a stagger does cut off
var windup_speed := 1.0 # share of normal speed while it winds up
var windup_holds_fire := false # the gun cannot be shot while it winds up
var still_windup := false # the player stands still while it winds up
var still_active := false # and while it is active
var braced := false # while it is active no gun fires and no hole takes them, as in a wind-up
var shoots := "" # its shots that hit at once are drawn and heard as this, "" for those of the hero's gun
var ends_on_death := false # an ACTIVE phase that dying ends
var every_command := false # on_command() is called for it
var early := 0 # ticks a short press waits for it, when it comes just before it is ready; see player/keyboard.gd
var refusal := "NO ROOM" # said when can_start() refused, "" for nothing. See why_not()
var dull := "" # the sound of a refusal that says nothing, once a press
var sound := "" # what others hear as it winds up or, without a wind-up, begins: "" for the slot's usual, "none" if it makes its own
var sound_everywhere := false # and whether all hear it wherever they are

# Its shots that take time to arrive, see flight.gd
var shot_radius := 0.0 # metres they are wide beyond a line, against people and things
var shot_held := false # judged no further than their shooter's own commands have come, so that they can still end them
var shot_left := "bolt_fire" # the sound and the flash as one leaves
var shot_met := "bolt_hit" # what is drawn where a screen stops one, "" for nothing
var shot_met_sound := "bolt_hit" # and what is heard there, "" for nothing
var shot_bursts := false # one that meets nothing bursts at the end of its way all the same
var shot_from_drawn := false # it is drawn leaving the very place its hero's body calls muzzle(), wherever that is
var shot_met_body := "" # what is heard there instead when it was somebody's body, "" for the same
var shot_passes := "" # and as one goes close by your head
var shot_hum := "" # the loop heard where it is, for as long as it flies: ui/sound_list.gd LOOPS

# If it puts a Thing in the world
var thing_solid := false # a standing wall nobody and no shot passes
var thing_radius := 0.0
var thing_height := 0.0
var thing_target := false # the other crew can shoot and hit it: guns, blows, arcs and bursts. It never blocks walking
var thing_view := "" # script that draws it, see abilities/things_view.gd
var world_look := "" # script that draws all that the hero's abilities put in the world, made once
var no_bell := false # a bell cannot be dropped on it
var thing_screen := false # the other crew's shots, blows and throws stop on it and hurt it; nobody walking does


static func seconds(s: float) -> int:
	return roundi(s * TICKS)


# ---- for one whose timing or key is not always the same

## Ticks of its wind-up and of the pause after it, where they differ from time to time.
func windup_ticks(_kit: RefCounted) -> int:
	return windup


func recover_ticks(_kit: RefCounted) -> int:
	return recover


## Whether it is on its key just now: one of two that share a key by a side, say. Off it, it cannot be
## started and is not shown.
func keyed(_kit: RefCounted) -> bool:
	return true


## {title, icon}: what its key shows just now instead of the usual, empty for the usual.
func face(_p: Node) -> Dictionary:
	return {}


## Seconds left on whatever else is on this key, shown small on it. 0 for nothing.
func beside(_p: Node) -> float:
	return 0.0


## Inside step(): this player's waits run faster, and `ticks` of one go by on top of this command's own.
func hasten(kit: RefCounted, ticks: int) -> void:
	if kit.phase[slot] == Phase.WAITING:
		kit.left[slot] = maxi(1, kit.left[slot] - ticks)


## Extra conditions. Called once, on the tick it would start.
func can_start(_p: Node, _c: RefCounted) -> bool:
	return true


## Ends ACTIVE early.
func over(_p: Node, _c: RefCounted) -> bool:
	return false


## Inside step(), while ACTIVE with `left` ticks to go: true for a tick on which it does something (Moment.BEAT).
func beats(_left: int) -> bool:
	return false


## Inside Player.step(), for each step of this ability in that command, as it happens.
func predicted(_p: Node, _c: RefCounted, _moment: Moment) -> void:
	pass


## The same, but once all abilities have had their step in that command, and before moving.
func on_step(_p: Node, _c: RefCounted, _moment: Moment) -> void:
	pass


## Inside step(): a pull this ability started has ended, arrived or stopped.
func arrived(_p: Node) -> void:
	pass


## Inside step(): share of normal speed this leaves its user in whatever phase, see Kit.pace().
func pace(_kit: RefCounted) -> float:
	return 1.0


## Inside step(): while this is so nothing slows, holds, staggers or shoves its user, and what does so already is
## over. Their own dashes and pulls still work.
func steadies(_kit: RefCounted) -> bool:
	return false


## Inside step(): they walk and cannot jump.
func keeps_down(_kit: RefCounted) -> bool:
	return false


## The share of the damage to its user that gets through.
func toughens(_kit: RefCounted) -> float:
	return 1.0


## Inside step(): while ACTIVE it keeps its user where they are in the air.
func holds(_p: Node) -> bool:
	return false


## The same, but it carries them: metres a second they can steer and metres a second they sink. ZERO: it does not.
func carries(_p: Node) -> Vector2:
	return Vector2.ZERO


## Whether what carries them has room with their feet at `feet`.
func has_room(_p: Node, _feet: Vector3) -> bool:
	return true


## Inside step(), while ACTIVE: moves the player itself for this command. True if it did.
func steers(_p: Node, _c: RefCounted) -> bool:
	return false


## Inside step(), every command of a living player, after they have moved.
func after_move(_p: Node, _c: RefCounted) -> void:
	pass


## While ACTIVE: share of normal speed. Of several the biggest counts, they never add up.
func haste(_kit: RefCounted) -> float:
	return 1.0


## Server only: `eye` is the player's eye as they saw it on this command.
func on_server(_server: RefCounted, _p: Node, _c: RefCounted, _moment: Moment, _eye: Vector3) -> void:
	pass


## The owner's machine only, at once. Never decides anything. Returns true if it looks like it hit someone.
func on_client(_session: Node, _p: Node, _c: RefCounted, _moment: Moment, _eye: Vector3) -> bool:
	return false


# ---- its Things. The tick given is a server tick.

## The crew whose shots, blows and bursts can hit a Thing with `thing_target`. Usually the other one.
func thing_foe(t: RefCounted) -> int:
	return 1 - t.crew


## Server: a hit of `amount` by `by` is about to take from a Thing's health. True if it saw to it itself,
## and nothing else is done with the hit.
func thing_hit(_server: RefCounted, _thing: RefCounted, _amount: int, _by: Node) -> bool:
	return false


## Whether a bot that can shoot this Thing goes for it before the people it sees.
func bot_first(_thing: RefCounted, _p: Node, _brain: RefCounted) -> bool:
	return false


## A Thing of this ability reaches command `c` of player `p`. `last`: the command before it.
func touch(_thing: RefCounted, _p: Node, _c: RefCounted, _last: int) -> void:
	pass


## Player `p` has just walked from `from` onto where it now stands: the place a Thing of this takes them
## to, below ground, or Vector3.INF. Runs as part of step(), so the same rules as touch() apply.
func takes(_thing: RefCounted, _p: Node, _c: RefCounted, _from: Vector3, _was_grounded: bool) -> Vector3:
	return Vector3.INF


## Metres along from->to at which this Thing is met, or -1, for one that is a screen (thing_screen).
## `time` is the tick at which whatever it may ride on is taken to stand.
func screen_hit(_thing: RefCounted, _from: Vector3, _to: Vector3, _cart: RefCounted, _time: float) -> float:
	return -1.0


## Screens only, on screens only: a shot stopped on this one at `at`.
func screen_struck(_view: Node3D, _thing: RefCounted, _at: Vector3) -> void:
	pass


## Server: `amount` of damage is about to reach `p`. How much of it this Thing takes instead of them.
func soaks(_server: RefCounted, _thing: RefCounted, _p: Node, _amount: float) -> float:
	return 0.0


## Health this Thing gives `p` on top of full at `tick`, for health bars.
func extra_health(_thing: RefCounted, _p: Node, _tick: int) -> int:
	return 0


## Whether a Thing of this keeps a slow from working on someone whose feet are at `feet`.
func frees_slow(_thing: RefCounted, _feet: Vector3, _tick: int) -> bool:
	return false


## The tick thing_shape() is asked for when a shot is judged: `seen` is where its shooter saw everyone else,
## `tick` their own. Only what rides the cart is seen in the shooter's own time.
func thing_seen(_t: RefCounted, _tick: int, seen: float) -> float:
	return seen


## Where the other crew can hit a Thing with `thing_target`, as it was at `tick`: {centre, radius, height},
## upright and round. Empty when it cannot be hit.
func thing_shape(t: RefCounted, _tick: float) -> Dictionary:
	return {"centre": t.pos + Vector3(0, thing_height / 2.0, 0), "radius": thing_radius, "height": thing_height}


## Metres around a Thing that the other crew had better leave now, 0 for none. Bots use it.
func thing_danger(_t: RefCounted) -> float:
	return 0.0


## Its Thing has run out of health. By default it cracks and is gone a moment later.
func thing_broke(things: RefCounted, thing: RefCounted, now: int) -> void:
	things.crack(thing, now)


## A client has just heard where its Thing is at `tick`.
func thing_heard(_thing: RefCounted, _tick: int) -> void:
	pass


## Sounds its Thing makes on this screen now: [[name, key it is played once for, heard everywhere], ...]
func thing_sounds(_thing: RefCounted, _tick: float) -> Array:
	return []


## What goes on sounding while its Thing is there: [loop, metres round its middle it fills, where that is], or [].
## A fourth, if it tells something in order: the seconds into it where everybody is now.
func thing_loop(_thing: RefCounted, _tick: float) -> Array:
	return []


## What only those hear who stand in its Thing, round them and from nowhere: [loop, seconds into it], or [].
func thing_within(_thing: RefCounted, _tick: float, _feet: Vector3) -> Array:
	return []


## A bot is near a Thing of this: may change its move and command, knowing only what a player would.
func bot_react(_p: Node, _c: RefCounted, _brain: RefCounted, _thing: RefCounted, move: Vector3) -> Vector3:
	return move


# ---- one that takes ranged basic attacks out of the air (`catches`). Where it stands follows from what everyone sees of its user.

## Whether it is up, going by what can be seen of them: `act` and `shown` as in Kit.
func catching(_act: int, _shown: int) -> bool:
	return false


## Metres along from->to at which a shot is taken, or -1. `feet` and `yaw` are its user's, `wide` the shot's own radius.
func catch_at(_feet: Vector3, _yaw: float, _from: Vector3, _to: Vector3, _wide: float) -> float:
	return -1.0


## Where what is caught ends up.
func catch_point(feet: Vector3, _yaw: float) -> Vector3:
	return feet


## Server: a shot of `amount` damage by `by` was taken by `p`'s on its way from `from`.
func on_caught(_server: RefCounted, _p: Node, _amount: int, _by: Node, _from: Vector3) -> void:
	pass


# ---- one that takes somebody along (`takes_along`). Everyone else is drawn in the past, the two in it are drawn together.

## Server: whether `p` has `q` in front of them right now.
func carrying(_p: Node, _q: Node) -> bool:
	return false


## Where to draw `q` on the screen of `me`, one of the two having this ability; the server had `q` at `was`.
func drawn_at(_me: Node, _q: Node, was: Vector3) -> Vector3:
	return was


# ---- the hero's own predicted state, Kit.memory: runs on the server and the owner's machine alike

## Every command of the player, dead or alive.
func age(_kit: RefCounted) -> void:
	pass


## Inside step(), every command of a player who is dead, after their waits have gone on. All that can be done dead.
func when_down(_p: Node, _c: RefCounted) -> void:
	pass


## While this is so they lie where they fell until it is over: the usual way back does not take them.
func rises(_kit: RefCounted) -> bool:
	return false


## Server: the player has just died.
func on_death(_kit: RefCounted) -> void:
	pass


## One number everyone may see about this player (a byte, every snapshot).
func shown(_kit: RefCounted) -> int:
	return 0


## Whether the next command may be judged against the picture the player has, see Command.view.
func looking(kit: RefCounted) -> bool:
	return needs_view and kit.phase[slot] == Phase.WINDUP and kit.left[slot] <= 2


## Server: this player has just been hurt.
func on_hurt(_kit: RefCounted) -> void:
	pass


## Server: the share of the damage they do to people that comes back to them as health, beside what items give.
func drinks(_kit: RefCounted) -> float:
	return 0.0


## Server: this player has just been hurt, and how much of it got through.
func on_damaged(_server: RefCounted, _p: Node, _amount: float) -> void:
	pass


# ---- not being seen or heard

## They count for nobody at the point or the cart.
func unseen(_kit: RefCounted) -> bool:
	return false


## Metres beyond which the other crew may not know where this player is, 0 for no hiding. The server sends
## them no place then, see net/server_side.gd hidden().
func hidden_beyond(_kit: RefCounted) -> float:
	return 0.0


## `bits` as in shown(): their steps make no sound.
## Whether, going by what everyone can see of them (`bits`, see shown), the other crew is not to be helped
## to make them out: no dust at their feet, no name or bar over them.
func veiled(_bits: int) -> bool:
	return false


func quiet(_bits: int) -> bool:
	return false


## `bits` as in shown(): metres at which the other crew hears their steps, 0 for the usual.
func heavy(_bits: int) -> float:
	return 0.0


## What is heard as shown() of a player goes from `was` to `now`, at them.
func sounds(_was: int, _now: int) -> PackedStringArray:
	return PackedStringArray()


# ---- for the key on screen

## A small mark per thing carried: 1 ready, 0 to 1 being made again, -1 out in the world.
func pips(_p: Node) -> PackedFloat32Array:
	return PackedFloat32Array()


## A small number on its key, -1 for none.
func badge(_p: Node) -> int:
	return -1


## Whether pressing the key now would do something.
func usable(_p: Node) -> bool:
	return true


## Said when can_start() refused.
func why_not(_p: Node) -> String:
	return refusal


# ---- shots of its own that take time to arrive, see flight.gd

## Where a drawn shot leaves from, in the shot's own axes from where its true line starts.
func shot_muzzle(_own: bool) -> Vector3:
	return Vector3.ZERO


## Server: one of them has ended at `at`, on `victim`, on what `met` names ("bell", "thing", "screen",
## "ring", "cart", "wall", "cut" for ended early, "" for its full reach). `thing` is the bell, screen or thing
## met, or whose ring it was. `off` leads away from what it met. True if this saw to who is hurt.
func shot_ends(_server: RefCounted, _shot: RefCounted, _at: Vector3, _off: Vector3, _victim: Node, _met: String, _thing: Object) -> bool:
	return false


## Every sound it asks for beyond `sound` and sounds(): what its shots, its things and ui/ears.gd say of
## it. For tests/sound/sound_test.gd, which lists what has not been made.
func other_sounds() -> PackedStringArray:
	return []


## What draws one of them. -z is the way it flies.
func shot_node(_color: Color) -> Node3D:
	return null


# ---- server only

## Once a tick for every player who has this ability, after everyone's commands.
func serve(_server: RefCounted, _p: Node) -> void:
	pass


## Once a tick for every Thing of this ability.
func serve_thing(_server: RefCounted, _thing: RefCounted) -> void:
	pass


## Every command of a player with `every_command`, after it has run. `eye` as they saw it.
func on_command(_server: RefCounted, _p: Node, _c: RefCounted, _eye: Vector3) -> void:
	pass


## After every command of a player in whose kit this is ACTIVE.
func while_active(_server: RefCounted, _p: Node, _c: RefCounted) -> void:
	pass


## The player whose ability this is has died.
func on_owner_died(_server: RefCounted, _p: Node) -> void:
	pass


## The player whose ability this is has left the game, or is another hero now.
func on_owner_left(_server: RefCounted, _p: Node) -> void:
	pass


## A shot of this that takes time to arrive was taken out of the air, see `catches`: it does nothing where it ended.
func shot_caught(_server: RefCounted, _shot: RefCounted) -> void:
	pass


## Player `p` was reached by a Thing on one of their commands, see Kit.reached.
func on_reached(_server: RefCounted, _thing: RefCounted, _p: Node, _data: Variant) -> void:
	pass


## A Thing of this has just begun to count.
func on_lands(_server: RefCounted, _thing: RefCounted) -> void:
	pass


## The share of damage to `p` that gets through because of its Thing.
func shelters(_thing: RefCounted, _p: Node, _tick: int) -> float:
	return 1.0


## The share of any damage to `p` that is added because of its Thing. Of several the biggest counts.
func opens(_thing: RefCounted, _p: Node, _tick: int) -> float:
	return 0.0


## The same, but only of the damage `by` does to them.
func opens_for(_thing: RefCounted, _p: Node, _by: Node, _tick: int) -> float:
	return 0.0


## The cart stands as `back` says (its inverse turns a place into the cart's own).
func meets_cart(_things: RefCounted, _thing: RefCounted, _back: Transform3D, _now: int) -> void:
	pass


## A Thing of this ability while the cart stands at `cart`. Returns true if the Thing was changed.
func on_cart(_thing: RefCounted, _cart: Transform3D, _space: PhysicsDirectSpaceState3D) -> bool:
	return false
