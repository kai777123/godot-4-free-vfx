// VulnaluxImpact3D / VulnaluxFlash3D / VulnaluxStrike3D (muzzle, blast core): short flashes
// in the air. A batch of camera-facing quads, one per slot, so one node flashes again before
// the last one is gone. Slot k: s_a = (position, start second), s_b = (blow direction, size m),
// s_c = (life s, rays 0..1, strength, unused).
// A near-white core only in the middle, a coloured edge and a deep halo round it, with thin
// rays along the blow when rays > 0. Fast attack, short tail: most of it is gone by 0.06 s
// (the same rhythm as the sword pack's hit).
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
uniform vec3 col_fresh : source_color = vec3(0.42, 0.012, 0.012);
uniform vec3 col_dark : source_color = vec3(0.12, 0.003, 0.004);
uniform vec3 col_dry : source_color = vec3(0.085, 0.032, 0.02);
uniform vec3 col_core : source_color = vec3(1.0, 0.86, 0.74);
uniform vec3 col_edge : source_color = vec3(1.0, 0.3, 0.1);
uniform vec3 col_halo : source_color = vec3(0.5, 0.03, 0.02);
uniform float glow_gain = 2.4;
uniform float seed = 1.0;
// How far the core reaches out of the quad (0.09 = a small white heart).
uniform float core_w = 0.08;

varying vec2 v_q;
varying vec2 v_ray;
varying float v_age;
varying float v_life;
varying float v_rays;
varying float v_str;
varying float v_rnd;

void vertex() {
	int i = int(CUSTOM0.x + 0.5);
	int k = clamp(i, 0, 7);
	vec4 A = s_a[k];
	vec4 B = s_b[k];
	vec4 C = s_c[k];
	vec2 q = UV * 2.0 - 1.0;
	v_q = q;
	float age = vx_time - A.w;
	v_age = age;
	v_life = max(C.x, 0.01);
	v_rays = C.y;
	v_str = C.z;
	v_rnd = CUSTOM0.y + float(k) * 0.37;
	bool on = i < slots && age >= 0.0 && age < v_life && B.w > 0.0;
	vec3 r = INV_VIEW_MATRIX[0].xyz;
	vec3 u = INV_VIEW_MATRIX[1].xyz;
	vec3 c = A.xyz;
	float sz = B.w * (on ? 1.0 : 0.0);
	// Pull the flash a little towards the camera so the body it sits on does not cut it.
	vec3 tc = CAMERA_POSITION_WORLD - c;
	c += (length(tc) > 1e-4 ? normalize(tc) : vec3(0.0)) * sz * 0.3;
	VERTEX = on ? c + (r * q.x + u * q.y) * sz : vec3(0.0, -1000.0, 0.0);
	vec3 vd = (VIEW_MATRIX * vec4(B.xyz, 0.0)).xyz;
	v_ray = length(vd.xy) > 1e-4 ? normalize(vd.xy) : vec2(1.0, 0.0);
}

void fragment() {
	if (v_age < 0.0 || v_age > v_life) {
		discard;
	}
	float x = v_age / v_life;
	float env = smoothstep(0.0, 0.012, v_age) * pow(1.0 - x, 2.4);
	float r = length(v_q);
	float ang = atan(v_q.y, v_q.x);
	float along = abs(dot(normalize(v_q + 1e-5), v_ray));
	float rays = pow(along, 36.0) * 0.95;
	rays += pow(max(vx_vnoise(vec2(ang * 5.0, seed + v_rnd * 13.0)), 0.0), 6.0) * 0.55;
	rays *= v_rays;
	// Grows out of a point in the first frame, the rays shorten as it fades.
	float d = r / mix(0.42, 1.0, rays * (1.0 - x * 0.6)) / mix(0.55, 1.0, smoothstep(0.0, 0.03, v_age));
	vec3 band = vx_band3(d, core_w * (1.0 - x * 0.7), 0.26, 0.72);
	vec3 c = vx_compose(col_core, col_edge, col_halo, band) * glow_gain * env * v_str;
	c *= 1.0 - smoothstep(0.85, 1.0, r);
	ALBEDO = vx_safe(c);
	ALPHA = 1.0;
}
