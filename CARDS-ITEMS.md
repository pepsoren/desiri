# Items and cards

Everybody has everything from the first match. Nothing is unlocked, bought with money or random.
All of it together is a small edge on top of skill: see the numbers at the end.
There are no talents.

## Items

Bought with **scrap** (the hex nut). Four kinds, one item of each kind, three levels. Level 2 costs twice
the first price, level 3 three times. An item lasts for the match and cannot be sold, but everything bought in one visit can be
undone for its full price until you leave.

You can buy while the doors are shut, in your base's start room, in a tunnel room of your own, and while you are down.
**B** opens the shop. 1 to 4 picks the kind, then 1 to 3 the item.

| Kind | Item | Price | Does | Level 1 / 2 / 3 | Why |
|---|---|---|---|---|---|
| Attack | Salt | 300 / 600 / 900 | Who you hit is healed less, for 2 s | 15 / 30 / 45% | Anti-heal, never free. Level 3 leaves 55% of the healing, where old Cauterize left 10% |
| Attack | Crowbar | 250 / 500 / 750 | Hits lamps, kites, pegs and bells harder | 20 / 40 / 60% | The answer to lamps and kites when nobody wants Salt |
| Attack | Dye | 250 / 500 / 750 | Your crew sees who you hit through walls | 1 / 1.5 / 2 s | For crews that talk: a hit is a call-out |
| Defence | Hobnails | 300 / 600 / 900 | Slows, holds and staggers end sooner | 12 / 24 / 36% | Against Ring pushes, Stake, Toll |
| Defence | Thick coat | 300 / 600 / 900 | Blasts and ultimates hurt less | 5 / 10 / 15% | Only blasts and ultimates, so no weapon ever needs one more hit |
| Healing | Bandage | 250 / 500 / 750 | You are healed more | 10 / 20 / 30% | Worth it only with a healer in the crew |
| Healing | Flask | 250 / 500 / 750 | Health for every takedown | 10 / 20 / 30 | Paid by takedowns, not by hits: no life steal |
| Healing | Rations | 200 / 400 / 600 | Health comes back faster out of a fight | 15 / 30 / 45% | For whoever has no healer |
| Utility | Light pack | 300 / 600 / 900 | Run faster | 1.5 / 3 / 4.5% | On the ground only: no jump reaches further than before |
| Utility | Old watch | 350 / 700 / 1050 | Abilities are back sooner | 3 / 6 / 9% | All waits together never drop by more than 25% |
| Utility | Battery | 350 / 700 / 1050 | Ultimate is ready sooner | 4 / 7 / 10% | 150 s becomes 135 s at level 3 |

A full set is 12 levels and about 7,200 scrap, more than a normal match pays. You choose.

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
nobody has to open the page. Your own sets are kept on your machine (`user://cards.json`), one per hero.
Change them on the pick page or behind the shut doors. They are locked when the round starts.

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

## What was left out, and why

- **More health, flat armour, more damage to people.** Hits to kill are the game's grammar: three Ines shots (210) beat
  200 health, four claws (200) do, four clappers do. A few percent either way would move all of them, and nobody could see why.
- **Life steal.** It rewards spraying, not placing.
- **A reload item.** Only Ines reloads. It is a card of hers.
- **Mounts** (Paladins' Master Riding): there are none.
- **Anything that changes what the enemy has to read.** Wind-ups, warning times, shapes and radii are the same with every item and card.
  The other side can always trust their eyes. Ring is as wide as ever, Cave-in as loud.
- **Amber** in the shop: that colour is the cart's.

## Where it comes from

Paladins of 2017 and 2018: four kinds of item, one of each, no selling, ×2 and ×3 for the higher levels, bought in the spawn room;
five loadout cards with twelve points and three ready-made decks.

- **Cauterize** (anti-heal) was bought then: 300 credits, 30/60/90% for 1.5 s. It became the one item everyone had to have,
  and in January 2022 it was given to everybody for free. Salt is weaker (15/30/45%), and Crowbar in the same
  column answers the same healers by breaking what they heal with, so there is a real choice.
- **Cards Unbound** (early 2018) made card levels something you collect. It was hated as pay to win and taken back within two months.
  So: no levels to collect, ever.
- Late Paladins' shop snowballed through credits for kill streaks. Ours pays for time and place first.

Sources: the Paladins wiki (Item Shop, Loadout, patch notes OB64, OB67 and 4.7), Steam guides, PC Gamer and MP1st on Cards Unbound.

## Measured

Whole matches between bots of equal skill, `tests/shop/balance.py`. The gear changes sides on every second run. With 850 to 1,000
kills in a row of the table, its kill number is right to about 0.08 either way; the share of rounds won only to about 10 points.

| What | Rounds | Rounds won | Kills for each death | Damage |
|---|---|---|---|---|
| Everything (4 items at level 3, 12 card points) against nothing | 22 | 62% | 1.14 | 1.04 |
| The ready-made cards against none | 28 | 43% | 0.96 | 0.98 |

The first numbers were too strong: the same everything gave 1.27 kills for each death and four rounds of five. Salt, Thick coat,
Flask, Hobnails, Light pack, Old watch and most cards were cut by a fifth to two fifths until it fell to this.
The first row is the most there can ever be between two crews. In a match both buy.

The game as it is, 24 rounds:

- 1,217 scrap for each player and round; 7.5 of 12 levels at the end of a match.
- The poorest player of a round has 79% of the average, 59% at worst. Even that buys a level or two a round.
- By hero, against the average: Ines 1.19, Morra 1.06, Merjensy 0.96, Sunday 0.92, Koshen 0.87.
- No sign that items decide who wins next, though these are few rounds: who won a round won the next one 9 of 16 times, without any items 10 of 16.
  A crew that began a round two or more levels ahead won 5 of 9.
- One item alone at level 3 for a whole crew, before the last cut (four short runs each, so rough, 0.12 either way): Salt 1.24,
  Thick coat 1.19, Old watch 1.13, Flask 1.05, Crowbar 1.02, Light pack 0.89. Salt and Thick coat were cut again after this.

Bots buy from a fixed list for their hero, so what they buy says nothing about what people will want, and they do not use Dye.

## In the code

`abilities/items.gd` and `cards.gd` are the lists. `abilities/mods.gd` answers every question about one player's own numbers
(`mods.wait(a)`, `mods.run(kit)`, `mods.healed(now)`): abilities are shared by both crews and are never written to.
`abilities/deeds.gd` notices takedowns and hits, `sim/shop_rules.gd` holds the scrap, `main/shop.gd` decides who may buy and tells everyone.
A purchase is announced for a command 12 ticks ahead, so the server and your own machine change on exactly the same step.

Tests: `tests/shop/rules.sh`, `tests/shop/net.py 0|100|150|bad`, `tests/shop/balance.py`, pictures `tests/shop/shots.tscn`.
