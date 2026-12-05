@tool
@icon("res://addons/terralux_fx/icons/palette.svg")
class_name TerraluxPalette
extends Resource
## Colours shared by cracks, rock shards, dust, grit and ground marks.
##
## The rule this resource enforces: **the inside of a crack is darker than the floor, and
## never a colour of its own.** A ground effect has no light source in it - nothing here
## burns or glows - so the only thing that says "the floor has opened" is that the groove
## is darker than what is around it. A palette whose `shadow` is as bright as its `ground`
## draws a pattern painted on the floor instead of a hole in it, so apply_to() pulls
## `shadow` down to at least SHADOW_DROP below `ground` in value before the shaders see it.
##
## Set the mood with `ground`, `dust` and `debris`. PASS.md S2 needs the groove at least
## 0.05 darker than the floor and the lip at least 0.03 brighter; SHADOW_DROP of 0.12 and
## LIP_RISE of 0.08 leave room for the ground itself to be dark.

## How much darker in value `shadow` is forced to be than `ground`.
const SHADOW_DROP: float = 0.12
## How much brighter in value `lip` is forced to be than `ground`.
const LIP_RISE: float = 0.08

## The floor this palette belongs to. Crack walls, clods and chips are tinted with it.
@export var ground: Color = Color(0.34, 0.25, 0.17)
## Inside of a crack and the underside of a lifted shard. Kept dark; see the class note.
@export var shadow: Color = Color(0.08, 0.06, 0.04)
## The 1-pixel lit edge along the top of a crack and the sunlit face of a shard. Without
## it a crack is a smudge instead of an edge.
@export var lip: Color = Color(0.58, 0.48, 0.35)
## Airborne powder (alpha = density).
@export var dust: Color = Color(0.58, 0.49, 0.36, 0.52)
## Rock shards, clods, grit and splinters.
@export var debris: Color = Color(0.40, 0.32, 0.23)
## Colour of a footprint, a wheel track or a scorch left on the floor (alpha = strength).
@export var mark: Color = Color(0.14, 0.10, 0.07, 0.75)
## Colour of the optional light an effect can flash with. Off by default on ground effects
## - soil does not glow - and used only by the handful of presets that want a warm bounce.
@export var light: Color = Color(0.86, 0.74, 0.55)
## Multiplier for anything that emits. Ground effects sit near 0; the ember presets go up.
@export_range(0.0, 8.0, 0.01) var emission: float = 0.0


## `shadow` pulled down to at least SHADOW_DROP below `ground` in value, which is what the
## shaders get.
func shadow_dark() -> Color:
	var c: Color = shadow
	var want: float = maxf(ground.v - SHADOW_DROP, 0.0)
	if c.v <= want:
		return c
	return Color.from_hsv(c.h, c.s, want, c.a)


## `lip` pushed up to at least LIP_RISE above `ground` in value.
func lip_bright() -> Color:
	var c: Color = lip
	var want: float = minf(ground.v + LIP_RISE, 1.0)
	if c.v >= want:
		return c
	return Color.from_hsv(c.h, c.s, want, c.a)


func apply_to(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("tx_col_ground", ground)
	mat.set_shader_parameter("tx_col_shadow", shadow_dark())
	mat.set_shader_parameter("tx_col_lip", lip_bright())
	mat.set_shader_parameter("tx_col_dust", dust)
	mat.set_shader_parameter("tx_col_debris", debris)
	mat.set_shader_parameter("tx_col_mark", mark)
	mat.set_shader_parameter("tx_col_light", light)
	mat.set_shader_parameter("tx_emission", emission)
