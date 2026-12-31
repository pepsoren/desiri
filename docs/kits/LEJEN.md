# Lejen: kit, agreed with the designer on 31 December 2026

**Name confirmed by the designer on 31 December: Lejen.** He said "looks good" to the hands and to building him with the settings below.

**the designer's own decisions**
- **Left click, pistol:** six heavy, slow, exact shots; about five hits kill a normal hero. His other hands reload while the gun stays up. A kill fills it again at once.
- **Right click, Empty the gun:** fires everything left in the pistol in about a second, wild, deadly up close.
- **Q, The walk:** he drops to a slow walk. Nothing can slow, hold, push or stop him. The barrel never runs out while it lasts. He takes HALF damage. He shoots the whole time. Seen in THIRD PERSON (the designer, 31 Dec), with a dark aura and a bit of a trail ("not too intense but makes it more noticable") and noticeable trails from his eyes, all only in the walk.
- **E, All hands:** a gun in each of the three hands. He still clicks to fire; each click fires all three at once. It lasts for one filling: six clicks, 18 bullets.
- The walk and All hands may run at the same time ("a smart player should be able to do the walk at the same time as all hands").
- The walk's endless barrel does NOT touch the ultimate: "The ult is only 6 shots no matter what."

**Mine, put to the designer with the pictures; he answered "looks good"** (damage numbers and story are still mine)
- The walk: about 4 s, a bit over half speed, no jumping or running, his steps heard by everyone near.
- Role: damage rather than flank.
- All hands: a kill does not refill it (follows from "no matter what"); all three bullets go to the crosshair.
- Empty the gun inside the walk: one burst of six, then its normal wait (else it would never end). Not usable in All hands.
- Story and damage numbers: still open.

First-person pictures: `concepts/round-12/3d/eyes-*.png`. the designer found the first ones held the gun wrongly (31 December); since then the hands are his real first-person ones:
- `build/lejen_arms.py -- third|own` builds the arms with joints in every finger (`out/lejen_arms/*.npz`)
- `build/lejen_grip.py -- solve third|own [again]` closes the hand round the pistol (`grip_*.json`, the same form as `bali_grips.json`); `./grip_see.sh third own` shows it from four sides
- `BG=<picture> S=<folder> ./lejen_pose.sh` poses and photographs the three views
- The outside model uses the same hold (`gun3` in `build/lejen_poses.py`).
Still to do for the game: the arms as one file with a skeleton (three arms; `fingered.py` only knows two).

## Gun hold
Thumb over the top of the grip, forward and down, tip just above the middle finger (never pointing up). Built in `work/models/build/lejen_grip.py` and `lejen_poses.py`.

## In the game (31 December), worktree `work/join/lejen`, branch `lejen`
Rules: `heroes/lejen.gd`, `abilities/lejen_{state,empty,walk,hands}.gd`; bot `heroes/lejen_bot.gd`; test `tests/abilities/lejen.sh` (one check per sentence above).
| What | Numbers (after bot duels) |
|---|---|
| Pistol | 45 a shot, one every 0.55 s, six; loads by itself in 1.4 s; full damage to 24 m, 60% from 45 m |
| Empty the gun | 28 a shot, one every 1/6 s, scatters 4.5 degrees, full to 7 m, 35% from 18 m; wait 9 s; costs no charge of the walk |
| The walk | 3.5 s at 55% speed, no jumping, half damage, no slow/hold/stagger/shove, also ends those he is in; wait 16 s; steps heard at 30 m |
| All hands | 0.6 s to draw, six clicks of 3 x 45 to the crosshair, one press each, 12 s at most; 150 s charge |
What others can see: `Kit.shown()` bits in `lejen_state.gd` (WALKS, HANDS, clicks left).
