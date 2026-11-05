shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// The demo's floor (demo only, not part of the addon). Lit, because the stage's sun
// through the window is half of the attic picture. One albedo with a quiet mottle and,
// for the attic, floorboards: seams darker than the board by a hair, well under the
// 0.05 PASS.md counts as a changed pixel.

#include "res://addons/atmolux_fx/shaders/atmolux_noise.gdshaderinc"

uniform vec4 ground_color : source_color = vec4(0.16, 0.12, 0.08, 1.0);
uniform float mottle = 0.08;
uniform float mottle_scale = 1.4;
// Floorboards: 0 = none, 1 = boards `board_width` metres wide running along z.
uniform float boards = 0.0;
uniform float board_width = 0.22;

varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float n = ax_fbm2(v_world.xz / max(mottle_scale, 0.01), 3);
	float k = 1.0 - mottle * 0.5 + mottle * n;
	if (boards > 0.5) {
		float bx = v_world.x / max(board_width, 0.01);
		float seam = 1.0 - smoothstep(0.0, 0.08, abs(fract(bx) - 0.5) * 2.0 - 0.84);
		float grain = ax_vnoise2(vec2(v_world.z * 3.0, floor(bx) * 7.1)) * 0.12;
		k *= (1.0 - 0.35 * seam) * (0.94 + grain);
	}
	ALBEDO = ground_color.rgb * k;
	ROUGHNESS = 0.92;
	SPECULAR = 0.1;
}
