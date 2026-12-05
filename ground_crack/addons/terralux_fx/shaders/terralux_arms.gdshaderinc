// TERRALUX shared crack skeleton: where the arms of a radial crack run. Pulled out of
// terralux_place.gdshaderinc **unchanged** in step 4, when the 2D side needed the same
// arms: the hero's crack, its shards and TerraluxSlam2D's top-down crack all call these
// with the same seed, arm count and wobble, so a shard is never beside a crack and the
// 2D effect is the same drawing as the 3D one rather than a second guess at it.
//
// The 3D half reaches this file through terralux_place.gdshaderinc; a canvas_item shader
// includes it directly (terralux_place.gdshaderinc declares a spatial effect's own
// uniform block, which would collide with terralux_place_2d.gdshaderinc).
//
// **Include terralux_noise.gdshaderinc before this file**: TX_TAU, tx_hash11, tx_vnoise2.

#ifndef TERRALUX_ARMS_INC
#define TERRALUX_ARMS_INC

// Signed shortest turn from `a` to `b`, in radians (-PI..PI).
float tx_wrap_angle(float a, float b) {
	return mod(b - a + TX_TAU * 1.5, TX_TAU) - TX_TAU * 0.5;
}

// A line that runs straight and then steps: cell i = floor(x) holds a value in -0.5..0.5
// and the line crosses to the next over a stretch 2s wide in the middle of the cell, s
// 0.18..0.5 per cell. The corners are not rounded.
//
// This is tx_kink() of terralux_look.gdshaderinc written out again rather than included:
// terralux_crack_2d.gdshader includes this file on its own, and look.gdshaderinc carries
// a `tx_quality` uniform that a canvas_item shader must not be given (the pack's uniform
// list is part of its API). Keep the two in step.
float tx_arm_kink(float x, float seed) {
	float i = floor(x);
	float f = fract(x);
	float h0 = tx_hash11(i * 1.731 + seed * 0.137 + 3.1) - 0.5;
	float h1 = tx_hash11((i + 1.0) * 1.731 + seed * 0.137 + 3.1) - 0.5;
	float s = mix(0.18, 0.5, tx_hash11(i * 2.913 + seed * 0.071 + 7.7));
	return mix(h0, h1, clamp((f - 0.5) / (2.0 * s) + 0.5, 0.0, 1.0));
}

// Direction of arm `k` of `arms` at normalised radius `r` (0 at the centre, 1 at the rim).
// `wobble` 0 is a straight spoke; 1 bends by about a third of the gap between two arms.
float tx_arm_angle(int k, int arms, float r, float wobble, int seed_value) {
	float fk = float(k);
	float sd = float(seed_value) * 0.0137;
	float h = tx_hash11(fk * 13.17 + sd);
	float base = TX_TAU * (fk + h * 0.55) / float(max(arms, 1));
	// A crack is straight with kinks, not a curve (SPEC_look_1128 section 2): two
	// straight runs and a step, and a shorter one laid on top of it. Value noise, which
	// is what this was until look1128 step 2, is smooth everywhere and the arms read as
	// tentacles however many octaves are stacked on it.
	float bend = tx_arm_kink(r * 3.0, fk * 4.73 + sd)
		+ 0.45 * tx_arm_kink(r * 9.0, fk * 2.11 + sd + 17.0);
	return base + bend * wobble * (0.25 + 0.75 * r) * (TX_TAU / float(max(arms, 1))) * 0.9;
}

// Distance from the point at (angle `a`, radius `r`) to the nearest arm.
//   x = distance, in the same units as `r`, so a width is a fraction of the radius
//   y = which side of the arm the point is on
//   z = how far that arm reaches, 0..1 - they are not all the same length, which is the
//       difference between a crack and a sea star

// The same, and which arm was nearest in .w (a branch carries its own arm's number). The
// plate between arm k and arm k+1 is then k + 0.5 whichever side it is read from, which
// is how terralux_crack.gdshader tips one plate per fan without drawing a seam down the
// middle of it (look1128 step 2).
vec4 tx_arm_field_id(float a, float r, int arms, float wobble, int seed_value,
		float branch) {
	float best = 9.0;
	float side = 1.0;
	float reach = 1.0;
	float which = 0.0;
	for (int k = 0; k < 16; k++) {
		if (k >= arms) {
			break;
		}
		float aa = tx_arm_angle(k, arms, r, wobble, seed_value);
		float dd = tx_wrap_angle(aa, a);
		float d = abs(dd) * max(r, 0.015);
		float h = tx_hash11(float(k) * 7.91 + float(seed_value) * 0.0137);
		float arm_reach = 0.62 + 0.38 * h;
		if (d < best) {
			best = d;
			side = sign(dd);
			reach = arm_reach;
			which = float(k);
		}
		// one branch per arm, leaving it part way out at a fixed angle
		float rb = 0.3 + 0.28 * h;
		float ab = aa + (h > 0.5 ? 1.0 : -1.0) * 0.5 * (r - rb);
		float db = abs(tx_wrap_angle(ab, a)) * max(r, 0.015)
			+ (r < rb ? 9.0 : 0.0) + (1.0 - branch) * 9.0;
		if (db < best) {
			best = db;
			side = sign(tx_wrap_angle(ab, a));
			reach = arm_reach * 0.8;
			which = float(k);
		}
	}
	return vec4(best, side, reach, which);
}

vec3 tx_arm_field(float a, float r, int arms, float wobble, int seed_value,
		float branch) {
	return tx_arm_field_id(a, r, arms, wobble, seed_value, branch).xyz;
}

#endif
