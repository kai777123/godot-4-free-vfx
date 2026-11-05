// The light stage of the web demo's first load (demo_stage.gd, lite_start): one unshaded
// shader that every stage mesh shares until the real materials come back. A browser builds a
// WebGL program per lit, shadowed material version, about a second each; an unshaded shader
// is one cheap program however many meshes use it (measured 2026-10-18, _dev/webprobe/floor).
// A little hand-made shading (a fixed key direction) keeps the statue, crate and wall readable
// as solids while it lasts. Never shipped as an effect: demo only.
shader_type spatial;
render_mode unshaded, cull_back;

uniform vec4 base_color : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform float gain = 0.62;

varying vec3 v_normal;

void vertex() {
	v_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 n = normalize(v_normal);
	float key = clamp(dot(n, normalize(vec3(-0.5, 0.75, 0.45))), 0.0, 1.0);
	ALBEDO = base_color.rgb * gain * (0.55 + 0.6 * key);
}
