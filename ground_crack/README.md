# Free Ground Crack VFX for Godot 4

![Free Ground Crack VFX for Godot 4](media/cover_free_crack.gif)

*Part of [Free Godot 4 VFX](../README.md), MIT licensed.*


A crack that tears the floor open along a line. The groove runs from one point to another,
rock on either side stands up as it goes, grit flies off it and a line of dust rolls out.
One node, three grounds (dirt, grass, stone), three presets, one demo scene, free.

This is a free sample of **Ground & Rock VFX for Godot 4**:
https://gennai.itch.io/ground-rock-vfx-godot-4?utm_source=github&utm_medium=readme&utm_campaign=ground_crack

(In code the pack goes by TERRALUX: the classes start with `Terralux` and the folder is
`addons/terralux_fx`.)

- Godot **4.4 or newer**. Tested on **4.4.1 and 4.7.2**: import, editor open, editor lite_demo,
  editor preset fissure_rip / fissure_grass / fissure_stone_seam, run lite_demo, 0 errors and
  0 warnings
- **Forward+, Mobile and Compatibility**, and it works in Web exports too
- No textures, no imported meshes, no compute shaders, no `GPUParticles`, no `Decal`. The crack,
  the rock that stands up beside it and the grit it throws are static index meshes moved in the
  vertex shader; a rip is three `vec4`s written into a uniform array
- No raycast and no physics server: the floor is a plane you hand the node, so it works on a
  hillside (`surface_normal`) and in a scene with no collision at all

## What the full version adds

[Ground & Rock VFX for Godot 4](https://gennai.itch.io/ground-rock-vfx-godot-4?utm_source=github&utm_medium=readme&utm_campaign=ground_crack) is the full pack
this comes from. On top of what is here it has 11 more 3D nodes and 5 2D nodes, 67 more presets
(70 against 3 here) and 6 palettes, a 3D demo scene, a 2D demo scene, a play area and a
benchmark scene, plus an addon-only zip and a browser demo on the store page:

- `TerraluxSlam3D` is the hero. The floor cracks open in a star, rock shards lift along the
  cracks, a ring of dust crawls outward and a column of soil goes up in the middle
- `TerraluxSpikes3D`, `TerraluxRubble3D`, `TerraluxDust3D`, `TerraluxFootfall3D`,
  `TerraluxTracks3D` (footprints, paw prints, wheel tracks and skid marks that stay, with no
  `Decal` node), `TerraluxCrack3D` (a crack on its own, opened by time or by hand),
  `TerraluxQuake3D`, `TerraluxCrumble3D`, `TerraluxBurrow3D` (something moving under the
  ground), `TerraluxSinkhole3D` (the floor giving way in a circle)
- A full 2D set (slam, rubble, dust, footsteps and spikes as `Node2D`), side view or top-down,
  with a pixel-art mode
- The other six grounds (sand, gravel, mud, snow, wood floor, ash) and the automatic ground
  detection this sample skips; here you pass the ground id yourself
- Six palettes, up to 16 live hits per node (4 here)

To upgrade, copy its `addons/terralux_fx/` over this one (see Upgrading below).

## Install

1. Copy `project/addons/terralux_fx` into your own project (keep the folder name).
2. There's no plugin to enable. Every node is a `class_name` and `TerraluxFissure3D` shows up
   in **Add Node** straight away.
3. Open `project/` in Godot and run `demo/lite_demo.tscn` to try it: Space tears the floor open,
   N changes the ground between dirt, grass and stone, R clears the crack.

Godot 4.4 or newer. No autoloads, no project settings, no input actions. `catalog.json` and
`AGENTS.md` inside the folder describe the node and its presets for a coding assistant.

## Use it

```gdscript
@onready var fissure: TerraluxFissure3D = $Fissure

func _ready() -> void:
    fissure.rip(Vector3(-4, 0, 0), Vector3(4, 0, 2))      # two points in world space
    fissure.rip_along(Vector3.FORWARD)                    # from the node, its own length
```

**TerraluxFissure3D** has `rip(from, to, speed = 0.0)`, `rip_along(dir, length = 0.0,
speed = 0.0)`, `rip_path(path: Path3D)`, `clear()`, `get_rip_count()` and `get_live_count()`,
plus the signal `ripped(slot)` and `finished`.

Four layers, one material each, so a rip costs four draw calls however long it is: `rip` (the
floor splitting), `dust` (soil thrown up along the line), `lips` (the rock edges standing up
beside it, lit and casting shadows) and `grit` (clods thrown sideways off the crack).

- `length`, `width`, `speed`, `linger`, `fade_out`; Rip: `wobble`, `branch`, `depth_tint`,
  `film` (the density of the thrown soil lying beside it), `glow_core`; Lips: `lip_count`,
  `lip_height`, `lip_rise`, `lip_tilt`, `lip_shadows`; Dust: `dust_count`, `dust_amount`,
  `dust_life`, `dust_opacity`, `dust_rise`; Grit: `grit_count`, `grit_size`, `grit_speed`,
  `grit_life`

`TerraluxEffect3D` adds `amount`, `time_scale`, `autoplay`, `fade_time`, `preview_in_editor`,
`preview_interval`, `random_seed`, `quality`, `max_concurrent` (up to 4 here), `surface`,
`use_ground_y` + `ground_y`, `surface_normal`, `light_enabled`, `light_energy` and
`light_range`.

This ships three grounds, `dirt`, `grass` and `stone`, each with its own crack depth and dust
(the full pack's ground table, `TerraluxSurfaces`, is shipped whole here; the other six ids
fold onto one of these three automatically), and three presets:
`addons/terralux_fx/presets/3d/fissure_rip.tscn` (dirt), `fissure_grass.tscn` and
`fissure_stone_seam.tscn` (stone).

## Known limitations

- The ground is treated as one plane. No raycast and no physics server is used, so the node
  also works in a scene with no collision at all; on a step or a hillside, pass `ground_y` and
  `surface_normal` yourself.
- The Compatibility renderer (which is also what the Web export uses) renders a lit ground
  brighter than Forward+ does, and blends transparency in sRGB space, so the same dust lands
  closer to the floor colour than it does on Forward+ and Mobile. The shader corrects for this,
  which is why the browser demo and the desktop one show the same cloud.
- Rock shards never fade. They sink back into the floor, because an alpha-blended shard cannot
  cast the contact shadow that makes it look like rock.

## What this sample doesn't do

This is one node out of twelve 3D nodes and five 2D nodes. Each of these is in the
[full pack](https://gennai.itch.io/ground-rock-vfx-godot-4?utm_source=github&utm_medium=readme&utm_campaign=ground_crack):

1. **The floor never cracks open in a star and no slab of rock lifts out of it.** The full
   pack's main node, `TerraluxSlam3D`, is the hero: a groove with a lit lip, thick slabs
   standing up in their own contact shadow, a ring of dust and a column of soil
2. **Nothing else stays behind.** No footprints, paw prints, wheel tracks or skid marks
   (`TerraluxTracks3D`), no crack that outlives the hit on its own (`TerraluxCrack3D`)
3. **Three grounds of nine, and no automatic ground detection.** You pass the id yourself.
   The full pack adds sand, gravel, mud, snow, wood floor and ash, and works the ground out
   from the collider's meta, its `PhysicsMaterial` or its name
4. **No palette of your own**, and live rips are capped at 4, so a flurry of them drops the
   oldest. The full pack has six palettes, a `palette` per node and up to 16 live hits
5. **No other effect**: no ground slam, spikes, rubble, dust node, footsteps, an earthquake or
   a crumbling ledge, nothing moving under the ground or giving way beneath it, and no 2D

70 presets in the full pack, 3 here.

## Upgrading

Copy the full pack's `addons/terralux_fx` over this one and overwrite everything. Every
property this sample has exists in the full pack with the same default, at the same file path,
with the same `.uid`, so a scene built against it keeps its settings and keeps working.
`max_concurrent` was capped at 4 here; it goes to 16 there.

The full pack is **Ground & Rock VFX for Godot 4**
(https://gennai.itch.io/ground-rock-vfx-godot-4?utm_source=github&utm_medium=readme&utm_campaign=ground_crack). There is a browser demo on the page: you can
try every effect before you buy.

## Support

If something breaks or you have a question, open an issue on this repository and I will answer.

## Changelog

### 1.0

- First release. `TerraluxFissure3D` on three grounds (dirt, grass, stone), re-cut from
  TERRALUX 1.1.0's SPEC_look_1128 rewrite (new fissure, groove and look shaders);
  `fissure_grass` is a new preset, added for this sample's three grounds.

## License

See `LICENSE.txt`. Free for commercial and non-commercial projects, no credit required; don't
redistribute the pack itself. `CREDITS.txt` lists where everything came from.
