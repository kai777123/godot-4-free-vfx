// VulnaluxImpact3D: what a hit knocks loose - torn bits of cloth and leather that tumble, catch
// the light and come to rest on the floor, and a puff of dust. Never flesh.
// A lit batch, per_slot quads per slot: the first chip_n of each slot are chips, the next
// dust_n are dust puffs. Slot k: s_a = (origin, start second), s_b = (emit direction, strength),
// s_c = (blow direction, 0).
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://addons/vulnalux_fx/shaders/vulnalux_common.gdshaderinc"
#include "res://addons/vulnalux_fx/shaders/vulnalux_strike.gdshaderinc"

uniform float vx_time = 0.0;
uniform bool blood = true;
uniform vec4 s_a[8];
uniform vec4 s_b[8];
uniform vec4 s_c[8];
uniform int slots = 4;
uniform int per_slot = 24;
uniform int chip_max = 14;
uniform int chip_n = 8;
uniform int dust_n = 4;
uniform float chip_size = 0.018;
uniform float chip_speed = 2.2;
uniform float chip_life = 1.4;
uniform float dust_size = 0.09;
uniform float dust_speed = 0.7;
uniform float dust_life = 0.9;
uniform float dust_alpha = 0.32;
uniform float gravity = 9.8;
uniform float floor_y = 0.0;
uniform float blow_bias = 0.4;
uniform vec3 chip_a : source_color = vec3(0.16, 0.18, 0.22);
uniform vec3 chip_b : source_color = vec3(0.2, 0.11, 0.055);
uniform vec3 chip_c : source_color = vec3(0.5, 0.46, 0.4);
uniform vec3 dust_col : source_color = vec3(0.42, 0.38, 0.33);
uniform vec3 col_fresh : source_color = vec3(0.42, 0.012, 0.012);
uniform vec3 col_dark : source_color = vec3(0.12, 0.003, 0.004);
uniform vec3 col_dry : source_color = vec3(0.085, 0.032, 0.02);
uniform vec3 col_core : source_color = vec3(1.0, 0.86, 0.74);
uniform vec3 col_edge : source_color = vec3(1.0, 0.3, 0.1);
uniform vec3 col_halo : source_color = vec3(0.5, 0.03, 0.02);
uniform float glow_gain = 2.4;

// 0 chip, 1 dust, -1 hidden.
varying float v_kind;
varying vec2 v_q;
varying float v_age;
varying float v_life;
varying float v_rnd;
varying vec3 v_col;

// Rotation of angle vx_a round unit axis vx_u.
mat3 rot_axis(vec3 vx_u, float vx_a) {
	float vx_c = cos(vx_a);
	float vx_s = sin(vx_a);
	float vx_t = 1.0 - vx_c;
	return mat3(
		vec3(vx_t * vx_u.x * vx_u.x + vx_c, vx_t * vx_u.x * vx_u.y + vx_s * vx_u.z, vx_t * vx_u.x * vx_u.z - vx_s * vx_u.y),
		vec3(vx_t * vx_u.x * vx_u.y - vx_s * vx_u.z, vx_t * vx_u.y * vx_u.y + vx_c, vx_t * vx_u.y * vx_u.z + vx_s * vx_u.x),
		vec3(vx_t * vx_u.x * vx_u.z + vx_s * vx_u.y, vx_t * vx_u.y * vx_u.z - vx_s * vx_u.x, vx_t * vx_u.z * vx_u.z + vx_c));
}

void vertex() {
	int i = int(CUSTOM0.x + 0.5);
	int ps = max(per_slot, 1);
	int k = clamp(i / ps, 0, 7);
	int rank = i - k * ps;
	vec4 A = s_a[k];
	vec4 B = s_b[k];
	vec4 C = s_c[k];
	float age = vx_time - A.w;
	float fi = float(i);
	float r1 = CUSTOM0.y;
	float r2 = CUSTOM0.z;
	float r3 = CUSTOM0.w;
	float r4 = vx_rnd(fi, 11.0 + float(k));
	float r5 = vx_rnd(fi, 23.0 + float(k));
	float str = B.w;
	vec2 q = UV * 2.0 - 1.0;
	v_q = q;
	v_age = age;
	v_rnd = r5;
	v_kind = -1.0;
	v_life = 1.0;
	v_col = chip_a;
	vec3 wp = vec3(0.0, -1000.0, 0.0);
	vec3 nw = vec3(0.0, 1.0, 0.0);
	vec3 axis = normalize(mix(B.xyz, C.xyz, blow_bias) + vec3(0.0, 0.25, 0.0));
	bool live_slot = k < slots && age >= 0.0;
	int nc = int(float(chip_n) * clamp(str, 0.0, 2.0) + 0.5);
	int nd = int(float(dust_n) * clamp(str, 0.0, 2.0) + 0.5);
	if (live_slot && rank < min(nc, chip_max) && age < chip_life) {
		v_kind = 0.0;
		v_life = chip_life;
		vec3 dir = vx_cone_dir(axis, 0.9, r1, r2);
		vec3 v = dir * chip_speed * mix(0.45, 1.25, r3) * clamp(str, 0.5, 1.6);
		float drag = mix(2.0, 5.0, r4);
		vec3 p = vx_flight(A.xyz, v, age, drag, gravity * 0.75);
		bool landed = p.y <= floor_y + 0.002;
		p.y = max(p.y, floor_y + 0.002);
		float s = chip_size * mix(0.5, 1.3, r5) * clamp(str, 0.7, 1.3);
		// Shrink away at the end of its life.
		s *= 1.0 - smoothstep(0.75, 1.0, age / chip_life);
		vec3 spin_ax = normalize(vec3(r2 - 0.5, r3 - 0.5, r4 - 0.5) + vec3(1e-3));
		mat3 R = rot_axis(spin_ax, age * mix(10.0, 26.0, r1) + r5 * 6.28);
		vec3 ex = R * vec3(1.0, 0.0, 0.0);
		vec3 ey = R * vec3(0.0, 1.0, 0.0) * mix(0.45, 0.9, r4);
		nw = R * vec3(0.0, 0.0, 1.0);
		if (landed) {
			ex = vec3(1.0, 0.0, 0.0);
			ey = vec3(0.0, 0.0, mix(0.45, 0.9, r4));
			nw = vec3(0.0, 1.0, 0.0);
		}
		wp = p + (ex * q.x + ey * q.y) * s;
		v_col = r5 < 0.4 ? chip_a : (r5 < 0.75 ? chip_b : chip_c);
	} else if (live_slot && rank >= chip_max && rank < chip_max + nd && age < dust_life) {
		v_kind = 1.0;
		v_life = dust_life;
		vec3 dir = vx_cone_dir(axis, 1.2, r1, r2);
		vec3 v = dir * dust_speed * mix(0.4, 1.2, r3);
		vec3 p = vx_flight(A.xyz, v, age, 3.0, -0.15);
		float rr = dust_size * mix(0.6, 1.3, r4) * (0.35 + 1.2 * (1.0 - exp(-3.5 * age))) * clamp(str, 0.6, 1.5);
		vec3 cr = INV_VIEW_MATRIX[0].xyz;
		vec3 cu = INV_VIEW_MATRIX[1].xyz;
		wp = p + (cr * q.x + cu * q.y) * rr;
		vec3 tc = CAMERA_POSITION_WORLD - p;
		nw = length(tc) > 1e-4 ? normalize(tc) : vec3(0.0, 0.0, 1.0);
		v_col = dust_col;
	}
	VERTEX = wp;
	NORMAL = nw;
}

void fragment() {
	if (v_kind < -0.5) {
		discard;
	}
	float x = clamp(v_age / max(v_life, 0.01), 0.0, 1.0);
	float r = length(v_q);
	if (v_kind < 0.5) {
		// A torn, uneven scrap: a jagged outline from noise round its centre.
		float ang = atan(v_q.y, v_q.x);
		float edge = 0.62 + 0.3 * vx_vnoise(vec2(ang * 2.2 + v_rnd * 17.0, v_rnd * 5.0));
		if (r > edge) {
			discard;
		}
		vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
		NORMAL = n;
		float weave = 0.85 + 0.15 * vx_vnoise(v_q * 9.0 + v_rnd * 3.0);
		ALBEDO = v_col * weave;
		ROUGHNESS = 0.85;
		ALPHA = 1.0;
	} else {
		float soft = 1.0 - smoothstep(0.15, 1.0, r);
		soft *= 0.7 + 0.3 * vx_fbm(v_q * 2.5 + v_rnd * 9.0);
		ALBEDO = v_col;
		ROUGHNESS = 1.0;
		SPECULAR = 0.0;
		ALPHA = vx_safe1(soft * dust_alpha * smoothstep(0.0, 0.05, v_age) * pow(1.0 - x, 1.4));
	}
}
