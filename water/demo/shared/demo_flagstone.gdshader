// Hero look-redesign round 2 (PASS.md task "stage: a small courtyard that reads at 640 px"):
// a flat sand-colour plane read as "bare" and "cheap" at 640px (round-1 user feedback). This
// paints a cobble/flagstone pattern on the existing ground plane procedurally (no texture
// file, per the pack's code-only rule): irregular rectangular slabs with a darker mortar seam
// and a little per-slab colour/roughness variance, lit normally (not unshaded) so it still
// reads as a real floor under the courtyard's directional light.
shader_type spatial;
render_mode blend_mix, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec4 stone_color : source_color = vec4(0.58, 0.52, 0.44, 1.0);
uniform vec4 mortar_color : source_color = vec4(0.32, 0.28, 0.24, 1.0);
uniform float tile_size = 0.9;
uniform float seam_width = 0.05;
uniform float roughness_base = 0.88;

varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float ud_hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

void fragment() {
	// Slabs jitter in size/offset per row so the grid doesn't read as a perfect checkerboard
	// (a ruler-straight grid is as "cheap" as the flat colour it replaces).
	vec2 p = v_world.xz / tile_size;
	vec2 row = floor(p);
	float jitter_x = (ud_hash(row + vec2(0.0, 7.0)) - 0.5) * 0.3;
	vec2 cell = vec2(p.x + jitter_x, p.y);
	vec2 id = floor(cell);
	vec2 f = fract(cell) - 0.5;
	float seam = 1.0 - smoothstep(0.5 - seam_width, 0.5, max(abs(f.x), abs(f.y)));
	float tone = ud_hash(id);
	vec3 slab = mix(stone_color.rgb * 0.82, stone_color.rgb * 1.12, tone);
	vec3 col = mix(mortar_color.rgb, slab, seam);
	ALBEDO = col;
	ROUGHNESS = roughness_base - tone * 0.1;
	METALLIC = 0.0;
}
