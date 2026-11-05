@tool
@icon("res://addons/cinelux_fx/icons/palette.svg")
class_name CineluxPalette
extends Resource
## Color palette for CINELUX death, dissolve and petrify effects.
##
## Defines body, glowing edge, inner glow/veins, smoke/dust, light and emission strength.

## Base body color (charred ash, petrified stone, acidic sludge, sand).
@export var body: Color = Color(0.08, 0.07, 0.07, 0.95)
## High-contrast erosion/dissolve border (incandescent embers, mineral rim, boiling acid foam, glistening sand).
@export var edge: Color = Color(1.0, 0.86, 0.45, 1.0)
## Inner glow, cracks, petrified veins, or toxic light.
@export var glow: Color = Color(1.0, 0.36, 0.06, 1.0)
## Smoke, ash dust, or acid vapors.
@export var smoke: Color = Color(0.18, 0.16, 0.15, 0.65)
## Light source color emitted by the dissolution.
@export var light: Color = Color(1.0, 0.48, 0.14, 1.0)
## Multiplier for glowing elements and rim emission.
@export_range(0.0, 8.0, 0.01) var emission: float = 2.4


func apply_to(mat: ShaderMaterial) -> void:
	if mat == null:
		return
	mat.set_shader_parameter("col_body", body)
	mat.set_shader_parameter("col_edge", edge)
	mat.set_shader_parameter("col_glow", glow)
	mat.set_shader_parameter("col_smoke", smoke)
	mat.set_shader_parameter("emission", emission)
