# desiri_look

The approved look for Godot 4.5 or newer (tested on 4.7.2, Forward+). Self-contained: copy this folder
to `res://desiri_look/`. It needs no autoload, asset or shader global in project.godot.
`res://ui/look.gd` in the game is the menu theme and is unrelated.

## Put it in the game
```gdscript
const DesiriLook := preload("res://desiri_look/look.gd")
const DesiriSkin := preload("res://desiri_look/skin.gd")

# main.gd, after the Map is in the tree (not on a headless server)
DesiriSkin.map(map, MapData)          # materials, water, sky, sun. Geometry and collision untouched
# view.gd, after the cart is added; then whenever it moves
DesiriSkin.cart(cart)                 # brass, iron, lit seams, the amber light
DesiriSkin.cart_moved(map, cart.position)   # its reflection
# player.gd set_friendly(yes), in place of the StandardMaterial3D
$View/Body.material_override = DesiriLook.other(BLUE if yes else RED,
    DesiriLook.FRIEND if yes else DesiriLook.ENEMY)
# allies only, once: $View.add_child(DesiriLook.ally_mark())   (hide it when the crew changes)
# the local player's gun and hands, never a rim: material_override = DesiriLook.own(Color("3f4650"))
```
For a modelled character: `DesiriLook.dress(model_root, friend)` keeps each surface's albedo colour and
adds the rim. Textures are dropped; glow surfaces are left alone.

Project settings used for every measurement: MSAA 3D 4x (`rendering/anti_aliasing/quality/msaa_3d=2`),
debanding on, directional shadow size 2048.

`skin.gd` reads map.gd's private `_materials` dictionary to know each mesh's kind, and finds its nodes
named `Sun` and `Environment`. Rename any of those and update skin.gd.

## Settings in look.gd
| Name | Value | What it does |
|---|---|---|
| `FOG.fog_near_col` | #0f2a30 | air close by |
| `FOG.fog_far_col` | #3a6f68 | air far off and at the horizon |
| `FOG.sky_top_col` | #1d4044 | sky overhead |
| `FOG.mist_col` | #26504f | low mist on water |
| `FOG_SHAPE` | 10, 0.026, 60, 0.93 | clear metres, density, metres to reach far colour, most it hides |
| `MIST_SHAPE` | 2.6, 0.45, 14 | mist height, strength, metres before it starts |
| `FRIEND` / `ENEMY` | #62ccff / #ff3a4c | rim colour, chosen per viewer |
| `SUN_COLOUR`, `SUN_ENERGY` | #a5d6cc, 0.7 | the lit side of everything |
| `SUN_ANGLE` | -46, -62, 0 | degrees |
| `SUN_SHADOW_DISTANCE` | 70 | metres; past it, roofed places look lit |
| `CART_COLOUR`, `CART_ENERGY`, `CART_RANGE` | #ffad45, 6, 8 | amber pool (skin.cart uses range 10) |
| `MAP_SHADE`, `MAP_SHADE_ENERGY` | #5c7490, 0.72 | shadow colour and strength on the map |
| `BODY_SHADE`, `BODY_SHADE_ENERGY` | #8c88b4, 0.72 | the same on other characters |
| `RECIPES` | per kind | colour and surface parameters of each map and cart material |
| `MAP_WATER` | streaks 0.55 | water overrides on the map |

`DesiriLook.set_air(name, value)` changes the fog values at run time. `register(name, shader, params)`
adds a material. `environment()` holds the rest: linear tonemap, no engine fog or ambient light, glow
(threshold 1.0, intensity 0.8, strength 0.9, additive), saturation 1.12.

## Shader parameters (default)
**surface / surface_other** (`surface_body.gdshaderinc`): `base` lit colour; `shade`, `shade_energy` 0.55
(shadow = base x shade x energy); `patch_amount` 0.35 light brush patches; `blot` 0.22 dark ones;
`patch_scale` 0.11; `edge_jitter` 0.22 raggedness of the light edge; `joints` 0 and `joint_size`
1.3x0.55 stone seams; `moss` 0, `moss_col`; `wet` 0 darkening at the waterline; `fog_scale` 1.

**rim**: `rim` colour; `width_px` 1.7 (at 1080p); `energy` 1.15; `far_width` 0.6 (share of the width
left at `far_distance` 30, from `near_distance` 8); `fog_scale` 0.3.

**water**: `deep`, `sheen`, `foam`, `warm` colours; `streaks` 1; `cart_pos`, `cart_on` 1; `dist_map`,
`map_rect` (set by `water()`); `rings[8]` = x, z, radius, on: ripples round legs and posts.

**glow**: `glow` colour; `energy` 2.2; `fog_scale` 0.45; `pulse` 0.

**far** (flat distant silhouettes, unused on the grey box): `base`, `fog_scale` 1.

**sky**: no parameters; uses the fog colours.

## Rules the code cannot enforce
- Amber is the cart's alone. Only working old tech glows.
- Never `other()` or `dress()` on the player's own hands and gun.
- The rim needs smooth normals: hard or split edges break it. It uses stencil value 1.
