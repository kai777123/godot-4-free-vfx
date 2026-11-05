@tool
@icon("res://addons/undalux_fx/icons/palette.svg")
class_name UndaluxPalette
extends Resource
## Colours shared by every wet surface, splash, bolt and puddle.
##
## Water is never pure white and never a flat saturated blue: `body` carries its own hue
## (teal, navy, murky green, brown, ink) and `foam` is the near-white edge and crown on top
## of it, so the effect reads on a blue background as well as a dry one
## (RESEARCH.md: a pure-blue "cover" GIF loses 99% of its readable pixels against a blue sky).

## Translucent body of the water. The darkest of the three main colours.
@export var body: Color = Color(0.22, 0.52, 0.62, 0.55)
## Foam, crowns and the fresnel rim of the wet shell. Near-white, but never fully white.
@export var foam: Color = Color(0.85, 0.95, 0.97)
## Tint of the fake sky reflection the "film" layer fakes on Compatibility, where the real
## environment reflection is weak or absent (see _dev/probe/NOTES.md section C).
@export var glint: Color = Color(0.75, 0.92, 0.97)
## Spray and mist (alpha = density).
@export var mist: Color = Color(0.82, 0.9, 0.94, 0.4)
## Colour of the OmniLight3D / PointLight2D that follows the effect.
@export var light: Color = Color(0.55, 0.8, 0.9)
## Multiplier for the brightness of foam highlights and glint.
@export_range(0.0, 8.0, 0.01) var emission: float = 0.3


## Sets the colours the bolt and splash shaders read (body, foam, emission). The full pack's
## wet shell and jets also read glint and mist.
func apply_to(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("col_body", body)
	mat.set_shader_parameter("col_foam", foam)
	mat.set_shader_parameter("emission", emission)
