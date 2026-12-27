# What the four new heroes share

Four people build Ines, Koshen, Merjensy and Morra at the same time, each in their own copy of the game. The copies are merged afterwards, so anything two heroes need has ONE name, ONE place and ONE owner. The owner builds it fully. Anyone else who needs it before then writes the smallest version that works, in the same file with the same names, and says so in the report; at the merge the owner's version stays.

## Order in heroes/list.gd (also what is sent)
gunner, sunday, ines, koshen, merjensy, morra. In your copy add only yours; put a one-line comment with the full order. Never write a hero's index as a number anywhere.

## Files
- Yours alone: `heroes/<key>.gd`, `heroes/<key>_look.gd`, `heroes/<key>_bot.gd`, `abilities/<key>_<ability>.gd`, `tests/abilities/<key>_test.gd/.tscn` (and a network part for your hero next to `tests/net/abilities.py`).
- Shared files (`net/*`, `player/*`, `abilities/kit.gd`, `things.gd`, `things_view.gd`, `ability.gd`, `bots/*`, `main/*`): small added pieces only. No renaming, no moving, no reformatting. Hooks go on Ability or Hero as virtual functions, so that nothing in `net/` knows any hero.

## Shared pieces
| Piece | Owner | Others who use it | Shape |
|---|---|---|---|
| Healing | Merjensy | Morra | `abilities/healing.gd`, server only. `offer(target, per_second, healer)` any number of times in a tick; at the end of the tick each person gets only the strongest offer. Fractions add up over ticks. Healing done earns charge like damage does (40 = 1 s, at most 30 s per charge). A healer gets half from their own source. |
| Objects that can be shot (lamp, kite, peg) | Merjensy | Morra, Ines (hitting one is a hit), Koshen (cave-in breaks them) | On Ability: `thing_target := false` and `thing_shape(thing, tick) -> Dictionary` (centre, radius, height). Guns, blows, arcs and bursts of the other crew damage them through `Things.hurt`, rewound for lag as people are. They never block walking. |
| Something extra about a Thing | Merjensy | all | `Thing.extra: int`, 16 bits, at the end of its packing. Your ability decides what it means. One field only. |
| Seen through walls | Merjensy | Koshen | `net/reveals.gd`. Server: `show(crew, target_slot, kind, ticks)`. Sent only to the crew that may know, only while it lasts. Kinds: OUTLINE (lamp), RIPPLE (a spot, not a person: Listen). The person seen is told that they are. |
| Being pulled in a straight line | Ines | Morra (Ride) | In `player/player.gd` as predicted state: `pull(to, speed)`, stops at the first thing the body can't pass, `pulled()`. Survives reconciliation like the rest of the state. |
| Held in place | Koshen | Ines and Morra check it before a pull | Third status in `kit.gd`: `HELD`. No walking, jumping, pull or holes. Turning, guns and other abilities work. Wears out like the other two. |
| Gone under | Koshen | - | Predicted state on the player: hidden, can't be hit or act, doesn't count for point or cart. |
| Shots that take time to arrive | Morra (straight), Koshen (arc) | - | `abilities/flight.gd`: position from the start, the direction and the age only, the same on every machine; the server alone decides hits. |

## Rules for everyone
- `kits/BUILD.md` has the exact rules, `../HEROES.md` the numbers. Where they disagree, BUILD.md wins. An ultimate cut off during its wind-up loses HALF its charge (already in `kit.gd`).
- The server decides damage, healing, legality and positions. The owner's machine predicts its own movement and wind-ups and undoes quietly. Never send a client the place of someone it may not know about.
- Amber/orange belongs to the cart alone. Ines glows pink-white, Merjensy green, Koshen dull violet, Morra pale cloth and sky blue. Both crews must be able to tell whose something is.
- Plain shapes from `parts.gd` are right for now. The real models are being made separately; keep each look in `<key>_look.gd` so it can be swapped. Your own hands and weapon never have an outline.
- Short words on screen: names of abilities at most, no explaining sentences.

## The cart is solid (the designer, 2026-12-26)
Being built in the live game by the Sunday agent. At the merge every hero's shots, beams, throws, lamps, holes, pulls and the kite's line must treat it as a wall that moves, through the one function that build provides. Lamps still never ride it; Morra's peg still does.

## Sounds and effects are part of the kit (the designer, 2026-12-26)
Every ability needs BOTH a sound and a visual effect at every moment: wind-up, leaving the hand, in the air, landing on stone, landing on a person, ending or breaking; for herself, a mate and an enemy. A kit without them is not finished.
