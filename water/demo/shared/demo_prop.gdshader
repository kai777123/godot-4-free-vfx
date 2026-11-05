shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// One lit material for every code-built prop of a demo stage (demo only): walls, rafters,
// barrels, crates, shelves, trunks, leaves and rocks. UV2.y is the face kind the builders in
// demo_props.gd write (0 top, 1 side, 2 underside), so a rock has a dusty top and a dark
// base; `planks` draws board seams from UV, so a crate is a crate and not a box.
// Self-contained (no #include of the addon), so it works in any pack and in its Lite demo.
// Generated from WS/shared/demo_kit/demo_prop.gdshader by tools/vfxpack/demo_kit_sync.py
// (DEMO_KIT_VERSION 1).

uniform vec4 side_color : source_color = vec4(0.3, 0.22, 0.14, 1.0);
uniform vec4 top_color : source_color = vec4(0.36, 0.27, 0.18, 1.0);
uniform vec4 under_color : source_color = vec4(0.1, 0.08, 0.06, 1.0);
uniform float mottle = 0.12;
uniform float mottle_scale = 0.5;
// 0 = none, otherwise planks per unit of UV.
uniform float planks = 0.0;
uniform float roughness = 0.9;

varying vec3 v_world;
varying float v_kind;

float dk_hash12(vec2 q) {
	vec3 q3 = fract(vec3(q.xyx) * 0.1031);
	q3 += dot(q3, q3.yzx + 33.33);
	return fract((q3.x + q3.y) * q3.z);
}

float dk_hash13(vec3 q) {
	q = fract(q * 0.1031);
	q += dot(q, q.zyx + 31.32);
	return fract((q.x + q.y) * q.z);
}

float dk_vnoise2(vec2 q) {
	vec2 i = floor(q);
	vec2 f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	float a = dk_hash12(i);
	float b = dk_hash12(i + vec2(1.0, 0.0));
	float c = dk_hash12(i + vec2(0.0, 1.0));
	float d = dk_hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float dk_vnoise3(vec3 q) {
	vec3 i = floor(q);
	vec3 f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	float x00 = mix(dk_hash13(i), dk_hash13(i + vec3(1.0, 0.0, 0.0)), f.x);
	float x10 = mix(dk_hash13(i + vec3(0.0, 1.0, 0.0)), dk_hash13(i + vec3(1.0, 1.0, 0.0)), f.x);
	float x01 = mix(dk_hash13(i + vec3(0.0, 0.0, 1.0)), dk_hash13(i + vec3(1.0, 0.0, 1.0)), f.x);
	float x11 = mix(dk_hash13(i + vec3(0.0, 1.0, 1.0)), dk_hash13(i + vec3(1.0, 1.0, 1.0)), f.x);
	return mix(mix(x00, x10, f.y), mix(x01, x11, f.y), f.z);
}

float dk_fbm3(vec3 q) {
	return 0.5 * dk_vnoise3(q) + 0.25 * dk_vnoise3(q * 2.03);
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_kind = UV2.y;
}

void fragment() {
	vec3 c = side_color.rgb;
	if (v_kind < 0.5) {
		c = top_color.rgb;
	} else if (v_kind > 1.5) {
		c = under_color.rgb;
	}
	float n = dk_fbm3(v_world / max(mottle_scale, 0.01));
	float k = 1.0 - mottle * 0.5 + mottle * n;
	if (planks > 0.5) {
		float p = UV.y * planks;
		float seam = 1.0 - smoothstep(0.0, 0.1, abs(fract(p) - 0.5) * 2.0 - 0.8);
		float grain = dk_vnoise2(vec2(UV.x * 9.0, floor(p) * 5.3)) * 0.1;
		k *= (1.0 - 0.4 * seam) * (0.95 + grain);
	}
	ALBEDO = c * k;
	ROUGHNESS = roughness;
	SPECULAR = 0.12;
}
