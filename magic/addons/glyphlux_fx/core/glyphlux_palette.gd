@tool
@icon("res://addons/glyphlux_fx/icons/palette.svg")
class_name GlyphluxPalette
extends Resource
## Colours shared by every GLYPHLUX rune, bolt, circle and aura of one school.
##
## A rune is drawn in three bands over the same mask (core, edge, halo) instead of relying
## on WorldEnvironment glow, so `tint` and `mote` round the look out: `tint` is the faint
## stain the rune leaves on the skin around the line (DARK darkens it, HOLY brightens it),
## `mote` colours the motes that rise or fall off the rune, and `light` is the OmniLight3D
## an effect that wants one attaches alongside it.

## Near-white centre of every line. Never pure white, so it still reads as this school's hue.
@export var core_col: Color = Color(1.0, 1.0, 1.0, 1.0)
## The school's own hue: the coloured edge around the core.
@export var edge_col: Color = Color(0.3, 0.6, 1.0, 1.0)
## Soft outer glow past the edge. Alpha is how dense the halo reads.
@export var halo_col: Color = Color(0.3, 0.6, 1.0, 0.4)
## Faint stain the rune leaves on the skin around the line. Alpha is how strong the stain is.
@export var tint_col: Color = Color(0.0, 0.0, 0.0, 0.2)
## Colour of the motes (rising sparks, falling ash) the rune sheds.
@export var mote_col: Color = Color(1.0, 1.0, 1.0, 1.0)
## Colour of the OmniLight3D / PointLight2D an effect attaches alongside it.
@export var light_col: Color = Color(0.3, 0.6, 1.0, 1.0)
## Multiplier for the brightness of everything this palette colours.
@export_range(0.0, 8.0, 0.01) var emission: float = 1.2


func apply_to(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("col_core", core_col)
	mat.set_shader_parameter("col_edge", edge_col)
	mat.set_shader_parameter("col_halo", halo_col)
	mat.set_shader_parameter("col_tint", tint_col)
	mat.set_shader_parameter("col_mote", mote_col)
	mat.set_shader_parameter("emission", emission)
