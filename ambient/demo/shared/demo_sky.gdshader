shader_type spatial;
render_mode cull_front, unshaded, shadows_disabled;

// The demo's sky: one gradient on the inside of a big sphere (demo only). Not a Sky
// resource: on the Compatibility renderer a Sky leaks its textures when the window
// closes, and PASS.md C1 counts every error line. Dark on purpose: a light shaft only
// reads against something darker than itself.
// Opaque with depth (step 2b): `depth_draw_never` moved the dome into the transparent
// pass, where its origin (6 m away) sorted it in front of a shaft 9 m away and the dome
// covered the beam wherever the sky showed between the trunks.

uniform vec4 sky_top : source_color = vec4(0.02, 0.025, 0.04, 1.0);
uniform vec4 sky_horizon : source_color = vec4(0.07, 0.08, 0.1, 1.0);
uniform float falloff = 0.42;

varying vec3 v_local;

void vertex() {
	v_local = VERTEX;
}

void fragment() {
	float h = clamp(normalize(v_local).y, 0.0, 1.0);
	float k = 1.0 - pow(1.0 - h, max(1.0 / max(falloff, 0.01), 0.1));
	ALBEDO = mix(sky_horizon.rgb, sky_top.rgb, clamp(k, 0.0, 1.0));
}
