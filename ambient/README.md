# Free Fireflies VFX for Godot 4 (Lite)

![Free Fireflies VFX for Godot 4 (Lite)](media/cover_lite.gif)

*Part of [Free Godot 4 VFX](../README.md), MIT licensed.*

Fireflies in a box. Each one wanders its own path and blinks on its own clock - a short soft
light, a longer dark, never in step with the others. One node, three presets, one demo scene,
free.

This is the free sample of **Light Shafts & Ambient VFX for Godot 4**:
https://gennai.itch.io/light-shafts-ambient-vfx-godot-4?utm_source=github&utm_medium=readme&utm_campaign=ambient

(In code the pack goes by ATMOLUX: the classes start with `Atmolux` and the folder is
`addons/atmolux_fx`.)

<!-- vfxpack:tested -->
- Godot **4.4 or newer**. Tested on **4.4.1 and 4.7.2**: 20 headless cells (import, editor open,
  editor lite_demo, editor preset fireflies_forest_night, editor preset fireflies_meadow, editor
  preset fireflies_swamp, run lite_demo), 0 errors and 0 warnings (table of 2026-10-16)
- **Forward+, Mobile and Compatibility**, so it also works in Web exports
<!-- /vfxpack:tested -->
- No textures, no imported meshes, no compute shaders, no `GPUParticles`, no `FogVolume`, no
  `Decal`. The swarm is one mesh of camera-facing quads and the vertex shader computes each
  firefly's drift, wander and blink from its element index, so the CPU does no per-firefly work
  and a hundred fireflies cost one draw call
- No depth texture and no screen texture, which is why it looks the same on Compatibility and
  in a browser build as it does on Forward+
- No lights: the glow is additive geometry, so it never touches your lighting budget
- No autoloads, no project settings, no input actions, no audio

## What the Full version adds

<!-- vfxpack:full_adds -->
[Light Shafts & Ambient VFX for Godot 4](https://gennai.itch.io/light-shafts-ambient-vfx-godot-4?utm_source=github&utm_medium=readme&utm_campaign=ambient) is the full pack this comes from. On top of what is here it has 10 more 3D nodes and 5 2D
nodes, 64 presets (against 3 here) and 6 palettes, a 3D showcase, a 2D showcase, a playground
and a benchmark scene, plus an addon-only zip and a browser demo on the store page:

- `AtmoluxBubbles3D`: Bubbles rising through water.
- `AtmoluxDust3D`: Dust drifting in a box: the air of an attic, a cellar, a library.
- `AtmoluxGodRays3D`: God rays: a bundle of near-parallel rays coming through an opening, a gap
  in the canopy, a hole in a roof, a high window, and running down to the floor.
- `AtmoluxHaze3D`: Placed haze: the thin mist on a cellar floor, a standing bank of fog in a
  cave, the damp air of a whole room.
- `AtmoluxLeaves3D`: Falling leaves: maple, oval, needle or a mix of maple and oval (the
  default), each its own autumn colour, tumbling end over end and swaying down through the box
  on the wind.
- `AtmoluxPollen3D`: Pollen, spores, seeds or ash sinking slowly through a box, turning as they
  go, carried by the wind.
- `AtmoluxRoom3D`: A whole room's light in one node.
- `AtmoluxShaft3D`: A shaft of light: sunlight through an attic window, a gap in a canopy, a
  crack in a cave roof, a skylight, or a pillar of moonlight.
- `AtmoluxSparkles3D`: Sparkles: star-shaped glints taking turns in a box.
- `AtmoluxSteam3D`: Steam: puffs rising from a grate, a pipe, a kettle, a hot spring, growing
  and thinning as they climb and gone before they get far.
- `AtmoluxBubbles2D`: Bubbles rising through water, 2D.
- `AtmoluxDust2D`: Dust drifting in a box, 2D: the air of an attic, a cellar, a library.
- `AtmoluxFireflies2D`: Fireflies in a box, 2D.
- `AtmoluxLeaves2D`: Falling leaves, 2D: maple, oval, needle or a mix of maple and oval (the
  default), each its own autumn colour.
- `AtmoluxShaft2D`: A shaft of light for a 2D game: sunlight through a window of a platformer's
  attic, a gap in a canopy, a crack in a cave roof, a pillar of moonlight.

To upgrade, copy its `addons/atmolux_fx/` over this one (see Upgrading below).
<!-- /vfxpack:full_adds -->

## Install

<!-- vfxpack:install -->
1. Copy `project/addons/atmolux_fx` into your own project (keep the folder name).
2. There is no plugin to enable: every node is a `class_name`, so `AtmoluxFireflies3D` shows up in
   **Add Node** straight away.
3. Open `project/` in Godot and run `demo/lite_demo.tscn` to try it: N changes the preset
   between forest night, meadow and swamp, T changes the stage, R clears the fireflies and lets
   them come back, H is the help.

Godot 4.4 or newer. No autoloads, no project settings, no input actions. `catalog.json` and
`AGENTS.md` inside the folder describe the nodes and presets for a coding assistant.
<!-- /vfxpack:install -->

## Use it

```gdscript
Atmolux.play(self, "fireflies_meadow", Vector3(0, 1.5, 0))
```

Or place the node yourself:

```gdscript
var f := AtmoluxFireflies3D.new()
f.position = Vector3(0, 1.5, 0)
f.box = Vector3(8.0, 2.5, 8.0)   # the box they fill, metres
f.count = 120                    # about a fifth of them are lit at any moment
f.glow_size = 0.12
f.brightness = 1.2
add_child(f)
```

Properties: `count`, `blink_period` (seconds from one light to the next of one firefly, each
0.7 to 1.3 of it), `duty` (the lit share of that period), `glow_size`, `brightness`, `speed`,
`wander`, `box`, `edge_fade`, plus the ones every effect has - `amount`, `time_scale`,
`autoplay`, `fade_time`, `preview_in_editor`, `random_seed`, `palette`, `quality`,
`use_floor_y` / `floor_y` / `floor_soft`, `use_global_wind` / `wind`.

Methods: `play()`, `stop()`, `reset()`, `is_playing()`, `set_amount_smooth(v, seconds)`,
`rebuild()`. The `finished` signal fires when a `stop()` has fully faded.

Global settings, once at startup:

```gdscript
Atmolux.quality = Atmolux.Quality.MEDIUM   # LOW 0.35x MEDIUM 0.65x HIGH 1x elements
Atmolux.wind = Vector3(0.3, 0.0, 0.1)      # metres per second
Atmolux.sun_direction = -$Sun.global_basis.z
```

Three presets ship here: `fireflies_meadow`, `fireflies_forest_night` and `fireflies_swamp`.
`fireflies_forest_night` is the cold, sparse one; `fireflies_swamp` is the slow green one.

Colours live in an `AtmoluxPalette` resource. One of them (`forest`) is in this download; set
`palette` on the node to use it, or make your own and set the seven colours.

## Known limitations

<!-- vfxpack:limits -->
- No depth texture is read, so a layer fades softly only towards `floor_y`; a crate or a wall
  crossing it gets a plain edge. Stepped floors pick one height.
- The Compatibility renderer (and the browser) blends in 8-bit sRGB, so the pack remaps its
  layer strength there (0.85 x s^0.45). Set `Atmolux.gain_override` / `gain_pow_override` to
  change or disable it.
- An airborne effect fills the box you give it and never looks at the geometry inside it: a mote
  or a firefly drifts through a trunk or a wall that stands in the box. No collision is read,
  which is what keeps a swarm at one draw call.
<!-- /vfxpack:limits -->

## What Lite doesn't do

Lite is here so you can put real fireflies in your own scene tonight. It is one of sixteen
nodes, and it is deliberately not the main one; each of these is in the full pack.

1. **No light shafts.** The full pack's hero, `AtmoluxShaft3D`, is sunlight coming through an
   attic window, a gap in a canopy, a crack in a cave roof, a skylight or a pillar of
   moonlight: a beam with thickness from every angle, dust turning over inside it, a pool of
   light where it lands and a glare at the opening. One line:
   `Atmolux.play(self, "shaft_attic_window", Vector3(0, 3.2, 0))`.
2. **No god rays** (`AtmoluxGodRays3D`): a bundle of near-parallel rays through a gap in the
   canopy or a hole in a roof, with trunks and pillars taking some of them out.
3. **Nothing else in the air.** No drifting dust (`AtmoluxDust3D`, with the motes inside a
   beam lighting up and the ones outside it going dark), no pollen, spores, seeds or ash
   (`AtmoluxPollen3D`), no falling leaves that land and lie on the floor in a carpet
   (`AtmoluxLeaves3D`), no placed haze on a cellar floor or standing in a cave
   (`AtmoluxHaze3D`), no steam (`AtmoluxSteam3D`), no bubbles under water
   (`AtmoluxBubbles3D`), no sparkles (`AtmoluxSparkles3D`).
4. **No whole-room node.** `AtmoluxRoom3D` builds a room's light from one node - windows,
   a shaft per window, the room's dust and the floor haze, one palette and one sun angle - and
   `transition_to()` glides it from day to evening to moonlight.
5. **One palette of six, and no 2D.** The full pack has six palettes (warm sun, dusk, cold
   moon, forest, cave, underwater) and five `Node2D` effects (shaft, dust, fireflies, leaves,
   bubbles) in side view and top-down, with a pixel-art mode that snaps to a grid and steps
   the alpha.

64 presets in the full pack, 3 here.

## Upgrading

Copy the full pack's `addons/atmolux_fx` over this one and overwrite everything. Every property
Lite has exists in the full pack with the same default, at the same file path, with the same
`.uid`, so your scenes keep their settings and keep working, and a firefly swarm you have
already placed looks exactly the same afterwards.

The full pack is **Light Shafts & Ambient VFX for Godot 4**
(https://gennai.itch.io/light-shafts-ambient-vfx-godot-4?utm_source=github&utm_medium=readme&utm_campaign=ambient). There is a browser demo on the page:
you can try every effect before you buy.

## Rating

If this pack is useful to you, a rating on its itch page helps other Godot users find it:
https://gennai.itch.io/free-fireflies-vfx-godot-4?utm_source=github&utm_medium=readme&utm_campaign=ambient
If something breaks or you have a question, leave a comment on the same page and I will answer.

## Changelog

<!-- vfxpack:changelog -->
### 1.0

- First release: 11 3D nodes (shaft, god rays, dust, fireflies, pollen, leaves, haze,
  steam, bubbles, sparkles, room), 5 2D nodes (shaft, dust, fireflies, leaves, bubbles),
  64 presets (52 3D, 12 2D), 6 palettes and 5 demo scenes (12-slot showcase, 6-slot 2D
  showcase, the rooms walk-through, benchmark, Lite demo) plus a browser demo.
- Verified on Godot 4.4.1 and 4.7.2 with Forward+, Mobile and Compatibility, and as a
  Web export, with no errors and no warnings in any cell of the test table.
- The free Lite version is `AtmoluxFireflies3D` with its three presets and the Lite demo.
<!-- /vfxpack:changelog -->

## License

<!-- vfxpack:license -->
MIT, like everything in this repository: see [LICENSE](../LICENSE). Use it in commercial or non-commercial projects, change it, ship it. `CREDITS.txt` lists where everything came from.
<!-- /vfxpack:license -->
