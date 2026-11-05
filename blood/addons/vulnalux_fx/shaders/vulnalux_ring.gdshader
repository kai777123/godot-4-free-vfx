// VulnaluxImpact3D: the thin shock ring that follows the flash; VulnaluxStrike3D: the air a
// blunt blow pushes and the dust ring a blast throws along the floor (air = true).
// One quad per slot lying in the plane normal to s_b.xyz; slot k:
// s_a = (centre, start second), s_b = (normal, final radius m), s_c = (life s, width m,
// strength, delay s). The ring races out and slows (1 - (1 - x)^3), thinning as it goes; a
// near-white line rides its inner edge for the first moment only.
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
// Air / dust instead of the palette's glow: a pale, dim ring.
uniform bool air = false;
uniform vec3 air_col : source_color = vec3(0.8, 0.84, 0.9);
uniform vec3 col_fresh : source_color = vec3(0.42, 0.012, 0.012);
uniform vec3 col_dark : source_color = vec3(0.12, 0.003, 0.004);
uniform vec3 col_dry : source_color = vec3(0.085, 0.032, 0.02);
uniform vec3 col_core : source_color = vec3(1.0, 0.86, 0.74);
uniform vec3 col_edge : source_color = vec3(1.0, 0.3, 0.1);
uniform vec3 col_halo : source_color = vec3(0.5, 0.03, 0.02);
uniform float glow_gain = 2.4;
uniform float seed = 1.0;

varying vec2 v_p;
varying float v_age;
varying float v_life;
varying float v_rad;
varying float v_w;
varying float v_str;
varying float v_k;

void vertex() {
	int i = int(CUSTOM0.x + 0.5);
	int k = clamp(i, 0, 7);
	vec4 A = s_a[k];
	vec4 B = s_b[k];
	vec4 C = s_c[k];
	float age = vx_time - A.w - C.w;
	float life = max(C.x, 0.01);
	bool on = i < slots && age >= 0.0 && age < life && B.w > 0.0;
	float x = clamp(age / life, 0.0, 1.0);
	float grow = 1.0 - pow(1.0 - x, 3.0);
	float rad = B.w * (0.12 + 0.88 * grow);
	float w = C.y * (1.0 - 0.65 * grow);
	float half_size = rad + w * 2.5;
	vec2 q = UV * 2.0 - 1.0;
	v_p = q * half_size;
	v_age = age;
	v_life = life;
	v_rad = rad;
	v_w = max(w, 1e-4);
	v_str = C.z;
	v_k = float(k) + seed;
	mat3 pb = vx_plane_basis(B.xyz);
	vec3 wp = A.xyz + pb[2] * 0.004 + (pb[0] * v_p.x + pb[1] * v_p.y);
	VERTEX = on ? wp : vec3(0.0, -1000.0, 0.0);
}

void fragment() {
	if (v_age < 0.0 || v_age > v_life) {
		discard;
	}
	float x = v_age / v_life;
	float r = length(v_p);
	float ang = atan(v_p.y, v_p.x);
	// Signed distance from the ring's middle, in widths (negative inside).
	float sd = (r - v_rad) / v_w;
	float body = exp(-sd * sd * 1.6);
	// Broken a little along its length so it reads as a wave, not a hoop.
	float brk = mix(0.55, 1.0, vx_vnoise(vec2(ang * 7.0 + v_k * 3.1, x * 3.0)));
	float env = smoothstep(0.0, 0.03, v_age) * pow(1.0 - x, 1.6);
	vec3 c;
	if (air) {
		c = air_col * body * brk * 0.2;
	} else {
		float inner = exp(-pow((sd + 0.55) * 3.2, 2.0)) * (1.0 - smoothstep(0.0, 0.35, x));
		c = col_edge * body * brk * 0.8 + col_core * inner * 0.9 + col_halo * exp(-sd * sd * 0.25) * 0.2;
		c *= glow_gain;
	}
	// Fades where it is seen edge on (a flat ring seen side on would be a hard line).
	vec3 n = normalize(NORMAL);
	float face = mix(0.35, 1.0, abs(dot(n, normalize(VIEW))));
	ALBEDO = vx_safe(c * env * v_str * face);
	ALPHA = 1.0;
}
