# Free Footstep & Landing Dust VFX for Godot 4 (Lite)

![Free Footstep & Landing Dust VFX for Godot 4 (Lite)](media/cover_lite.gif)

*Part of [Free Godot 4 VFX](../README.md), MIT licensed.*


<!-- vfxpack:rate -->
If this free pack saved you time, a quick rating on itch helps other Godot devs find it:
https://gennai.itch.io/free-footstep-dust-vfx-godot-4/rate?utm_source=github&utm_medium=readme&utm_campaign=ground
<!-- /vfxpack:rate -->

A puff of dust for every step, a wider ring for a landing, a trail for a skid, and a few bits
of grit that bounce. One node, three grounds (dirt, grass, stone), three presets, one demo
scene, free.

This is the free sample of **Ground & Rock VFX for Godot 4**:
https://gennai.itch.io/ground-rock-vfx-godot-4?utm_source=github&utm_medium=readme&utm_campaign=ground

(In code the pack goes by TERRALUX: the classes start with `Terralux` and the folder is
`addons/terralux_fx`.)

<!-- vfxpack:tested -->
- Godot **4.4 or newer**. Tested on **4.4.1 and 4.7.2**: 20 headless cells (import, editor open,
  editor lite_demo, editor preset footfall_dirt, editor preset footfall_grass, editor preset
  footfall_stone, run lite_demo), 0 errors and 0 warnings (table of 2026-10-14)
- **Forward+, Mobile and Compatibility**, and it works in Web exports too
<!-- /vfxpack:tested -->
- No textures, no imported meshes, no compute shaders, no `GPUParticles`. Every pattern is
  computed in a shader and every mesh is built in code; the puffs and the grit are moved by
  the vertex shader, so the CPU does no per-particle work
- No raycast and no physics server: the floor is a plane you hand the node, so it works on a
  hillside (`surface_normal`) and in a scene with no collision at all

## What the Full version adds

<!-- vfxpack:full_adds -->
[Ground & Rock VFX for Godot 4](https://gennai.itch.io/ground-rock-vfx-godot-4?utm_source=github&utm_medium=readme&utm_campaign=ground) is the full pack this comes from. On top of what is here it has 11 more 3D nodes and 5 2D
nodes, 69 presets (against 3 here) and 6 palettes, a 3D showcase, a 2D showcase, a playground
and a benchmark scene, plus an addon-only zip and a browser demo on the store page:

- `TerraluxBurrow3D`: Something moving under the ground: a mole, a sand worm, a boss on its way
  to the player.
- `TerraluxCrack3D`: A crack in the floor on its own, with nothing coming out of it:
- `TerraluxCrumble3D`: A piece of floor or wall giving way: the face breaks up, the chunks come
  off it and fall, and the dust rolls out along the bottom.
- `TerraluxDust3D`: Soil in the air, in the three shapes a ground effect ever needs it:
- `TerraluxFissure3D`: A fissure: the ground tears open along a line and the rip runs from one
  point to another, lifting its lips as it goes.
- `TerraluxQuake3D`: The ground shaking: ripples travelling out through the loose surface,
  pebbles jumping off the floor, and sand shaken down out of the ceiling.
- `TerraluxRubble3D`: Rock and rubble thrown out of the ground: chunks and pebbles on a
  ballistic arc, one skip off the floor, then they stay where they landed until the burst is
  over.
- `TerraluxSinkhole3D`: The floor giving way in a circle: a trap under the player's feet, a boss
  coming up, a plank floor caving in, sand draining into an hourglass.
- `TerraluxSlam3D`: The ground slam: the floor cracks open in a star, rock shards lift along the
  cracks, a ring of dust crawls outward and a column of soil goes up in the middle.
- `TerraluxSpikes3D`: Stone spikes bursting up through the floor, with a skirt of soil around
  their feet.
- `TerraluxTracks3D`: Footprints, paw prints, wheel tracks and skid marks left on the floor:
- `TerraluxDust2D`: Soil in the air, in 2D, in the three shapes a ground effect ever needs it:
- `TerraluxFootfall2D`: What a character's feet do to the ground, in 2D: the puff of a step, the
  ring of a landing and the trail of a skid.
- `TerraluxRubble2D`: Rock and rubble thrown out of the ground, in 2D: chunks and pebbles on a
  ballistic arc with one skip off the floor, and the puff the burst leaves where it started.
- `TerraluxSlam2D`: The ground slam in 2D: the floor cracks open, rock slabs stand up out of it,
  a ring of dust crawls outward along the floor and a column of soil goes up in the middle.
- `TerraluxSpikes2D`: Stone columns bursting up through the floor, in 2D, with a skirt of soil
  around their feet and the floor broken where they came through.

To upgrade, copy its `addons/terralux_fx/` over this one (see Upgrading below).
<!-- /vfxpack:full_adds -->

## Install

<!-- vfxpack:install -->
1. Copy `project/addons/terralux_fx` into your own project (keep the folder name).
2. There's no plugin to enable. Every node is a `class_name` and `TerraluxFootfall3D` shows up in
   **Add Node** straight away.
3. Open `project/` in Godot and run `demo/lite_demo.tscn` to try it: WASD or the arrow keys walk
   the figure and every step throws its own puff, Space jumps and the landing throws a ring, N
   changes the ground between dirt, grass and stone, R clears the dust.

Godot 4.4 or newer. No autoloads, no project settings, no input actions. `catalog.json` and
`AGENTS.md` inside the folder describe the nodes and presets for a coding assistant.
<!-- /vfxpack:install -->

## Use it

```gdscript
Terralux.step(self, foot.global_position, &"grass")     # one footstep, fire and forget
Terralux.land(self, feet.global_position, 7.0)          # a landing, scaled by the fall speed
Terralux.skid(self, feet.global_position, -velocity)    # dust thrown backwards

# Or one node per character, which keeps up to four footfalls in the air at once:
@onready var feet: TerraluxFootfall3D = $Feet

func _on_foot_down(p: Vector3) -> void:
    feet.step(p)                      # the node's own `surface`
    feet.step(p, &"stone")            # a ground per step: grass onto stone

func _on_landed(p: Vector3, fall_speed: float) -> void:
    feet.land(p, fall_speed)          # 6 m/s is about a two-metre drop
```

**TerraluxFootfall3D**: `step(position, surface)`, `land(position, fall_speed)`,
`skid(position, direction)`, `clear()`, `get_step_count()`. Signal `stepped(slot, kind)`
with the kind (0 step, 1 land, 2 skid), and `finished`.

- `life`, `dust_amount`, `opacity` (kept quiet on purpose: a walking character kicks dust up
  to the knee, not the waist)
- Step: `step_puffs`, `step_radius`, `step_rise`; Landing: `land_puffs`, `land_radius`,
  `land_rise`, `land_flatten`; Skid: `skid_puffs`, `skid_length`, `skid_speed`, `skid_width`;
  Grit: `grit_count`, `grit_size`, `grit_speed`, `grit_life`

From `TerraluxEffect3D`: `amount`, `time_scale`, `autoplay`, `fade_time`, `preview_in_editor`,
`preview_interval`, `random_seed`, `quality`, `max_concurrent` (up to 4 here), `surface`,
`surfaces`, `use_ground_y` + `ground_y`, `surface_normal`, `use_global_wind`, `wind`,
`light_enabled`, `light_energy`, `light_range`, `light_shadows`.

Settings for your scene: `Terralux.sun_direction = -$Sun.global_basis.z` (the puffs light
themselves against it, so they get a bright side and a shadow side that agree with your sun),
`Terralux.wind`, `Terralux.quality = Terralux.Quality.MEDIUM` (LOW 35 % / MEDIUM 65 % /
HIGH 100 % of the elements).

Three grounds: `dirt` (a mid-height puff of soil), `grass` (ankle high, two colours: torn
blades over the soil) and `stone` (little dust, grey, chips that skip). The ground table
(`TerraluxSurfaces`) is the full pack's, with the other six ids (sand, gravel, mud, snow,
wood_floor, ash) folded onto the nearest of these three, so a scene that names `sand` draws
dirt here and sand after the upgrade with nothing else changed. Give a ground your own
colours and numbers through `TerraluxSurfaces.overrides`.

Three presets: `addons/terralux_fx/presets/3d/footfall_dirt.tscn`, `footfall_grass.tscn` and
`footfall_stone.tscn`.

## Known limitations

<!-- vfxpack:limits -->
- The ground is treated as one plane. No raycast and no physics server is used, so an effect
  also works in a scene with no collision at all; on a step or a hillside, pass `ground_y` and
  `surface_normal` yourself.
- The Compatibility renderer (which is also what the Web export uses) renders a lit ground
  brighter than Forward+ does. Check your own ground albedo in the browser too.
- The Compatibility renderer blends transparency in sRGB space, so the same dust lands about
  half as far from the floor colour as it does on Forward+ and Mobile. The pack's own shaders
  compensate for that, which is why the browser demo and the desktop one show the same cloud; a
  shader you add yourself will not.
- `random_seed` values above about 100 000 give fewer distinct layouts in the 3D effects (two
  seeds close together can land on the same pattern). Nothing breaks; the patterns stay intact.
  Keep seeds small, or leave `random_seed` at 0 for a fresh one per instance.
- The Compatibility correction for dust assumes the floor is what is behind the cloud. A puff
  seen against the sky or a bright wall is a little lighter on Compatibility than on Forward+;
  on the floor, where dust lives, the three renderers agree.
<!-- /vfxpack:limits -->

## What Lite doesn't do

Lite is here so you can put real dust under a character's feet in your own project. It
cannot finish the job a game about the ground needs; each of these is in the full pack.

1. **The floor never cracks and no rock comes out of it.** The full pack's main node,
   `TerraluxSlam3D`, cracks the ground open in a star, levers rock shards up along the
   cracks, throws a ring of dust and a column of soil, and keeps the scar until you clear it.
   One line: `Terralux.slam(self, hit.position, 1.0, &"stone")`.
2. **Nothing stays behind.** No footprints, paw prints, wheel tracks or skid marks
   (`TerraluxTracks3D`), no crack that outlives the hit (`TerraluxCrack3D`). The full pack
   draws them without Godot's `Decal` node, so they work on Compatibility and on the web.
3. **Three grounds of nine, and no automatic ground detection** - you pass the id yourself.
   The full pack adds sand, gravel, mud, snow, wood floor and ash, each one a different
   picture in grey scale, and works the ground out from the collider's meta, its
   `PhysicsMaterial` or its name.
4. **One set of colours**, and live footfalls are capped at 4, so a long sprint drops the
   oldest puff. The full pack has six palettes, a `palette` per node and up to 16 live hits.
5. **No other effect**: no fissure, spikes, rubble, dust node (puff, ring, haze), earthquake
   or crumbling ledge, and **no 2D** (side view, top-down and a pixel-art mode).

69 presets in the full pack, 3 here.

## Upgrading

Copy the full pack's `addons/terralux_fx` over this one and overwrite everything. Every
property Lite has exists in the full pack with the same default, at the same file path, with
the same `.uid`, so your scenes keep their settings and keep working. `max_concurrent` was
capped at 4 here; it goes to 16 there.

The full pack is **Ground & Rock VFX for Godot 4**
(https://gennai.itch.io/ground-rock-vfx-godot-4?utm_source=github&utm_medium=readme&utm_campaign=ground). There is a browser demo on the page: you
can try every effect before you buy.

## Support

If something breaks or you have a question, leave a comment on its itch page and I will answer.

## Changelog

<!-- vfxpack:changelog -->
### 1.1.0

- The whole look is redone (SPEC_look_1128.md), and two nodes new since 1.0 ship here:
  `TerraluxBurrow3D` (something moving under the ground, breaking the surface as it goes) and
  `TerraluxSinkhole3D` (the floor giving way in a circle). 69 presets (was 61), nine grounds
  unchanged. The API and every shader uniform name are unchanged: a scene built against a
  1.0.x version keeps working.
- `film` no longer draws a glowing halo around a crack. It is now the density of the sparse
  clods of dirt thrown on the ground beside it: a 6 cm grid, 1-4 cm grains with their own
  normals, fading to 0 at 0.6 m from the edge, never more than 12% of the ground there.
- Mobile and Compatibility are simplified against Forward+ on purpose now, not identical to
  it: the ground detail a shader draws at is capped (Mobile at MEDIUM, Compatibility at LOW)
  through `tx_q()` in the new `terralux_look.gdshaderinc`. Measured within the pack's own
  L* tolerance of the look tests (Mobile dL* -0.19, Compatibility dL* -3.01, both inside ±15).
- New floor shader, `shaders/terralux_ground.gdshader`, ships with the addon.

### 1.0.5

- Demo only: the demo runs on the shared studio stage (black backdrop, matte floor painted in the ground's own colour, tamed lights) instead of the old stone yard. Floors re-measured so the dust and cracks read as before. Addon unchanged.

### 1.0.4

- Lite only: the license is now MIT (LICENSE.txt and the README License section). Nothing else changed. Full is unchanged.

### 1.0.3

- Demo: the demo figures are the shared kit mannequin (the same walking figure as the other packs). Addon unchanged.

### 1.0.1

- Fixed lighting on the slabs and shards that stand up after a slam (and on the plates,
  stone spikes, rubble chunks, crumble pieces and grit). The normals of every generated
  solid pointed into the piece, and the placement in the shader mirrored the piece, which
  turned its winding around: `cull_back` hid the faces looking at the camera and showed
  the far faces from inside, lit from behind. Top faces came out dark, the sides facing
  away from the sun came out lit, and a stone plate showed its dark underside as a square
  in the floor. The meshes now carry outward normals and are wound clockwise seen from
  outside, and `terralux_shards.gdshader` undoes the mirror for the piece's own shape.
  Same on Forward+, Mobile and Compatibility, Godot 4.4.1 and 4.7.2.
- The normal of a widened shard (`stout`) is now scaled with the inverse of the stretch,
  and the shards and grit shaders bring the world normal into model space with the
  transpose of the model matrix.
- Demo: the rocks of the stage and the falling boulder were drawn inside out for the same
  reason (wound anticlockwise). They are now solid.
- Lite: the grit of `TerraluxFootfall3D` and the rocks of the Lite demo get the same fix.

### 1.0

- First release: 10 3D nodes (slam, fissure, spikes, rubble, dust, footfall, tracks,
  crack, quake, crumble), 5 2D nodes (slam, rubble, dust, footfall, spikes), 61 presets
  (49 3D, 12 2D), 6 palettes, 9 grounds, 5 demo scenes (showcase, 2D showcase, field,
  benchmark, Lite demo) and a browser demo.
- Verified on Godot 4.4.1 and 4.7.2 with Forward+, Mobile and Compatibility, and as a
  Web export, with zero errors and zero warnings in every cell of the test table.
- The free Lite version is `TerraluxFootfall3D` on three grounds (dirt, grass, stone)
  with its three presets and the Lite demo.
<!-- /vfxpack:changelog -->

## License

<!-- vfxpack:license -->
See `LICENSE.txt`. Free for commercial and non-commercial projects, no credit required;
don't redistribute the pack itself. `CREDITS.txt` lists where everything came from.
<!-- /vfxpack:license -->
