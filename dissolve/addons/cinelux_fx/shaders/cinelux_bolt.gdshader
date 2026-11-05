shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, shadows_disabled;

#include "res://addons/cinelux_fx/shaders/cinelux_noise.gdshaderinc"

uniform int seed = 1;
uniform float level = 1.0;
uniform int style = 0; // 0: ASH_BOLT, 1: PETRIFY_RAY, 2: ACID_GLOB, 3: VOID_LANCE
uniform vec3 flight_dir = vec3(0.0, 0.0, -1.0);
uniform vec3 em_origin = vec3(0.0);
uniform vec3 em_x = vec3(1.0, 0.0, 0.0);
uniform vec3 em_y = vec3(0.0, 1.0, 0.0);
uniform vec3 em_z = vec3(0.0, 0.0, 1.0);
uniform vec4 col_glow = vec4(1.0, 0.45, 0.1, 1.0);
uniform vec4 col_edge = vec4(1.0, 0.88, 0.5, 1.0);
uniform vec4 col_body = vec4(0.2, 0.1, 0.05, 0.95);
uniform float emission = 1.4;

varying vec3 v_local_pos;

void vertex() {
	v_local_pos = VERTEX;
	if (level < 0.001) {
		VERTEX = vec3(0.0);
	} else {
		vec3 f_dir = length(flight_dir) > 0.001 ? normalize(flight_dir) : vec3(0.0, 0.0, -1.0);
		mat3 b = cn_basis_from_normal(f_dir);

		// Stretch and taper along flight direction
		float forward_stretch = (VERTEX.y > 0.0) ? (VERTEX.y * 1.8) : (VERTEX.y * 0.8);
		float cross_taper = (VERTEX.y > 0.0) ? max(1.0 - (VERTEX.y / 0.36) * 0.5, 0.2) : 1.0;
		float fbm_pulse = cn_fbm(vec3(VERTEX * 8.0 - f_dir * (TIME * 6.0)), 3) * 0.08;

		vec3 oriented = b[1] * forward_stretch + (b[0] * VERTEX.x + b[2] * VERTEX.z) * (cross_taper + fbm_pulse);
		vec3 oriented_n = b[1] * NORMAL.y + (b[0] * NORMAL.x + b[2] * NORMAL.z);

		VERTEX = em_origin + em_x * oriented.x + em_y * oriented.y + em_z * oriented.z;
		NORMAL = normalize(em_x * oriented_n.x + em_y * oriented_n.y + em_z * oriented_n.z);
	}
}

void fragment() {
	if (level < 0.001) {
		discard;
	}
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float fres = pow(1.0 - clamp(abs(dot(n, v)), 0.0, 1.0), 2.0);

	float core_pulse = 0.85 + 0.15 * sin(TIME * 12.0 + float(seed % 17));
	// White-hot core where the head faces the camera, the palette's glow toward the rim.
	float facing = pow(clamp(abs(dot(n, v)), 0.0, 1.0), 6.0);
	vec3 c = mix(col_glow.rgb, col_edge.rgb, fres * 0.6);
	c = mix(c, vec3(1.0, 0.98, 0.92), facing * 0.7);

	ALBEDO = c;
	EMISSION = (col_glow.rgb * core_pulse * 1.6 + col_edge.rgb * fres * 0.8 + vec3(1.0, 0.98, 0.92) * facing * 1.6)
		* emission * 0.5 * level * (float(style) * 0.0 + 1.0);
	ALPHA = level * col_body.a;
}
