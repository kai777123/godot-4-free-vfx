shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, shadows_disabled;

#include "res://addons/cinelux_fx/shaders/cinelux_noise.gdshaderinc"

uniform int seed = 1;
uniform float level = 1.0;
uniform float progress = 0.0;
uniform float helix_radius = 0.35;
uniform float helix_speed = 3.0;
uniform float ribbon_length = 2.0;
uniform float width_taper = 0.08;
uniform float y_offset = 0.0;
uniform vec3 ribbon_axis = vec3(0.0, 1.0, 0.0);
uniform vec3 em_origin = vec3(0.0);
uniform vec3 em_x = vec3(1.0, 0.0, 0.0);
uniform vec3 em_y = vec3(0.0, 1.0, 0.0);
uniform vec3 em_z = vec3(0.0, 0.0, 1.0);
uniform vec4 col_glow = vec4(0.4, 0.8, 1.0, 1.0);
uniform vec4 col_edge = vec4(0.8, 0.95, 1.0, 1.0);
uniform vec4 col_body = vec4(0.1, 0.2, 0.4, 0.8);
uniform vec4 col_smoke = vec4(0.3, 0.3, 0.32, 0.8);
uniform float emission = 2.8;
// 1 = soft grey smoke (col_smoke, no emission, wide and slow), 0 = the glowing ribbon.
uniform int smoke_mode = 0;
// How much the ribbon's core goes white-hot (the death bolt's tail).
uniform float core_white = 0.0;

varying vec2 v_uv;
varying float v_strip_idx;

void vertex() {
	v_uv = UV;
	float strip_idx = VERTEX.x;
	v_strip_idx = strip_idx;

	if (level < 0.001) {
		VERTEX = vec3(0.0);
	} else {
		float u = UV.y; // 0 (base) to 1 (tip)
		float side = (UV.x - 0.5) * 2.0;

		float w = width_taper * (1.0 - u * 0.7) * (0.8 + 0.3 * sin(u * 10.0 + TIME * 2.0 + strip_idx));
		if (smoke_mode == 1) {
			// Smoke widens as it climbs and thins out: a loose veil, not a blade.
			w = width_taper * (0.5 + 1.6 * u) * (0.85 + 0.15 * sin(u * 6.0 + TIME * 0.9 + strip_idx));
		}

		float phase = float(seed % 37) + strip_idx * 2.39996;
		float ang = u * 4.2 + TIME * helix_speed + phase;
		float rad = helix_radius * (0.5 + 0.5 * sin(strip_idx * 1.5)) * (0.3 + 0.7 * u) * (1.0 - u * 0.25);
		if (smoke_mode == 1) {
			// A lazy drift: the wisps lean a little with the time, no tight spiral.
			ang = u * 1.6 + TIME * helix_speed + phase;
			rad = helix_radius * (0.6 + 0.4 * sin(strip_idx * 1.5)) * (0.2 + 0.8 * u);
		}

		vec3 axis_norm = length(ribbon_axis) > 0.001 ? normalize(ribbon_axis) : vec3(0.0, 1.0, 0.0);
		mat3 basis_axis = cn_basis_from_normal(axis_norm);

		vec3 helix_offset = basis_axis[0] * (cos(ang) * rad) + basis_axis[2] * (sin(ang) * rad);
		vec3 center = axis_norm * (u * ribbon_length) + helix_offset + vec3(0.0, y_offset, 0.0);

		vec3 side_raw = cross(axis_norm, helix_offset);
		vec3 side_dir = length(side_raw) > 0.001 ? normalize(side_raw) : basis_axis[0];

		vec3 local_p = center + side_dir * (side * w);
		VERTEX = em_origin + em_x * local_p.x + em_y * local_p.y + em_z * local_p.z;
	}
}

void fragment() {
	if (level < 0.001) {
		discard;
	}
	float u = v_uv.y;
	float side = abs(v_uv.x - 0.5) * 2.0;

	float noise_edge = cn_vnoise2(vec2(v_uv.y * 14.0, TIME * 2.5 + v_strip_idx)) * 0.28;
	if (side > (0.88 + noise_edge)) {
		discard;
	}

	float edge_mask = smoothstep(0.4, 0.88 + noise_edge, side);
	float core_glow = 1.0 - side;
	float tip_fade = 1.0 - smoothstep(0.75, 1.0, u);
	float root_fade = smoothstep(0.0, 0.12, u);
	float alpha_all = tip_fade * root_fade * level;
	// A one-shot owner (the soul release) passes its progress: the ribbon thins out at the end.
	alpha_all *= 1.0 - smoothstep(0.7, 1.0, progress);

	if (smoke_mode == 1) {
		// Dark grey smoke: a soft veil across the strip, fading up its length. No emission.
		float veil = 1.0 - smoothstep(0.2, 0.95, side);
		float wisps = 0.55 + 0.45 * cn_vnoise2(vec2(u * 6.0 - TIME * 0.5, v_strip_idx * 3.1 + side * 2.0));
		float climb = 1.0 - smoothstep(0.3, 1.0, u);
		ALBEDO = col_smoke.rgb * 0.5;
		ALPHA = veil * wisps * climb * root_fade * level * col_smoke.a * 0.42;
		EMISSION = vec3(0.0);
	} else {
		float root_ember = 1.0 - smoothstep(0.08, 0.28, u);
		vec3 c = mix(col_body.rgb, col_edge.rgb, edge_mask * 0.7);
		c = mix(c, col_glow.rgb, core_glow * 0.85 + root_ember * 0.9);
		c = mix(c, col_body.rgb * 0.25, smoothstep(0.28, 0.75, u) * (1.0 - edge_mask * 0.4));
		c = mix(c, vec3(1.0, 0.97, 0.9), core_white * pow(core_glow, 1.5));
		ALBEDO = c;
		ALPHA = alpha_all * col_body.a;
		float root_boost = 1.0 + root_ember * 2.0;
		EMISSION = (col_glow.rgb * core_glow * 1.8 * root_boost + col_edge.rgb * edge_mask * 0.9) * emission;
		EMISSION += vec3(1.0, 0.97, 0.9) * core_white * pow(core_glow, 1.5) * emission * 1.6;
	}
}
