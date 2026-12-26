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
No two of the lanterns swing alike, and they are still swinging when she has stopped.

**Morra**: light on the balls of her feet, always leaning a little away from the pull of the line.
Eyes go up to the kite whenever they have nothing better to do; the left hand winds the spool.
Quick steps, cloth trailing long after her; heavy work is done with all of her weight because there is so little of it.

**Moda**: a very big man who walks on the weight of it: slow low feet, rolling side to side, the drum landing late.
His right arm is the minigun. It hangs heavy and comes round a little behind him, levels when the barrels turn,
jumps at the shotgun and sags while it steams. The left hand slams the shield down and goes up for the war cry.

**Reva**: light and quick. Long low strides, leaning into them, almost no bounce; on Rush his arms stream out behind.
The throw is the whole body, sidearm from beside the head, twisting on after it. Then an open hand, waiting,
and when it comes home the hand snaps shut and the arm gives with it.

## Where it is

| | |
|---|---|
| `motion/styles.gd` | each hero's walk in numbers: change these first |
| `motion/gait.gd` | the legs: a foot that is down stays where it is |
| `motion/mover.gd` | the body over them, head, arms, weapon, far and unseen ones less often, falling down dead |
| `motion/own.gd` | your own arms: how they lag, bob, sink on landing, kick |
| `motion/idles.gd` | what your own hands do when nothing happens for a while |
| `motion/springs.gd` | springs, all that hangs, Sunday's chain |
| `motion/actor.gd` | what bodies share: which move plays, blows, small gestures, dying, the end of a match |
| `heroes/<key>_body.gd` | their moves: tables of a few points in time, in metres and radians |

A move is a table: part of the body, then `[seconds, x, y, z]`. Times are counted from the start of the wind-up and
have to match the ability's rules, which are never changed here. `tests/motion/sheet.sh <folder> <hero> [own|seen] [moves]`
draws any of them as strips without a window and measures how far the feet slide.
