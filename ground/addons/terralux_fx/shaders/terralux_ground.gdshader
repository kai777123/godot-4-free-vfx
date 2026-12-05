shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// TERRALUX ground (SPEC_look_1128 section 1): a floor for the demo, and for a buyer who
// wants one - put it on any flat mesh (a PlaneMesh is enough; the vertices are never moved,
// the unevenness is all in the normal and the colour).
//
//   var m := ShaderMaterial.new()
//   m.shader = preload("res://addons/terralux_fx/shaders/terralux_ground.gdshader")
//   m.set_shader_parameter("ground_color", Color(0.30, 0.22, 0.15))
//   m.set_shader_parameter("surface", 0)     # 0 dirt, 1 grass, 2 sand ... (TerraluxSurfaces.IDS)
//   $Floor.material_override = m
//
// Five steps of relief, 1.6 m down to 6 mm, each fading out once a pixel covers a quarter of
// it, so a far field is calm and a near one shows its grains. No texture: computed only.

#include "res://addons/terralux_fx/shaders/terralux_look.gdshaderinc"

// The floor's own colour, lit (the palette's `ground`).
uniform vec4 ground_color : source_color = vec4(0.30, 0.22, 0.15, 1.0);
// The grass in the valleys of a grass floor (surface 1).
uniform vec4 grass_color : source_color = vec4(0.20, 0.26, 0.10, 1.0);
// The row of the ground table: 0 dirt, 1 grass, 2 sand, 3 gravel, 4 stone, 5 mud, 6 snow,
// 7 wood_floor, 8 ash.
uniform int surface = 0;
// Multiplies the height of every step of the relief.
uniform float relief = 1.0;
// Shifts the pattern, so two floors side by side are not the same floor.
uniform float pattern_seed = 0.0;
// The floor's own light bounced back into its hollows (warm, because the floor is warm).
// 0 leaves the shade to the sky alone, which on soil is navy.
uniform float bounce = 0.11;

varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 xz = v_world.xz;
	// metres one pixel covers on the floor (the longer axis of the footprint)
	float px = max(length(dFdx(v_world)), length(dFdy(v_world)));
	int q = tx_q();
	int steps = q == 0 ? 3 : (q == 1 ? 4 : 5);
	int grp = tx_soil_group(surface, 1.0);
	TxSoil s = tx_soil(surface, grp, xz, px, relief, pattern_seed, steps);
	vec3 col = ground_color.rgb * s.shade;
	col = mix(col, grass_color.rgb, s.green);
	if (surface == 4) {
		vec2 f = tx_flags(xz, px, pattern_seed);
		col *= f.y;
		col *= 1.0 - 0.45 * f.x;
	}
	vec3 nw = normalize(vec3(-s.grad.x, 1.0, -s.grad.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	ALBEDO = col;
	// the slopes the fine steps no longer draw make the surface rougher, not flatter
	ROUGHNESS = clamp(s.rough + s.sig2 * 4.0, 0.0, 1.0);
	SPECULAR = 0.3;
	// The light the floor throws back at itself. A renderer's ambient is the sky alone, so
	// the shaded side of every dimple was lit by blue and nothing else and soil came out
	// navy (look1128 1d). A flat ground under a low sun bounces this much of its own warm
	// colour into its own hollows, and it is warm because the floor is.
	EMISSION = col * bounce;
}
