shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Demo only: the code-built rocks of the shared stage (TerraluxDemoRocks). Lit, opaque,
// casting shadows, and coloured by face the way terralux_shards.gdshader colours the
// rock the pack throws up: a dusty top that keeps the floor's colour, sides that are dark
// rock and brighten only where the sun reaches them, and a dark underside. The props and
// the product are then made of the same stone.

#include "res://addons/terralux_fx/shaders/terralux_noise.gdshaderinc"

uniform vec3 side_color : source_color = vec3(0.30, 0.25, 0.19);
uniform vec3 top_color : source_color = vec3(0.42, 0.38, 0.32);
uniform vec3 under_color : source_color = vec3(0.10, 0.09, 0.07);
uniform vec3 lip_color : source_color = vec3(0.5, 0.46, 0.4);
// The key light, the direction it comes **from** (TerraluxDemoStage.key_direction()).
uniform vec3 sun_dir = vec3(0.58, 0.62, -0.21);
uniform float grit_scale = 7.0;
uniform float seed_offset = 0.0;

varying float v_up;
varying float v_sun;
varying vec3 v_local;
varying float v_face;

void vertex() {
	// Rocks are only ever turned about Y, so the model-space normal's y is the world one.
	v_up = NORMAL.y;
	vec3 wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_sun = clamp(dot(wn, normalize(sun_dir)), 0.0, 1.0);
	v_local = VERTEX;
	v_face = UV2.y;
}

void fragment() {
	float grit = tx_fbm3(v_local * grit_scale + vec3(seed_offset), 3);
	// A hard line between the lit and the shaded side, as on the shards: faces meeting at
	// an edge, not a lump with a gradient over it.
	float facet = smoothstep(0.10, 0.60, v_sun);
	vec3 side = mix(side_color * 0.55, mix(side_color, lip_color, 0.5) * 1.25, facet);
	float is_top = smoothstep(0.30, 0.75, v_up) * (1.0 - smoothstep(0.25, 0.75, v_face));
	float is_under = 1.0 - smoothstep(-0.7, -0.25, v_up);
	vec3 col = mix(side, top_color * (0.75 + 0.45 * v_sun), is_top);
	col = mix(col, under_color, is_under);
	col *= 0.86 + 0.32 * grit;
	ALBEDO = col;
	ROUGHNESS = 0.93;
	SPECULAR = 0.1;
}
