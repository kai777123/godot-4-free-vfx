// TERRALUX groove (SPEC_look_1128 section 2): a groove cut into the floor, drawn on a flat
// layer with no depth read and no extra geometry. A pixel inside the mouth of the groove is
// traced down along the view ray (parallax): it either meets a wall or the bottom, and the
// wall or the bottom is what the pixel shows - with its own normal, so the sun lights the
// wall that faces it and the groove's own lip shades the rest (tx_groove_sun, in light()).
// Shared by fissure, crack, tracks and quake.
//
// The frame is the groove's own: x across the line (u, metres from the centre line), y up,
// z along the line.

#ifndef TERRALUX_GROOVE_INC
#define TERRALUX_GROOVE_INC

struct TxGroove {
	int part;        // 0 not in the mouth, 1 wall, 2 bottom, 3 shelf (a chipped edge)
	float z;         // metres down from the floor
	float u;         // across, where the ray met the wall or the bottom
	float along;     // along, the same
	vec3 n;          // normal in the groove frame
	float ao;        // the sky the point still sees, 0..1
};

// u: across (m, signed). along: metres along. vf: the view vector (toward the camera) in
// the groove frame. hl / hr: the half width on the -u and the +u side. shl / shr: how far a
// chip widens that side here (0 = no chip; the chip is a shelf 0.25 D down). d: the depth.
// parallax: false draws the bottom straight under the pixel (quality 0).
TxGroove tx_groove(float u, float along, vec3 vf, float hl, float hr, float shl, float shr,
		float d, bool parallax) {
	TxGroove g;
	g.part = 0;
	g.z = 0.0;
	g.u = u;
	g.along = along;
	g.n = vec3(0.0, 1.0, 0.0);
	g.ao = 1.0;
	float wl = hl + shl;
	float wr = hr + shr;
	if (u < -wl || u > wr) {
		return g;
	}
	float w = 0.5 * (hl + hr);
	// a chipped edge: the shelf beside the mouth proper
	if (u < -hl || u > hr) {
		g.part = 3;
		g.z = 0.25 * d;
		g.ao = w / sqrt(w * w + g.z * g.z);
		return g;
	}
	if (!parallax) {
		g.part = 2;
		g.z = d;
		g.ao = w / sqrt(w * w + d * d);
		return g;
	}
	float k = vf.x / max(vf.y, 0.2);
	float ka = vf.z / max(vf.y, 0.2);
	float zw = 1e3;
	float side = 0.0;
	if (k > 1e-4) {
		zw = (u + hl) / k;
		side = 1.0;
	} else if (k < -1e-4) {
		zw = (hr - u) / -k;
		side = -1.0;
	}
	if (zw < d) {
		g.part = 1;
		g.z = zw;
		g.u = side > 0.0 ? -hl : hr;
		g.n = normalize(vec3(side, 0.2, 0.0));
	} else {
		g.part = 2;
		g.z = d;
		g.u = u - k * d;
		g.n = vec3(0.0, 1.0, 0.0);
	}
	g.along = along - ka * g.z;
	g.ao = w / sqrt(w * w + g.z * g.z);
	return g;
}

// How much of the sun reaches a point of the groove past its own lip. ll: the light
// direction in the groove frame. up / zp: where the point is (across, depth). hl / hr: the
// mouth.
float tx_groove_sun(vec3 ll, float up, float zp, float hl, float hr) {
	if (zp <= 0.0) {
		return 1.0;
	}
	float kl = ll.x / max(ll.y, 0.05);
	float ut = up + kl * zp;
	float w = 0.5 * (hl + hr);
	return smoothstep(0.0, 0.15 * w, min(ut + hl, hr - ut));
}

#endif
