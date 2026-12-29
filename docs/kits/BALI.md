# Bali (thirteenth hero, flank) - asked for by the designer, 29 December 2026
From Demba, a colony in the south (H7), a fighting colony with martial arts at its centre. Very disciplined, trained since he was a kid. Carries a spear. Key in code: `bali`. He is said BAH-lee.
SHARED.md holds. Keys: left click attack, right click ability 1, Q ability 2, E ultimate. "Deliberate, not chaotic": every strong thing warns first and has an answer. No magic: spear, body, dust, cloth.

## the designer's words
- Left click: basic thrust attack. Right click: leap thrust.
- Q: "he hits his stick on the ground and uses it as leverage to jump fairly high and drive his spear into someone doing good damage (this one would have the animation put him in 3rd person)".
- E: "empty hands but the spear will make that person take a bit more damage from you".
- 29 December, going to bed: "make sure the 3d models are accurate to the reference"; "i want really good vfx on this guy maybe greenish tints to the VFX?"; "really pay attention to how hands are positioned, that they are holding the things correctly"; "research any movement which may feel a bit more complex (especially Q)"; "Gemini is a great set of eyes if you are ever unsure".

The abilities are the designer's, the numbers are Claude's and may be tuned by tests.

## Numbers
- Health 200, normal speed × 1.05. A lean man of 1.82 m, eye 1.64. The spear is 2.15 m long.
- **Thrust (left click, held).** 0.12 s, then the point is out: one straight line, 3.6 m from the eye (4.2 before the movement research: with a lunge his point really gets to about 3.2, and a body is 0.4 thick), 0.3 m wide, so it must be aimed. 55 to the first one it meets (was 50, see *Built*), one every 0.6 s. Walls, bells, the cart and the other crew's walls stop it, as they stop other blows. It is not a shot: Anka's magnet does not catch it.
- **Leap thrust (right click).** 0.18 s he sinks (seen and heard), then he is flung the way he looks (up at most 25 degrees, never downwards on the ground), 15 m/s, about 8 m, the spear straight ahead. The first enemy whose body the point meets (2.6 m before him, 0.6 m wide) takes 90 (was 70, see *Built*) and he stops there on his feet. Works in the air as well. Wait 8 s. Held: not possible. Walls stop him.
- **Vault (Q, seen from behind his shoulder).**
  1. Plant, 0.25 s: he drives the butt of the spear into the ground ahead of him. Needs ground under his feet; held or stunned: not possible, a stun in the plant stops it and gives half the wait back.
  2. Rise, 0.6 s: the shaft carries him up and over, to 5.5 m above where he stood and 4 m forward; less under a ceiling. He can steer a little (3 m/s).
  3. The dive: at the top, or on left click as soon as he is above 3 m, or by itself 0.35 s after the top. It goes where he looks: at most 14 m away and at least 1.5 m below him, 28 m/s, straight. The place is drawn for him all the way up; the enemy near it sees a mark on the ground from the moment he dives, and hears the plant and the rise. An enemy within 1.2 m of the line's end is the one he goes for; the end does not follow them.
  4. Landing: 100 to the one the spear meets, 40 to everybody else within 2.4 m. If it meets nobody the point is stuck in the ground: 0.45 s in which he can only turn. On a hit he is free at once.
  In all of it he can be shot. No falling harm. Wait 13 s.
- **Empty hands (E, ultimate, 150 s).** 0.45 s wind-up, overhand, everybody near hears it (stopped: half the charge is lost). The spear flies 46 m/s, gravity 4, 35 m. The first enemy it meets takes 60 and is pinned where they stand for 0.6 s (HELD); walls, bells, the cart and walls of the other crew stop it: it stays there. The spear stays in them for 6 s, and for that time they take **20% more damage from Bali only**. For the same 6 s he fights with bare hands, whether it met somebody or not:
  - left click: right fist, left fist, kick; 0.34 s apart, 2.2 m (a step goes with each), 0.6 m wide; 35, 35, 55, and the kick pushes back (6 m/s). The third counts only if he keeps going (0.9 s).
  - right click is the same leap, as a flying kick: 50 and the push; its wait starts new when he throws.
  - Q needs the spear: not possible.
  - E again within 3.2 m of the spear, in sight, takes it back: out of a person 80 more (with the 20%), out of a wall or the ground for nothing. 0.25 s.
  - When the time is over, or the one with the spear dies, he tears it back on the thin olive cord that runs from the binding under the blade to his bracer: it comes loose and flies back to his hand in 0.35 s, for no damage. The cord is seen for as long as the spear is away, by everybody.
  - He walks 10% faster while his hands are empty.

## NOW (29 December, midday): Vault is the ultimate, Empty hands is Q
His words: "q should be balis ult tho and do more damage and ten have the unhanded as his q", and the vault "a bit more fluid". These numbers replace the ones above:
- **Vault (E, ultimate, 150 s).** 220 to the one the spear meets, 90 within 3.2 m. The dive starts at 9 m/s and reaches 36 within 0.18 s. The way on runs out softly at the top and he begins to fall by himself: no halt. A click above 3 m ends the rise in about 0.1 s. Stopped in the plant or before the dive: half the charge stays.
- **Empty hands (Q, wait 14 s from when the spear is home).** Throw 40, pinned 0.4 s, 15% more from Bali, 5 s. Pulled out by hand 45. E needs the spear.
- Card "Quick Vault" is now "Quick Hands": Empty hands back 0.4 s sooner a point.
- His spear still flies past Anka's magnet: that takes left clicks only.

## Built (29 December), what was changed and what the rules left open
Branch `bali-kit`; how to read what he does: BALI-STATE.md.
- **Leap thrust 70 -> 90, Thrust 50 -> 55.** Bots set on each other (`tests/abilities/bali.sh duels`, both maps, from behind at 9 m): with 70 and 50 he won only 42% against one he had surprised, often losing after a leap that hit. A leap that hits and two thrusts are now exactly 200. Against those (everybody but Sunday and Anka) he now wins about 60% from behind and 44% when they see him come, as Koshen does; he loses to Sunday and Anka, and to two always. Reach was left alone.
- The kick of the leap (without the spear) reaches 1.4 m before him, not 2.6: it is a foot. The leap is ready at once when he throws, and its wait starts with the leap.
- The rise is a push of 0.12 s and then a throw that gets slower to the top (BALI-MOVES.md); the butt leaves the ground 0.08 s into it.
- A vault that is cut off, or that finds no place to dive to, ends in a straight fall. No fall harm.
- He comes down only where people can walk: over a roof, a wall top or a room that is not his the way there is shut to him, and he slides along its edge.
- When the one with the spear dies, leaves or becomes somebody else, it lies there for 0.4 s and then comes home on the cord (0.35 s). Q does not work in that time.
- His spear flies past Anka's magnet, which takes left clicks only; Moda's wall, bells, walls, doors and the cart stop it, and on the cart it rides along.
- Eight cards: Long Arm, Hard Hands, Quick Feet, On to the Next, Quick Hands, Long Dive, Loose Point, Deep Spear.
- 16 bot matches (8 seeds, sides swapped, city and hill, a minute alive): Bali 586 damage, 1.36 kills, 2.25 deaths; Koshen 590, 1.69, 1.80; Reva 406, 0.75, 1.53. From his first blow to the kill: 1.0 s in the middle, others helping.

## Answers
Keep more than 5 m away. A wall between, always. The plant is loud: walk away from where he looks, up there he cannot turn round. After a miss he stands still for a moment. A bell or a wall eats the throw. Without the spear he has no height and no reach.

## Colours
Undyed linen, deep brown, dark olive. His effects: a dry **moss green**, pale at the edge (linen), dark olive in the shadow; `b7c56a` is the middle. Not Merjensy's lantern green, not healing's `7dffa6`, not Anka's mint `7ff0c4`, never yellow or orange. Dust is the colour of the ground.

## His voice
"Desiri - Bali", 7 of the designs: calm, exact, Ghanaian. Lines in work/voices/lines.py.

## Colours (29 Dec)
`art/bali_rigged.glb` and `art/bali_arms.glb` are the files of `work/models/done` run once through `work/models/build/bali_sun.py`: in the warm sun of the maps his skin was salmon and his linen pink. After a new model: run it again, then `tests/motion/bali_leg.gd`.
