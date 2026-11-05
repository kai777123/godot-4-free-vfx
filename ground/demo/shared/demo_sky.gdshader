shader_type spatial;
render_mode cull_front, unshaded, shadows_disabled, depth_draw_never;

// The demo's sky: one dark gradient on the inside of a big sphere. Demo only.
//
// **Not a `Sky` resource**: on the Compatibility renderer a Sky leaks its two textures
// when the window closes ("Texture with GL ID of 25: leaked 349524 bytes") and PASS.md C1
// counts every error line in a capture log. A sphere with a gradient on the inside costs
// one draw call, leaks nothing, and gives back the vertical gradient the flat BG_COLOR
// band had to give up (round 1 of the step 5 look pass: a flat brown band across the top
// of the frame was a third of why the sheet looked cheap next to the competitors').
//
// Dark on purpose. Everything this pack throws up - dust, rock, thrown soil - is a
// mid-value warm grey, and it can only read against something darker than itself.

// The two ends of the gradient. The horizon colour is the lower one.
uniform vec4 sky_top : source_color = vec4(0.020, 0.024, 0.034, 1.0);
uniform vec4 sky_horizon : source_color = vec4(0.072, 0.078, 0.092, 1.0);
// How quickly the horizon colour gives way to the top one, in sphere radii.
uniform float falloff = 0.42;

varying vec3 v_local;

void vertex() {
	v_local = VERTEX;
}

void fragment() {
	// Height on the sphere, 0 at the horizon and 1 straight up. Everything below the
	// horizon is hidden by the floor anyway, so the lower half just keeps the horizon
	// colour and the band behind a shard standing on the skyline stays even.
	float h = clamp(normalize(v_local).y, 0.0, 1.0);
	float k = 1.0 - pow(1.0 - h, max(1.0 / max(falloff, 0.01), 0.1));
	ALBEDO = mix(sky_horizon.rgb, sky_top.rgb, clamp(k, 0.0, 1.0));
}
