shader_type sky;
// TERRALUX demo sky (SPEC_look_1128 section 7 (TERRALUX, the same sky as VESTILUX)): a zenith-to-horizon gradient whose horizon is
// warm on the sun's side and cool opposite it, the sun's disc and its halo, and two hazy ranges
// of hills 0-4 degrees above the horizon. Below the horizon it is the horizon's own colour, so a
// far field fading into the fog (aerial perspective) meets the sky with no line. Computed only,
// no texture.

uniform vec3 zenith : source_color = vec3(0.10, 0.17, 0.36);
uniform vec3 horizon_sun : source_color = vec3(0.95, 0.55, 0.32);
uniform vec3 horizon_away : source_color = vec3(0.42, 0.40, 0.52);
// 0 = the horizon tint does not turn with the sun (noon: one colour all round)
uniform float sun_side = 1.0;
uniform vec3 sun_tint : source_color = vec3(1.0, 0.56, 0.28);
uniform float sun_disc = 24.0;
uniform float halo = 1.6;
// metres of nothing: degrees of the two hill ranges' highest crests
uniform float hills_far_deg = 3.6;
uniform float hills_near_deg = 2.0;
uniform float hills_far_mix = 0.10;
uniform float hills_near_mix = 0.2;
uniform float sky_energy = 1.0;
// how fast the sky turns from the horizon's colour to the zenith's going up (lower = faster)
// 0.2 took a quarter of the way to the mid sky inside the first tenth of a degree, which
// is one row of a 720 line frame: the sky stood one step darker just above the horizon
// than just below it, and that step was the pale band of look1128 1d.
uniform float gradient_pow = 0.45;
// The mid sky is the same brightness as the horizon and only a different colour (warm to
// blue). At 5.5 it was a third brighter, and the brightest part of the sky was the strip
// right over the horizon.
uniform float mid_gain = 4.0;
// TERRALUX: the colour under the horizon, which only the ambient light ever sees - the light
// the ground throws back up. VESTILUX kept it blue (a warm one turned its snow's shade red);
// on soil a blue one turned every face of a rock that looks sideways navy (look1128 1c).
uniform vec3 below : source_color = vec3(0.16, 0.25, 0.54);

float ridge(float az, float k) {
	return 0.5 + 0.22 * sin(az * 3.0 + k) + 0.15 * sin(az * 7.0 + 1.7 * k)
			+ 0.08 * sin(az * 17.0 + 2.3 * k) + 0.05 * sin(az * 41.0 + 0.7 * k);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 sd = LIGHT0_ENABLED ? normalize(LIGHT0_DIRECTION) : vec3(0.0, 0.3, -1.0);
	float el = asin(clamp(d.y, -1.0, 1.0));
	float az = atan(d.x, d.z);
	// how far round from the sun, on the horizon: 1 facing it, 0 opposite
	vec2 dh = normalize(d.xz + vec2(1e-5));
	vec2 sh = normalize(sd.xz + vec2(1e-5));
	// clamped: dot() of two unit vectors can come out a hair under -1, and pow() of a negative is NaN -
	// one NaN texel in the sky's radiance cubemap turned every lit surface black for some sun directions
	float face = clamp(mix(0.5, 0.5 + 0.5 * dot(dh, sh), sun_side), 0.0, 1.0);
	vec3 hz = mix(horizon_away, horizon_sun, pow(face, 1.6));
	float up = clamp(el / 1.5708, 0.0, 1.0);
	// the zenith colour is the darkest of the sky; half way up it is about twice as bright (the
	// clear blue of an evening sky), so the light the sky casts on a shade is blue, not mauve
	vec3 c = mix(hz, zenith * mix(mid_gain, 1.0, up), pow(up, gradient_pow));
	// hills: two ranges, the far one lighter (more air in front of it). The foot of a range
	// is behind the horizon, so the darkening it lays on the sky carries on down past the
	// horizon - `elh` holds the elevation at 0 there. Cut at the horizon instead, the sky
	// below it stood a full step brighter than the sky above, and the two of them with the
	// fogged far field between them read as a pale band along the horizon (look1128 1d).
	float elh = max(el, 0.0);
	float far_h = radians(hills_far_deg) * ridge(az, 0.0);
	float near_h = radians(hills_near_deg) * ridge(az * 1.3, 4.1);
	float hpx = 0.0015;
	float in_far = 1.0 - smoothstep(far_h - hpx, far_h + hpx, elh);
	float in_near = 1.0 - smoothstep(near_h - hpx, near_h + hpx, elh);
	vec3 shade = hz * vec3(0.78, 0.8, 0.9);
	c = mix(c, mix(hz, shade, 0.5), in_far * hills_far_mix * 2.0);
	c = mix(c, shade, in_near * hills_near_mix);
	if (el <= -0.002) {
		// below the horizon: the horizon's own colour where the eye can meet it (the far
		// field is fogged into it), turning to a dim warm brown lower down. Nothing in view
		// is ever drawn there, but the ambient light is integrated over it.
		c = mix(c, below, smoothstep(-0.1, -0.4, el));
	}
	// the sun's glow on the sky, then the disc
	float cs = max(dot(d, sd), 0.0);
	c += sun_tint * pow(cs, 64.0) * 0.6 * halo * 0.5;
	// the wide glow is left out of the light the sky casts (the cubemap pass): it is what the
	// eye sees round a low sun through the haze, and integrated over the sky it turned every
	// shade on the snow warm
	if (AT_CUBEMAP_PASS == false) {
		c += sun_tint * pow(cs, 8.0) * 0.35 * halo * 0.5;
		float disc = smoothstep(cos(radians(0.55)), cos(radians(0.45)), cs);
		c += sun_tint * disc * sun_disc;
	}
	COLOR = c * sky_energy;
}
