// UNDALUX shared noise. Written from scratch, no texture is ever sampled: hashes, value
// noise, fBm and voronoi, in 2D and 3D, plus the small geometry helpers every shell /
// rivulet / foam layer needs. Every function is deterministic and gives the same result on
// every renderer, so Forward+, Mobile, Compatibility and Web all draw the same water.
//
// The hashes avoid sin(), whose precision differs between GPUs.

const float UD_TAU = 6.2831853;

float ud_hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

float ud_hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.x, p.y, p.x) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float ud_hash13(vec3 p) {
	vec3 p3 = fract(p * 0.1031);
	p3 += dot(p3, p3.zyx + 31.32);
	return fract((p3.x + p3.y) * p3.z);
}

vec2 ud_hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.x, p.y, p.x) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

vec3 ud_hash33(vec3 p) {
	vec3 p3 = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yxz + 33.33);
	return fract((p3.xxy + p3.yxx) * p3.zyx);
}

// ---------------------------------------------------------------- value noise

float ud_vnoise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = ud_hash12(i);
	float b = ud_hash12(i + vec2(1.0, 0.0));
	float c = ud_hash12(i + vec2(0.0, 1.0));
	float d = ud_hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float ud_vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(ud_hash13(i), ud_hash13(i + vec3(1.0, 0.0, 0.0)), f.x);
	float b = mix(ud_hash13(i + vec3(0.0, 1.0, 0.0)), ud_hash13(i + vec3(1.0, 1.0, 0.0)), f.x);
	float c = mix(ud_hash13(i + vec3(0.0, 0.0, 1.0)), ud_hash13(i + vec3(1.0, 0.0, 1.0)), f.x);
	float d = mix(ud_hash13(i + vec3(0.0, 1.0, 1.0)), ud_hash13(i + vec3(1.0, 1.0, 1.0)), f.x);
	return mix(mix(a, b, f.y), mix(c, d, f.y), f.z);
}

// ---------------------------------------------------------------- fBm

float ud_fbm(vec3 p, int octaves) {
	float sum = 0.0;
	float amp = 0.5;
	float norm = 0.0;
	for (int o = 0; o < 6; o++) {
		if (o >= octaves) {
			break;
		}
		sum += ud_vnoise(p) * amp;
		norm += amp;
		p *= 2.02;
		amp *= 0.5;
	}
	return sum / max(norm, 0.0001);
}

float ud_fbm2(vec2 p, int octaves) {
	float sum = 0.0;
	float amp = 0.5;
	float norm = 0.0;
	for (int o = 0; o < 6; o++) {
		if (o >= octaves) {
			break;
		}
		sum += ud_vnoise2(p) * amp;
		norm += amp;
		p *= 2.02;
		amp *= 0.5;
	}
	return sum / max(norm, 0.0001);
}

// ---------------------------------------------------------------- voronoi

// Returns (distance to the nearest cell point, distance to the edge between the two
// nearest). Foam cells and puddle ripple rings read the first component; the second draws
// a crack-like network between cells.
vec2 ud_voronoi2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	float f1 = 8.0;
	float f2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = ud_hash22(i + g);
			float d = length(g + o - f);
			if (d < f1) {
				f2 = f1;
				f1 = d;
			} else if (d < f2) {
				f2 = d;
			}
		}
	}
	return vec2(f1, f2 - f1);
}

vec2 ud_voronoi(vec3 p) {
	vec3 i = floor(p);
	vec3 f = p - i;
	float f1 = 8.0;
	float f2 = 8.0;
	for (int z = -1; z <= 1; z++) {
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				vec3 g = vec3(float(x), float(y), float(z));
				vec3 o = ud_hash33(i + g);
				float d = length(g + o - f);
				if (d < f1) {
					f2 = f1;
					f1 = d;
				} else if (d < f2) {
					f2 = d;
				}
			}
		}
	}
	return vec2(f1, f2 - f1);
}

// ---------------------------------------------------------------- helpers

// Builds a basis whose +y is `n`. Stands a drip or a foam billboard up from a surface normal.
mat3 ud_basis_from_normal(vec3 n) {
	vec3 up = abs(n.y) < 0.95 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
	vec3 t = normalize(cross(up, n));
	vec3 b = cross(n, t);
	return mat3(t, n, b);
}

// A fresnel term (0 at normal incidence, 1 grazing), the way the shell's "film" layer fakes
// a sky reflection without sampling one: pow(1 - dot(N, V), power).
float ud_fresnel(vec3 n, vec3 v, float power) {
	return pow(clamp(1.0 - max(dot(normalize(n), normalize(v)), 0.0), 0.0, 1.0), power);
}

// A unit vector that is the same for every element with the same index. Drip order, foam
// jitter and splash droplet directions all come from this instead of a texture lookup.
vec3 ud_unit_from_index(float idx, float salt) {
	vec3 h = ud_hash33(vec3(idx, salt, idx * 0.37 + salt));
	vec3 v = h * 2.0 - 1.0;
	return length(v) > 0.0001 ? normalize(v) : vec3(0.0, 1.0, 0.0);
}
