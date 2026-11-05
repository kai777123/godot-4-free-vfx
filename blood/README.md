# Free Hit Spark VFX for Godot 4 (Lite)

![Free Hit Spark VFX for Godot 4 (Lite)](media/lite_first.gif)

*Part of [Free Godot 4 VFX](../README.md), MIT licensed.*

<!-- vfxpack:rate -->
If this free pack saved you time, a quick rating on itch helps other Godot devs find it:
https://gennai.itch.io/free-hit-spark-vfx-godot-4/rate?utm_source=github&utm_medium=readme&utm_campaign=blood
<!-- /vfxpack:rate -->

A hit with no blood in it. Where it lands you get a flash, a thin ring that races out, sparks
that bounce once off the floor and burn out, a puff of dust and a few chips. That's two nodes,
three presets and one demo scene, free.

This is the free sample of **Blood & Hit VFX for Godot 4**:
https://gennai.itch.io/blood-hit-vfx-godot-4?utm_source=github&utm_medium=readme&utm_campaign=blood

In code the pack is called VULNALUX. The classes start with `Vulnalux` and the folder is
`addons/vulnalux_fx`.

<!-- vfxpack:tested -->
- Godot **4.4 or newer**. Tested on **4.4.1 and 4.7.2**: 20 headless cells (import, editor open,
  editor lite_demo, editor preset impact_blunt_dust, editor preset impact_metal_spark, editor
  preset spray_sparks, run lite_demo), 0 errors and 0 warnings (table of 2026-10-23)
- **Forward+, Mobile and Compatibility**, and it works in Web exports too
<!-- /vfxpack:tested -->

I didn't use textures, imported meshes, compute shaders or GPUParticles. The sparks and the dust
are static meshes that the vertex shader moves, and I work out where each spark meets the floor
without physics. It doesn't read the depth or screen texture either, which is why it looks the
same in a browser build. You won't need autoloads, project settings or input actions.

## What the full version adds

The full version is [Blood & Hit VFX for Godot 4 - 13 Effects, 47 Wound, Splatter & Impact Presets](https://gennai.itch.io/blood-hit-vfx-godot-4?utm_source=github&utm_medium=readme&utm_campaign=blood).
Its main node is a wound that stays where the hit landed, on a walking character or a statue. It
bleeds, runs down the body and drips, and the drops pool on the floor and dry over half a
minute. It also has the weapon that made the wound (a sword, a bullet, claws, a club or a
blast), blood that sprays and sticks to the floor and the walls, a dripping blade, a hit flash
over the body, and six 2D nodes for sprites. That's 13 effects with 47 presets and 8 palettes,
plus a 3D and a 2D showcase, a playground and a benchmark. The bloodless mode you see here is a
switch there, `Vulnalux.blood = false`.

## Install

<!-- vfxpack:install -->
1. Copy `project/addons/vulnalux_fx` into your own project (keep the folder name).
2. There is no plugin to enable: `VulnaluxImpact3D` and `VulnaluxSpray3D` show up in
   **Add Node** straight away.
3. Open `project/` in Godot and run `demo/lite_demo.tscn` to try it: Space hits the statue, R
   resets, H shows the help.

Godot 4.4 or newer. No autoloads, no project settings, no input actions. `catalog.json` and
`AGENTS.md` inside the folder describe the nodes and presets for a coding assistant.
<!-- /vfxpack:install -->

## Use it

```gdscript
var impact := load("res://addons/vulnalux_fx/presets/3d/impact_metal_spark.tscn").instantiate() as VulnaluxImpact3D
add_child(impact)
impact.burst(hit_point, blow_direction, 1.0, surface_normal)
```

The impact takes up to four bursts at once. A burst of gunfire doesn't cut the last hit
short. For more sparks flying off, add a spray at the same point.

```gdscript
var spray := load("res://addons/vulnalux_fx/presets/3d/spray_sparks.tscn").instantiate() as VulnaluxSpray3D
add_child(spray)
spray.floor_height = 0.0                          # where the sparks bounce
spray.burst(hit_point, blow_direction, surface_normal, 0.8)
```

| Preset | What it is |
|---|---|
| `impact_metal_spark` | A hard, bright hit on armour or metal, mostly sparks |
| `impact_blunt_dust` | A dull blow with a wide ring, a big puff of dust and some chips |
| `spray_sparks` | A fan of sparks thrown off the hit that bounce once and burn out |

`VulnaluxImpact3D` has `size_m`, `ring_size_m`, `chip_count`, `dust_count`,
`bloodless_spark_count` and `light_energy`. `VulnaluxSpray3D` has `drop_count`, `puff_count`,
`speed_min`, `speed_max`, `cone_deg`, `floor_height` and `walls`. Both have `light_enabled` and
`light_strength` for the short light they cast, and `reset()`.

I let the flash go brighter than 1.0. With a WorldEnvironment glow on it blooms the way it does
in the demo. In a browser the first hit can stall for a moment while its shader compiles. Call
`Vulnalux.warmup($Camera3D)` behind a loading screen.

## Known limitations

- This version is always bloodless. `blood_mode` and `Vulnalux.blood` are there so a scene you
  upgrade keeps its settings, but here nothing draws blood whatever they say.
- Nothing stays after a hit. The sparks burn out and leave no scorch on the floor. The marks
  that stay are in the full version.
- In Compatibility and in a Web export the glow is weaker and the flash blooms less than on
  Forward+.

## Upgrading

Copy the full version's `addons/vulnalux_fx` over this one and overwrite everything. Every
property here exists in the full version with the same default, at the same path, and your
scenes keep their settings. The full version has blood on by default. To keep these hits
bloodless after the upgrade, set `Vulnalux.blood = false`, or set `blood_mode` to OFF on the
nodes you placed.

## Support

And if something breaks, leave a comment on its itch page and I'll answer.

## License

<!-- vfxpack:license -->
MIT, like everything in this repository: see [LICENSE](../LICENSE). Use it in commercial or non-commercial projects, change it, ship it. `CREDITS.txt` lists where everything came from.
<!-- /vfxpack:license -->
