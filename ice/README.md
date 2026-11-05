# Free Ice Lance VFX for Godot 4 (Lite)

![Free Ice Lance VFX for Godot 4 (Lite)](media/lite_lance_studio.gif)

*Part of [Free Godot 4 VFX](../README.md), MIT licensed.*

<!-- vfxpack:rate -->
If this free pack saved you time, a quick rating on itch helps other Godot devs find it:
https://gennai.itch.io/free-ice-lance-vfx-godot-4/rate?utm_source=github&utm_medium=readme&utm_campaign=ice
<!-- /vfxpack:rate -->

An ice lance that flies, leaves a trail of cold mist and sparkles, hits, and shatters into a
crown of ice, flying shards, a puff of cold mist and a patch of frost. One projectile node,
one impact node, two presets, one demo scene, free.

This is the free sample of **Ice & Frost VFX for Godot 4**:
https://gennai.itch.io/ice-frost-vfx-godot-4?utm_source=github&utm_medium=readme&utm_campaign=ice

(In code the pack goes by GLACILUX: the classes start with `Glacilux` and the folder is
`addons/glacilux_fx`.)

<!-- vfxpack:tested -->
- Godot **4.4 or newer**. Tested on **4.4.1, 4.5.2, 4.6.3 and 4.7.2**: 36 headless cells
  (import, editor open, editor lite_demo, editor preset impact_shards, editor preset
  projectile_ice_lance, run lite_demo), 0 errors and 0 warnings (table of 2026-10-11)
- **Forward+, Mobile and Compatibility**, and it works in Web exports too
<!-- /vfxpack:tested -->
- No textures, no imported meshes, no compute shaders, no GPUParticles. Every pattern is
  computed in a shader and every mesh is built in code; the lance, its trail and every shard
  are moved by the vertex shader, so the CPU does no per-particle work

## What the Full version adds

<!-- vfxpack:full_adds -->
[Ice & Frost VFX for Godot 4](https://gennai.itch.io/ice-frost-vfx-godot-4?utm_source=github&utm_medium=readme&utm_campaign=ice) is the full pack this comes from. On top of what is here it has 8 more 3D nodes and 5 2D
nodes, 49 presets (against 2 here) and 6 palettes, a 3D showcase, a 2D showcase, a playground
and a benchmark scene, plus an addon-only zip and a browser demo on the store page:

- `GlaciluxAura3D`: The cold around a character: a ring of frost at the feet, cold mist sinking
  off them, slow flakes, sparkles, and a frosty rim on their own mesh.
- `GlaciluxBreath3D`: Cold that keeps coming: a dragon's frost breath, a frost spray, or a
  freeze ray.
- `GlaciluxFreeze3D`: Freezes any mesh.
- `GlaciluxGroundFrost3D`: Frost on the ground, with no Decal (Compatibility has none) and no
  texture: flat quads lying in the node's own plane, with fern dendrites, ragged edges and, for
  a frozen puddle, cracks and trapped bubbles.
- `GlaciluxShards3D`: A burst of ice or glass debris.
- `GlaciluxSpikes3D`: Ice spikes erupting from the ground.
- `GlaciluxVortex3D`: A blizzard whirl: snow and ice shards climbing a helix, mist ribbons
  wrapped round the funnel and a frost ring turning on the ground under it.
- `GlaciluxWall3D`: A wall of ice slabs that comes up out of the ground, cracks, and then breaks
  or melts away.
- `GlaciluxBreath2D`: A 2D cone of cold that keeps coming: a dragon's frost breath, a frost
  spray, a cryo gun.
- `GlaciluxFreeze2D`: Freezes a sprite.
- `GlaciluxFrost2D`: A patch of frost or a sheet of ice on the ground, at any size.
- `GlaciluxShards2D`: A 2D burst of ice or glass debris.
- `GlaciluxSpikes2D`: Ice spikes erupting out of the ground, in 2D.

To upgrade, copy its `addons/glacilux_fx/` over this one (see Upgrading below).
<!-- /vfxpack:full_adds -->

## Install

<!-- vfxpack:install -->
1. Copy `project/addons/glacilux_fx` into your own project (keep the folder name).
2. There is no plugin to enable: `GlaciluxProjectile3D` and `GlaciluxImpact3D` show up in
   **Add Node** straight away.
3. Open `project/` in Godot and run `demo/lite_demo.tscn` to try it: click the floor, a crate or
   a barrel and an ice lance flies there from the camera side and shatters where it hits. R
   clears everything.

Godot 4.4 or newer. No autoloads, no project settings, no input actions. `catalog.json` and
`AGENTS.md` inside the folder describe the nodes and presets for a coding assistant.
<!-- /vfxpack:install -->

## Use it

```gdscript
const LANCE := preload("res://addons/glacilux_fx/presets/3d/projectile_ice_lance.tscn")

func throw_lance(from: Vector3, to: Vector3) -> void:
    var lance: GlaciluxProjectile3D = LANCE.instantiate()
    lance.free_when_done = true
    add_child(lance)
    lance.global_position = from
    lance.fire_at(to)            # or lance.fire(direction)
    lance.hit.connect(func(pos: Vector3, nrm: Vector3, col: Object) -> void: print(col))

# Just the impact, anywhere:
Glacilux.spawn(self, "impact_shards", hit.position)
```

The lance follows its path with a raycast (`collision_mask`) and stops at the first body,
then plays its `impact_preset` (`impact_shards`) there, turned to the surface it hit.

**GlaciluxProjectile3D**: `fire(direction)`, `fire_at(target_point)`, `cancel()`,
`is_flying()`, `get_flight_age()`, `get_flight_position()`. Signals
`hit(position, normal, collider)`, `finished`.

- `speed` (16), `gravity` (0 = flies straight), `max_distance`, `max_lifetime`
- Body: `body_length`, `body_radius`, `sides`, `spin`, `crack_amount`
- Trail: `trail` (30), `sparkles` (22), `trail_span`, `trail_size`
- Hit: `use_raycast`, `collision_mask`, `stop_at_target`, `impact_scene`, `impact_preset`

**GlaciluxImpact3D**: one-shot. `burst()`, `burst_at(position, normal)`, `get_burst_age()`,
`get_duration()`. Signal `finished`.

- `radius` (0.8), `spread_time`, `hold_time`
- Shards: `shards` (70), `shard_size`, `force`, `shard_lifetime`, `gravity`,
  `ground_from_raycast`, `ground_height`
- Crown: `crown` (14), `crown_size`; Frost: `frost`, `frost_opacity`; Mist: `mist`, `sparkles`

From `GlaciluxEffect3D` (both): `amount`, `time_scale`, `autoplay`, `fade_time`,
`preview_in_editor`, `preview_interval`, `random_seed`, `quality`, `use_global_wind`, `wind`,
`light_enabled`, `light_energy`, `light_range`, `light_shadows`.
`Glacilux.quality = Glacilux.Quality.MEDIUM` scales element counts globally
(LOW 35 % / MEDIUM 65 % / HIGH 100 %).

Two presets: `addons/glacilux_fx/presets/3d/projectile_ice_lance.tscn` (the lance) and
`impact_shards.tscn` (the hit it lands with).

## Known limitations

<!-- vfxpack:limits -->
- Shards, icicles and wall debris bounce on one ground height only; they do not collide with
  each other or with other objects.
<!-- /vfxpack:limits -->

## What Lite doesn't do

Lite is here so you can try an ice spell in your own project. It cannot finish the job an
ice-themed game needs; each of these is in the full pack.

1. **Nothing it hits freezes.** The full pack's main node, `GlaciluxFreeze3D`, freezes any
   mesh: frost spreads from the hit point, an ice shell grows, crystals and icicles appear.
   Then it **thaws** (drips and a wet sheen) or **shatters** into shards of itself that fly,
   bounce and fade. A projectile with `freeze_on_hit` freezes what it lands on with no code
   in between. It works on animated characters too, and slows their animation to a stop.
2. **One projectile shape.** The full pack adds the ice shard, frost bolt, frost orb and
   snowball styles, and the frost nova ring and snowball burst impacts.
3. **One colour** (ice blue). The full pack has six palettes: frost white, glacier teal,
   arcane violet, black ice and blood ice as well.
4. **No other effect.** The full pack adds ice spikes erupting from the ground, a frost
   breath and a freeze ray, a blizzard vortex, ground frost and frozen puddles, loose ice and
   glass shards, walls of ice slabs and a cold aura - ten 3D nodes and 38 3D presets in all.
5. **No 2D.** The full pack has a 2D set: freeze a sprite (its own pixels break apart when
   it shatters), spikes, shards, breath and frost floors, for side view and top-down, with a
   pixel-art mode.

## Upgrading

Copy the full pack's `addons/glacilux_fx` over this one and overwrite everything. Every
property Lite has exists in the full pack with the same default, at the same file path, with
the same `.uid`, so your scenes keep their settings and keep working. A lance you set up in
Lite keeps its look: Lite writes the lance's size out in `body_length`, `body_radius` and
`sides`, which is what the full pack's default style uses.

The full pack is **Ice & Frost VFX for Godot 4**
(https://gennai.itch.io/ice-frost-vfx-godot-4?utm_source=github&utm_medium=readme&utm_campaign=ice). There is a browser demo on the page: you
can try every effect before you buy.

## Support

If something breaks or you have a question, leave a comment on its itch page and I will answer.

## Changelog

<!-- vfxpack:changelog -->
### 1.0.4

- Demo only; the addon is unchanged. I moved the demos onto the shared studio stage: a dark, seamless floor and wall, so the only detail in the frame is the ice. The stone statue is a smooth stone figure on a plinth, the crates and barrels are plain props, and the walking figure is the shared mannequin. The demos draw no real shadows now (each prop has a soft blob shadow on the floor), and the Web demo starts after its first scenes have compiled, so it no longer stalls after the start card.

### 1.0.3

- Demo: the demo figures are the shared kit mannequin (the same walking figure as the other packs). This upload is also the first to ship the 1.0.1 addon changes (`Glacilux.warmup()`, the Godot version check, `catalog.json` and `AGENTS.md`); the 1.0.2 upload carried the 1.0 addon.

### 1.0.1

- `Glacilux.warmup(parent, presets)`: builds every preset (or the given list) under a
  throwaway node for a few frames and frees it again, so every shader is compiled behind a
  loading screen instead of on the first hit. Returns the number of presets built. The demos
  call it behind the start panel.
- `Glacilux.preset_names()` and `Glacilux.VERSION`.
- Version guard: on a Godot older than 4.4 every effect reports "GLACILUX needs Godot 4.4
  or newer (you have X)" once, instead of a parse error somewhere in the addon.
- `catalog.json` and `AGENTS.md` inside `addons/glacilux_fx/`: every node, property,
  method, signal and preset in a form a coding assistant (Cursor, Claude Code) can read.
- README: the Install, Tested on, Known limitations, Upgrading, Changelog and License
  sections are generated from the project's data, so they cannot drift from it.

### 1.0 (2026-10-10)

- 2026-10-11: README: a short Rating section with the itch page link.
- First release: 10 3D nodes, 5 2D nodes, 49 presets, 6 palettes, 4 demo scenes.
- 2026-10-08: the store names became descriptive (Ice & Frost VFX for Godot 4; the free
  version Free Ice Lance VFX for Godot 4). The code names (`Glacilux*`, `addons/glacilux_fx`)
  and the file names stayed.
- 2026-10-08: the demo's title and help card, and the Lite demo's start card, use the store
  name.
- 2026-10-09: the browser demo fits small and narrow screens (larger text on phones, the
  help card and long lines wrap, the button bar wraps, and a cut-off itch.io embed keeps the
  help and buttons in the visible part). The addon itself was not changed.
- 2026-10-09: the free version was rebuilt as the ice lance and its impact
  (`GlaciluxProjectile3D` with one shape, `GlaciluxImpact3D` with the shards style, 2
  presets, 1 demo scene); the earlier freeze-only Lite was never published. Lite writes the
  lance's size out in `body_length`, `body_radius` and `sides`, so copying the full pack
  over it keeps the look.
- 2026-10-09: the README's "Upgrading from the free Lite version" and the FAQ link follow
  the new Lite, README_LITE gained "What the Full version adds", and the Lite demo has a
  "Full version" button in the corner.
<!-- /vfxpack:changelog -->

## License

<!-- vfxpack:license -->
MIT, like everything in this repository: see [LICENSE](../LICENSE). Use it in commercial or non-commercial projects, change it, ship it. `CREDITS.txt` lists where everything came from.
<!-- /vfxpack:license -->
