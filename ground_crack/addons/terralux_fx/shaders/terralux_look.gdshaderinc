// TERRALUX look (SPEC_look_1128 section 0): the pieces the ground, the grooves, the rock
// and the dust share since v1.1.0.
//   - a value noise with an analytic slope (quintic fade), and the five-step relief of a
//     ground built from it (tx_soil), each step fading out once a pixel covers too much of it
//   - tx_kink: a line that runs straight and then steps, the centre line of a crack
//   - tx_rock: the face of a broken piece of rock (three steps of normal and a colour)
//   - the light: a soft wrap and a GGX highlight
//   - tx_q(): the detail level, the node's quality capped by what the renderer can carry
// Nothing here reads a texture: every number is computed.

#ifndef TERRALUX_LOOK_INC
#define TERRALUX_LOOK_INC

#include "res://addons/terralux_fx/shaders/terralux_noise.gdshaderinc"

// 0 low, 1 medium, 2 high. Written by TerraluxEffect3D.make_layer() from the node's quality.
uniform int tx_quality = 2;

// The detail level a shader draws at: the node's own, capped by the renderer
// (Compatibility 0, Mobile 1, Forward+ 2).
int tx_q() {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return 0;
#elif CURRENT_RENDERER == RENDERER_MOBILE
	return min(tx_quality, 1);
#else
	return clamp(tx_quality, 0, 2);
#endif
}

float tx_sat(float x) {
	return clamp(x, 0.0, 1.0);
}

// A hash with no sin() in it (Compatibility keeps fewer low bits of a big sin product).
float tx_lhash(vec2 p) {
	vec3 q = fract(vec3(p.x, p.y, p.x + p.y) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// Value noise 0..1 and its slope per noise cell, with the quintic fade: its second
// derivative is zero at the cell edges, so a normal built from the slope shows no crease
// along the grid (the cubic fade's crease reads as a tiled sheet).
float tx_noise_d(vec2 p, out vec2 slope) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	vec2 du = 30.0 * f * f * (f * (f - 2.0) + 1.0);
	float a = tx_lhash(i);
	float b = tx_lhash(i + vec2(1.0, 0.0));
	float c = tx_lhash(i + vec2(0.0, 1.0));
	float d = tx_lhash(i + vec2(1.0, 1.0));
	float k1 = b - a;
	float k2 = c - a;
	float k3 = a - b - c + d;
	slope = vec2(du.x * (k1 + k3 * u.y), du.y * (k2 + k3 * u.x));
	return a + k1 * u.x + k2 * u.y + k3 * u.x * u.y;
}

// Quintic value noise without the slope.
float tx_noise5(vec2 p) {
	vec2 s;
	return tx_noise_d(p, s);
}

// fbm with the quintic fade and every octave turned 37 degrees (no octave shares a grid).
float tx_fbm5(vec2 p, int octaves) {
	mat2 turn = mat2(vec2(0.79864, 0.60181), vec2(-0.60181, 0.79864));
	float sum = 0.0;
	float amp = 0.5;
	float norm = 0.0;
	for (int i = 0; i < octaves; i++) {
		sum += amp * tx_noise5(p);
		norm += amp;
		p = turn * p * 2.03 + vec2(17.3, 9.1);
		amp *= 0.5;
	}
	return sum / max(norm, 1e-4);
}

// The same, with its slope (d fbm / d p).
float tx_fbm5_d(vec2 p, int octaves, out vec2 slope) {
	mat2 turn = mat2(vec2(0.79864, 0.60181), vec2(-0.60181, 0.79864));
	mat2 acc = mat2(vec2(1.0, 0.0), vec2(0.0, 1.0));
	float sum = 0.0;
	float amp = 0.5;
	float norm = 0.0;
	slope = vec2(0.0);
	for (int i = 0; i < octaves; i++) {
		vec2 s;
		sum += amp * tx_noise_d(p, s);
		slope += amp * (transpose(acc) * s);
		norm += amp;
		p = turn * p * 2.03 + vec2(17.3, 9.1);
		acc = turn * acc * 2.03;
		amp *= 0.5;
	}
	slope /= max(norm, 1e-4);
	return sum / max(norm, 1e-4);
}

// ------------------------------------------------------------------ the kinked line

float tx_kink_h(float i, float seed) {
	return tx_hash11(i * 1.731 + seed * 0.137 + 3.1) - 0.5;
}

float tx_kink_s(float i, float seed) {
	// SPEC_look_1128 had 0.08..0.5. At 0.08 a step crossed its cell in 13 cm, nearly square
	// to the line, and the groove's walls (traced across the line) broke into dark fins there
	return mix(0.18, 0.5, tx_hash11(i * 2.913 + seed * 0.071 + 7.7));
}

float tx_seg_dist(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	float t = clamp(dot(p - a, ab) / max(dot(ab, ab), 1e-8), 0.0, 1.0);
	return length(p - (a + ab * t));
}

// A line that runs straight and then steps (SPEC_look_1128 section 2). Cell i = floor(x)
// holds a value h_i in -0.5..0.5; the line keeps h_i and crosses to h_{i+1} over a stretch
// 2s wide in the middle of the cell, s 0.08..0.5 per cell. The corners are not rounded:
// straight runs and sharp steps are what a torn floor shows. Returns the offset (in cell
// heights) and its slope d/dx in `slope`.
float tx_kink(float x, float seed, out float slope) {
	float i = floor(x);
	float f = fract(x);
	float h0 = tx_kink_h(i, seed);
	float h1 = tx_kink_h(i + 1.0, seed);
	float s = tx_kink_s(i, seed);
	float k = (f - 0.5) / (2.0 * s) + 0.5;
	float m = clamp(k, 0.0, 1.0);
	slope = (k > 0.0 && k < 1.0) ? (h1 - h0) / (2.0 * s) : 0.0;
	return mix(h0, h1, m);
}

// The true distance (signed: + on the side the offset grows to) from (x, y) - metres
// along and across - to the tx_kink line drawn with `cell` metres per cell and `amp` metres
// per unit of its value. A distance taken as |y - c(x)| / sqrt(1 + c'^2) holds only near a
// straight run: beside a steep step it pulls everything in the step's own stretch onto the
// line, and the crack grew long needles there (look1128 1b).
float tx_kink_dist(float x, float y, float cell, float amp, float seed) {
	float xi = floor(x / cell);
	float best = 1e9;
	for (int j = -1; j <= 1; j++) {
		float c = xi + float(j);
		float h0 = tx_kink_h(c, seed) * amp;
		float h1 = tx_kink_h(c + 1.0, seed) * amp;
		float sw = tx_kink_s(c, seed);
		vec2 p0 = vec2(c * cell, h0);
		vec2 pa = vec2((c + 0.5 - sw) * cell, h0);
		vec2 pb = vec2((c + 0.5 + sw) * cell, h1);
		vec2 p1 = vec2((c + 1.0) * cell, h1);
		vec2 p = vec2(x, y);
		best = min(best, min(tx_seg_dist(p, p0, pa), min(tx_seg_dist(p, pa, pb), tx_seg_dist(p, pb, p1))));
	}
	float sl;
	float cy = tx_kink(x / cell, seed, sl) * amp;
	return y >= cy ? best : -best;
}

// ------------------------------------------------------------------ the ground

// The five steps of a ground's own unevenness, 1.6 m down to 6 mm.
const float TX_LAMBDA[5] = float[5](1.6, 0.4, 0.1, 0.025, 0.006);
// Each step's grid turned 37 degrees further, so no two steps share a grid line.
const vec2 TX_ROT[5] = vec2[5](vec2(1.0, 0.0), vec2(0.79864, 0.60181), vec2(0.27564, 0.96126),
		vec2(-0.35837, 0.93358), vec2(-0.85717, 0.51504));

// Which family a row of the ground table belongs to: 0 soil (dirt, grass, mud), 1 hard
// (stone, wood_floor, gravel), 2 soft (sand, snow, ash). A row a buyer adds is sorted by
// how readily it cracks.
int tx_soil_group(int row, float crack_amount) {
	if (row == 0 || row == 1 || row == 5) return 0;
	if (row == 3 || row == 4 || row == 7) return 1;
	if (row == 2 || row == 6 || row == 8) return 2;
	return crack_amount < 0.5 ? 2 : 0;
}

// Metres from valley to crest, steps 1..5, per family (SPEC_look_1128 section 1).
// look1128 1d: step 2 lifted from 18 to 24 mm. The warm bounce the floor now throws into
// its own hollows takes the picture up the tone curve, where AgX has less contrast left,
// and the middle band of the floor (4..32 cm) fell under the 4 the gate asks for.
const float TX_AMP_SOIL[5] = float[5](0.028, 0.024, 0.014, 0.003, 0.0006);
const float TX_AMP_HARD[5] = float[5](0.004, 0.003, 0.0025, 0.0015, 0.0005);
const float TX_AMP_SOFT[5] = float[5](0.008, 0.003, 0.0012, 0.0008, 0.0004);

float tx_soil_amp(int grp, int i) {
	if (grp == 1) {
		return TX_AMP_HARD[i];
	}
	if (grp == 2) {
		return TX_AMP_SOFT[i];
	}
	return TX_AMP_SOIL[i];
}

struct TxSoil {
	vec2 grad;      // dh/dx, dh/dz (world metres), every step still drawn
	float shade;    // colour multiplier (valleys, blotches, grains)
	float rough;    // roughness
	float valley;   // 0..1 how far down in the coarse steps
	float green;    // 0..1 how much of the grass colour (grass only)
	float sig2;     // slope variance of the steps that faded out
};

// sid: the row of the ground table (TerraluxSurfaces.IDS order). xz: world metres on the
// floor. px: metres one pixel covers there. gain: multiplies every step's height (the
// demo floor and an effect's own patch of soil use the same 1). seedf: shifts the pattern.
TxSoil tx_soil(int sid, int grp, vec2 xz, float px, float gain, float seedf, int steps) {
	TxSoil r;
	r.grad = vec2(0.0);
	r.sig2 = 0.0;
	r.green = 0.0;
	float hv = 0.0;
	float h2 = 0.5;
	float h5 = 0.5;
	for (int i = 0; i < 5; i++) {
		float lam = TX_LAMBDA[i];
		float a = tx_soil_amp(grp, i) * gain;
		float g = a / lam;
		float w = 1.0 - smoothstep(0.25, 0.5, px / lam);
		if (i >= steps) {
			w = 0.0;
		}
		r.sig2 += (1.0 - w * w) * (0.55 * g) * (0.55 * g);
		if (w <= 0.0) {
			continue;
		}
		vec2 cs = TX_ROT[i];
		mat2 rot = mat2(vec2(cs.x, cs.y), vec2(-cs.y, cs.x));
		vec2 s;
		float n = tx_noise_d(rot * (xz / lam) + vec2(17.31, 9.17) * float(i + 1) + seedf, s);
		r.grad += transpose(rot) * s * g * w;
		if (i < 3) {
			hv += (n - 0.5) * w;
		}
		if (i == 1) {
			h2 = n;
		}
		if (i == 4) {
			h5 = mix(0.5, n, w);
		}
	}
	r.valley = tx_sat(-hv / 1.5 * 2.2);
	float shade = 1.0;
	if (grp == 0) {
		// dark valleys (0..18 %), damp and dry blotches on step 2 (+-10 %)
		shade *= 1.0 - 0.18 * r.valley;
		shade *= 1.0 + 0.2 * (h2 - 0.5);
		if (sid == 1) {
			r.green = 0.35 * smoothstep(0.1, 0.7, r.valley);
		}
	} else if (grp == 1) {
		shade *= 1.0 - 0.08 * r.valley;
	} else {
		shade *= 1.0 - 0.06 * r.valley;
		// the grain's own colour, step 5 (+-8 %)
		shade *= 1.0 + 0.16 * (h5 - 0.5);
	}
	// pebbles: one round grain per 0.25 m cell in soil, more and smaller in gravel.
	// look1128 1d: a third as many on soil and their sizes spread over four to one - at
	// one in three cells, all the same size, a close shot of the floor read as the moon.
	if ((grp == 0 || sid == 3) && steps >= 3) {
		float cell = sid == 3 ? 0.07 : 0.25;
		vec2 cid = floor(xz / cell + seedf);
		float hp = tx_lhash(cid * 1.37 + vec2(4.1, 2.9));
		float keep = sid == 3 ? 0.85 : 0.10;
		if (hp < keep) {
			float hs = tx_lhash(cid + vec2(2.7, 6.1));
			// hs^2.2 puts most of the grains at the small end, a few at four times that
			float rad = (sid == 3 ? mix(0.008, 0.02, hp / keep)
					: mix(0.006, 0.030, pow(hs, 2.2)));
			vec2 c = vec2(tx_lhash(cid + vec2(1.3, 7.7)), tx_lhash(cid + vec2(9.1, 3.3))) * 0.5 + 0.25;
			vec2 dm = (fract(xz / cell + seedf) - c) * cell;
			float q = length(dm) / rad;
			// fades out where the grain is under two pixels
			float vis = smoothstep(0.6, 1.6, rad / max(px, 1e-5));
			if (q < 1.0 && vis > 0.0) {
				// a grain sits in the soil, it is not a ball on it: the sphere's own slope
				// runs away at the rim (z -> 0) and drew a black crescent round every one
				// of them, which is what made them read as craters. Held to 0.4.
				float z = sqrt(max(1.0 - q * q, 0.0));
				r.grad -= dm / (rad * max(z, 0.45)) * 0.2 * vis;
				shade *= mix(1.0, 1.15 * (0.85 + 0.3 * tx_lhash(cid + vec2(5.5, 1.1))),
						smoothstep(1.0, 0.75, q) * vis);
			}
		}
	}
	// No face of the ground turns further from a 14 degree sun than the sun stands: past
	// that the face sees the blue sky alone and soil goes navy (look1128 1d).
	r.grad = clamp(r.grad, vec2(-0.32), vec2(0.32));
	r.shade = shade;
	r.rough = sid == 5 ? 0.45 : 0.9;
	return r;
}

// The stone floor's slabs: 0.9..1.6 m plates in running courses, the joints straight with
// kinks (tx_kink). Returns the joint (0..1, 1 in the 8 mm joint) in .x and the plate's
// colour multiplier (+-6 %) in .y.
vec2 tx_flags(vec2 xz, float px, float seedf) {
	float sl;
	// courses 1.1 m deep, the joint between courses bent a little
	float zc = xz.y / 1.1 + 0.03 * tx_kink(xz.x / 0.9, seedf + 3.0, sl);
	float row = floor(zc);
	// plates along the course 0.9..1.6 m long: the joint positions are a running sum
	float off = tx_lhash(vec2(row, seedf + 1.0)) * 1.6;
	float len = mix(0.9, 1.6, tx_lhash(vec2(row, seedf + 5.0)));
	float xc = (xz.x + off) / len + 0.04 * tx_kink(xz.y / 0.7 + row * 3.1, seedf + 9.0, sl);
	float col = floor(xc);
	float dz = min(fract(zc), 1.0 - fract(zc)) * 1.1;
	float dx = min(fract(xc), 1.0 - fract(xc)) * len;
	float d = min(dz, dx);
	float half_w = 0.004;
	float aa = max(px, 1e-4);
	float joint = 1.0 - smoothstep(half_w - aa, half_w + aa, d);
	float tint = 1.0 + 0.12 * (tx_lhash(vec2(col, row) + vec2(seedf, 2.0)) - 0.5);
	return vec2(joint, tint);
}

// ------------------------------------------------------------------ rock

const float TX_ROCK_LAM[3] = float[3](0.5, 0.12, 0.03);
const float TX_ROCK_AMP[3] = float[3](0.22, 0.12, 0.05);

// The face of a broken piece of rock (SPEC_look_1128 section 3). p: object-space point,
// n: object-space face normal, size: metres across the piece. Returns the slope to bend
// the normal by (object space, perpendicular to n) in .xyz and a colour multiplier in .w.
vec4 tx_rock(vec3 p, vec3 n, float size, int steps) {
	vec3 nn = normalize(n);
	vec3 t = normalize(abs(nn.y) < 0.9 ? cross(nn, vec3(0.0, 1.0, 0.0)) : cross(nn, vec3(1.0, 0.0, 0.0)));
	vec3 b = cross(nn, t);
	vec2 q = vec2(dot(p, t), dot(p, b));
	vec3 bend = vec3(0.0);
	float col = 0.0;
	for (int i = 0; i < 3; i++) {
		if (i >= steps) {
			break;
		}
		vec2 s;
		float v = tx_noise_d(q / (TX_ROCK_LAM[i] * size) + vec2(5.3, 1.7) * float(i + 1), s);
		// amp is the slope (rise over the step's own length)
		bend += (t * s.x + b * s.y) * TX_ROCK_AMP[i];
		col += (v - 0.5) * (i == 0 ? 0.16 : 0.08);
	}
	return vec4(bend, 1.0 + col);
}

// ------------------------------------------------------------------ light

// The diffuse share of one light, wrapped round the terminator by `wrap`.
float tx_wrap_diffuse(float ndl, float wrap) {
	return pow(tx_sat((ndl + wrap) / (1.0 + wrap)), 1.0 + wrap);
}

float tx_ggx(float ndh, float ndl, float ndv, float rough) {
	float a = rough * rough;
	float a2 = a * a;
	float d = ndh * ndh * (a2 - 1.0) + 1.0;
	float dd = a2 / (3.14159265 * d * d + 1e-6);
	float k = a * 0.5;
	float vis = 0.25 / ((ndl * (1.0 - k) + k) * (ndv * (1.0 - k) + k) + 1e-5);
	return dd * vis;
}

#endif
