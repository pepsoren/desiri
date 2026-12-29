# Bali: what his body, hands, effects and sounds read
Branch `bali-kit`, first usable commit **2ae1d84**, finished at **8d2b551**, take the head of the branch (checkout work/join/bots). The file is `abilities/bali_state.gd`; its top is the truth, this is a copy. Rules: BALI.md.

## Whose file is whose
- **Body and hands**: replace `heroes/bali_look.gd` (a tiny stand-in from boxes) and add `heroes/bali_body.gd`, `heroes/bali_own.gd`, `motion/*`. The look is made by player.gd: it needs `player`, `set_crew(color)`, `show_act(act, now)`. The view from behind his shoulder in the vault is in the stand-in already (motion/shoulder.gd, `player.outside`); keep that part.
- **Effects**: `vfx/book_bali.gd`, and either draw in it or take over `abilities/bali_view.gd`. That one draws everything plainly now: the spear out of his hands, the cord, the ring where his dive would go (his screen only), the mark of a dive on its way (everybody). Switch a part off as yours is there: `BaliView.plain.spear / cord / aim / mark = false`.
- **Sounds**: names asked for are in `other_sounds()` and `sound` of abilities/bali_*.gd. Nothing breaks while they are missing.

## The interface
```
THE ONE PLACE BALI'S LOOK, HANDS, EFFECTS AND SOUNDS READ FROM: what he is doing, for his own screen and for everybody
else's alike, each at the tick that screen is showing. Nothing else of his rules (abilities/bali_*.gd) is needed.

  var seen := State.Watch.new()          # one for each body, pair of hands, effect or ear: it remembers the last frame
  seen.follow(player, now)               # once a drawn frame; `now` is what show_act(act, now) was given
                                         # (elsewhere State.time_of(player) gives the same number)

and then, until the next frame. "One frame" words are true for exactly one follow().

  seen.what       "" | "thrust" | "leap" | "vault" | "throw" | "back": what his hands do. "back": the spear comes home
  seen.phase      Ability.Phase: WINDUP, ACTIVE, RECOVER, 0 for nothing
  seen.since      seconds in that phase
  seen.wind       0..1 of the wind-up, 1 once it is over
  seen.empty      his hands are empty: from the spear leaving them until it is in them again

  LEFT CLICK
  seen.blow       "thrust" | "right" | "left" | "kick": the blow under way or the last one
  seen.struck     one frame: this blow is out, at its full length. The point goes THRUST_REACH, a fist FIST_REACH from the eye

  LEAP
  seen.leap       "" | "sink" | "fly"
  seen.leap_way   one metre long: where he flies, from the first tick of "fly"
  seen.leaped     one frame: he leaves the ground
  seen.landed     one frame: the leap is over, or the dive has come down
  seen.hit        with `landed` and until the next leap or vault: it met somebody (or something they built)

  VAULT (ultimate)
  seen.vault      "" | "plant" | "rise" | "top" | "dive" | "stuck"
  seen.vault_since  seconds in that part. How long each may last: PLANT, RISE, WAITS, dive_whole, STUCK
  seen.plant      where the butt of the spear stands on the ground, from "plant" to the end of "rise". INF otherwise.
                  It is lifted off that spot LIFTS ticks into "rise"
  seen.plant_way  level, one metre long: the way he goes
  seen.mark       where the point comes down: "dive", "stuck" and the frame of landing. INF otherwise
  seen.dive_from  where his feet were as he dived, seen.dive_share 0..1 how far he has come
  seen.stuck_left seconds until the point is out of the ground again
  seen.cut        one frame: a leap, vault or throw was broken off by a stagger, a hold or his death
  State.aim(player)  his own screen only: {ok, at, feet} where the dive would go now, {} while there is none to aim

  THE SPEAR (Q)
  seen.spear      Spear.HAND | AIR | PERSON | WORLD | CART | CORD (torn back, flying home) | GRIP (his hand is on it, pulling)
  seen.spear_at   the middle of what is seen of it: its POINT. INF in his hand, or in somebody this screen cannot see
  seen.spear_way  the way the point looks, one metre long. The butt is LONG metres behind it
  seen.spear_in   the Player who has it in them, or null; also while his hand is on it there
  seen.spear_since  seconds in that place
  seen.spear_left seconds until he tears it back by the cord, INF in his hand or in the air
  seen.spear_back 0..1 of the way home (CORD) or of the pull (GRIP), else 0
  seen.thrown, seen.sticks, seen.torn, seen.gripped, seen.home   one frame each: it leaves his hand; it has gone into
                  somebody or something; the cord tears it loose; he takes hold of it; his hands are full again
  seen.near       his own screen only: Q would take it back now
  State.has_spear(q, tick)  the Balis whose spear is in `q`, an Array of Players: for the one who takes more damage

The cord runs from his bracer to spear_at - spear_way * CORD_AT for as long as `empty`.

Told once to every screen (Session.told, ServerSide.tell), with what only the server knows. Slots are -1 for nobody:
  "bali_hit"    [slot, blow 0..3 (BLOWS), victim's slot, at, met]   a blow met somebody, or "thing", "bell", "screen", "wall", "cart"
  "bali_leap"   [slot, victim's slot, at, kick]    the point (or the foot) of the leap met them, or something built
  "bali_land"   [slot, at, victim's slot, [slots hurt beside them]]   the dive has come down
  "bali_throw"  [slot, tick, from, way]            the spear leaves his hand; on his own screen at once
  "bali_stick"  [slot, victim's slot, met, at, way] it has stopped: "player", "wall", "cart", "bell", "screen", "ring", "thing" or "" (out of reach)
  "bali_grip"   [slot, victim's slot, at]          he pulls it out by hand; "bali_out" the same as it comes out
  "bali_cord"   [slot, at]                         the cord tears it loose
Everything that lasts is a Thing of his as well, so whoever joins late sees it too: see _spear() and _vault() below.
```

## Lengths in ticks (60 a second), all in bali_state.gd
THRUST_WINDUP 7, THRUST_EVERY 36, FIST_WINDUP 6, FIST_EVERY 20, SINK 11, FLIES 32 at most, PLANT 15, RISE 36 (the butt lifts off LIFTS 5 ticks into it), WAITS 21 at most, STUCK 27, THROW 27, LASTS 360, GRIP 15, TEAR 21. Reach from the eye: THRUST_REACH 3.6 m, FIST_REACH 2.2 m.
A dive takes distance / 28 m/s: 0.2 to 0.5 s, `seen.dive_whole`.

## Try it
`tests/abilities/bali.sh watch` prints every word as it changes through a thrust, a leap, a vault and both ways the spear comes back.
