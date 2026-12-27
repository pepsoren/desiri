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

**Azza**: slow and certain. She draws breath, then lets go. The staff is her walking stick: standing, its foot is on
the ground beside her; walking, it comes down before her with the left foot, she goes past it, and it swings round to the
front again, in her own view and in everyone else's. It is up for three seconds after a fight. The cape follows late, in
three lengths. Fireball: the staff dips to them and comes back, no more. Cold field: she lifts it and slams it down. Drain: it is
thrust at them, and the other hand tears back. Blackfire: both hands raise it over her while the fire swells, a breath, and it comes down at them.

**Sella**: a child with wide eyes, nothing in a hurry. She throws overhand with all of her small arm: up past her ear, over, down
across her. Under the seed head she hangs like a clock's weight: she lags behind where it goes, swings past, and settles.

**Korda**: two people in one coat. First side: upright, exact, nothing wasted; far side: loose, quick, never still. Never hunched.
The needles are flicked from the fingers of either hand in turn. Rewind: the hands wind the tape between them. Loop: swung back low
and tossed underhand. Flip: one hand high, one low, as on a wheel, and turned over. Lash: drawn across the chest, whipped out.
Playback: drawn like a bow and let go. Last reel: gathered at the belt, raised overhead on threads, thrown wide; the reels on
their back run backwards while it winds up.
In their own view they are one performer with a length of tape between two hands. `heroes/korda_own.gd` only says where hands, elbows
and fingers should be; `korda_arms.gd` takes them there on springs, shoulder first, then forearm, wrist and each finger, so a move that
cuts another carries on from the place and the speed the arms have; `korda_strand.gd` is the tape, slack at rest, tight on a pull, let go
and caught again, and never over the crosshair. Needles run on as one round from hand to hand; a Lash that follows another comes back the
other way. On the far side everything swings past where it should stop. The threads and the tape are small meshes, since effect lines fade
near the eye. `tests/motion/korda_flow.sh [chain;chain] [table]` plays every move and the chains between them 120 times a second and fails on a
jump, a wrist bent too far, hands that stand still, or anything over the crosshair; `korda_play.tscn` films them all in the real game.
`tests/motion/korda_sleeves.sh [first|far]` watches that no end of a sleeve comes into sight; `korda_moments.tscn -- own|enemy`
(through `window.sh`) takes a picture of every move in the real game.
Two walks too: the first side careful and soft-footed, listening; the far side tall and much too still, head tilted, its loose tape
lagging behind. A Flip stops the reels dead, and the change of body hides in a short whirl of tape.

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
| `heroes/korda_own.gd`, `korda_arms.gd`, `korda_strand.gd` | Korda's own hands: what they do, the arms on springs, the tape between them |
| `heroes/<key>_body.gd` | their moves: tables of a few points in time, in metres and radians |

A move is a table: part of the body, then `[seconds, x, y, z]`. Times are counted from the start of the wind-up and
have to match the ability's rules, which are never changed here. `tests/motion/sheet.sh <folder> <hero> [own|seen] [moves]`
draws any of them as strips without a window and measures how far the feet slide.
