![Desiri](source/brand/logo/desiri-dark.png)

A five against five first-person hero shooter that takes its time. Two crews of scavengers fight over one cart in the ruins of a world that ended centuries ago. *Desiri* means dead city. Work in progress; the name may change.

![Moda and Reva](docs/concepts/round-6/splash-both.jpg)

## Download

- **[Windows](https://github.com/pepsoren/desiri/releases/latest/download/Desiri-windows.zip)**: unzip, start `Desiri.exe`. Windows warns about an unknown app: *More info*, *Run anyway*.
- **[Linux](https://github.com/pepsoren/desiri/releases/latest/download/Desiri-linux.tar.gz)**: unpack, start `Desiri.x86_64`.

**With friends:** press `Games`, then `Host`. The game runs on your own computer and gets a code of four letters. The others press `Games` and type it, or pick your game from the list. No network settings and no account needed. `Code only` keeps a game off the list. Everyone needs the same version. Whoever hosts and whoever joins are connected directly, so their computers learn each other's internet address.

## How a round goes

1. Each crew votes in secret on the route it wants the cart to take.
2. Both fight for the middle.
3. Whoever takes it hauls the cart home. It only moves while someone is with it.
4. The other crew can steal it and haul it to their side instead.
5. If the clock runs out while the cart is on its way home with its crew beside it, play goes on until it is there or they leave it alone for a few seconds.

Taking the middle is one point at once, bringing the cart home makes it two. Stealing it and bringing it home is two for the thieves. First crew to five wins, on the spot. Bots fill the empty places. While you are down you watch one of your crew. The middle mouse button, or up on the D-pad, marks what you look at for your crew.

The music follows the match: quiet in the menu, hard once the base doors open, heavier in a fight, and it dips when somebody walks near you. There are four songs, another one every round.

Before a match both crews choose their heroes side by side. You see what each one can do, what your own crew picks, and how many of the other crew have locked. Away from the fight for five seconds, you start to heal by yourself.

Who plays through [grapple](https://github.com/pepsoren/grapple) gains levels. Every level is a crate with an outfit or a weapon skin in it, never one you already have. Only playing earns them; nothing is for sale.

Scrap from fighting and hauling buys items between rounds: four slots, twenty items, any mix, and you can sell again.

New here? The menu has a short tutorial, and a practice area with every hero.

## Heroes

| | Role | |
|---|---|---|
| **Sunday** | front | swings a church bell on a chain |
| **Moda** | front | his right arm is a minigun |
| **Anka** | front | catches shots with a magnet hammer, and gets up again when her heart restarts |
| **Ines** | damage | shots that miss hang in the air until she calls them back |
| **Koshen** | flank | digs tunnels that anyone can use |
| **Reva** | flank | throws a boomerang and has to catch it |
| **Bali** | flank | a spearman who throws his only weapon, and vaults on it to come down point first |
| **Azza** | damage | black fire that burns and white frost that slows, from a staff she walks with |
| **Sella** | damage | a mushroom child who lobs seeds that swell and burst |
| **Korda** | damage | two sides of one tape: thin threads on the first, a black lash on the other |
| **Lejen** | damage | a gunman from the looting zones with six slow, exact shots and a third arm that does the shooting |
| **Merjensy** | support | a caretaker robot whose lanterns heal and show enemies |
| **Morra** | support | flies a kite that heals whoever is under it |
| **Jubal** | support | throws healing quills from the back of Pinto, the creature on his shoulder, and sends him running into the enemy |

## Maps

| | |
|---|---|
| **Danton** | a ruined, overgrown city with a metro under it. The cart is a metro truck |
| **Valla** | a canyon full of rooms cut into the rock. The cart is a village wagon |
| **The hill** | two ways up and over |
| **The city** | the first one, streets and tunnels |

## The world

![Theria](ui/places/theria.webp)

Two hundred years after everything fell, people live in whatever was left standing. This is Theria, the biggest colony there is. The loading screens show ten such places and where they lie.

## Run it from the source

You need [Godot 4.7.2](https://godotengine.org).

    git clone https://github.com/pepsoren/desiri && cd desiri
    godot --headless --import            # once, takes a minute
    godot                                # the menu
    godot -- --host --map=hill           # straight into a match with bots (or ring for Danton, valla, city)
    godot -- --practice --hero=sella     # the practice area
    godot -- --join=ADDRESS              # into a match on the same network, UDP 8810

Left click attacks; right click, Q and E are the abilities, F1 explains them, B is the shop. Controllers work too, with the right signs for Xbox and PlayStation.

## What is where

| | |
|---|---|
| `net/` `sim/` `player/` | netcode, rules, movement. The server decides everything |
| `heroes/` `abilities/` `bots/` | what each hero can do, and how bots play them |
| `motion/` `vfx/` `ui/` `sounds/` `music/` | how it moves, looks and sounds |
| `map/` | the four maps |
| `tests/` | headless checks, e.g. `godot --headless --fixed-fps 60 res://tests/abilities/rules_test.tscn` |
| `docs/` | the idea, the heroes, the art rules, concept pictures |
| `source/` | what the models, the map, the sounds and the logo are made from (Blender and Python scripts). Some paths in there are those of the machine they were made on |

## Credits

Sounds are made from CC0 recordings on Freesound. The music is written for the game and played from such recordings too; the duduk comes from recordings by juskiddink (CC BY 4.0) and arakedikian (CC BY 3.0), cut, retuned and joined into new melodies. Netcode clock and tick by [netfox](https://github.com/foxssake/netfox) (MIT). Everything is listed in [CREDITS.md](CREDITS.md).
