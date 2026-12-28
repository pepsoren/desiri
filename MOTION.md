# How they move

Nothing is played back. Every frame each hero is posed in code from where they really are and what they are
doing (`motion/`), so feet, weight and everything that hangs follow the real speed, at any frame rate, for
your own hero, for bots and for people over the network alike.

**Sunday**: carries a church. Every step comes down through hips, shoulders and then the bell, late.
They never start or stop at once, and a swing is the whole back; the arm only holds on to the chain.
The chain sways and settles, the iron drags on the floor behind them, the bell clonks against their back.

**Ines**: upright, spare, exact: nothing moves that does not have to. The body is still; coat and hair are not.
At a run the long rifle is carried across her, never by the barrel, and is at her shoulder in a tenth of a second.
The recoil is one short sharp knock, taken in the shoulder and gone.

**Koshen**: low and broad, knuckles near the floor, back rounded over everything he does.
Finds his way by nose and ear: the head is never quite still, he sniffs, stops, tilts, listens.
Short fast steps, long arms; claws come with the whole back behind them, and the sign on it rattles.

**Merjensy**: tall, thin and built by somebody who had only read about walking. Knees up like a heron, body level.
The head waits, turns all at once and overshoots; the trunk sits on a spring; arms move one joint at a time.
No two of the lanterns swing alike, and they are still swinging when he has stopped.

**Morra**: light on the balls of her feet, always leaning a little away from the pull of the line.
Eyes go up to the kite whenever they have nothing better to do; the left hand winds the spool.
Quick steps, cloth trailing long after her; heavy work is done with all of her weight because there is so little of it.

**Moda**: a very big man who walks on the weight of it: slow low feet, rolling side to side, the drum landing late.
His right arm is the minigun. It hangs heavy and comes round a little behind him, levels when the barrels turn,
jumps at the shotgun and sags while it steams. The left hand slams the shield down and goes up for the war cry.

**Reva**: light and quick. Long low strides, leaning into them, almost no bounce; on Rush his arms stream out behind.
The throw is the whole body, sidearm from beside the head, twisting on after it. Then an open hand, waiting,
and when it comes home the hand snaps shut and the arm gives with it.
Dash: the claws reach far ahead, the blade is swept out behind, and he digs in to stop; if he meets something both hands
go up against it and it gives him back. Rush takes hold of him first: he folds round it, his veins light up, he bursts out.
In his own view the blade leaves his hand where the hand is fastest, the empty hand opens, waits, reaches to meet it, and gives with it.

**Azza**: slow and certain. She draws breath, then lets go. The staff is her walking stick: standing, its foot is on
the ground beside her; walking, it comes down before her with the left foot, she goes past it, and it swings round to the
front again, in her own view and in everyone else's. It is up for three seconds after a fight. The cape follows late, in
three lengths. Fireball: the staff dips to them and comes back, no more. Cold field: she lifts it and slams it down. Drain: it is
thrust at them, and the other hand tears back. Blackfire: both hands raise it over her while the fire swells, a breath, and it comes down at them.

**Sella**: a child with wide eyes, nothing in a hurry. She throws overhand with all of her small arm: up past her ear, over, down
across her. Under the seed head she hangs like a clock's weight: she lags behind where it goes, swings past, and settles.
Filling her bag she shakes a sleeve out over a cupped hand, and everybody can see it. In her own view the seed lies soft on her
palm, wobbles as she moves, flies on from exactly where it lay, and the next one swells up; left alone she touches it, twice.
Two thin stalks of the seed head come down into her hands.

**Reva's and Sella's own hands** work as Korda's do: `heroes/reva_own.gd` and `sella_own.gd` hold only holds and moves, `motion/acts.gd` lays
them over each other and carries on from what was cut off, `motion/arms.gd` moves the arms. The arms have a bone for every finger joint
(`work/models/build/<hero>_arms.py`, built by `own_arms.sh <hero> <checkout>`). `tests/motion/rs_flow.sh <reva|sella> [chain;chain]
[table]` is their flow test; `reva_play.tscn` and `sella_play.tscn` film them in the real game (through `window.sh`).

**Korda**: two people in one coat. First side: upright, exact, nothing wasted; far side: loose, quick, never still. Never hunched.
The needles are flicked from the fingers of either hand in turn. Rewind: the hands wind the tape between them. Loop: swung back low
and tossed underhand. Flip: one hand high, one low, as on a wheel, and turned over. Lash: drawn across the chest, whipped out.
Playback: drawn like a bow and let go. Last reel: gathered at the belt, raised overhead on threads, thrown wide; the reels on
their back run backwards while it winds up.
In their own view they are one performer with a length of tape between two hands. `heroes/korda_own.gd` only says where hands, elbows
and fingers should be; `motion/arms.gd` takes them there on springs, shoulder first, then forearm, wrist and each finger, so a move that
cuts another carries on from the place and the speed the arms have; `korda_strand.gd` is the tape, slack at rest, tight on a pull, let go
and caught again, and never over the crosshair. Needles run on as one round from hand to hand; a Lash that follows another comes back the
other way. On the far side everything swings past where it should stop. The threads and the tape are small meshes, since effect lines fade
near the eye. `tests/motion/korda_flow.sh [chain;chain] [table]` plays every move and the chains between them 120 times a second and fails on a
jump, a wrist bent too far, hands that stand still, or anything over the crosshair; `korda_play.tscn` films them all in the real game.
`tests/motion/korda_sleeves.sh [first|far]` watches that no end of a sleeve comes into sight; `korda_moments.tscn -- own|enemy`
(through `window.sh`) takes a picture of every move in the real game.
Two walks too: the first side careful and soft-footed, listening; the far side tall and much too still, head tilted, its loose tape
lagging behind. A Flip stops the reels dead, and the change of body hides in a short whirl of tape.

**Anka**: slow, heavy, sure. The hammer leads and she goes with it: hips first, then shoulders, the head of the hammer last, and its
weight carries on after a blow. Killed, she drops it and it stands on its head beside her; restarted, she pulls herself up on it.
In her own view `heroes/anka_own.gd` only says where the hammer is. `motion/hefts.gd` swings it there on springs, `motion/haft.gd` lays both
fists on it: the steel one under the head, the stone one at the end, the wrist following the forearm, the haft slanting across the palm, a
new grip only as fast as a hand can turn. The fingers for every slant come from `tests/motion/grip.gd`. In a blow the upper fist slides
down to the lower one and back; in a charge the stone fist lets go and is the ram. A move that is cut off coasts into the next.
At rest it lies aslant before her, both hands and the haft between them in sight, or nobody sees how she holds it. In a blow the hand at the
end is the hinge, near her belly; the other one drives and slides down to it as the head goes by, so that her fists end side by side, one palm
down and one up. The fists never leave the picture while the head is behind her on either side. The second blow is no backhand: she changes
hands while the hammer hangs at her left (`SWAPS`) and strikes the same blow mirrored, the stone fist driving; on her right she changes back.
After a pause (`SWING_AGAIN`) a blow always comes from her right. Elbows hang low and a little out.
From outside she carries it on the steel shoulder in one hand, the stone arm free and swinging. `_over()` in `anka_body.gd` leans the haft away
from both shoulders in every pose, so it lies on the plate and never in it. In a fight it is across her in both hands. In a blow hips, chest
and hammer follow each other and her feet turn with them on the ball (`gait.pivot`). `tests/motion/touch.sh [hero] [moves]` lays the model on the
bones and says what the hammer goes through; nothing may.
Killed with a charge left, her own eyes go down to the ground and climb up again with her (`_lie()` in
`heroes/anka_look.gd`). `tests/motion/anka_play.tscn` films all she has, with sound.
`tests/motion/anka_flow.sh [chain;chain] [table] [watch=from-to]` checks sixteen chains as Korda's test does; `watch` prints every joint.

## Their own hands

Ines, Moda, Koshen, Merjensy, Morra and Sunday see arms of their own, as Korda does: `art/<key>_arms.glb`, with a joint for every
finger (`work/models/build/<key>_arms.py`, built by `own_arms.sh`). `heroes/<key>_own.gd` says what they do, in tables of places, turns
and fingers for each hand; `motion/acting.gd` reads those tables and lets one move go on from the place and speed another was cut off
at; `motion/arms.gd` takes the arms there. Whoever has a weapon uses `motion/gun_arms.gd`: it is placed first, on a spring of its own,
the hands that hold it go with it to a hair, and one that lets go (`let_go`) takes hold again only where it has arrived.
What is held is put where the hand has it, never the other way round: Sunday's chain runs through the fist, Morra's line and peg
through hers.

`tests/motion/own_flow.sh <hero> [chain;chain] [table]` plays every move and the chains between them 120 times a second and fails on a jump,
a wrist bent or wrung too far, hands that stand still, or a hand over the crosshair. `own_play.tscn -- --hero= --parts= --out=` (through
`window.sh`) films them in the real game. `hand_look.sh <picture> <hero> left|right "12 numbers;..."` draws one hand with those fingers,
for finding a grip. Azza still has her old arms and does not pass `own_flow.sh`.

## Jubal and Pinto

Pinto is a figure of his own (`heroes/mender_creature.gd`): whoever has him says in a Pose how he sits or goes, apply()
bends him to it. `mender_body.gd` has him on the shoulder, out on the arm, over the head and dead; `mender_own.gd` beside
Jubal's own hands, smaller and turned in so that his faces show; `mender_buddy.gd` alone in the world. When he is sent the
one on the arm flies on until the run is told of, or there would be a gap. The leap turns the figure, not the player
(`mover.tumble`): a kick, over, Pinto's soles on the ground, off them tucked, and the legs reached out ahead to land on; his
curves are stretched to the time that is left until the ground. The hand under Pinto keeps its palm up from first to last.
A pose that comes out bent or turned over: look first whether `fingersL/R` in the `_arms.glb` lies ahead of the wrist.
Films: `tests/motion/mender_play.gd`, its part `seen` is from outside.

## Where it is

| | |
|---|---|
| `motion/styles.gd` | each hero's walk in numbers: change these first |
| `motion/gait.gd` | the legs: a foot that is down stays where it is |
| `motion/mover.gd` | the body over them, head, arms, weapon, far and unseen ones less often, falling down dead |
| `motion/own.gd` | your own arms: how they lag, bob, sink on landing, kick |
| `motion/eyes.gd` | the camera's part in a move: a lean, a knock, a wider view, less with shake turned down |
| `motion/shoulder.gd` | your view steps out behind your own left shoulder (Ines's ultimate): a second, whole figure of you is shown then |
| `motion/idles.gd` | what your own hands do when nothing happens for a while |
| `motion/springs.gd` | springs, all that hangs, Sunday's chain |
| `motion/actor.gd` | what bodies share: which move plays, blows, small gestures, dying, the end of a match |
| `heroes/korda_own.gd`, `motion/arms.gd`, `korda_strand.gd` | Korda's own hands: what they do, the arms on springs, the tape between them |
| `heroes/anka_own.gd`, `motion/hefts.gd`, `motion/haft.gd` | Anka's own hands: where the hammer goes, the hammer on springs, fists round a long haft |
| `motion/acts.gd`, `heroes/reva_own.gd`, `sella_own.gd` | Reva's and Sella's own hands: holds, moves, and one laid over the other |
| `heroes/<key>_own.gd`, `motion/acting.gd`, `motion/gun_arms.gd` | the same for Ines, Moda, Koshen, Merjensy, Morra, Sunday: tables for each hand, how they are read, hands on a weapon |
| `heroes/<key>_body.gd` | their moves: tables of a few points in time, in metres and radians |

A move is a table: part of the body, then `[seconds, x, y, z]`. Times are counted from the start of the wind-up and
have to match the ability's rules, which are never changed here. `tests/motion/sheet.sh <folder> <hero> [own|seen] [moves]`
draws any of them as strips without a window and measures how far the feet slide and how suddenly the hands change their speed: more
than about 20 m/s from one picture to the next is a snap. Others see a move start from nothing: its weight (`WT`) begins at 0.
