shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, shadows_disabled;

#include "res://addons/cinelux_fx/shaders/cinelux_noise.gdshaderinc"

uniform int seed = 1;
uniform float level = 1.0;
uniform float burst_age = -1.0;
uniform float lifetime = 1.0;
uniform float burst_speed = 3.5;
uniform float gravity = 4.0;
uniform float ember_size = 0.04;
uniform float spawn_radius = 0.35;
uniform vec3 em_origin = vec3(0.0);
uniform vec3 em_x = vec3(1.0, 0.0, 0.0);
uniform vec3 em_y = vec3(0.0, 1.0, 0.0);
uniform vec3 em_z = vec3(0.0, 0.0, 1.0);
uniform vec4 col_glow = vec4(1.0, 0.45, 0.1, 1.0);
uniform vec4 col_edge = vec4(1.0, 0.88, 0.5, 1.0);
uniform vec4 col_body = vec4(0.18, 0.1, 0.06, 0.9);
uniform float emission = 3.0;

varying vec2 v_uv;
varying float v_age_u;

void vertex() {
	v_uv = UV;
	float element_idx = VERTEX.x;
	float age = burst_age;
	float u = (burst_age >= 0.0) ? clamp(burst_age / max(lifetime, 0.001), 0.0, 1.0) : 0.0;
	v_age_u = u;

	if (burst_age < 0.0 || age > lifetime || level < 0.001) {
		VERTEX = vec3(0.0);
	} else {
		vec3 salt = cn_hash33(vec3(element_idx, float(seed % 43), element_idx * 0.19));
		vec3 start_p = (salt - vec3(0.5)) * 2.0 * spawn_radius;
		vec3 dir = cn_unit_from_index(element_idx, float(seed % 71));
		float spd = burst_speed * mix(0.6, 1.4, salt.x);

		vec3 local_p = start_p + dir * (spd * age) + vec3(0.0, -0.5 * gravity * age * age, 0.0);
		vec3 world_p = em_origin + em_x * local_p.x + em_y * local_p.y + em_z * local_p.z;

		vec3 v_dir = dir * spd + vec3(0.0, -gravity * age, 0.0);
		vec3 cam_right = normalize(vec3(VIEW_MATRIX[0][0], VIEW_MATRIX[1][0], VIEW_MATRIX[2][0]));
		vec3 cam_up = normalize(vec3(VIEW_MATRIX[0][1], VIEW_MATRIX[1][1], VIEW_MATRIX[2][1]));
		vec3 v_world_raw = em_x * v_dir.x + em_y * v_dir.y + em_z * v_dir.z;
		vec3 v_world = length(v_world_raw) > 0.01 ? normalize(v_world_raw) : cam_up;
		vec3 cam_to_p = normalize(world_p - CAMERA_POSITION_WORLD);
		vec3 v_side_raw = cross(v_world, cam_to_p);
		vec3 v_side = length(v_side_raw) > 0.01 ? normalize(v_side_raw) : cam_right;

		vec2 c = (UV - vec2(0.5));
		float len_s = ember_size * 2.5 * (1.0 - u * 0.4);
		float wid_s = ember_size * (1.0 - u * 0.5);
		VERTEX = world_p + v_world * (c.y * len_s) + v_side * (c.x * wid_s);
	}
}

void fragment() {
	if (v_age_u <= 0.0 || v_age_u >= 1.0 || level < 0.001) {
		discard;
	}
	vec2 c = (v_uv - vec2(0.5)) * 2.0;
	float r = length(c);
	if (r > 1.0) {
		discard;
	}

	float core = 1.0 - smoothstep(0.0, 0.75, r);
	float fade = (1.0 - v_age_u) * level;

	vec3 col = mix(col_body.rgb, col_edge.rgb, core);
	col = mix(col, col_glow.rgb, pow(core, 1.8));
	col = mix(col, vec3(1.0, 0.98, 0.9), pow(core, 3.5));

	ALBEDO = col;
	ALPHA = fade * core * col_body.a;
	EMISSION = col_glow.rgb * (emission * 2.5) * core * (1.0 - v_age_u);
}
