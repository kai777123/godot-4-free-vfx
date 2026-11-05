# Free Water Bolt VFX for Godot 4 (Lite)

![Free Water Bolt VFX for Godot 4 (Lite)](media/cover_lite.gif)

*Part of [Free Godot 4 VFX](../README.md), MIT licensed.*

A bolt of water with a trail of drops, and the splash it bursts into where it lands. One node,
three presets, one demo scene, free.

This is the free sample of **Water & Splash VFX for Godot 4**:
https://gennai.itch.io/water-splash-vfx-godot-4?utm_source=github&utm_medium=readme&utm_campaign=water

(In code the pack goes by UNDALUX: the classes start with `Undalux` and the folder is
`addons/undalux_fx`.)

<!-- vfxpack:tested -->
- Godot **4.4 or newer**. Tested on **4.4.1 and 4.7.2**: 20 headless cells (import, editor open,
  editor lite_demo, editor preset projectile_bolt, editor preset projectile_bolt_heavy, editor
  preset projectile_bolt_slow, run lite_demo), 0 errors and 0 warnings (table of 2026-10-19)
- **Forward+, Mobile and Compatibility**, so it also works in Web exports
<!-- /vfxpack:tested -->
- No textures, no imported meshes, no compute shaders, no `GPUParticles`, no `Decal`. The bolt
  and the splash are static meshes of camera-facing quads, and the vertex shader works out every
  drop's flight from its index, so the CPU does no per-drop work.
- No depth texture and no screen texture, which is why it looks the same on Compatibility and
  in a browser build as it does on Forward+.
- No autoloads, no project settings, no input actions, no audio.

## What the Full version adds

<!-- vfxpack:full_adds -->
[Water & Splash VFX for Godot 4](https://gennai.itch.io/water-splash-vfx-godot-4?utm_source=github&utm_medium=readme&utm_campaign=water) is the full pack this comes from. On top of what is here it has 6 more 3D nodes and 5 2D
nodes, 48 presets (against 3 here) and 6 palettes, a 3D showcase, a 2D showcase, a playground
and a benchmark scene, plus an addon-only zip and a browser demo on the store page:

- `UndaluxDrips3D`: Drips from a ceiling pipe, a cave crack or any ledge: a line of points along
  the node's local X axis, each letting a drop go, fall and land on its own period, forever.
- `UndaluxPour3D`: Water falling off a lip: a pipe, a cliff edge, a tipped bucket, a small
  waterfall.
- `UndaluxPuddle3D`: A puddle of standing water at the node's position (no target mesh, unlike
  UndaluxWet3D): grow it in, let rain dapple it with ripples, step in it for a splash and an
  expanding ring, dry it away again.
- `UndaluxSplash3D`: A one-shot splash: a dense fan of fine droplets on parabolas, knots of
  spray that burst apart, a thin drifting mist, and - when it lands on a water plane at
  surface_y - a ring that spreads out and fades.
- `UndaluxStream3D`: A continuous jet of water (a hose, a fountain spout) from the node toward
  target_point, spraying where it hits (undalux_splash.gdshader, re-triggered on its own timer
  while active).
- `UndaluxWet3D`: Soaks any mesh.
- `UndaluxProjectile2D`: A water bolt (or lance/orb/bubble): fire() throws one from the node's
  current position, a trail of droplets lagging behind it, and it bursts into a small splash
  when it reaches its target.
- `UndaluxPuddle2D`: A puddle of standing water at the node's position, 2D (no target sprite,
  unlike UndaluxWet2D): grow it in, let rain dapple it with ripples, step in it for a splash and
  an expanding ring, dry it away again.
- `UndaluxSplash2D`: A one-shot splash: a bright burst at the impact point, a crown of petal
  droplets and a finer foam scatter, plus a ring that spreads out from the same point and fades.
- `UndaluxVortex2D`: Water turning, 2D: a flat whirlpool seen from above (view_mode TOP_DOWN) or
  a climbing waterspout seen from the side (SIDE).
- `UndaluxWet2D`: Soaks a Sprite2D or an AnimatedSprite2D.

To upgrade, copy its `addons/undalux_fx/` over this one (see Upgrading below).
<!-- /vfxpack:full_adds -->

## Install

<!-- vfxpack:install -->
1. Copy `project/addons/undalux_fx` into your own project (keep the folder name).
2. There is no plugin to enable: every node is a `class_name`, so `UndaluxProjectile3D` shows up in
   **Add Node** straight away.
3. Open `project/` in Godot and run `demo/lite_demo.tscn` to try it: Space fires a water bolt at
   the crate, R resets, H shows the help.

Godot 4.4 or newer. No autoloads, no project settings, no input actions. `catalog.json` and
`AGENTS.md` inside the folder describe the nodes and presets for a coding assistant.
<!-- /vfxpack:install -->

## Use it

```gdscript
Undalux.spawn(self, "projectile_bolt", muzzle.global_position)
```

Or place the node yourself:

```gdscript
var bolt := UndaluxProjectile3D.new()
bolt.speed = 12.0
bolt.max_range = 25.0
add_child(bolt)
bolt.fire(-global_basis.z)          # along a direction
bolt.fire_at(target.global_position) # at a point
```

Properties: `speed` (metres per second, 9), `max_range` (15), `collision_mask` (1), plus the ones
every effect has: `amount`, `time_scale`, `autoplay`, `fade_time`, `preview_in_editor`,
`random_seed`, `palette`, `quality`, `use_global_wind` / `wind` and the optional light
(`light_enabled`, `light_energy`, `light_range`, `light_shadows`).

Methods: `fire(direction)`, `fire_at(world_point)`, `play()`, `stop()`, `is_playing()`,
`rebuild()`. The `hit(point, object)` signal fires when a bolt lands, so you can do damage or
play a sound; the `finished` signal fires when everything has faded. Up to six bolts fly at
once from one node.

Global settings, once at startup:

```gdscript
Undalux.quality = Undalux.Quality.MEDIUM   # LOW 0.35x, MEDIUM 0.65x, HIGH 1x elements
```

Three presets ship here: `projectile_bolt` (the default), `projectile_bolt_heavy` (faster and
longer ranged) and `projectile_bolt_slow` (a lob).

Colours live in an `UndaluxPalette` resource. One of them (`fresh`) is in this download; set
`palette` on the node to use it, or make your own and set its colours.

## Known limitations

<!-- vfxpack:limits -->
- A bolt finds where it lands with a physics ray, so a target needs a collision shape; with
  none, the bolt flies its full range and bursts there.
<!-- /vfxpack:limits -->

## What Lite doesn't do

Lite is here so you can put a real water bolt in your own scene tonight. It is one of thirteen
nodes, and it is deliberately not the main one; each of these is in the full pack.

1. **Nothing gets wet.** The full pack's main node, `UndaluxWet3D`, soaks any mesh: water
   spreads from where it hit, the surface darkens and starts to shine, drips run down and fall,
   and then it dries. A bolt in the full pack soaks what it hits (`wet_on_hit`) and leaves a
   wet mark on the ground. Here the bolt splashes and the target stays dry. One line:
   `Undalux.spawn(self, "wet_hit", hit_point)`.
2. **One shape of bolt.** The full pack also throws a spear, a heavy ball and a bubble. There is
   no stand-alone splash either (crown, footstep, belly flop).
3. **No jets, drips, puddles or pours**, and no cannon: `UndaluxStream3D`,
   `UndaluxDrips3D`, `UndaluxPuddle3D` and `UndaluxPour3D`. Water that lands
   on a fire does not put it out.
4. **One palette of six, and no 2D.** The full pack has six palettes (fresh, tropical, deep,
   swamp, mud, ink) and five `Node2D` effects in side view and top-down, with a pixel-art mode.

52 presets in the full pack, 3 here.

## Upgrading

Copy the full pack's `addons/undalux_fx` over this one and overwrite everything. Every property
Lite has exists in the full pack with the same default, at the same file path, with the same
`.uid`, so your scenes keep their settings and keep working, and a bolt you have already
placed looks exactly the same afterwards.

The full pack is **Water & Splash VFX for Godot 4**
(https://gennai.itch.io/water-splash-vfx-godot-4?utm_source=github&utm_medium=readme&utm_campaign=water). There is a browser demo on the page: you can
try every effect before you buy.

## Rating

If this pack is useful to you, a rating on its itch page helps other Godot users find it:
https://gennai.itch.io/free-water-bolt-vfx-godot-4?utm_source=github&utm_medium=readme&utm_campaign=water
If something breaks or you have a question, leave a comment on the same page and I will answer.

## Changelog

<!-- vfxpack:changelog -->
### 1.0.1

- Fixed a Parse error when the demo was opened in Godot 4.4 and 4.7 (two warm-up helpers were missing from the `Undalux` script).

### 1.0

- First release: 7 3D nodes (soak any mesh, splash, water bolt, jet and cannon, drips,
  puddle, pour), 5 2D nodes (wet sprite, splash, bolt, whirlpool, puddle), 48 presets
  (36 3D, 12 2D), 6 palettes and 5 demo scenes (9-slot showcase, 6-slot 2D showcase,
  playground, benchmark, Lite demo).
- Tested on Godot 4.4.1 and 4.7.2 with Forward+, Mobile and Compatibility.
- The free Lite version is `UndaluxProjectile3D`'s water bolt with its impact splash, three
  presets and the Lite demo.
<!-- /vfxpack:changelog -->

## License

<!-- vfxpack:license -->
MIT, like everything in this repository: see [LICENSE](../LICENSE). Use it in commercial or non-commercial projects, change it, ship it. `CREDITS.txt` lists where everything came from.
<!-- /vfxpack:license -->
