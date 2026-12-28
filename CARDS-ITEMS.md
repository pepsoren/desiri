# Items and cards

Everybody has everything from the first match. Nothing is unlocked, bought with money or random.
Items are something you feel; skill still decides: see the numbers at the end.
There are no talents.

## Items

Bought with **scrap** (the hex nut). **Four slots, any mix.** The four headings only help you find things. Nothing is owned
twice; each item has three levels, and level 2 costs twice the first price, level 3 three times. Scrap is the limit: a match
pays for about eight levels, so four things at level 3 never happens. Which four is the choice.

**Selling** gives back three quarters of what was paid. What you bought on this visit comes back whole, and undo takes back
the last buy or sale exactly. So nobody is stuck: swap a Thick coat for a Tin plate when you learn what is killing you.

You can buy while the doors are shut, in your base's start room, in a tunnel room of your own, and while you are down.
**B** opens the shop. 1 to 4 picks the heading, then 1 to 5 the item. 5, then 1 to 4, sells a slot. **Space** buys what is
suggested. **R** takes back.

| Heading | Item | Price (level 1) | Does | Level 1 / 2 / 3 |
|---|---|---|---|---|
| Weapon | Whetstone | 300 | Your weapon hurts more | +6 / 12 / 18% |
| Weapon | Oil can | 300 | You attack more often | +7 / 14 / 21% |
| Weapon | Hose | 350 | Weapon damage heals you | 8 / 14 / 20% of it |
| Weapon | Salt | 300 | Who you hit is healed less, for 2 s | 10 / 20 / 30% |
| Weapon | Crowbar | 250 | Lamps, kites, pegs and bells break faster | +20 / 40 / 60% |
| Ability | Fuse | 300 | Your abilities hurt more | +6 / 12 / 18% |
| Ability | Tin cup | 350 | Ability damage heals you | 8 / 14 / 20% of it |
| Ability | Old watch | 350 | Abilities are back sooner | -4 / 8 / 12% |
| Ability | Battery | 350 | Ultimate is ready sooner | -5 / 10 / 15% |
| Ability | Chalk | 250 | You hurt more for 6 s after a takedown | +5 / 10 / 15% |
| Defence | Stew | 300 | More health | +6 / 12 / 18% |
| Defence | Tin plate | 300 | Weapons hurt you less | -5 / 10 / 15% |
| Defence | Thick coat | 300 | Abilities hurt you less | -6 / 12 / 18% |
| Defence | Tourniquet | 250 | Below a third of your health you are hurt less | -10 / 20 / 30% |
| Defence | Hobnails | 300 | Slows, holds and staggers end sooner | -12 / 24 / 36% |
| Utility | Bandage | 250 | You are healed more | +10 / 20 / 30% |
| Utility | Ladle | 300 | You heal others more | +6 / 12 / 18% |
| Utility | Thermos | 300 | At the point or cart you heal, even in a fight | 4 / 8 / 12 a second |
| Utility | Matches | 250 | You hurt more for 6 s out of your own room | +6 / 12 / 18% |
| Utility | Light pack | 300 | Run faster, on the ground | +2 / 4 / 6% |

Weapon and ability are the two halves of every hero: the shot, swing, blade, beam or orb of the weapon, and everything else.

### Where things stop

| What | Never more than | Why |
|---|---|---|
| Damage: Whetstone or Fuse, with Chalk and Matches | +19% | one blast of Full Bore (150, so 179) still does not one-shot 180 health, and no kill is ever more than twice as fast |
| Armour: Tin plate or Thick coat, with Tourniquet | -30% | Somebody nearly down must still go down |
| Attack speed: Oil can with Moda's roar | +35% | Past that a swing stops being something you can read and answer |
| Waits: Old watch with cards | -25% | As before |
| Healing: Bandage with the healer's Ladle | +40% | Two people must not make one beam unbeatable |

**No item makes one hit of what was two.** A hit that is weaker than somebody's full health never takes all of it at once,
whatever the attacker bought.

### The rules that keep fights readable

- **Attack speed only shortens the pause after a blow or a throw** (for guns, the whole time from shot to shot). Wind-ups,
  warning times, shapes, reaches and radii are the same with every item: the other side can always trust its eyes. Reva's blade
  flies out as ever and only comes home faster. Reload and Sella's bag fill as before. The animation in the pause plays that
  much faster, so no swing is cut or frozen. Parts of a tick are kept from one attack to the next, so 21% is 21%.
- **Life steal** comes only from health really taken off people: not from lamps, bells or the cart, not from a shield or
  health on top of full, not from the part of a hit beyond the last point. A blast or volley that reaches several gives the
  full share for the first and a third for each more. Salt cuts it like any healing. It pays no scrap, and it looks like
  any other healing.
- **Stew** raises your full health by a share of the hero's own, so it is worth as much to a big one as to a small one. Your health goes up and down with it, so selling and buying never heals you, and never kills.

### Why these

- the designer: "i dont like that i am locked at one item per category and i think there could be more for stuff like life steal,
  attack speed attack damage." So: no lock, and each of those three exists, twice where it matters (weapon and ability).
- The number items (Whetstone, Fuse, Stew, plate, coat) are about 18% at level 3 for 1,800 scrap: you feel it, and one
  break point turns. Attack and defence weigh about the same at the same price (see Measured).
- The others change what you do: Chalk pays for a kill chain, Thermos for standing on the objective, Matches for fighting
  close to your own tunnel room, Tourniquet for the last third, Salt and Crowbar answer healers in two different ways.
- Dropped: **Dye** (information is weak to buy, bots never used it), **Flask** (Chalk and the two life steals do its job),
  **Rations** (Thermos is the same idea where it matters).

### Bots and the suggestion

Every hero has a build list in `sim/shop_rules.gd`; bots buy it in order, and the same list makes the one "next" suggestion
on the shop page. Salt is only bought against healers, Crowbar against lamps, kites, shields and pods, Hobnails against
holds, and the armour is Tin plate or Thick coat by what the other crew hurts with. A bot with four full slots sells what no
longer works on anybody. Bots buy during the vote only once their hero is locked.

### Scrap

| For | Scrap |
|---|---|
| Start of the match | 450: one item and a bit |
| Every second of play, dead or alive | 2.5 |
| Every second on the point or at the cart | 2 more |
| Your crew captures or steals the cart | 150 each |
| 100 damage to people / to lamps, kites, pegs, bells | 15 / 10 |
| 100 healing to others / 100 stopped by Ring or bell | 20 / 10 |
| Kill / assist | 35 / 25 |
| Round won / lost | 100 / 200 |

- Losing a round pays more than winning one, so nobody falls out of reach.
- Being there pays more than killing, and healers and front liners are paid for what they do.
- Whoever joins late starts with what the others earned on average.
- Kill streaks pay nothing extra: that only makes the leader richer.

## Cards

Eight per hero. Pick five and spread twelve points over them, one to four on each. Every hero has a ready-made set, so
nobody has to open the page. Your own are presets, up to six a hero, each with a name, one marked to start with
(`user://presets.json`, `ui/presets.gd`): made on the HEROES page of the main menu, picked in a match or in the
practice yard. In a match the cards, like the hero, are chosen before the doors first open (45 s, 20 s once
everyone has locked) and stay that way to its end; someone who comes later has until they lock a hero. Practice
lets you change both at any time.

**Sunday**

| Card | Does (1 point / 4 points) | Ready-made |
|---|---|---|
| Long Ring | Ring holds 0.1 / 0.4 s longer | 3 |
| Quick Ring | Ring is back 0.25 / 1 s sooner |  |
| Ring Walk | Run 2 / 8% faster behind your Ring |  |
| Thick Bell | The bell has 12 / 48 more health | 4 |
| Quick Bell | The bell is back 0.3 / 1.2 s sooner | 2 |
| Light Back | Run 2 / 8% faster while the bell is down | 2 |
| Warm Bell | Your crew under the bell heals 2 / 8 a second | 1 |
| Loud | Shots you stop charge Toll 10 / 40% more |  |

**Ines**

| Card | Does (1 point / 4 points) | Ready-made |
|---|---|---|
| Fast Hands | Reload 3 / 12% faster | 3 |
| Slow Glow | Misses hang 0.6 / 2.4 s longer | 2 |
| Quick Recall | Recall is back 0.2 / 0.8 s sooner | 4 |
| Old Debts | Each Recall hit charges Return by 0.2 / 0.8 s |  |
| Quick Reel | Reel is back 0.25 / 1 s sooner | 2 |
| Long Reel | Reel reaches 1 / 4 m further |  |
| Loaded Reel | Reel loads 1 / 4 more | 1 |
| Running Start | Run 2 / 8% faster for 2 s after Reel |  |

**Koshen**

| Card | Does (1 point / 4 points) | Ready-made |
|---|---|---|
| Quick Dig | Dig is back 0.3 / 1.2 s sooner | 4 |
| Open Holes | Holes stay open 0.4 / 1.6 s longer |  |
| Up and Out | Run 3 / 12% faster for 1 s out of a hole | 2 |
| Burrow Rest | Going down a hole heals 4 / 16 | 3 |
| Blood Scent | A takedown takes 0.75 / 3 s off Dig | 2 |
| Quick Ear | Listen is back 0.25 / 1 s sooner | 1 |
| Wide Ear | Listen reaches 1 / 4 m further |  |
| Stonebreaker | Rubble hits lamps, kites and bells 10 / 40% harder |  |

**Merjensy**

| Card | Does (1 point / 4 points) | Ready-made |
|---|---|---|
| Spare Parts | A lost lamp is back 0.25 / 1 s sooner | 4 |
| Thick Glass | Lamps have 3 / 12 more health | 3 |
| Long Throw | Throw lamps 0.75 / 3 m further |  |
| Own Light | Your lamps heal you 1 / 4 a second more | 1 |
| Afterglow | Enemies stay seen 0.25 / 1 s longer after the light |  |
| Strong Feed | A lamp you feed heals 1.5 / 6 a second more | 2 |
| Quick Overload | Overload is back 0.25 / 1 s sooner | 2 |
| Long Watch | All lights lasts 0.3 / 1.2 s longer |  |

**Morra**

| Card | Does (1 point / 4 points) | Ready-made |
|---|---|---|
| Strong Cloth | The kite has 10 / 40 more health | 4 |
| Quick Mend | A lost kite is back 0.3 / 1.2 s sooner | 3 |
| Fast Kite | The kite flies 6 / 24% faster | 2 |
| Quick Charge | Bolts reach full power 0.3 / 1.2 s sooner |  |
| Long Stake | Stake holds 0.5 / 2 s longer |  |
| Quick Stake | Stake is back 0.25 / 1 s sooner | 1 |
| Long Ride | Hang under the kite 0.25 / 1 s longer |  |
| Quick Ride | Ride is back 0.25 / 1 s sooner | 2 |

**Korda**

| Card | Does (1 point / 4 points) | Ready-made |
|---|---|---|
| Quick Spool | The tape winds back 5 / 20% faster |  |
| Tight Knot | Ties hold 0.1 / 0.4 s longer | 3 |
| Quick Flip | Flip is back 0.3 / 1.2 s sooner | 3 |
| Spare Tape | The guard has 4 / 16 more health | 2 |
| Long Play | The Loop plays 0.4 / 1.6 s longer |  |
| Thick Case | The machine has 10 / 40 more health |  |
| Quick Playback | Playback is back 0.35 / 1.4 s sooner | 2 |
| Long Echo | The echo lasts 0.25 / 1 s longer | 2 |

**Waits in Korda's Loop.** Waits of their crew run 30% faster inside it, on top of whatever cards and items have already
cut off them (the items shorten the wait, the Loop then runs what is left faster). Never an ultimate, never the Loop.

**Anka**

| Card | Does (1 point / 4 points) | Ready-made |
|---|---|---|
| Quick Magnet | Magnet is back 0.3 / 1.2 s sooner | 3 |
| Deep Iron | The hammer holds 12 / 48 more damage | 2 |
| Long Hold | The magnet stays up 0.25 / 1 s longer |  |
| Steady Walk | Walk 4 / 16% faster behind the magnet | 3 |
| Quick Charge | Charge is back 0.4 / 1.6 s sooner | 2 |
| Hard Wall | Running them into a wall hurts 4 / 16 more |  |
| Second Wind | Stand up with 15 / 60 more health | 2 |
| Live Wire | Shots you catch charge Restart 10 / 40% more |  |

## What was left out, and why

- **A reload item.** Only Ines reloads. It is a card of hers.
- **Mounts** (Paladins' Master Riding): there are none.
- **Critical hits, true damage, on-hit extras, buttons to press.** More things to read and no more decisions.
- **Flat penetration.** Armour is one item on each side and small; the answer to it is another item, not a number against a number.
- **Anything that changes what the enemy has to read.** Wind-ups, warning times, shapes and radii are the same with every
  item and card. Ring is as wide as ever, Cave-in as loud.
- **Selling at full price** later: then counter-buying costs nothing and everybody re-kits at every door.
- **Kill streak scrap.** It only makes the leader richer.
- **Amber** stays the cart's and the one main button's.

## Where it comes from

- **Paladins.** Four items once one per category, then the lock was lifted in 2.1: with four free slots the categories are
  only headings. ×1 / ×2 / ×3 levels, selling in the spawn room, an autobuy for new players, shrinking returns when one
  effect is stacked, and anti-heal that grows for everybody.
  [Items](https://paladins.fandom.com/wiki/Items). Here: no lock, four slots, caps instead of shrinking returns (a player can
  read "+12%" and get it), one suggested buy instead of autobuy.
- **Cauterize** (Paladins' anti-heal item) was 30/60/90% and became the one item everyone had to have; it was then given to
  everyone for free. Salt stays weak (10/20/30%, since 28 Dec: it was 15/30/45%, with only two healers to use it on) and Crowbar answers the same healers another way.
- **Cards Unbound** (2018) made card levels something you collect, was hated as pay to win and taken back within two months.
  So: no levels to collect, ever.
- **Deadlock** dropped category slots for universal ones in 2025 ([Flex slots](https://deadlock.wiki/Flex_Slots)), sells back
  at half and refunds in full before you leave the shop ([Sell](https://deadlock.wiki/Sell)); life steal is weaker against
  anything that is not a hero and stacks by multiplying ([Lifesteal](https://deadlock.wiki/Lifesteal)). Here: full refund on
  the same visit, a kinder 75% later because a match is short; no life steal from things at all.
- **Smite 2**: six items, sold back at two thirds, undo until you leave the fountain, attack speed as a share of the base
  ([Items](https://wiki.smite2.com/w/Items)). Here: four slots, undo until you leave, attack speed as a share.
- **Predecessor**: weapon and ability life steal are separate, area damage heals a third, life steal is on damage after armour,
  and anti-heal is 40% for 3 s ([Lifesteal](https://predecessor.wiki.gg/wiki/Lifesteal)). Here: Hose and Tin cup apart, a
  third for each further person, on health really taken.
- **Wind-up weapons.** Where attack speed scales the whole swing, a fast build makes wind-ups unreadable. Here the wind-up
  is never touched.
- **Snowballing.** Paladins paid for kill streaks. Ours pays for time and place first, pays the losers of a round more, and
  starts latecomers with the average.

## Measured

Two measures: every hero against every hero with the arithmetic of the game (`tests/shop/ttk.tscn`), and whole matches between
bots (`tests/shop/balance.py`). The match numbers are a first look, not a verdict: the runs are short (about one round
each), so a crew's share of rounds is right to about 15 points and a hero's to about 20.

### Break points

| Stack (level 3 unless said) | Effect on time to kill |
|---|---|
| Whetstone | ×0.88 on average, fewer hits in 48 of 81 pairs |
| Oil can | ×0.83 |
| Stew | ×1.23 |
| Tin plate | ×1.26 |
| Tourniquet (when low) | ×1.15 |
| Whetstone and Oil can, 3,600 scrap | ×0.74 |
| Stew and Tin plate, 3,600 scrap | ×1.47 |
| Both of those against both | ×1.02 |
| Paid-for attack (8 levels), worst case | never faster than ×0.57 of plain |
| Paid-for defence (8 levels) | ×1.54 on average (1.27 to 2.0) |
| Paid against paid | ×1.08 |

No hero dies in half the plain time, and defence answers attack at about the same scrap.

### Matches

| What | Rounds | Rounds won | Kills for each death | Damage |
|---|---|---|---|---|
| Eight levels of items and the cards, against nothing at all | 11 | 11 of 11 | 2.33 | 1.28 |
| Before the rebuild: four items at level 3 and the cards, against nothing | 22 | 62% | 1.14 | 1.04 |
| The game as it is, both buying | 14 | 8 to 6 | 1.07 | 1.11 |
| Before the rebuild, both buying | 13 | 4 to 8 | 0.98 | 1.06 |

**Gear is now worth far more than it was.** That was asked for (items should be felt), but a crew that buys beats one that
never does every time. In a real game both buy: the poorest player had 74% of the average scrap, a round began with one crew
two or more levels ahead twice in 14, and the crew ahead won one of those two. If crews that fall behind turn out not to
come back, scale the `steps` in `abilities/items.gd` down together.

The game as it is: 1,998 scrap for each player and round (2,105 before).

### Heroes, both crews buying

| Hero | Kills for each death, before → now | Rounds won, before → now |
|---|---|---|
| Azza | 1.80 → 1.88 | 20% → 62% |
| Ines | 2.50 → 2.03 | 62% → 53% |
| Koshen | 0.65 → 0.54 | 30% → 30% |
| Merjensy | 0.78 → 0.62 | 50% → 56% |
| Moda | 0.77 → 0.78 | 50% → 43% |
| Morra | 1.63 → 1.77 | 67% → 69% |
| Reva | 0.52 → 0.48 | 55% → 36% |
| Sella | 2.46 → 2.59 | 50% → 53% |
| Sunday | 0.55 → 0.64 | 57% → 47% |

The spread between heroes was there before the rebuild and is much the same after it; items did not make it. The single
items were not measured in matches, only in the break-point script.

## In the code

`abilities/items.gd` and `cards.gd` are the lists, with the caps. `abilities/mods.gd` answers every question about one player's
own numbers (`mods.hurts(weapon)`, `mods.taken(weapon, low)`, `mods.steals(weapon)`, `mods.wait(a)`): abilities are shared by
both crews and are never written to. Attack speed is in `abilities/kit.gd` (`rate`, `gap`, `pause_of`), part of the predicted
state so client and server agree on the tick. `net/server_side.gd` applies damage, armour, life steal and health;
`abilities/deeds.gd` notices takedowns; `sim/shop_rules.gd` holds the scrap, the slots, selling and the builds; `main/shop.gd`
decides who may buy and tells everyone. A purchase is announced for a command a little ahead (12 ticks and the buyer's round
trip), so the server and your own machine change on exactly the same step.

Tests: `tests/shop/rules.sh`, `tests/shop/page.sh`, `tests/shop/net.py 0|100|150|200|bad`, `tests/shop/balance.py`,
break points `tests/shop/ttk.tscn` (`-- --all` for every table), pictures `tests/shop/shots.tscn`.
