shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// The studio sweep (LOOK_STUDIO, kit v12, 2026-10-31 look_1031 A): one seamless surface, the floor
// curving up into the back wall, in a dark satin grey. No pattern and no texture: the premium look
// comes from smooth light falling off over it. A soft brighter pool on the floor round the subject
// and the wall darkening as it rises keep the eye in the middle. In Forward+ the floor also gets
// screen-space reflections (the stage turns SSR on); Mobile and Compatibility have no SSR, so the
// floor there is a little glossier (`gloss_no_ssr`) and the pool a little stronger, so the subject
// still stands on a sheen.
// Colour spaces as demo_flagstone.gdshader: worked in linear light, handed back as the renderer
// reads it.
// Generated from WS/shared/demo_kit/demo_studio.gdshader by tools/vfxpack/demo_kit_sync.py
// (DEMO_KIT_VERSION 12).

uniform vec4 base_color : source_color = vec4(0.11, 0.11, 0.12, 1.0);
// The wall far up, and the floor far from the subject, sink toward this.
uniform vec4 far_color : source_color = vec4(0.035, 0.036, 0.042, 1.0);
// The pool round `pool_centre` (world xz), its radius in metres and its strength.
uniform vec3 pool_centre = vec3(0.0, 0.0, 0.0);
uniform float pool_radius = 3.2;
uniform float pool_gain = 0.35;
// Height (metres) over which the wall darkens to far_color, and the floor's fall-off distance.
uniform float wall_fade = 6.0;
uniform float floor_fade = 9.0;
uniform float roughness_base = 0.32;
uniform float gloss_no_ssr = 0.08;
uniform float specular_base = 0.5;

varying vec3 v_w;

vec3 ds_to_linear(vec3 c) {
	c = max(c, vec3(0.0));
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, step(c, vec3(0.04045)));
}

vec3 ds_to_srgb(vec3 c) {
	c = max(c, vec3(0.0));
	return mix(1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, c * 12.92, step(c, vec3(0.0031308)));
}

vec3 ds_uniform(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return ds_to_linear(c);
#else
	return c;
#endif
}

vec3 ds_albedo(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return ds_to_srgb(c);
#else
	return c;
#endif
}

void vertex() {
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 base = ds_uniform(base_color.rgb);
	vec3 far = ds_uniform(far_color.rgb);
	float r = length(v_w.xz - pool_centre.xz);
	float extra = 0.0;
	float rough = roughness_base;
#if CURRENT_RENDERER != RENDERER_FORWARD_PLUS
	extra = 0.12;
	rough = max(roughness_base - gloss_no_ssr, 0.05);
#endif
	// A smooth (Gaussian) pool: no visible edge anywhere.
	float pool = exp(-(r * r) / (pool_radius * pool_radius)) * (pool_gain + extra);
	float sink = max(smoothstep(0.0, wall_fade, v_w.y), smoothstep(pool_radius, floor_fade, r) * 0.7);
	vec3 c = mix(base, far, sink) * (1.0 + pool);
	ALBEDO = ds_albedo(c);
	// Only the floor is glossy: the cove is a concave mirror, and its upside-down reflections of a
	// rising plume showed as streaks hanging from the top of the frame.
	ROUGHNESS = mix(rough, 1.0, smoothstep(0.02, 0.5, v_w.y));
	SPECULAR = specular_base;
}
