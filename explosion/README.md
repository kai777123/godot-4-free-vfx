# Free Shockwave VFX for Godot 4 (Lite)

![Free Shockwave VFX for Godot 4 (Lite)](media/lite_first.gif)

*Part of [Free Godot 4 VFX](../README.md), MIT licensed.*

<!-- vfxpack:rate -->
If this free pack saved you time, a quick rating on itch helps other Godot devs find it:
https://gennai.itch.io/explosion-vfx-godot-4/rate?utm_source=github&utm_medium=readme&utm_campaign=explosion
<!-- /vfxpack:rate -->

A shockwave for Godot 4: a dust ring racing over the ground, a pressure disc standing up
through the air, and a heat ripple that bends what is behind it. One node, three presets, one
demo scene, free.

This is the free sample of **Explosion VFX for Godot 4**:
https://gennai.itch.io/explosion-vfx-godot-4?utm_source=github&utm_medium=readme&utm_campaign=explosion

(In code the pack goes by BLASTLUX: the classes start with `Blastlux` and the folder is
`addons/blastlux_fx`.)

<!-- vfxpack:tested -->
- Godot **4.4 or newer**. Tested on **4.4.1 and 4.7.2**
- **Forward+, Mobile and Compatibility**, and it works in Web exports too
<!-- /vfxpack:tested -->
- No textures, no imported meshes, no compute shaders, no `GPUParticles`, no `Decal`. The wave
  is built in code and animated in the shaders.
- The heat ripple reads the screen texture (Forward+ and Mobile); on Compatibility the ring and
  the disc carry the wave.
- No autoloads, no project settings, no input actions, no audio.

## Install

<!-- vfxpack:install -->
1. Copy `project/addons/blastlux_fx` into your own project (keep the folder name).
2. There's no plugin to enable. Every node is a `class_name` and `BlastluxShockwave3D` shows up in
   **Add Node** straight away.
3. Open `project/` in Godot and run `demo/lite_demo.tscn` to try it: Space sends a shockwave
   across the yard, N changes the preset, R resets, H shows the help.

Godot 4.4 or newer. No autoloads, no project settings, no input actions. `catalog.json` and
`AGENTS.md` inside the folder describe the nodes and presets for a coding assistant.
<!-- /vfxpack:install -->

## Use

```gdscript
Blastlux.spawn(self, "shockwave_dust_ring", point)   # a wave from point, freed when done

var wave := BlastluxShockwave3D.new()
add_child(wave)
wave.wave_at(point, 6.0)                              # radius in metres
```

`radius`, `wave_speed`, `ring`, `dust`, `disc`, `ripple`, `ripple_strength`, `thickness`, `palette`.

## What the full pack adds

<!-- vfxpack:full_adds -->
[Explosion VFX for Godot 4](https://gennai.itch.io/explosion-vfx-godot-4?utm_source=github&utm_medium=readme&utm_campaign=explosion) is the full pack this comes from. On top of what is here it has 7 more 3D nodes and 3 2D
nodes, 112 presets (against 3 here) and 20 palettes, a 3D showcase, a 2D showcase, a playground
and a benchmark scene, plus an addon-only zip and a browser demo on the store page:

- `BlastluxBlast3D`: One explosion: flash, fireball that cools into smoke, dust skirt, shock
  ring, sparks, embers, debris, a light pulse, a crater on the ground, and every mesh within
  blast_radius reacts (a BlastluxShock3D is put under it: it buckles, scorches on the blast
  side, breaks if it is breakable and close).
- `BlastluxCluster3D`: Several blasts in a pattern, one after another: a LINE along the node's
  -Z, a RING around it, a SCATTER inside its radius, bomblets that RAIN from above and burst
  where they land, or a CHAIN through the points you give.
- `BlastluxCrater3D`: The mark a blast leaves on the ground: a bowl with a raised rim, a scorch
  pattern with radial streaks, embers that cool, a little smoke; it fades flat over fade_time.
- `BlastluxDebris3D`: Debris on its own: chunks of stone, wood, metal or embers thrown from a
  point, bouncing and skidding to a stop.
- `BlastluxFlakBurst3D`: Airbursts: one or several black puffs with a flash each and sparks
  raining down, spread around the node.
- `BlastluxShock3D`: What a mesh does when a blast reaches it.
- `BlastluxSmokeColumn3D`: What is left after a blast: a column of smoke rising from the point,
  embers wandering up through it, drifting with the wind; it can roll into a mushroom cap.
- `BlastluxBlast2D`: A 2D explosion: flash, fireball that cools into smoke, shock ring, sparks,
  embers, debris chips, a scorch mark that stays, a light pulse, and every Sprite2D with a
  BlastluxShock2D within blast_radius reacts.
- `BlastluxShock2D`: What a Sprite2D does when a 2D blast reaches it: it jolts away and springs
  back, a wave ripples across it, the side that faced the blast turns sooty and glows for a
  moment, and the soot fades over scorch_time.
- `BlastluxShockwave2D`: A 2D shockwave on its own: a dust ring (an ellipse on the ground in
  SIDE view, a circle in TOP_DOWN) and a ripple that bends the screen behind it.

To upgrade, copy its `addons/blastlux_fx/` over this one (see Upgrading below).
<!-- /vfxpack:full_adds -->

What you will miss in the Lite version:

1. There is no explosion: no fireball, smoke, flash, sparks or debris, only the wave.
2. Meshes do not react: nothing buckles, scorches or breaks.
3. No crater stays on the ground.
4. No debris, smoke column, cluster or flak.
5. No 2D nodes.

## Known limitations

<!-- vfxpack:limits -->
None known.
<!-- /vfxpack:limits -->

## Changelog

<!-- vfxpack:changelog -->
### 1.1

- 20 blast families instead of 8, each in three sizes: grenade, fuel, mushroom cloud, plasma,
  arcane, dust, flak, cluster, red barrel, vehicle, demolition charge, impact, flashbang, gas,
  cryo, toxic, electric, water, implosion and cartoon (`BlastluxBlast3D.Family`).
- 112 presets (95 3D, 17 2D) and 20 palettes. 3D: 60 blasts, 9 shocks (new: frost, stain, wet,
  electric), 8 craters (new: ice, toxic, wet), shockwaves, smoke columns, debris, clusters and
  flak. 2D: 13 blasts (new: cryo, toxic, electric, toon, impact_wall, pixel_cryo) and the
  sprite shocks and shockwaves.
- A mesh reacts to the family: soot, frost, a green stain, wet, electric burn lines, a white
  flash or flat toon soot (`BlastluxShock3D.residue`, `BlastluxCrater3D.residue`). IMPLOSION
  pulls first and pushes after (`pull_time`).
- New exports: `BlastluxBlast3D.direction` (demolition charge), `BlastluxBlast3D.surface_normal`
  and `BlastluxBlast2D.surface_normal` (impact).
- Demos: the 3D showcase has 13 slots ("Twenty blast families", "Six ways a mesh reacts"), the
  2D showcase slot 2 is "Seven 2D families", and the playground picks the 20 families with
  1-9, 0 and Q-P (reset is Backspace).

### 1.0

- First release: 8 3D nodes (blast, shock on any mesh, crater, shockwave, smoke column, debris,
  cluster, flak burst) and 3 2D nodes (blast, sprite shock, shockwave), 63
  presets (52 3D, 11 2D), 8 palettes and 5 demo scenes (12-slot showcase, 4-slot 2D showcase, playground,
  benchmark, Lite demo).
- Tested on Godot 4.4.1 and 4.7.2 with Forward+, Mobile and Compatibility.
- Before release, after a blind check of the demo: the fireball stays fire for about half a
  second before it turns to smoke, the smoke of a mushroom cap and a flak puff is lit from below
  and has a pale rim so it reads against a night sky, the light pulse follows the radius (a small
  blast no longer lights the whole yard), the flash disc is lifted off the floor, a far mesh
  shivers visibly, the soot stays on the side that faced the blast, and break-apart chunks are
  bigger (`chunk_size` 0.14) and lie on the floor longer (`chunk_life` 6 s).
- Second blind check: a breakable mesh now breaks into flat boards (`chunk_shape` PLATES, the
  old lumps are CHUNKS) and is made transparent rather than hidden, so the boards stay visible;
  the crater is a ragged soot stain that is black only at its centre; smoke puffs are filled
  lumps without a bright rim; the blast light reaches three radii with a steep falloff; the 2D
  jolt eases over several frames; Compatibility smoke and dust are darkened to match.
- Third blind check: the fireball is an opaque bright core (the wall never shows through the
  middle of a blast), a shocked mesh moves further and springs back over 0.6 s (`push` 0.2,
  `ring_time` 0.6), boards are at most a third of the mesh and fade within 1.5 m of the camera,
  and the 2D stage has a lit ledge, a shadow line and a shadow under every sprite.
<!-- /vfxpack:changelog -->

## License

<!-- vfxpack:license -->
MIT, like everything in this repository: see [LICENSE](../LICENSE). Use it in commercial or non-commercial projects, change it, ship it. `CREDITS.txt` lists where everything came from.
<!-- /vfxpack:license -->
