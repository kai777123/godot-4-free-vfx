@tool
class_name VulnaluxPalette
extends Resource
## The colours of one blood (or of one bloodless hit). Three stages for what stays on a body or
## a floor - fresh, clotted, dried - and three bands for what glows at the moment of the hit -
## a near-white core, a coloured edge, a deep halo - plus the colour of the flash light.
## The free pack has one, spark (Vulnalux.default_palette()), made in code; the export defaults
## below are the full pack's fresh blood.

## Fresh, wet blood (or, bloodless, the scuffed surface colour).
@export var fresh: Color = Color(0.40, 0.035, 0.028)
## Clotted, a few seconds old: darker and less red.
@export var dark: Color = Color(0.16, 0.012, 0.01)
## Dried crust: brown, matte.
@export var dry: Color = Color(0.11, 0.03, 0.02)
## Hottest centre of the flash at the hit (HDR, times `emission`).
@export var core: Color = Color(1.0, 0.86, 0.74)
## Coloured band round the core.
@export var edge: Color = Color(1.0, 0.3, 0.1)
## Outer halo / glow colour.
@export var halo: Color = Color(0.5, 0.03, 0.02)
## Colour of the flash light (OmniLight3D).
@export var light: Color = Color(1.0, 0.5, 0.38)
## Emission multiplier for core / edge / halo.
@export_range(0.0, 8.0, 0.01, "or_greater") var emission: float = 2.4
## false for the bloodless palettes (spark, dust, ink, oil): marks glow and scorch, no drips.
@export var blood: bool = true


func set_colors(c_fresh: Color, c_dark: Color, c_dry: Color, c_core: Color, c_edge: Color, c_halo: Color, c_light: Color) -> void:
	fresh = c_fresh
	dark = c_dark
	dry = c_dry
	core = c_core
	edge = c_edge
	halo = c_halo
	light = c_light


## Pushes the colours to a material that declares the vulnalux uniform names (col_fresh ...).
## `gain` is Vulnalux.renderer_gain().
func apply_to(mat: ShaderMaterial, gain: float = 1.0) -> void:
	if mat == null:
		return
	mat.set_shader_parameter("col_fresh", fresh)
	mat.set_shader_parameter("col_dark", dark)
	mat.set_shader_parameter("col_dry", dry)
	mat.set_shader_parameter("col_core", core)
	mat.set_shader_parameter("col_edge", edge)
	mat.set_shader_parameter("col_halo", halo)
	mat.set_shader_parameter("glow_gain", emission * gain)
