# Two new heroes: Moda and Reva (asked for by the designer, 2026-12-26)
the designer gave the role and every ability. The numbers are a first guess and may be tuned from tests; the idea of each ability may not change.
The rules in SHARED.md ("Rules for everyone", healing, things that can be shot, statuses, pull, flight) still hold. Keys: left click attack, right click ability 1, Q ability 2, E ultimate.
The game is "deliberate, not chaotic": every strong thing warns first and has an answer.

## Moda (front line) - his name was "motor"
One object: his right arm, a minigun spun by an old motor.
**His look (the designer, 2026-12-26):** a big, bulky, bionic man. His right arm IS the minigun (motor at the elbow, shotgun mouth under the barrels); his left is a normal hand. Scrappy armour. So the minigun and the shotgun fire from the right arm, and the left hand slams the shield down and goes up for the war cry.
- Health 400, a little slower than others (like Sunday). Body as Sunday's.
- **Minigun (left click, held).** 0.6 s to spin up (heard by everyone), then 11 shots a second, 9 damage each, hits at once, full damage to 16 m, falling to 4 at 32 m, nothing past 45 m. Spread 2.6 degrees when it starts, 1.4 after 1 s of firing. He walks at 65% while it spins. 5 s of firing overheats it: 2 s of steam, no minigun, everything else works. It cools at twice the speed it heats. The barrels go from iron to glowing red with the heat, muzzle first, for everyone to see (the designer). Letting go keeps it spinning 0.4 s, so tapping does not cost the whole spin-up.
- **Shotgun (right click).** 0.25 s wind-up, 9 pellets of 11 damage in a 9 degree cone, falling to nothing at 14 m. Whoever takes 5 or more is pushed back 3.5 m (never through walls, never off a protected spot; pushed off the map counts as his kill). 5 s wait. Works while the minigun is hot. Does not need a spin-up.
- **Shield (Q).** Slams a curved wall of old light down 2 m in front of him: 4.5 m wide, 2.4 m high, 500 health, 6 s. His crew's shots, throws and beams pass, the other crew's stop on it. People walk through it. Set within 2 m of the cart it rides with the cart. 0.35 s wind-up, 13 s wait from when it is gone. One at a time. Koshen's holes, Morra's peg and Merjensy's lamps are not stopped by it; bursts (Overload, cave-in) are not either.
- **Rally (E, ultimate).** 1.2 s wind-up: he roars. He and friends within 15 m that he could shout to (through walls is fine) get for 8 s: 75 extra health on top of full that is lost first and not healed, 20% faster running, 20% faster attacks and reloads. Friends are clearly marked for both crews. Costs 150 s of charge like the others. Interrupted in the wind-up: half is lost (kit.gd does it).
- Answers: he is slow and loud, get behind the wall, wait out the heat, stay past 20 m, interrupt the roar.
- Bot: holds a corner or the cart's front, fires in bursts so as not to overheat, wall when two or more enemies see him or when the cart is being contested, shotgun within 7 m, Rally when three friends are near and a fight has started.

## Reva (flank) - his name was "forever"
One object: a big old rotor blade he throws and that always comes back.
- Health 180. Runs 8% faster than others.
- **Boomerang (left click).** 0.12 s wind-up, flies 26 m a second to 15 m, then back to WHERE HE IS NOW at 30 m a second. 50 damage (45 before 27 Dec) to each person once on the way out and once on the way back. A wall turns it round at once. Nothing to throw until it is back in his hand, so walking towards it, or throwing at someone close, is faster: near a wall about 0.45 s, at full length about 1.1 s. Bells and shields: it turns round there and hurts them. Drawn the same on every machine from start, direction, age and his known places; the server alone decides hits, rewound as with other slow shots. If he dies it falls.
- **Dash (right click).** 8 m the way he looks, level with the ground unless he is in the air (then up to 30 degrees up or down), in 0.22 s. Stops at walls and people's shields do not stop him. Goes through no gate, room door or fence. Predicted on his machine, no pull-back at 200 ms. 7 s wait. Catching the blade during a dash takes 2.5 s off the wait.
- **Rush (Q).** Runs 40% faster for 4 s, and his steps are quiet. No wind-up. 12 s wait after it ends. Does not add to the cart's push or to Rally: the bigger speed counts.
- **Unseen (E, ultimate).** 0.5 s wind-up with a sound everybody near hears. Invisible until his next attack (throwing), at most 12 s. Dash and Rush do not end it. Being hurt makes him flicker for 0.4 s but does not end it. Within 4 m an enemy sees a faint shimmer. His first hit within 1 s after coming out does 50% more. He does not count for the point or the cart while unseen. Lamps' light, Listen and Every light still show him. The server does not send his place to the other crew while they may not know it (beyond the shimmer distance), the same way as "gone under". Own crew sees him faintly. Costs 150 s of charge.
- Answers: he has nothing in his hand while the blade is out, turn your back to a wall, lamps, and he is weak in the open.
- Bot: goes round by the flank paths, throws when an enemy is alone or already fighting, dashes away under 40% health, Unseen to get behind the crew around the cart.

## Both
- 8 cards each and four suggested items in the style of the others (abilities/cards.gd, sim/shop_rules.gd), kit page text, binds, icons drawn as the present ones are, sounds asked for by name (list the names wanted, make none).
- Colours of what they make: not amber or orange (the cart's), not crew blue or red. Moda pale lime `d6f27a`, Reva silver white `e6eef5`. the designer is still choosing their looks, so keep colour in one constant.
- Stand-in bodies from parts.gd with the right outline (Moda huge, his right arm the gun, a normal left hand; Reva slim, blade in one hand), swappable later exactly like the other heroes' `_look.gd`/`_body.gd`.

## Reva's look (the designer picked, 26 Dec)
The middle one of `concepts/round-6/reva-gemini-pick-middle.png`: a mask of mirror pieces over the whole face, dark messy hair, bare arms, black clothes, pale cloth wraps round chest, forearms and legs, a big bent blade. The picture's STYLE is wrong (outlines, texture, too many small wraps): keep the idea, draw it in the game's style.

## Moda's look (the designer picked, 26 Dec)
Rough C, `concepts/round-6/moda-pick-C.png`, built by `work/models/build/moda_rough.py -- c`: olive ammunition drum across his back, ribbed hose over the right shoulder into the gun arm, welding mask with one lime slit, round olive lid on the belly, olive knee caps, black top, iron legs, bare left arm with a normal hand.

the designer, 26 Dec, later: Reva's arms are mutated: black hands and forearms fading to skin half way up the bicep, purple veins. No spiky hair: soft and short. The boomerang is a boomerang he throws. Models: `work/models/build/{moda,reva,reva_blade}.py`, rigs in `build/rig.py`, finished in `work/models/done/`.
