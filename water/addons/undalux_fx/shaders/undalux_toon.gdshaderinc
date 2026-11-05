// Stylised-water helpers. 2026-10-19, user's verdict at the workbench on the pre-polish 3D
// (STATE.md "方針変更"): photoreal water is not what this pack is for - it should read as
// GAME water. Strong cyan-to-blue, white highlights and white edges, a shape you can read
// at 640 px, 2-4 flat tones rather than a continuous gradient.
//
// Every water layer that draws a surface - the jet's ribbon, the pour's sheet - runs its shading through these two calls so the whole pack is banded
// the same way and one change of taste is one change here.

#include "res://addons/undalux_fx/shaders/undalux_noise.gdshaderinc"

// Snaps 0..1 to `steps` flat levels, with `soft` of cross-fade at each step so the bands
// do not crawl with the noise and do not alias at 640 px. steps <= 1 leaves it alone.
float ud_band(float value, float steps, float soft) {
	if (steps <= 1.0) {
		return clamp(value, 0.0, 1.0);
	}
	float v = clamp(value, 0.0, 1.0) * steps;
	float i = floor(v);
	float f = v - i;
	return clamp((i + smoothstep(0.5 - soft, 0.5 + soft, f)) / steps, 0.0, 1.0);
}

// The pack's water ramp: `t` 0 = the deep body colour, 1 = white foam, banded into `steps`
// flat tones. The middle band is pushed toward a saturated cyan so the water never greys
// out between its dark and its white (the "pale pane" the rebuild is getting rid of).
vec3 ud_water_ramp(vec3 body, vec3 foam, float t, float steps) {
	float b = ud_band(t, steps, 0.09);
	// Measured, not guessed (step 7a round 10): these layers are `unshaded`, so what is
	// written here is a LINEAR colour that still goes through FILMIC. Filmic's toe lifts a
	// small channel a long way - a linear red of 0.165 comes out of the pipe at sRGB 0.53 -
	// so a colour that looks like a strong cyan in the inspector reaches the screen as pale
	// blue-grey. Round 4-9 kept re-tuning the ramp without knowing that and kept getting
	// white water. Red has to be pushed nearly to zero in LINEAR for the cyan to survive.
	vec3 deep = vec3(body.r * 0.1, body.g * 0.3, body.b * 0.5);
	vec3 mid = clamp(vec3(body.r * 0.18, body.g * 0.9, body.b * 1.5), vec3(0.0), vec3(1.0));
	vec3 col = mix(deep, mid, smoothstep(0.0, 0.55, b));
	col = mix(col, foam, smoothstep(0.55, 1.0, b));
	return col;
}
