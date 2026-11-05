# Free Death Bolt VFX for Godot 4 (Lite)

![Free Death Bolt VFX for Godot 4 (Lite)](media/lite_first_640x360.gif)

*Part of [Free Godot 4 VFX](../README.md), MIT licensed.*

<!-- vfxpack:rate -->
If this free pack saved you time, a quick rating on itch helps other Godot devs find it:
https://gennai.itch.io/death-dissolve-petrify-vfx-godot-4/rate?utm_source=github&utm_medium=readme&utm_campaign=dissolve
<!-- /vfxpack:rate -->

A cinder curse bolt for Godot 4: a glowing head, a helix tail, and a burst of embers and ash
smoke where it lands. One node, three presets, one demo scene, free.

This is the free sample of **Death, Dissolve & Petrify VFX for Godot 4**:
https://gennai.itch.io/death-dissolve-petrify-vfx-godot-4?utm_source=github&utm_medium=readme&utm_campaign=dissolve

(In code the pack goes by CINELUX: the classes start with `Cinelux` and the folder is
`addons/cinelux_fx`.)

<!-- vfxpack:tested -->
- Godot **4.4 or newer**. Tested on **4.4.1 and 4.7.2**: 20 headless cells (import, editor open,
  editor lite_demo, editor preset bolt_cinder_curse, editor preset bolt_cinder_fast, editor
  preset bolt_cinder_heavy, run lite_demo), 0 errors and 0 warnings (table of 2026-10-31)
- **Forward+, Mobile and Compatibility**, and it works in Web exports too
<!-- /vfxpack:tested -->
- No textures, no imported meshes, no compute shaders, no `GPUParticles`, no `Decal`. The bolt
  is built in code and animated in the shaders.
- No depth texture and no screen texture.
- No autoloads, no project settings, no input actions, no audio.

## Install

<!-- vfxpack:install -->
1. Copy `project/addons/cinelux_fx` into your own project (keep the folder name).
2. There's no plugin to enable. Every node is a `class_name` and `CineluxDeathBolt3D` shows up in
   **Add Node** straight away.
3. Open `project/` in Godot and run `demo/lite_demo.tscn` to try it: Space casts a cinder bolt
   at the crate, N changes the preset, R resets, H shows the help.

Godot 4.4 or newer. No autoloads, no project settings, no input actions. `catalog.json` and
`AGENTS.md` inside the folder describe the nodes and presets for a coding assistant.
<!-- /vfxpack:install -->

## Use it

Add a `CineluxDeathBolt3D`, put it where the bolt starts and fire it at a point:

```gdscript
var bolt := CineluxDeathBolt3D.new()
bolt.autoplay = false
bolt.free_when_done = true
add_child(bolt)
bolt.global_position = $Staff.global_position
bolt.hit.connect(func(point: Vector3, normal: Vector3) -> void: print("hit at ", point))
bolt.fire_at($Crate.global_position)
```

Or instance a preset in one line: `Cinelux.spawn(self, "bolt_cinder_fast", $Staff.global_position)`.
A spawned bolt flies straight ahead (along -Z); call `fire_at()` or `fire(direction)` on it to
aim.

Properties: `speed` (16 m/s), `max_distance` (30 m), `target_node`, `target_position`, plus the
ones every effect has: `amount`, `time_scale`, `autoplay`, `fade_time`, `random_seed`, `quality`,
`palette`, `use_global_wind` / `wind` and the light group (`light_enabled`, `light_energy`,
`light_range`). The signal `hit(position, normal)` fires when the bolt lands.

Three presets ship here, all in the cinder-ash palette: `bolt_cinder_curse` (16 m/s),
`bolt_cinder_fast` (30 m/s, a little smaller) and `bolt_cinder_heavy` (9 m/s, 1.5 times bigger).

## Known limitations

<!-- vfxpack:limits -->
- Godot 4.4.1 on Direct3D 12 prints one engine notice at start ("PSO caching is not implemented
  yet in the Direct3D 12 driver"). It comes from the engine, not from the pack.
<!-- /vfxpack:limits -->

## What the Full version adds

<!-- vfxpack:full_adds -->
[Death, Dissolve & Petrify VFX for Godot 4](https://gennai.itch.io/death-dissolve-petrify-vfx-godot-4?utm_source=github&utm_medium=readme&utm_campaign=dissolve) is the full pack this comes from. On top of what is here it has 7 more 3D nodes and 2 2D
nodes, 45 presets (against 3 here) and 6 palettes, a 3D showcase, a 2D showcase, a playground
and a benchmark scene, plus an addon-only zip and a browser demo on the store page:

- `CineluxDeathSlash3D`: One-shot reaper execution slash: crescent blade with white-hot inner
  edge, delayed afterglow ribbon, and ember sparks.
- `CineluxDissolve3D`: Dissolves, petrifies, or melts any mesh (including skinned/animated
  characters).
- `CineluxDoomMark3D`: Looping doom sigil: rotating ground runic circle, rising dark flame
  pillar, and orbiting curse motes.
- `CineluxMiasmaCloud3D`: Looping miasma cloud: volumetric billboard fog puffs, swirling vortex
  ribbons, and fluttering spore particles.
- `CineluxRemainsPile3D`: Persistent remains on ground: deformed ash mound, scattered stone
  rubble chunks, and rising smoke ribbons.
- `CineluxShatterBurst3D`: One-shot physical shatter burst: convex chunks bounce on floor,
  accompanied by shockwave ring and debris streaks.
- `CineluxSoulRelease3D`: One-shot soul release: a translucent ghost of the target's own mesh
  (humanoid or not) lifts off the body, stands up if it was lying, floats up and erodes from the
  head down into drifting motes.
- `CineluxDissolve2D`: 2D Sprite dissolve: turns any Sprite2D or AnimatedSprite2D to ash,
  petrifies into stone, or melts in acid.
- `CineluxSoulBurst2D`: 2D defeat VFX: crescent execution slash, rising soul wisp, and expanding
  debris burst.

To upgrade, copy its `addons/cinelux_fx/` over this one (see Upgrading below).
<!-- /vfxpack:full_adds -->

## What Lite doesn't do

Lite is here so you can put a real spell bolt in your own scene tonight. It is one of the
fourteen nodes and deliberately not the main one; each of these is in the full pack.

1. **Nothing dissolves.** The full pack's main node, `CineluxDissolve3D`, turns any mesh,
   skinned or not, to ash, stone, acid or sand from the point of impact, and `Cinelux.apply()`
   does it in one line.
2. **No bodies left behind.** Shatter bursts, remains piles, rising souls, death slashes,
   doom marks and miasma clouds are all in the full pack.
3. **One style, one palette.** The ash bolt in `cinder_ash` here. The petrify beam, acid glob
   and void lance and six palettes are in the full pack.
4. **No 2D.** The full pack has a 2D sprite dissolve with a pixel-art mode and a 2D soul burst.

45 presets in the full pack, 3 here.

## Upgrading

Copy the full pack's `addons/cinelux_fx` over this one and overwrite everything. Every property
Lite has exists in the full pack with the same default, at the same file path, with the same
`.uid`, so your scenes keep their settings and keep working.

The full pack is **Death, Dissolve & Petrify VFX for Godot 4**
(https://gennai.itch.io/death-dissolve-petrify-vfx-godot-4?utm_source=github&utm_medium=readme&utm_campaign=dissolve). There is a browser demo on the
page: you can try every effect before you buy.

## Support

If something breaks or you have a question, leave a comment on its itch page and I will answer.

## Changelog

<!-- vfxpack:changelog -->
### 1.0

- Soul release redesigned before release: `CineluxSoulRelease3D` now draws a ghost of the
  target's own mesh (any mesh, humanoid or not) that lifts off, stands up if it was lying and
  erodes into motes; new `release_from(body)`, `target`, `stand_up`, `motes`, `mote_size`.
  The ghost keeps the palette's hue only (its brightness is fixed in the shader, `emission` is
  not read), and its alpha is corrected on Compatibility so all three renderers match. The
  showcase shows it on two fallen figures and a fallen hound.
- Demo: the casters hold the staff in the hand nearest the camera and the bolt flies slower
  (7 m/s), so the flash at the staff, the flight and the hit read in one look.
- Playground: the controls are now the shared demo UI, a list of the six curses on the left and
  a button bar at the bottom (Fire, Target, Quality, Reset, 3D showcase, Help), so mouse and
  touch users can do everything the keys do. The showcase key is X (B still works).

- First release: 8 3D nodes (mesh dissolve, shatter burst, soul release, remains pile, death
  slash, doom mark, miasma cloud, death bolt) and 2 2D nodes (sprite dissolve, soul burst),
  45 presets (35 3D, 10 2D), 6 palettes and 5 demo scenes (9-slot showcase, 5-slot 2D
  showcase, playground, benchmark, Lite demo).
- Tested on Godot 4.4.1 and 4.7.2 with Forward+, Mobile and Compatibility.
- The free Lite version is `CineluxDeathBolt3D` (the ash curse bolt), three presets and the
  Lite demo.
<!-- /vfxpack:changelog -->

## License

<!-- vfxpack:license -->
MIT, like everything in this repository: see [LICENSE](../LICENSE). Use it in commercial or non-commercial projects, change it, ship it. `CREDITS.txt` lists where everything came from.
<!-- /vfxpack:license -->
