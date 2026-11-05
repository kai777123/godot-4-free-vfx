# Free Bullet Impact VFX for Godot 4

![Free Bullet Impact VFX for Godot 4](media/cover_lite_descriptive.gif)

*Part of [Free Godot 4 VFX](../README.md), MIT licensed.*

**Material-specific bullet impacts for concrete, metal and wood. Free.**

This is the free Lite version of
[Gun & Shooting VFX for Godot 4](https://gennai.itch.io/gun-shooting-vfx-godot-4?utm_source=github&utm_medium=readme&utm_campaign=gun).
It ships **the hit side only**: you already have a gun, so this is the part that makes the
hit look like it landed on something real.

- **Concrete** - grey chips and a cone of powder that hangs in the air.
- **Metal** - many white-hot curving sparks, metal flakes, a thin grey puff.
- **Wood** - long splinters that spin end over end, and a tan puff.

Same visual quality as the paid pack for those three. Godot **4.4 minimum**, verified on
**4.4.1 and 4.7.2**, each on **Forward+, Mobile and Compatibility**, zero errors and zero
warnings. Web export works. No textures, no imported meshes, no `GPUParticles*`, no audio.

## Install

1. Copy `addons/muzzlux_fx/` into your project.
2. That is all - no plugin to enable, no autoload, no project setting.

## Use

```gdscript
# one impact node per surface, reused for every hit
var concrete: MuzzluxImpact3D = $Impacts/Concrete
concrete.burst(hit.position, hit.normal, &"concrete")

# or fire and forget
Muzzlux.impact_parent = self                           # once, at startup
Muzzlux.impact(hit.position, hit.normal, &"metal")     # per hit
```

The three ids are `&"concrete"`, `&"metal"` and `&"wood"`. **Pass the id yourself** - Lite
has no surface table, so nothing works it out from the collider for you. An id Lite does not
know draws the concrete hit, so a typo shows something rather than nothing.

Useful exports: `size` (the whole hit, in metres), `strength_scale`, `debris_count`,
`spark_count`, `dust_count`, `dust_scale`, `bloom`, `bloom_time`, `light_energy`,
`light_range`, `quality`. `Muzzlux.quality` (LOW / MEDIUM / HIGH) scales every count at once
to 35% / 65% / 100%.

The demo scene (`demo/lite_demo.tscn`) has three panels. Click one and it gets hit where you
clicked; **R** clears and starts the slow loop again.

## What Lite does not do

Each of these is the reason the full pack exists. They are not switched off in here, they are
not in the download at all.

1. **No muzzle flash and no tracer.** Lite is the hit side only. The full pack has five flash
   shapes (star, spear, fan, bloom, suppressor gas) and six tracer modes (burning tracer,
   hitscan line, shotgun pellets, slug, ricochet, railgun vapor) - and a `MuzzluxGun3D` that
   fires the whole chain from one `fire()`.
2. **Shots leave nothing behind.** No bullet holes, no shell casings, no gun smoke. The full
   pack has a bullet-hole manager with a cap, a lifetime and a fade that works **without
   Godot's `Decal` node**, so holes also show up on the Compatibility renderer and on the
   web; shell casings with analytic bounces and a glint; and barrel smoke, breech gas and
   cordite haze that build while you hold the trigger.
3. **Three surfaces of nine, and no automatic surface detection.** The full pack adds `dirt`,
   `sand`, `water`, `glass`, `metal_plate` (a ricochet fan along a steel plate) and `flesh`,
   plus `energy`, and it works the surface out from the collider on its own - a meta key, a
   `PhysicsMaterial` name or a hint in the node name. It also lets you add your own materials
   without touching any code.
4. **One set of colours.** The full pack has six palettes (service, night, sci-fi blue,
   sci-fi green, retro banded, mono).
5. **`max_concurrent` is capped at 4 here**, so sustained fire drops hits. The full pack
   ships 16 and allows up to 32, which is what a weapon on full auto needs.
6. **No energy weapons, no flashbang, no smoke grenade, no blood option, no 2D.** The full
   pack has a laser beam, a plasma bolt, a railgun, a coolant vent, a flashbang with an
   accessibility switch for the screen flash, a smoke grenade, an optional dark-red layer
   (off by default, gated twice) and five 2D nodes with a pixel-art mode.
7. **No hooks into other packs.** The full pack's gun can ignite a burning object or shatter
   a frozen one through duck-typed `ignite()` / `shatter()` calls.

58 presets in the full pack, 1 node and 3 presets here.

## Upgrading

**It is a folder copy.** Drop the full pack's `addons/muzzlux_fx` over this one. Same paths,
same file ids, and every export in here exists there with the same default, so nothing in a
scene you already built resets and your `burst()` and `Muzzlux.impact()` calls keep working.
`max_concurrent` stops being capped at 4, and everything in the list above appears.

## Notes

- **No audio**, not one sound file. Trigger your own from your hit code; `get_last_surface()`
  tells you which material was hit.
- Every node duplicates its material at `_ready`, so four copies of one preset in a scene
  animate independently.
- Root scale scales everything.
- `@tool` with an editor preview: drop a preset in and it plays in the viewport.

Licence: MIT, see [LICENSE](../LICENSE). Use it in anything you make, commercial or not, no
credit required.

Full version: https://gennai.itch.io/gun-shooting-vfx-godot-4?utm_source=github&utm_medium=readme&utm_campaign=gun
