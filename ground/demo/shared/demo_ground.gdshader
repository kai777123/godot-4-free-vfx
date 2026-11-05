shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// The demo's floor. Demo only - it is not part of the addon, and a buyer's own ground
// shader has nothing to do with it.
//
// Lit, because the whole look of this pack depends on the sun and on the shadows the rock
// shards drop onto the floor. One flat albedo with a very quiet mottle: the mottle is kept
// under about 0.02 in screen brightness, well below the 0.06 difference PASS.md counts as
// a changed pixel, so the floor never shows up as part of the effect when the shots are
// measured.

#include "res://addons/terralux_fx/shaders/terralux_noise.gdshaderinc"

// Albedo of the floor. demo_stage.gd picks it per ground theme **and per renderer**: the
// Compatibility renderer puts the same albedo on screen up to 45 % brighter than Forward+
// does (_dev/probe/NOTES.md C1), and the three themes are defined by what reaches the
// screen, not by the number in the material.
uniform vec4 ground_color : source_color = vec4(0.18, 0.13, 0.09, 1.0);
// Strength of the mottle, as a fraction of the albedo.
uniform float mottle = 0.07;
// Metres per mottle cell.
uniform float mottle_scale = 1.6;

varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float n = tx_fbm2(v_world.xz / max(mottle_scale, 0.01), 3);
	ALBEDO = ground_color.rgb * (1.0 - mottle * 0.5 + mottle * n);
	ROUGHNESS = 0.95;
	SPECULAR = 0.08;
}
