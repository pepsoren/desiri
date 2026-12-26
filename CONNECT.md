# Heroes and the interface

- `heroes/list.gd` says what can be played. `main/heroes_link.gd` says what the pick shows.
  A hero in the pick that `list.gd` does not hold yet is played with the basic gun.
- `sim/pick_rules.gd` + `main/picks.gd` decide who has which. `main/game.gd` (`_wear`) puts it on the
  player only once play is on: a hero on a player is told to everyone, and enemy picks are secret until then.
- The HUD reads the player's hero and kit (`heroes_link.abilities`), so a new hero needs no HUD code.

A new hero needs: its file in `heroes/list.gd` with the same `key` as its row in `heroes_link.gd`.
A hero with no row yet needs that row, `ui/art/<key>.webp` and `ui/icons/<key>-*.png`.
