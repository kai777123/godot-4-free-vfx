// Hero look round 4: the courtyard wall behind the hero prop. Rounds 7-10 used a flat
// mid-grey box and at 640 px it read as "a blank studio backdrop", which is also what
// flattened the jet (near-white water needs something darker AND busier behind it to read
// as water rather than as a light source). This paints courses of dark stone blocks on the
// existing box procedurally (no texture file, per the pack's code-only rule), in the wall's
// own XY plane so the courses stay horizontal whichever way the box faces.
shader_type spatial;
render_mode blend_mix, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec4 stone_color : source_color = vec4(0.15, 0.145, 0.14, 1.0);
uniform vec4 mortar_color : source_color = vec4(0.07, 0.068, 0.066, 1.0);
uniform float course_height = 0.42;
uniform float block_length = 0.95;
uniform float seam_width = 0.045;
uniform float roughness_base = 0.93;

varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float dsw_hash(vec2 p) {
	return fract(sin(dot(p, vec2(57.7, 113.3))) * 24634.6345);
}

void fragment() {
	// Courses run along X; every other course is offset half a block, like real masonry.
	vec2 p = vec2(v_world.x / block_length, v_world.y / course_height);
	float row = floor(p.y);
	float offs = fract(row * 0.5) > 0.25 ? 0.5 : 0.0;
	vec2 cell = vec2(p.x + offs + (dsw_hash(vec2(row, 3.0)) - 0.5) * 0.25, p.y);
	vec2 id = floor(cell);
	vec2 f = fract(cell) - 0.5;
	float seam = 1.0 - smoothstep(0.5 - seam_width, 0.5, max(abs(f.x) * 0.55, abs(f.y)));
	float tone = dsw_hash(id);
	// Blocks vary a lot in value: an even wall is as dead as a flat colour at 640 px.
	vec3 block = mix(stone_color.rgb * 0.62, stone_color.rgb * 1.5, tone);
	// A little grain so the big flat faces are not perfectly clean under the key light.
	float grain = dsw_hash(floor(v_world.xy * 34.0));
	block *= 0.92 + 0.16 * grain;
	ALBEDO = mix(mortar_color.rgb, block, seam);
	ROUGHNESS = roughness_base - tone * 0.12;
	SPECULAR = 0.35;
}
