# TERRALUX - notes for coding assistants

Free Ground Crack VFX for Godot 4 (the free Lite edition), version 1.0, by gennai. `catalog.json` next to this
file carries the same facts as data (every exported property with type and default, every public method
signature, every preset's values).

- Addon folder: `res://addons/terralux_fx/`. Nothing outside it is needed at runtime. There is no plugin to
  enable, no autoload, no project setting and no input action: every node is a `class_name`.
- Godot 4.4 or newer; tested on 4.4.1 and 4.7.2, on Forward+, Mobile and Compatibility. Web exports work.
- Every class name starts with `Terralux`. Effects are nodes; their geometry lives in internal child
  nodes that are never saved into the scene, so do not reach into an effect's children.
- No textures, no imported meshes, no `GPUParticles`, no `Decal`, no compute shaders: every
  element is a static mesh moved by its vertex shader.
- Presets: 3 scenes under `presets/3d/` whose root is `TerraluxFissure3D` with the listed values changed.
  Instantiate one, or `Terralux.spawn(parent, "<name>", position)`.
- This is the free Lite edition; the full pack (https://gennai.itch.io/ground-rock-vfx-godot-4) has the other nodes and presets.
- Lite fixes the side cracks, the time the scar stays and the ember glow, caps rock lips and grit at 8, keeps
  two rips alive at once and ships three grounds (dirt, grass, stone).

## Calls from the README

```gdscript
Terralux.rip(self, from_position, to_position, &"stone")
Terralux.play(self, "fissure_rip", global_position)
fissure.rip(from, to, speed = 0.0)
fissure.rip_along(direction, length = 0.0, speed = 0.0)
fissure.clear()
```

## Nodes

| Class | Extends | File | What it is |
|---|---|---|---|
| `Terralux` | `RefCounted` | `core/terralux.gd` | Global settings and one-line helpers for TERRALUX. |
| `TerraluxEffect3D` | `Node3D` | `core/terralux_effect_3d.gd` | Base class for the TERRALUX 3D effects. |
| `TerraluxFissure3D` | `TerraluxEffect3D` | `nodes_3d/terralux_fissure_3d.gd` | A fissure: the ground tears open along a line and the rip runs from one point to another, lifting its lips as it goes. |

`TerraluxFissure3D`: methods `rip()`, `rip_along()`, `clear()`, `get_rip_count()`, `get_last_slot()`, `get_live_count()`; signal `ripped`.
Everything else it inherits from `TerraluxEffect3D` (`play()`, `stop()`, `trigger()`, `reset()`, `surface`, `quality`, ...).
