// VULNALUX shared shader helpers. Every name is vx_-prefixed so it never shadows a uniform of
// the including shader (shader_audit.py SHADOW check).
// Colours are computed in linear light (godot-vfx-pack section 7): source_color uniforms
// arrive linear in Forward+ / Mobile and as written in Compatibility, and nothing here assumes
// either beyond that.

float vx_hash12(vec2 vx_p) {
	vec3 q = fract(vec3(vx_p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float vx_hash11(float vx_x) {
	return fract(sin(vx_x * 127.1 + 311.7) * 43758.5453);
}

// Value noise, 0..1.
float vx_vnoise(vec2 vx_p) {
	vec2 i = floor(vx_p);
	vec2 f = fract(vx_p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = vx_hash12(i);
	float b = vx_hash12(i + vec2(1.0, 0.0));
	float c = vx_hash12(i + vec2(0.0, 1.0));
	float d = vx_hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// Three octaves of value noise, 0..1.
float vx_fbm(vec2 vx_p) {
	return vx_vnoise(vx_p) * 0.55 + vx_vnoise(vx_p * 2.03 + 7.1) * 0.3 + vx_vnoise(vx_p * 4.11 + 3.3) * 0.15;
}

// Smooth minimum (polynomial), for blobs that merge.
float vx_smin(float vx_a, float vx_b, float vx_k) {
	float h = clamp(0.5 + 0.5 * (vx_b - vx_a) / vx_k, 0.0, 1.0);
	return mix(vx_b, vx_a, h) - vx_k * h * (1.0 - h);
}

// The final colour guard: a NaN or an infinity in any channel (a division by a zero length on
// some driver) becomes black instead of a white disc in the glow.
vec3 vx_safe(vec3 vx_c) {
	vec3 c = max(vx_c, vec3(0.0));
	if (!(c.x < 65000.0) || !(c.y < 65000.0) || !(c.z < 65000.0)) {
		return vec3(0.0);
	}
	return c;
}

float vx_safe1(float vx_a) {
	return (vx_a >= 0.0 && vx_a <= 1.0) ? vx_a : (vx_a > 1.0 ? 1.0 : 0.0);
}

// Octahedral unit normal from one float (Vulnalux.oct_pack). CUSTOM3 is never read (magic
// step 13: Godot 4.4.1 Direct3D 12 loses the GPU when a shader reads it).
vec3 vx_oct_unpack(float vx_f) {
	float u = floor(vx_f / 4096.0);
	float v = vx_f - u * 4096.0;
	vec2 e = vec2(u, v) / 4095.0 * 2.0 - 1.0;
	vec3 n = vec3(e.x, e.y, 1.0 - abs(e.x) - abs(e.y));
	if (n.z < 0.0) {
		vec2 sg = vec2(e.x >= 0.0 ? 1.0 : -1.0, e.y >= 0.0 ? 1.0 : -1.0);
		n.xy = (1.0 - abs(e.yx)) * sg;
	}
	return normalize(n);
}

// The near-white core / coloured edge / deep halo of anything that glows at a hit, over one
// distance (0 on the line). Each band owns only its own ring, so the centre never sums all three.
vec3 vx_band3(float vx_d, float vx_core_w, float vx_half_w, float vx_halo_w) {
	float aa = max(fwidth(vx_d), 1e-5);
	float core = 1.0 - smoothstep(vx_core_w, vx_core_w + aa, vx_d);
	float edge = 1.0 - smoothstep(vx_half_w, vx_half_w + aa, vx_d);
	float halo = 1.0 - smoothstep(vx_half_w, vx_half_w + max(vx_halo_w, aa), vx_d);
	return vec3(core, edge, halo);
}

vec3 vx_compose(vec3 vx_core_c, vec3 vx_edge_c, vec3 vx_halo_c, vec3 vx_b) {
	return vx_core_c * vx_b.x + vx_edge_c * max(vx_b.y - vx_b.x, 0.0) + vx_halo_c * max(vx_b.z - vx_b.y, 0.0) * 0.6;
}
