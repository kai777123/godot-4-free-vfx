# Free Dark Magic Bolt VFX for Godot 4 (Lite)

![Free Dark Magic Bolt VFX for Godot 4 (Lite)](media/lite_first.gif)

*Part of [Free Godot 4 VFX](../README.md), MIT licensed.*

<!-- vfxpack:rate -->
If this free pack saved you time, a quick rating on itch helps other Godot devs find it:
https://gennai.itch.io/free-magic-bolt-vfx-godot-4/rate?utm_source=github&utm_medium=readme&utm_campaign=magic
<!-- /vfxpack:rate -->

A dark spell bolt with a black heart, a violet rim and a trail that sheds smoke and black chips,
plus the impact it bursts into. You get two nodes, three presets and one demo scene, free.

This is the free sample of **Dark Magic, Holy & Arcane VFX for Godot 4**:
https://gennai.itch.io/magic-spell-vfx-godot-4?utm_source=github&utm_medium=readme&utm_campaign=magic

In code the pack is called GLYPHLUX. The classes start with `Glyphlux` and the folder is
`addons/glyphlux_fx`.

<!-- vfxpack:tested -->
- Godot **4.4 or newer**. Tested on **4.4.1 and 4.7.2**: 20 headless cells (import, editor open,
  editor lite_demo, editor preset dark_bolt_orb, editor preset dark_bolt_orb_heavy, editor
  preset dark_impact, run lite_demo), 0 errors and 0 warnings (table of 2026-10-23)
- **Forward+, Mobile and Compatibility**, and it works in Web exports too
<!-- /vfxpack:tested -->

I didn't use any textures, imported meshes, compute shaders or GPUParticles. The bolt, its trail
and the sparks are static meshes that the vertex shader moves, and it doesn't read the depth or
screen texture, which is why it looks the same in a browser build. It won't ask you for autoloads,
project settings, input actions or audio either.

## What the full version adds

<!-- vfxpack:full_adds -->
[Dark Magic, Holy & Arcane VFX for Godot 4 - 49 Crawling Curse, Blessing & Magic Circle Presets](https://gennai.itch.io/magic-spell-vfx-godot-4?utm_source=github&utm_medium=readme&utm_campaign=magic) is the full pack this comes from. On top of what is here it has 4 more 3D nodes and 6 2D
nodes, 49 presets (against 3 here) and 6 palettes, a 3D showcase, a 2D showcase, a playground
and a benchmark scene, plus an addon-only zip and a browser demo on the store page:

- `GlyphluxAura2D`: A standing aura in 2D (GlyphluxAura3D's twin).
- `GlyphluxAura3D`: A standing aura round whoever it is placed under: put it at the feet (its
  origin on the floor).
- `GlyphluxBolt2D`: A spell bolt in 2D, the twin of GlyphluxBolt3D: head + trail flown to a
  point, a built-in impact flash, and `mark_on_hit` starting a GlyphluxMark2D on the target
  (duck typing).
- `GlyphluxCast2D`: The cast at a staff tip or a hand in 2D (GlyphluxCast3D's twin): begin()
  opens a small circle facing where the spell goes, draws motes in from all round and grows an
  orb; release_at() fires a GlyphluxBolt2D from the orb and closes it all.
- `GlyphluxCast3D`: The cast at the hand: put it on the hand (or a marker in front of it), -Z
  pointing where the spell goes.
- `GlyphluxCircle2D`: A magic circle in 2D - the same figure as GlyphluxCircle3D (both read
  glyphlux_circle_df).
- `GlyphluxCircle3D`: A magic circle on the floor (its origin on the floor, +Y up).
- `GlyphluxImpact2D`: A spell's impact in 2D: flash, ring and sparks thrown off along a normal
  (GlyphluxImpact3D's twin).
- `GlyphluxMark2D`: The hero in 2D: add it under a Sprite2D or an AnimatedSprite2D and veins
  crawl over the sprite from where the spell hit - the same look as GlyphluxMark3D's VEINS: DARK
  forked violet veins (thick trunks, pale capillaries) with a round burst on the hit, HOLY
  straight gold circuit traces climbing with a hex lattice, ARCANE dashed blue lines with a
  sigil floating over the hit.
- `GlyphluxMark3D`: The hero: add it under any MeshInstance3D, still or skinned and walking, and
  runes crawl across that mesh from where the spell hit, pulse, and burn out.

To upgrade, copy its `addons/glyphlux_fx/` over this one (see Upgrading below).
<!-- /vfxpack:full_adds -->

## Install

<!-- vfxpack:install -->
1. Copy `project/addons/glyphlux_fx` into your own project (keep the folder name).
2. There is no plugin to enable: `GlyphluxBolt3D` and `GlyphluxImpact3D` show up in
   **Add Node** straight away.
3. Open `project/` in Godot and run `demo/lite_demo.tscn` to try it: Space fires a dark bolt at
   the statue, R resets, H shows the help.

Godot 4.4 or newer. No autoloads, no project settings, no input actions. `catalog.json` and
`AGENTS.md` inside the folder describe the nodes and presets for a coding assistant.
<!-- /vfxpack:install -->

## Use it

```gdscript
var bolt := load("res://addons/glyphlux_fx/presets/3d/dark_bolt_orb.tscn").instantiate() as GlyphluxBolt3D
add_child(bolt)
bolt.global_position = hand.global_position
bolt.fire_at(target_point)
```

The bolt flies straight to the point and bursts there, no physics involved. `fire(direction)`
throws it along a direction instead, and the `hit` signal tells you where it landed. Set `muzzle`
to a staff tip or a hand and every shot leaves from there.

For a hit that isn't a bolt, like a trap or a melee spell, use the impact on its own.

```gdscript
var hit := load("res://addons/glyphlux_fx/presets/3d/dark_impact.tscn").instantiate() as GlyphluxImpact3D
add_child(hit)
hit.burst(point, normal, 1.0)
```

| Preset | What it is |
|---|---|
| `dark_bolt_orb` | The dark orb, the same as in the full pack |
| `dark_bolt_orb_heavy` | A bigger, slower orb with a longer trail (free version only) |
| `dark_impact` | The impact: a flash, a thin ring racing out and sparks, a scorch on a floor |

`GlyphluxBolt3D` has `speed`, `head_size`, `trail_length`, `trail_width`, `draw_hit`,
`brightness` and `muzzle`. `GlyphluxImpact3D` has `duration`, `size` and `brightness`. Both have
`light_enabled` and `light_strength` for the small light they cast on the scene, and `reset()`.

I let the cores go brighter than 1.0. With a WorldEnvironment glow on they bloom the way they do
in the demo. In a browser the first bolt can stall for a moment while its shader compiles; call
`Glyphlux.warmup($Camera3D)` behind a loading screen.

## Known limitations

- This version draws the dark school only. Setting `school` to holy or arcane keeps it dark; those
  two schools and their palettes are in the full version.
- The bolt has the ORB shape only. `mark_on_hit` is there so a scene you upgrade keeps its
  setting, but with no curse node in this version it doesn't do anything.
- On Compatibility, and in a Web export, the glow is weaker and the trail blooms less than on
  Forward+.

## Upgrading

Copy the full version's `addons/glyphlux_fx` over this one and overwrite everything. Every
property here exists in the full version with the same default, at the same path. Your scenes
keep their settings.

## Support

If something breaks, leave a comment on its itch page and I'll answer.

## License

<!-- vfxpack:license -->
MIT, like everything in this repository: see [LICENSE](../LICENSE). Use it in commercial or non-commercial projects, change it, ship it. `CREDITS.txt` lists where everything came from.
<!-- /vfxpack:license -->
