// Helpers of the strike / impact / flash shaders (step 3b). Every name, locals included, is
// vx_-prefixed so nothing shadows a uniform of the including shader (shader_audit SHADOW).
// Batches are VulnaluxMeshes.batch() quads drawn top_level at the origin: CUSTOM0.x is the
// quad's index, .yzw three randoms; slot data come from uniform arrays (s_a / s_b / s_c).

// A camera-facing capsule from vx_a (tail) to vx_b (head), half width vx_w. vx_uv is the quad
// corner (UV.x 0 tail .. 1 head, UV.y across). Returns the world position of the corner and
// writes (along, across, length) in metres to vx_o for vx_capsule().
vec3 vx_segment(vec3 vx_a, vec3 vx_b, float vx_w, vec2 vx_uv, vec3 vx_cam, out vec3 vx_o) {
	vec3 vx_d = vx_b - vx_a;
	float vx_len = length(vx_d);
	vec3 vx_dn = vx_len > 1e-5 ? vx_d / vx_len : vec3(0.0, 1.0, 0.0);
	vec3 vx_mid = (vx_a + vx_b) * 0.5;
	vec3 vx_tc = vx_cam - vx_mid;
	vx_tc = length(vx_tc) > 1e-5 ? normalize(vx_tc) : vec3(0.0, 0.0, 1.0);
	vec3 vx_side = cross(vx_dn, vx_tc);
	float vx_sl = length(vx_side);
	if (vx_sl < 1e-4) {
		// Looking straight down the segment: any side will do.
		vx_side = cross(vec3(0.0, 1.0, 0.0), vx_tc);
		vx_sl = length(vx_side);
		vx_side = vx_sl > 1e-4 ? vx_side / vx_sl : vec3(1.0, 0.0, 0.0);
	} else {
		vx_side /= vx_sl;
	}
	float vx_al = mix(-vx_w, vx_len + vx_w, vx_uv.x);
	float vx_ac = (vx_uv.y * 2.0 - 1.0) * vx_w;
	vx_o = vec3(vx_al, vx_ac, vx_len);
	return vx_a + vx_dn * vx_al + vx_side * vx_ac;
}

// 1 on the segment, 0 at its round edge (soft from vx_soft of the width).
float vx_capsule(vec3 vx_o, float vx_w, float vx_soft) {
	float vx_x = clamp(vx_o.x, 0.0, vx_o.z);
	float vx_r = length(vec2(vx_o.x - vx_x, vx_o.y)) / max(vx_w, 1e-5);
	return 1.0 - smoothstep(vx_soft, 1.0, vx_r);
}

// An orthonormal basis (x, y) for the plane whose normal is vx_n.
mat3 vx_plane_basis(vec3 vx_n) {
	vec3 vx_z = length(vx_n) > 1e-5 ? normalize(vx_n) : vec3(0.0, 1.0, 0.0);
	vec3 vx_up = abs(vx_z.y) < 0.95 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
	vec3 vx_x = normalize(cross(vx_up, vx_z));
	vec3 vx_y = cross(vx_z, vx_x);
	return mat3(vx_x, vx_y, vx_z);
}

// A direction within vx_spread radians of vx_axis, from two randoms (uniform over the cap).
vec3 vx_cone_dir(vec3 vx_axis, float vx_spread, float vx_r1, float vx_r2) {
	mat3 vx_b = vx_plane_basis(vx_axis);
	float vx_c = mix(1.0, cos(vx_spread), vx_r1);
	float vx_s = sqrt(max(1.0 - vx_c * vx_c, 0.0));
	float vx_ph = 6.2831853 * vx_r2;
	return normalize(vx_b[0] * cos(vx_ph) * vx_s + vx_b[1] * sin(vx_ph) * vx_s + vx_b[2] * vx_c);
}

// Position after vx_t seconds from vx_p with velocity vx_v under linear drag vx_k and gravity
// vx_g (down), exact for that model.
vec3 vx_flight(vec3 vx_p, vec3 vx_v, float vx_t, float vx_k, float vx_g) {
	vec3 vx_gv = vec3(0.0, -vx_g, 0.0);
	if (vx_k < 1e-3) {
		return vx_p + vx_v * vx_t + 0.5 * vx_gv * vx_t * vx_t;
	}
	float vx_e = (1.0 - exp(-vx_k * vx_t)) / vx_k;
	return vx_p + (vx_v + vx_gv / vx_k) * vx_e - vx_gv * vx_t / vx_k;
}

// The three randoms of particle vx_i beyond CUSTOM0 (a fourth and fifth).
float vx_rnd(float vx_i, float vx_salt) {
	return vx_hash11(vx_i * 1.618 + vx_salt * 7.31);
}
