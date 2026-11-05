// GLYPHLUX shared noise. Written from scratch, no texture is ever sampled: hashes, value
// noise, fBm and voronoi (with the distance to the cell edge, which the branching DARK
// veins use), in 3D only. Every function is deterministic and gives the same result on
// every renderer, so Forward+, Mobile, Compatibility and Web all draw the same rune.

float sg_hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

float sg_hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.x, p.y, p.x) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float sg_hash31(vec3 p) {
	vec3 p3 = fract(p * 0.1031);
	p3 += dot(p3, p3.zyx + 31.32);
	return fract((p3.x + p3.y) * p3.z);
}

vec3 sg_hash33(vec3 p) {
	vec3 p3 = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yxz + 33.33);
	return fract((p3.xxy + p3.yxx) * p3.zyx);
}

// ---------------------------------------------------------------- value noise / fBm

float sg_value3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(sg_hash31(i), sg_hash31(i + vec3(1.0, 0.0, 0.0)), f.x);
	float b = mix(sg_hash31(i + vec3(0.0, 1.0, 0.0)), sg_hash31(i + vec3(1.0, 1.0, 0.0)), f.x);
	float c = mix(sg_hash31(i + vec3(0.0, 0.0, 1.0)), sg_hash31(i + vec3(1.0, 0.0, 1.0)), f.x);
	float d = mix(sg_hash31(i + vec3(0.0, 1.0, 1.0)), sg_hash31(i + vec3(1.0, 1.0, 1.0)), f.x);
	return mix(mix(a, b, f.y), mix(c, d, f.y), f.z);
}

float sg_fbm3(vec3 p, int octaves) {
	float sum = 0.0;
	float amp = 0.5;
	float norm = 0.0;
	for (int o = 0; o < 6; o++) {
		if (o >= octaves) {
			break;
		}
		sum += sg_value3(p) * amp;
		norm += amp;
		p *= 2.02;
		amp *= 0.5;
	}
	return sum / max(norm, 0.0001);
}

// ---------------------------------------------------------------- voronoi

// Returns (distance to the nearest cell point, distance to the edge between the two
// nearest cells). The second component is what a branching vein follows.
vec2 sg_voronoi3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = p - i;
	float f1 = 8.0;
	float f2 = 8.0;
	for (int z = -1; z <= 1; z++) {
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				vec3 g = vec3(float(x), float(y), float(z));
				vec3 o = sg_hash33(i + g);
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

// ---------------------------------------------------------------- output guards
// Step 7: a NaN or infinite pixel is one black dot without WorldEnvironment glow and a white
// disc with it (the first glow captures had dozens on the runes). Every shader writes its final
// colour through these.
vec3 sg_safe3(vec3 c) {
	if (any(isnan(c)) || any(isinf(c))) {
		return vec3(0.0);
	}
	return clamp(c, vec3(0.0), vec3(64.0));
}

float sg_safe1(float x) {
	if (isnan(x) || isinf(x)) {
		return 0.0;
	}
	return clamp(x, 0.0, 1.0);
}

vec4 sg_safe4(vec4 c) {
	return vec4(sg_safe3(c.rgb), sg_safe1(c.a));
}
