# Effects

Everything a fight throws up: blows, shots, waves, fire, dust, light. The rules stay in `abilities/` and
`heroes/`; this only draws what they say.

## How it should look

Risk of Rain 2 first, Deadlock second: flat shapes with hard cut edges in two or three tones, drawn like ink.

- **Three tones.** One colour goes in; the shader makes a dark violet-leaning edge and a pale heart from it
  (`vfx/shaders/ink.gdshaderinc`). No soft glows, no gradients, no additive haze.
- **Cut, not faded.** Things end by being eaten away from behind, not by turning transparent.
- **On twos.** Noise and flames change twelve times a second, like drawings. Movement itself stays smooth.
- **Three beats.** A short wind-up you can read, one very bright frame or two, then something slower that settles
  (dust, cracks, embers). The brightest part lasts under 0.15 s.
- **Impact comes first.** Every hit has a crack of white, a ring jumping off it and something flying *through*
  the way the blow went. Far ones are drawn larger, up to 2.2 times, so that they read across the map.
- **Whose it is.** Blue for yours, red for theirs, on the rim or the leading edge; the hero's colour fills the rest.
- **In your own eyes** effects are thinner, lower and shorter, and nothing stands on the crosshair. What passes
  close to the eye opens up (`thin`), and no shape may fill more than part of the view.
- **Amber belongs to the cart** and to nothing else.

| Hero | Colour | Shapes |
|---|---|---|
| Sunday | bone white, navy under it | broad crescents, rings of sound, cracked floor. Heavy and round. |
| Ines | pink | needles, long strokes, four-pointed stars. Thin and straight. |
| Merjensy | green fire | licking tongues, drops. Her lamps *brighten* the floor, they do not paint it. |
| Koshen | violet, stone, bone | three claws at once, slabs of rock, thick dust. |
| Morra | pale blue, linen | curls of wind, scraps of cloth, short bolts. |
| Reva | silver white | a turning blade, long thin streaks, light drawn in. |
| Azza | black with a white-hot edge, frost white | ragged black balls and tongues, ice needles. |
| Sella | bone white, soft pink | round, soft, matt: puffs, drops and rings of spores. Never a line. |
| Korda | magenta `ff2fb0`, glossy brown-black tape | thin lines and flat strips that run, whip and tear away, scraps that tumble. Nothing round and soft, never a star. |
| Anka | pale mint `7ff0c4`, dark scrap iron `4b5257`, dead grey stone | plates, bolts, bent bars and shavings that fly to the magnet, stick, shiver and fly out again; thin jagged arcs from metal to metal and light *in* cracks; stone chips and dust. Heavy: the ground answers. The mint is always a line, never round and never on the floor as light, so it is not taken for Merjensy's lamps. |
| the healer (`mender`) | bruised teal `2c8d97` and `1d4a5c`, dusty coral `e8806f`, slate, dirty bone `e4e2c4` | spit: a lumpy gob on a sagging string, teal outside and raw coral inside, never lit from within (heat 0). Quills: slim, a little bent, plain bone; one shape for all of them, in the air, in walls, in people. Dust the colour of the street with slate in it. Coral is only for wounds and for the sign over somebody who takes more damage. |
| Bali | dry moss `7d9853` (the light of the maps makes it warmer: pick no yellower), a linen edge `dfe3c9`, olive `4c5a2b` in the shadow and in the cord | one straight line in every moment (the line style `BLADE`: a thin shaft that opens into a blade, linen along the top, thinning out from behind), long at once and gone in a fifth of a second. What it passes is pressed aside: chaff, dust, crumbs. The ground splits in narrow straight cracks (`SPLIT`), exactly as far as it hurts; where he will come down blades close in from the edge (`POINTS`). No hoops, no glow, nothing that swings. What goes by his own eyes, or straight at the eye, is `GUST`: the same air, but it keeps its width whichever way it points. Bare hands push a short blunt press of it (`PRESS`), never a point. Every line starts where his hand, sole, point or butt is drawn (bali_look.gd). |

## How to play one

```gdscript
Vfx.play("ring_up", at, {"side": color, "way": direction, "own": true})
```

`Vfx.stage.played(moment, at, more)` is sent for each, so a sound can hang on the same name. Usual keys of `more`:
`side` (crew colour), `own` (seen from one's own eyes), `way` (where it goes or came from), `size`, `share` (0..1 of a wait).

A new moment: write a function with its name in the right `vfx/book_*.gd` and add the name to `MOMENTS`.

- **Everybody and the world:** `hit`, `kill`, `death`, `heal`, `spawn`, `wall_hit`, `cart_hit`, `splash`, `wade`, `captured`, `stolen`, `hurt_thing`, `swing_hit`, `land`, `jump`, `step`, `cart_rolls`, `cart_ember`
- **Sunday:** `swing`, `ring_rise`, `ring_up`, `ring_hit`, `ring_down`, `bell_throw`, `bell_fall`, `bell_land`, `bell_hit`, `bell_break`, `bell_gone`, `toll_beat`, `toll`, `toll_reach`
- **Ines:** `shot`, `shot_hang`, `recall`, `recall_loose`, `bolt_home`, `reel`, `reel_go`, `bore_plant`, `bore`
- **Merjensy:** `beam_touch`, `lamp_throw`, `lamp_on`, `lamp_break`, `lamp_away`, `lamp_fed`, `overload_start`, `overload_warn`, `overload_burst`, `every_light_rise`, `every_light`, `lamp_grows`
- **Koshen:** `claws`, `rubble_lift`, `rubble_throw`, `rubble_hit`, `dig_scrape`, `dig_claw`, `hole_open`, `hole_in`, `hole_out`, `hole_knock`, `listen`, `listen_pulse`, `ripple`, `listen_ping`, `cave_rumble`, `cave_jump`, `cave_drop`, `caught`
- **Morra:** `bolt_fire`, `bolt_hit`, `kite_open`, `kite_hit`, `kite_down`, `kite_folds`, `stake`, `peg_break`, `ride`, `ride_go`, `cloth_wind`, `cloth`, `cloth_over`
- **Reva:** `blade_throw`, `blade_whirl`, `blade_turn`, `blade_catch`, `dash`, `dash_ghost`, `dash_air`, `dash_bump`, `rush`, `rush_wisp`, `rush_air`, `unseen_windup`, `vanish`, `appear`
- **Azza:** `azza_fire`, `azza_fire_burst`, `azza_full`, `azza_frost_mist`, `azza_drain`, `azza_drain_hit`, `azza_drain_back`, `azza_light_trail`, `azza_black_windup`, `azza_black`, `azza_trail`, `azza_black_burst`, `azza_ember`
- **Sella:** `sella_toss`, `sella_trail`, `sella_stick`, `sella_ripe`, `sella_breath`, `sella_swell`, `sella_pop`, `sella_hit`, `sella_wither`, `sella_break`, `sella_harvest`, `sella_fill`, `sella_full`, `sella_sling_wind`, `sella_sling`, `sella_sling_burst`, `sella_seed_windup`, `sella_seed_open`, `sella_seed_drift`, `sella_rain`, `sella_seed_hit`, `sella_seed_down`, `sella_seed_tear`, `sella_seed_land`, `sella_spore`
- **Korda:** `korda_needle`, `korda_needle_end`, `korda_lash_wind`, `korda_lash`, `korda_lash_end`, `korda_rewind`, `korda_rewound`, `korda_tie`, `korda_untie`, `korda_torn`, `korda_guard`, `korda_guard_hit`, `korda_catch`, `korda_flip_wind`, `korda_flip_far`, `korda_flip_first`, `korda_loop_throw`, `korda_loop_land`, `korda_loop_start`, `korda_loop_hit`, `korda_loop_break`, `korda_loop_end`, `korda_playback_wind`, `korda_playback`, `korda_playback_end`, `korda_echo_on`, `korda_echo_hit`, `korda_echo_sent`, `korda_echo_off`, `korda_marked`, `korda_reel_wind`, `korda_reel_open`, `korda_reel_end`
- **Anka:** `anka_swing`, `anka_hit`, `anka_wall`, `anka_break`, `anka_lift`, `anka_hook`, `anka_full`, `anka_blast`, `anka_puff`, `anka_drop`, `anka_lower`, `anka_run`, `anka_grab`, `anka_drag`, `anka_slam`, `anka_stop`, `anka_aside`, `anka_falls`, `anka_beat`, `anka_restart`, `anka_turns`, `anka_rise`
- **The healer:** `mender_spit`, `mender_splat`, `mender_spit_hit`, `mender_quill`, `mender_quill_wall`, `mender_quill_in`, `mender_quill_out`, `mender_pulse`, `mender_leap`, `mender_trail`, `mender_bound`, `mender_down`, `mender_paw`, `mender_pounce`, `mender_burst`, `mender_pierced`, `mender_drip`, `mender_shed`
- **Bali:** `bali_thrust`, `bali_thrust_hit`, `bali_thrust_wall`, `bali_sink`, `bali_leap`, `bali_wake`, `bali_leap_hit`, `bali_slide`, `bali_plant`, `bali_spring`, `bali_rise`, `bali_gather`, `bali_dive`, `bali_land`, `bali_stuck`, `bali_free`, `bali_throw`, `bali_spear_in`, `bali_spear_wall`, `bali_grip`, `bali_out`, `bali_torn`, `bali_home`, `bali_fist`, `bali_fist_hit`, `bali_kick_hit`. `vfx/show_bali.gd` plays them from `abilities/bali_state.gd` and draws what lasts: wakes, the marks, the cord, the sign.
- **Lejen:** `lejen_shot`, `lejen_burst`, `lejen_all`, `lejen_walk`, `lejen_tread`, `lejen_dust`, `lejen_shade`, `lejen_walk_end`, `lejen_glance`, `lejen_draw`, `lejen_glint`, `lejen_click`, `lejen_hands_end`, `lejen_full`. `vfx/show_lejen.gd` plays them from `abilities/lejen_state.gd` and draws what lasts. Only in the walk: the dark round him (`shaders/lejen_shade.gdshader`, his own shape once more, always behind him), what it leaves behind, and the two pale lines from his eyes; they run out sideways under the brim so that somebody he comes towards sees them too. In All hands: one stroke over his hat for each click left.

## The parts

| File | What |
|---|---|
| `vfx/kit.gd` | the pieces: `bit` (a small shape), `strip` (a line), `chunk` (a lump), `sheet` (a swept surface), `mark` (on the ground) and `mark_on` (on a wall), `scrap` (a plate, bolt, bar, shaving or quill that flies and bounces), `flash` (a light), and `still`/`cord`/`stuck` (a piece of scrap held in place), which must be said again every frame |
| `vfx/stage.gd` | the moments by name, and groups many share: `pop`, `puffs`, `slivers`, `rubble`, `hoop`, `blast`, `jolt` |
| `vfx/book_*.gd` | what each moment is made of |
| `vfx/show_*.gd`, `lamp.gd`, `bolt.gd` | what lasts: Sunday's Ring, Merjensy's beam and lamps, Morra's circle and bolt, Anka's field, the scrap on her hammer and the arcs round her, all of what Bali does, Lejen's walk |
| `vfx/people.gd` | watches everyone: hurt, healed, killed, running, landing, wading, slowed, staggered |
| `vfx/air.gd` | what always moves: dust, ash, mist, far smoke, the cart's sparks and wheels |
| `vfx/warm.gd` | draws one of everything behind the menu, so no shader is built in a fight |
| `vfx/make_textures.py` | makes `vfx/tex/`: sixteen shapes and the noise |

## What it may cost

Under 1.5 ms on the card at 1080p with several abilities at once.

- Small shapes, lines and lumps are one draw each however many there are. They are written once when born; the card
  works out the rest from their age.
- Sheets (40), marks (64) and lights (4, no shadows) come from pools. When one runs out the oldest goes.
- Cut edges are solid pixels smoothed by MSAA, not blended layers. Only marks, lamp light and dust blend.
- `Vfx.reduced = true` draws two fifths of the pieces, no flashes of light and no shaking.
- `kit.gd: off = true` draws nothing, to measure with.

Measured from inside a ten-player bot match at 1080p on the GTX 1660, 45 s a run, three runs each way, taken in
turn (the PC had other work, so the frame times wander from run to run):

| | with effects | without |
|---|---|---|
| card, middle | 5.11 / 5.07 / 5.05 ms | 5.03 / 4.88 / 4.91 ms |
| card, 99% | 6.27 / 6.28 / 6.32 ms | 6.20 / 6.07 / 6.08 ms |
| whole frame, middle | 6.28 / 6.90 / 5.65 ms | 5.39 / 5.23 / 6.21 ms |
| whole frame, 99% | 14.45 / 12.97 / 11.08 ms | 10.47 / 10.27 / 13.11 ms |
| slowest frame | 23.1 / 21.1 / 19.9 ms | 18.8 / 15.0 / 25.6 ms |

So about 0.15 ms on the card. Timers round what `off` turns off give about 0.2 ms of scripts a frame.

Nothing may be built during a match. `warm.gd` draws everything once behind the menu, in the *same kind of mesh* it is
drawn with later (the card wants a shader again for each), and `kit.gd` keeps every shader it has read. Before that the
first lamp and the first overload stopped the game for 35 to 55 ms, with the effects off as well.

What lies over somebody (a blow, the outline through walls, Lejen's dark) asks `People.figure(p)` for the figure, which is a child
of the player and not of their look. Look at `people_shots` after changing how figures are made: for five days nothing was drawn there.

## Near the eye

What passes close by may not fill the picture: lines run out to a point before the eye, sheets and the Ring open up
round it, shapes are held to a share of the view (crosses and smoke the least). One's own strokes ask for `thin = -1`.

## Looking at it

```
tools/window_m.sh 115 <log> --audio-driver Dummy res://tests/vfx/shots.tscn -- <hero|people|world> [only=toll]
tests/motion/window.sh 80 <log> --audio-driver Dummy res://tests/vfx/anka_shots.tscn -- hammer|breaks|magnet|far|charge|slam|restart|own_restart|steps
tests/motion/window.sh 90 <log> --audio-driver Dummy res://tests/vfx/mender_shots.tscn -- [only=own] [hill] [reduced] spit|quill|healed|leap|fetch|burst|marked|cost
tests/motion/window.sh 80 <log> --audio-driver Dummy res://tests/vfx/bali_shots.tscn -- [only=own,far] [hill] [reduced] [film] thrust|walls|leaps|vault|throw|marks|fists|back|cut|costs|some
tests/motion/window.sh 58 <log> --audio-driver Dummy res://tests/vfx/lejen_shots.tscn -- [only=own,far] [hill] [reduced] pistol|empty|walk|hands|full|both|clip
tests/motion/window.sh 58 <log> --audio-driver Dummy res://tests/vfx/people_shots.tscn -- only=sunday,korda some    # a blow, the outline through walls and the death, on each of these
tests/vfx/film.sh bali_own    # clips of what a `film` run kept, half speed: screens/vfx/film_*.mp4
tests/vfx/strips.sh          # side by side: screens/vfx/strip_*.png
tools/window_m.sh 90 <log> --audio-driver Dummy res://tests/vfx/perf.tscn -- --seconds=45 [--off=effects] [--pictures]
```
