# Kits: Ines, Merjensy, Koshen, Morra

Numbers are in `../../HEROES.md`. This file is the exact rules. Fight simulation: `python3 duel.py` (under a minute).

## Summary

| Hero | What playing them feels like |
|---|---|
| Ines | A patient shooter whose misses become a trap you set by moving. |
| Merjensy | Lighting one corner of the map and daring the enemy to walk into it. |
| Koshen | Blind, patient, listening, then suddenly behind them. |
| Morra | Steering a big, slow, fragile thing over your friends while everyone tries to cut it down. |

**Decided (2026-12-25)**
1. Koshen carries the old warning sign he was found under, on his back. He plants it and puts his ear to it to Listen. He digs with his claws, not with the sign.
2. Merjensy heals only through her lamps. Her beam can make one lamp stronger.
3. Every round starts with an empty ultimate (the designer). Charge survives death within a round, not the end of it.

## Changed from the earlier ideas
| Hero | Change | Why |
|---|---|---|
| Koshen | The sign is his object | Failed our test: nothing to recognise or build abilities from |
| Koshen | Dig goes through walls, is aimed, enemies can use it | Makes it a route, not a teleport |
| Koshen | Listen is something you choose to do, and enemies hear it | Always-on wall vision has no decision and no answer |
| Koshen | Cave-in holds people and does not dig real pits | Buildable on floors, balconies and the point |
| Merjensy | Beam can feed a lamp | Planting three lamps and waiting was dull |
| Merjensy | Overload flickers for 0.8 s first | Every strong thing needs a warning |
| Merjensy | Ultimate only sees around lamps and her | "Holds a place", and there is somewhere to run |
| Morra | Kite is always flying; Ride and Stake are the abilities | She had three abilities |
| Ines | Recall draws its lines first; ultimate is three charged blasts (the designer, 27 Dec) | Each one can be seen coming and stepped off |

## Rules for all four
- Ultimate charge: 150 s. Each 40 damage or healing done takes 1 s off, at most 30 s off per charge. Dying keeps the charge. Being interrupted during the wind-up (death, Toll) spends half.
- Toll stops wind-ups that are running (Recall, Reel, Ride, Stake, Dig, Overload, every ultimate). The ability then waits its normal time.
- Healing from different sources does not add up: a person gets only the strongest one. (Normal regeneration after 4 s is separate.)
- Nothing may be placed, dug or aimed into a tunnel room, a base spawn room or through a barrier. Barriers stop all of it.
- The bell (Sunday's Drop): nothing goes in or out, including heals, beams, recalled shots and cave-ins. A bell landing on a lamp puts it out while it stands. The bell cannot land on a kite peg.
- **Server decides:** cooldowns, charge, range, line of sight, placement being legal, all damage and healing, where every object is.
- **Client predicts:** own shots and ammo, own ability wind-up animation and timer, own movement (Reel, Ride, Dig travel). If the server says no, undo quietly and give the wait time back. Damage numbers and hit markers only after the server agrees.
- Never send a client the position of anyone they are not allowed to see. Reveals and Listen are sent only while active and only to that crew.

## Ines
**Hanging shots**
- A shot misses if it touches no enemy and no enemy object (lamp, kite, peg, bell). Hitting an object is a hit: it does not hang.
- It hangs 0.25 m short of where it struck the map, or at 30 m along the line if it struck nothing by then. A shot that hits something past 30 m still hangs at 30 m.
- Friends don't stop shots. Sunday's Ring destroys a shot: it does not hang.
- At most 6 hang; a seventh removes the oldest. Each lasts 8 s. They stay where they are even if a door closes or the cart moves.
- On death every hanging shot disappears, including ones already flying.

**Recall**
- At the start of the 0.6 s wind-up, each shot draws a thin line to her chest; lines follow her. At the end they lock. Moving during the wind-up is aiming; an enemy who steps off a locked line is safe.
- Shots fly at 40 m/s. Each stops at the first wall, floor, deck, closed door, bell or (from outside) Ring. It passes through enemies, hitting each once. One person takes at most 3 hits per Recall (120).
- A shot with no clear line still flies and dies on the wall. Recall with nothing hanging does nothing and costs nothing.
- Recalled shots are gone.

**Reel**
- Needs a shot within 20 m, under her crosshair (within 3°), in clear sight from her eye.
- 18 m/s straight. Her body stops at the first thing it can't pass; then she falls normally. She can shoot while flying. Uses the shot up, even if she is stopped early.

**Ultimate**
- Full Bore (the designer, 27 Dec; it was: every miss of this life flies back at once). She plants her feet: no walking, no jumping, she can turn and aim. Three blasts go off by themselves along her aim: the first after 1.0 s, the others 0.7 s apart.
- 150 each, 0.35 m wide to each side of the line, through people and what they have put up; stopped by a wall, the cart, a bell, a screen or a Ring. One that meets nobody hangs like any other miss: Recall and Reel can use it.
- Staggered while the first charges: half the charge is lost. Later: what has not gone off is lost. The rifle fires again 0.4 s after the last.
- Seen: the rifle stands on end in her right hand, then comes down to arm's length; light winds up round her; from then on a dashed line shows where the blast will go. She sees it from behind her own left shoulder (motion/shoulder.gd). Shots are judged from her eyes all the same, and the crosshair lies on what they meet.

**Seen and heard:** hanging shots glow pink-white to everyone, through fog but not walls. A miss makes a soft chime at its spot. Recall: rising glass note from her and from each shot (25 m). Ultimate: a rising creak and a clack just before each blast, heard by everyone within 40 m.
**Predict:** her own hanging shot appears at once; remove it if the server says it hit. Reel movement. **Server:** shot positions, recall paths and hits, all three blasts.
**Bot:** shoot from 12 to 30 m. After 2 or more misses, step sideways until a line from a shot to her crosses an enemy, then Recall. Reel to a shot when a melee enemy is within 5 m, preferring the farthest and highest. Ultimate with two or more enemies in sight (one if the crew goes all in), none of them close, above 45% health.

## Morra
**The kite**
- It flies 6 m above the floor under it and follows the path she walked (so it never passes through a wall), at 3 m/s. If it falls more than 12 m behind on that path it speeds up to 6 m/s. After Dig travel or a respawn it jumps to her and unfurls again (1 s).
- Healing: a person heals if their feet are within 4 m of the spot under the kite and nothing solid is between the kite and their head. So roofs and balconies shelter you from it.
- Charge: counts up while it flies full size, to 10 s. Resets when it is shot down, she dies, or it has been folded for 3 s.

**Ceilings** (measure from the floor under the kite to the first solid above)
| Clear height | Kite |
|---|---|
| 6.5 m or more | Full |
| 4.5 to 6.5 m (arcade, 5 m) | Flies just under the roof, 2.5 m circle, no charge gain, no Ride, no ultimate |
| Under 4.5 m (under or on the balconies, tunnel rooms) | Folded: no heal, no charge gain |

- On the rooftops it flies 6 m above the roof. The invisible blockers above the arcade roof and stairhouse do not stop it. Use the lowest result of 3 rays across its width, and ease the height over 0.5 s so it doesn't jitter at edges.

**Shot down:** any hit from a gun, rubble or a burst can damage it. At 0 it drops as cloth and returns after 10 s, unfurling over her. Healing stops at once.

**Stake**
- Peg goes into ground within 1.5 m of her, or into the cart. 0.6 s wind-up. The kite hovers above the peg for 10 s. Press Q again to reel in early. The wait (8 s) starts when it is back.
- On the cart: the peg rides it, on either crew's haul or a steal. It does not change who moves the cart. The kite drops low under the arcade roof like anywhere else.
- Peg broken (100 health): the kite falls, as if shot down.
- If she dies the peg and kite go at once.

**Ride:** needs full-size kite, not staked. She is pulled in a straight line to 1 m under it (stopped by anything solid), hangs up to 3 s, can shoot and turn, can't steer. Press E or jump to drop. No fall damage in the game. Damage to her does not drop her; Toll does.

**Full cloth:** needs full-size conditions at cast. Circle 9 m, kite health set to 500, then back to what it was (up to 250). If carried under a low roof it shrinks by the table above and the timer keeps running. Staked plus Full cloth is allowed.

**Seen and heard:** kite and line visible to all; the circle is drawn faintly on the floor to both crews. Cloth flapping (15 m), a loud snap when shot down (30 m), sail crack for the ultimate (everywhere).
**Predict:** bolts' flight (visual), Ride movement. **Server:** kite position (clients only smooth it), health, ceiling size, heals, bolt hits (rewind for lag as the gun does).
**Bot:** walk so the kite covers the most hurt friends or the cart; stay 8 to 15 m from enemies. Prefer routes with open sky. Stake on the cart when escorting and no enemy can see the peg. Ride when an enemy is within 6 m and none further off has a clear shot. Full cloth when 3 friends are within 9 m and 2 are below 60% health.

## Koshen
**Dig**
- Entrance: the ground at his feet. Exit: a marker on the ground in the direction he faces; looking further up or down moves it between 4 and 14 m. It is drawn through walls, violet when legal, red when not.
- Legal: both ends on ground level or the point (height 0 to 0.4). Never decks, balconies, rooftops, ramps, stairs or the cart. Exit needs a 1.9 m high, 1 m wide clear space. Not inside the cart's footprint plus 1 m. Not in a protected room or past a barrier. The exit must be reachable on foot in under 40 m (use the bot waypoints), so no sealed pockets and no out of bounds.
- 0.9 s wind-up: he stands still. Then both holes are open 6 s.
- Stepping onto the middle of a hole (0.6 m) takes you: hidden 0.6 s, then up out of the other, facing the same way. Both directions. While under you can't be hit or act, and don't count for the point or cart. No using a hole again for 1 s.
- Cart rolls over a hole: both close. Anyone under comes out at the other end. Bell lands on a hole: that hole is inside the bell. Koshen dies: they close, travellers still come out.
- Wait 14 s from closing.

**Listen**
- 0.4 s plant, then up to 3 s; press Q to stop early. Stops if Toll hits. He can turn his head, nothing else.
- Every 0.3 s the server sends his crew the spot of each enemy within 18 m (flat, any floor) moving faster than 1 m/s. In the air does not count; landing does. Still means hidden.
- Every enemy within 18 m hears the ping and sees a small ear icon while it lasts.

**Cave-in**
- Aim the ground marker at any floor he can see, up to 20 m (balconies and rooftops allowed here). Needs line of sight.
- 2 s of cracking. Then every enemy whose feet are within 6 m of the centre and within 1.5 m of its height takes 100 and is held 2.5 s: no walking, jumping, Reel, Ride, or using holes. Aim, guns and other abilities work. No real hole: a cracked, sunken look for 3 s. Floors below a balcony are untouched.
- Destroys lamps and pegs in the circle. Never moves or stops the cart by itself (a held person still counts for point and cart).
- **Toll's slow does not apply to anyone inside a rumbling circle.**

**Seen and heard:** wind-up scraping at both ends (25 m); holes glow dull violet; knock and dust at the exit 0.4 s before someone pops out. Listen ping (18 m). Cave-in rumble and cracks to everyone, controller and screen shake inside the circle.
**Predict:** wind-up, travel and coming out. **Server:** legality, who uses a hole, Listen positions, who is held. A held client must stop predicting movement.
**Bot:** Listen when no enemy is in sight and he is near a fight. Dig to come out 3 to 5 m behind a support or damage hero who is looking away, or to get home when under 80 health. Rubble while approaching. Cave-in on 2 or more enemies on the point or around the cart, or on one who is already busy. Against him, bots wait at the exit if they have over 100 health.

## Merjensy
**Lamps**
- She owns 3. Each is on her rack, planted, or being rebuilt (6 s).
- E throws one up to 12 m in an arc. It stays only on a flat floor (ground, deck, rooftop, balcony, the point). Off a wall or ramp it drops to the floor below; off the cart it bounces to the ground beside it. Lamps never ride the cart.
- 4 s between throws, also when it only moves one (0.5 s was spam: the designer, 26 Dec).
- With an empty rack, E moves the oldest planted lamp. Walking over your own lamp picks it up.
- Light: 4 m around the lamp, only where nothing solid is between lamp and person's chest. Friends heal; enemies are outlined to her crew, for as long as they are in it plus 0.5 s.
- 75 health. All go out when she dies.

**Beam and feed:** instant, 18 m on enemies, 9 damage every 0.1 s. Held on her own lamp (within 30 m, in sight) it feeds it: 45 a second while held. One lamp at a time, no damage meanwhile.

**Overload:** the lamp nearest her crosshair (within 5°, 30 m, in sight). 0.8 s flicker and whine; the lamp can be shot to defuse it. Bursts 4 m, 90, needs a clear line from lamp to target. Hurts enemies and enemy objects only.

**Every light:** planted lamps get 6 m and 35 a second (no feeding needed). Her crew sees enemy outlines through walls within 18 m of a planted lamp or of her. Each lamp can still be shot; if she dies it ends.

**Seen and heard:** lamps glow green to all; each hums (8 m). A revealed enemy gets a green edge on their screen, so they know. Overload whine (20 m). Ultimate buzz (everywhere).
**Predict:** the throw arc and beam visuals, rack count. **Server:** lamp position and health, who is in light, reveals, feed, burst.
**Bot:** plant on the point, on the cart's road ahead, and at side doors; keep one lamp for a flank route. Feed when a friend in a lamp is under 60%. Overload when an enemy stands within 3 m of a lamp. Every light when the point or cart is contested with 3 friends near lamps.

## Miserable combinations
| Combination | Why it is bad | Fix (included above) |
|---|---|---|
| Toll + Cave-in | Slowed people can't get out in 2 s | No slow inside a rumbling circle |
| Drop + Cave-in | Trapped in the bell, then the floor goes | Cave-in doesn't reach into the bell |
| Drop on a lamp, then Overload | 90 damage you can't avoid | The bell puts lamps out |
| Lamp + kite healing | Nobody can be killed | Only the strongest heal counts |
| Lamp reveal + Cave-in or Ines ultimate | Seen through walls, then hit | Both still need line of sight; walls save you |
| Ring + kite over the cart | The kite can't be shot | Ring does not protect the kite or lamps |
| Holes into a spawn or tunnel room | Spawn trapping | Not allowed |
| Staked kite on the cart + Sunday | A very hard cart to stop | Allowed for now; the peg has only 100 health. Watch it in play |

## What the simulation found
"Gun" is today's basic gun with 200 health. Seed is fixed, so it repeats exactly.

```
TIME TO KILL a 200 health target that stands and takes it (seconds, typical aim)
              5 m   12 m   25 m
Gun           1.8    2.3    3.5
Sunday        2.9      -      -
Ines          2.4    2.4    2.4
Koshen        2.0    6.2   15.6
Merjensy      2.8    3.2      -
Morra         2.4    3.6    6.0

ONE ON ONE, row's win % against column (ranges weighted 35/45/20)
              Gun Sunday  Ines Koshen Merj. Morra   ALL   5 m  12 m  25 m
Gun             -     35    38     50    64    56    49    47    49    49
Sunday         65      -    71     47    57    56    59    71    56    45
Ines           62     29     -     45    60    49    49    34    49    74
Koshen         50     53    55      -    39    51    50    49    46    58
Merjensy       36     43    40     61     -    40    44    50    50    20
Morra          44     44    51     49    60     -    50    48    49    54

KOSHEN GETS THE JUMP (out of a hole 3 m away, they need 0.6 s to turn)
  Gun 92  Sunday 72  Ines 90  Merjensy 68  Morra 84

Crews with the hero against crews without:   2v2   5v5
  Gun                                         52    52
  Sunday                                      60    60
  Ines                                        51    54
  Koshen                                      40    40
  Merjensy                                    44    42
  Morra                                       52    52

ULTIMATE CHECK, 5v5: crew with one ultimate ready wins (50 = does nothing)
  Sunday 49  Ines 61  Koshen 52  Merjensy 64  Morra 64
```

**Good and bad match-ups**
- Sunday eats Ines up close; Ines and anyone patient beat him by keeping distance and walls between.
- Ines owns long sight lines and is weak under 8 m.
- Koshen face to face is ordinary (worst against Merjensy, 39). With the jump he beats everyone, Merjensy least. 90% against a gun or Ines may be too much: watch it, and lengthen the knock at the exit if so. Sunday was meant to beat him clearly and only breaks even (47).
- Merjensy loses most duels and should: her value is the ground she lights.

**Outside the targets**
- Time to kill: Sunday 2.9 s and Merjensy 2.8 s are slower than 2.5 s. Sunday's numbers are yours and I did not touch them; a swing every 0.8 s would bring him to 2.65. Merjensy is a support, so I left her.
- Koshen's crews win only 40% (Sunday's 60%, Merjensy's 42 to 44%). The simulation gives him almost none of what makes him good (see below), so I did not buff him.
- Sunday's ultimate shows 49: in a stand-up shootout Toll does little, because people can still shoot. Watch whether it feels weak in play.

## What this simulation cannot tell
- There is no map: no corners, cover, height, routes, the point or the cart. Cover is one guessed number.
- Aim is a guessed hit chance per range. The win rates move a lot if real people aim differently, especially Ines.
- Dodging warnings is a guessed chance too, and that is most of the game's "better decisions win".
- Not modelled at all: Listen, Stake, Ride, ceilings, lamp reveals, shooting lamps or the kite, Koshen's crew using his hole, stealing.
- Sunday's Drop only traps enemies, and ultimates are crude.
- It cannot say whether anything is fun.

Use it to catch a number that is wildly wrong. The real test is playing on the grey map.

## Closest existing heroes
Short web searches, so "nothing found" is not proof.

| Ours | Closest | What makes ours different |
|---|---|---|
| Ines | Xayah (League of Legends, not a shooter): leaves feathers and calls them back through enemies. This is the nearest thing to Recall, and it is close. | Only misses stay, in first person and in mid-air; lines warn first; she can pull herself to one |
| Merjensy | Illari's healing pylon (Overwatch), Grohk's healing totem (Paladins): a post you can shoot that heals | Three of them, they show enemies, her beam feeds one, one can be burst, and the count hangs on her body |
| Koshen | Symmetra's teleporter (Overwatch) for the linked pair; Venture (Overwatch) and Mo & Krill (Deadlock) for digging | Venture and Mo & Krill dig to move themselves; ours leaves a two-way route enemies can use too, and hears footsteps that standing still hides |
| Morra | No kite healer found. Nearest idea: Lúcio's aura (Overwatch), healing that moves with you | A separate thing in the sky that lags behind, can be shot, pegged down, climbed, and shrinks under roofs |
