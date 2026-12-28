# Anka (the designer, 2026-12-28)
the designer approved the idea, the look and the voice. He wanted a mix of Terminus and Ash from Paladins. The numbers and what is marked (mine) are mine and may be tuned from tests; the idea of each ability may not change. Key in code: `anka`. She.
The rules in SHARED.md still hold. Keys: left click attack, right click ability 1, Q ability 2, E ultimate.
The game is "deliberate, not chaotic": every strong thing warns first and has an answer.

## Who she is
- Her story (the designer's words, 28 Dec): she fought in one of the hugest wars since the destruction of the old wars, between the two biggest colonies, which opposed each other. She was a war hero until she got a spear to the heart. Luckily the best scrapper gave her a mechanical heart. (Not from the designer, so never state it anywhere: which colony, who the scrapper is.)
- Her stone arm (the designer's words, 28 Dec): "after that war there was a mission she was sent in to eradicate a close by mutant camp. While there, there was an explosion of some of the compounds that made these mutants. The explosion pushed up rock and formed itself to her arm. At first it was a giant block and she spent a whole month chiseling away at it to make it an arm."
- One object: a hammer made of a crane's lifting magnets, held in both hands. The mechanical heart in her chest can stop and be started again. No magic. Her left arm and neck are dead grey stone with light in the cracks, her right side is alive and in steel.
- Big (1.98 m), strong, warm, in charge. Slow and heavy, never clumsy.
- Colour: pale mint `7ff0c4` (one constant), always as light in cracks, thin arcs between magnet and iron, and dark scrap metal. Merjensy's green is lamp light and round; hers is thin and cold and always near iron. Nothing amber, blue or red.

## Anka (front line)
- Health 450 (400 until 28 Dec), a little slower than others (like Sunday and Moda), a body as wide as Sunday's. She has nothing at all beyond 12 m: she must be close.
- **Hammer (left click, held).** Slow swings from right to left and back, in turn. 0.38 s wind-up, one swing every 1.0 s, 65 damage once to everyone in a sweep of 110 degrees in front of her, reach 3.8 m from her eyes, walls in between stop it. Whatever was built (Moda's wall, Sunday's bell and ring, Merjensy's lamps, Korda's machine and echo, mushrooms, pegs) takes double: she is the one who breaks things open. She walks at 85% during the wind-up. A swing that has begun is finished, unless she is stunned.
- **Magnet (right click, hold).** 0.2 s to lift the hammer in front of her. While it is held enemy shots that come into the space in front of her (a flat field 3.4 m wide, 2.6 m high, 1.1 m before her, front only: a shot from behind or from the side passes) bend into the hammer and do nothing. So mates behind her are safe too. Counts (the designer, 28 Dec): every ranged basic attack, Merjensy's beam too, with the splash of it from in front, and Koshen's right click. Does not count: abilities (Moda's shotgun, Azza's drain, Recall, Harvest, Overload), ultimates, ground effects, claws, clapper.
  Everything caught is weighed in damage. Half of what goes in heals her, 80 at most. The hammer holds 160. Full: it still stops shots, but holds and heals no more. At most 3 s. She walks at 60% and cannot swing.
  **Letting go** (or 3 s): the scrap blasts out in a cone of 40 degrees, 11 m, 0.15 s after. Damage 15 plus 40% of what was caught (at most 79), falling to half at 11 m, and pushes 2 m plus up to 4 m more by how full it was (never through walls; rules of Moda's shotgun push). Nothing caught: only a small puff, no damage, no push, and half the wait. 9 s wait from the blast. Interrupted: what was caught falls to the ground, no blast.
- **Charge (Q).** 0.3 s wind-up, then a straight line where she looks, level with the ground, 11 m at 15 m a second. She cannot turn. The first enemy she meets is taken along in front of her: 30 damage. If they meet a wall, a closed gate or a built thing: 60 more and she stops. Otherwise they are pushed 2 m off at the end. Others she brushes against are only pushed aside 1 m, no damage. Stopped by walls and by things that were built (and does the double of 60 to those). Never off a protected spot, never through a gate or a room door, never into the other crew's room. Not predicted for the one who is carried, smooth for everyone at 200 ms. 11 s wait. Carried people can still use abilities that move them: Dash, Reel, Dig get them out.
- **Restart (E, ultimate).** Costs 150 s of charge like the others. It can only be used when she has just been killed: her own screen says so ("E" and one short word), for 4 s, and the light in her chest beats while she can. Pressed: her mechanical heart turns over. 2.0 s that everyone near hears and sees, on the spot where she fell, sparks along her body. Then she stands up with 240 health and a blast of 6 m: 50 damage, falling to 25 at the edge, and a push of 4 m away from her. The one who killed her keeps the kill. While the 2 s run nobody can hurt or stop her: the answer is to walk away, or to be ready for her. Pressed while alive: a dull click and nothing happens, nothing is lost. Not pressed: the charge stays for the next life (it empties each round like everyone's). Not when she fell off the map or the round is over. She does not count for the point or the cart until she stands. (mine: the exact times)
  When she is ready (charged) enemies who look at her see her chest burn brighter: a fair warning before they kill her.

## Answers
Stay away from her: past 12 m she can do nothing. Shoot from the side, or stop shooting when the hammer is almost full. Step aside when she lowers her shoulder. Kill her last, or walk 6 m away when she goes down.

## With the round
She walks in front of the cart with the magnet up, breaks what the others built around it, and is the one who goes down on the point and gets up again.

## Bot
Closes in along cover, magnet when two or more enemies or one strong shooter look at her within 25 m and she is not in reach, lets go when full or an enemy is within 8 m; swings in reach; charges at somebody within 9 m who has a wall behind them, or to reach a lone support; Restart if an enemy or the point or cart is within 10 m, always when it would decide the round.

## Also
- 8 cards and four suggested items, kit page (short), binds, icons drawn as the present ones are, the keys on screen: how full the magnet is.
- A sound and an effect at every moment (SHARED.md).
- Model and look are the designer's: `work/models/done/anka_rigged.glb`, hammer `anka_hammer_done.glb`.
- Voice: number 7 of `work/voices/design`; her twenty lines are in `work/voices/lines.py`.

## As built (28 Dec, branch `anka-kit`)
Every number above is in the game as written: none had to change so far. What the text left open:
- Charge: she runs over spore pods (0.36 m high); everything built that is higher stops her (lamps, stakes, mushrooms, machines, walls). Shot at, two Ankas can hold up magnets: the nearest on the shot's way takes it.
- On her own screen and on that of the one she carries the two are drawn together (abilities/anka_hold.gd), for at 200 ms each would see the other four metres off. Shots of the carried one at her are judged at that place too. Everybody else sees both a moment in the past, as always.
- Restart: E held while she dies counts at once. Not outside of play, not off the map or with no floor within 6 m under her. The usual six seconds run on until she presses.
- Practice yard: nothing there kills quickly, so with a full charge E drops her where she stands, and E again brings her back.
- Balance, bots only: 14 matches (78 minutes alive) gave 527 damage a minute, 1.5 kills and 2.1 deaths, against Sunday 345, 0.9, 1.4 and Moda 461, 0.9, 0.8. She trades more than the other two fronts, and about one death in six is one she got up from. Bots hold their fire at the magnet, so it catches little with them. No number changed for it; people have to show whether 2.1 deaths is too many.
