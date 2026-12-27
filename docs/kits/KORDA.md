# Korda (the designer, 2026-12-27) - the name was "recorder"
the designer gave every ability and approved the model and the name. The numbers, and what is marked (mine), are mine: they may be tuned from tests, the idea of each ability may not change. Key in code: `korda`. Say "they" for Korda.
The rules in SHARED.md still hold. Keys: left click attack, right click ability 1, Q ability 2, E ultimate.
The game is "deliberate, not chaotic": every strong thing warns first and has an answer.

## Who they are
- One object: an ancient tape recorder on the back, two big reels. Empty hands: the tape runs down both arms and round the fingers. **No microphone, no gun** (the designer hated the one that looked like a gun).
- Korda found the machine in a ruin with one reel in it: a stranger's last day. They have played it every night for years. The tape stops just before the end. Turned over, the stranger moves in Korda's place.
- First side (calm): careful, gentle, listening. Far side (torn): the stranger. Stands tall, much too still, head tilted. **Never hunched** (the designer disliked that pose).
- Colour: hot magenta `ff2fb0` and glossy brown-black tape. Always as thin LINES and flat STRIPS of tape: Sella's pink is round and soft, Ines's pink-white is stars and straight lines, Koshen's violet is dull. Nothing amber, blue or red.

## Korda (damage, with a little help for the crew)
- Health 200, normal speed, ordinary body. No way to escape.
- **The two sides.** Everyone can see and hear which side is playing: another body, another posture, other reels. Every life and every round begins on the first side. Each side has its own tape (ammunition), and the side that is not playing rewinds by itself, so turning the tape always gives a full one. (mine)

### Left click
- **Thread (first side).** Thin needles of tape off the fingertips, left and right hand in turn: 6 a second, 13 damage, 70 m a second, straight, reach 35 m, spread 0.5 degrees. 30 on the tape, 1.4 s to rewind. The 4th hit on the same enemy, each within 1 s of the last, ties a thread to them for 1.5 s: 15% slower, and Korda's crew sees their outline through walls (reveals.gd, OUTLINE). While tied, hits do not count towards the next tie. The tied enemy sees and hears that they are.
- **Lash (far side).** A stiff black blade of tape whipped out of the hand: 0.12 s wind-up, one every 0.75 s, 55 damage, 45 m a second, straight, reach 18 m. It tears: 20 more damage over 2 s; another hit starts that again and never adds up. 8 on the tape, 1.4 s to rewind.

### Right click: Flip
0.2 s wind-up: the reels stop dead, a clunk, and the other side plays. 6 s wait. Works while rewinding, cannot be done while silenced.
- To the far side: enemies within 4 m whom Korda can see are pushed back 2.5 m (never through walls; the rules of Moda's shotgun push). No damage.
- To the first side: every slow on Korda ends at once (one that is still being given, such as a cold field they stand in, comes back), and they get 40 extra health for 4 s, lost first and not healed (as Rally's).

### Q. Each side has its own, with its own wait (mine)
- **Loop (first side).** A small tape machine thrown onto the ground up to 10 m off, 0.3 s wind-up. It winds up for 0.6 s where it lies, then plays for 8 s: a circle of 5 m, seen by everyone. Waits of Korda's crew in it run 30% faster (not ultimates, not Loop itself; Korda's other waits do). Each enemy who is in the circle, the first time only, is caught by a loop of tape and HELD 0.7 s. 80 health. One at a time, stays when Korda flips. 16 s wait from when it is gone. Not on the cart, in tunnel rooms or spawn rooms.
- **Playback (far side).** A strip of tape, 0.3 s wind-up, 40 m a second, reach 25 m; walls stop it. The first enemy it touches is marked for 4 s, and an echo of them appears where they stood 3 s ago (their own body, still, in magenta and black lines, seen by everyone). Korda and their crew can shoot the echo: 60% of what it takes reaches the marked one wherever they are, walls or not, and 30% reaches the marked one's crew within 2.5 m of the marked one (walls stop that). At most 100 damage in all reaches the marked one. The echo is gone after 4 s, when that 100 is used up, or when either dies. No damage from the strip. 10 s wait. If they were not in play 3 s ago, or stood in a protected room: the oldest place since then that was in play. A miss costs half the wait.

### Last reel (E, ultimate)
1.5 s wind-up everyone near hears: the reels run backwards, Korda stands still and rises onto their toes. Then the stranger's last day plays out loud: a dome of 12 m where they stood, for 8 s. It stays there. It stops nobody and no shot.
- Every enemy in it, the first time only, sees in grey with doubled edges for 1.0 s: fading in and out, never black, never flashing.
- Korda is on the far side for all of it and cannot flip. While they are in the dome: Lash comes 30% more often and never needs rewinding, every Lash that hits ties a thread as Thread does, and Lash does 20% more to whoever is tied or marked. Outside it they are on the far side with nothing more.
- Ends with Korda's death. Afterwards they stay on the far side and Flip is ready. Costs 150 s of charge. Interrupted in the wind-up: half is lost (kit.gd).

## Answers
- First side: weak alone. Break their sight before the 4th needle, or run at them while Flip waits.
- Far side: past 18 m they can do nothing. Six seconds is a long time: count it.
- Loop: shoot it, or let one person take the hold first. Playback: stay on the move, or have a mate stand in front of the echo.
- Last reel: walk out of it. It does not follow.
- Two that no hero may have at once: no Loop hold plus Lash without a flip between them (0.2 s and a clunk).

## With the round
Loop beside the cart or behind a doorway makes the crew ready again sooner; a tied enemy cannot hide in a tunnel mouth; Last reel empties the point or the cart's surroundings, but the cart rolls on out of it.

## Bot
First side beyond 16 m, ties whoever the crew is fighting, Loop at the point or the cart when two of the crew are near. Flips to the far side when an enemy is within 13 m or below 80 health; Playback on somebody who has just gone round a corner, then shoots the echo if it can be seen; the crew's bots shoot an echo they can see better than its owner. Flips back when hurt below half, slowed or with nobody within 18 m. Last reel at two or more enemies within 12 m.

## Also
- 8 cards and four suggested items, kit page (both sides shown, short), binds, icons as the present ones are drawn; the keys on screen show the icons of the side that is playing, and Q's shows the other side's wait small.
- Sounds and effects at every moment (SHARED.md).
- Models, look approved by the designer, do not change: `work/models/done/korda_rigged.glb` (first side) and `korda_torn_rigged.glb` (far side). Same skeleton, the far side has more bones for the loose tape; the reels turn on `reelR` and `reelL`.
