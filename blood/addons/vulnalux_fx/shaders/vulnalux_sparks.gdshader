// VulnaluxImpact3D sparks and VulnaluxStrike3D blast fragments: hot streaks thrown from a
// point, slowed by drag, pulled down by gravity, white-hot for hot_s and cooling through the
// palette's edge to its halo. A batch of per_slot quads per slot; slot k:
// s_a = (origin, start second), s_b = (emit direction, strength), s_c = (blow direction, 0).
// Each quad picks its own speed, direction and life from its randoms: no CPU per spark.
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, shadows_disabled;

#include "res://addons/vulnalux_fx/shaders/vulnalux_common.gdshaderinc"
#include "res://addons/vulnalux_fx/shaders/vulnalux_strike.gdshaderinc"

uniform float vx_time = 0.0;
uniform bool blood = true;
uniform vec4 s_a[8];
uniform vec4 s_b[8];
uniform vec4 s_c[8];
uniform int slots = 4;
uniform int per_slot = 24;
// Sparks per slot at strength 1.
uniform int count = 12;
uniform float speed_min = 2.0;
uniform float speed_max = 7.0;
uniform float life_min = 0.16;
uniform float life_max = 0.45;
uniform float gravity = 9.8;
uniform float drag = 2.5;
// Radians round the throw direction (3.14 = every way).
uniform float spread = 1.1;
// How much the throw leans from the emit direction towards the blow.
uniform float blow_bias = 0.35;
// Seconds of flight one streak covers (its length follows its speed).
uniform float streak_s = 0.035;
uniform float width = 0.01;
uniform float hot_s = 0.07;
uniform float floor_y = -1000.0;
uniform vec3 col_fresh : source_color = vec3(0.42, 0.012, 0.012);
uniform vec3 col_dark : source_color = vec3(0.12, 0.003, 0.004);
uniform vec3 col_dry : source_color = vec3(0.085, 0.032, 0.02);
uniform vec3 col_core : source_color = vec3(1.0, 0.86, 0.74);
uniform vec3 col_edge : source_color = vec3(1.0, 0.3, 0.1);
uniform vec3 col_halo : source_color = vec3(0.5, 0.03, 0.02);
uniform float glow_gain = 2.4;

varying vec3 v_o;
varying float v_w;
varying float v_age;
varying float v_life;
varying float v_str;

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
	float r4 = vx_rnd(fi, 4.0 + float(k));
	float str = B.w;
	float life = mix(life_min, life_max, r3) * mix(0.8, 1.2, clamp(str - 0.5, 0.0, 1.0));
	int n = int(float(count) * clamp(str, 0.0, 2.0) + 0.5);
	bool on = k < slots && rank < n && age >= 0.0 && age < life;
	v_age = age;
	v_life = life;
	v_str = str;
	vec3 axis = normalize(mix(B.xyz, C.xyz, blow_bias) + vec3(0.0, 1e-4, 0.0));
	vec3 dir = vx_cone_dir(axis, spread, r1, r2);
	float sp = mix(speed_min, speed_max, pow(r4, 0.8)) * clamp(str, 0.5, 1.6);
	vec3 v = dir * sp;
	float ta = max(age - streak_s, 0.0);
	vec3 head = vx_flight(A.xyz, v, age, drag, gravity);
	vec3 tail = vx_flight(A.xyz, v, ta, drag, gravity);
	head.y = max(head.y, floor_y + 0.003);
	tail.y = max(tail.y, floor_y + 0.003);
	float w = width * mix(0.6, 1.25, r2) * (1.0 - 0.5 * clamp(age / life, 0.0, 1.0));
	v_w = w;
	vec3 o;
	vec3 wp = vx_segment(tail, head, w, UV, CAMERA_POSITION_WORLD, o);
	v_o = o;
	VERTEX = on ? wp : vec3(0.0, -1000.0, 0.0);
}

void fragment() {
	if (v_age < 0.0 || v_age > v_life) {
		discard;
	}
	float x = v_age / v_life;
	float shape = vx_capsule(v_o, v_w, 0.2);
	// Brighter at the head than at the tail.
	float headk = v_o.z > 1e-4 ? clamp(v_o.x / v_o.z, 0.0, 1.0) : 1.0;
	shape *= mix(0.35, 1.0, headk);
	float hot = 1.0 - smoothstep(0.0, hot_s, v_age);
	// Step 7: white only along the streak's core, its sides stay orange (a burst of fully white
	// streaks whitened 2-4 % of a close frame).
	vec3 c = mix(col_edge, col_core, hot * smoothstep(0.55, 0.95, shape));
	c = mix(c, col_halo, smoothstep(0.45, 1.0, x));
	float env = smoothstep(0.0, 0.01, v_age) * pow(1.0 - x, 1.3);
	ALBEDO = vx_safe(c * shape * env * glow_gain * clamp(v_str, 0.3, 1.5) * 1.6);
	ALPHA = 1.0;
}
