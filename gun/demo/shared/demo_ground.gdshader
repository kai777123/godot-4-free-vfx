shader_type spatial;
render_mode specular_schlick_ggx;
// Demo only: the floor of the MUZZLUX demo stages. Three looks, chosen by `look`:
//   0 DIM_RANGE     a dark concrete range floor with lane lines
//   1 NIGHT_STREET  wet asphalt with a faint sheen, so warm lamps have something to pool on
//   2 WHITE_ROOM    a pale painted floor - the look that proves a muzzle flash still reads
// A plain StandardMaterial3D would do, but then the three looks would need three materials
// and the demo could not cross-fade between them in one frame.

uniform int look = 0;
uniform float fade_radius = 46.0;

varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	vec2 p = v_world.xz;
	float grain = noise(p * 2.6) * 0.6 + noise(p * 11.0) * 0.4;
	vec3 base;
	float rough;
	float metal = 0.0;
	if (look == 1) {
		// Wet asphalt: darker, and smooth enough to catch the lamps.
		base = mix(vec3(0.045, 0.047, 0.055), vec3(0.085, 0.088, 0.1), grain);
		float wet = smoothstep(0.45, 0.85, noise(p * 0.7));
		rough = mix(0.62, 0.17, wet);
		metal = 0.08 * wet;
	} else if (look == 2) {
		// The bright white-walled room. Deliberately pale, but not pure white: a flash has
		// to be brighter than the floor or the dark-edge requirement cannot be met.
		base = mix(vec3(0.6, 0.6, 0.62), vec3(0.72, 0.72, 0.74), grain);
		rough = 0.78;
	} else {
		// Dim indoor range: dark grey concrete with lane lines every four metres.
		base = mix(vec3(0.075, 0.077, 0.085), vec3(0.13, 0.132, 0.14), grain);
		float lane = smoothstep(0.06, 0.0, abs(fract(p.x / 4.0 + 0.5) - 0.5) * 4.0);
		base = mix(base, vec3(0.3, 0.29, 0.26), lane * 0.55);
		rough = 0.88;
	}
	// The plane is 180 m across. Fading the albedo towards the far colour (rather than the
	// alpha) keeps the floor opaque, so it never sorts in front of an effect quad.
	float edge = 1.0 - smoothstep(fade_radius * 0.5, fade_radius, length(p));
	ALBEDO = mix(base * 0.35, base, edge);
	ROUGHNESS = rough;
	METALLIC = metal;
}
