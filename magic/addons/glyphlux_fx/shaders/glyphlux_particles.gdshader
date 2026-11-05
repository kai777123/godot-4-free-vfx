shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// GLYPHLUX's shared particles (step 7): sparks, motes, ash, smoke and soft light blobs for every
// 3D node - the secondary motion the runes, bolts, impacts, circles and auras had none of.
// The mesh is a static list of quads (GlyphluxMeshes.puffs / surface_points); every position is
// solved here from the quad's random numbers and the clock, so the CPU does no per-particle work.
//
// Spawn `shape`:
//   0 point     the node's origin (plus `origin`)
//   1 sphere    inside a ball of `shape_r`
//   2 disc      on the node's XZ plane, out to `shape_r` (`shape_inner` keeps the middle empty)
//   3 surface   VERTEX / NORMAL are points on a host mesh (GlyphluxMeshes.surface_points), UV2.x
//               the geodesic distance from the hit: a point only spawns once the rune's front has
//               reached it (start_t + UV2.x / front_speed) and before the purge has burned it
//   4 path      along a bolt's flight: a quadratic curve p_from -> p_ctrl -> p_to between
//               fire_t and fire_t + flight (world space; the layer sits at the world origin)
// `mode` 0 loops (each quad is reborn every life; `level` 0..1 thins them out), 1 is a one-shot
// burst `age` seconds old.
// `kind`: 0 spark (a streak stretched along its velocity, white-hot then the school's colour),
// 1 mote (a soft twinkling dot), 2 ash (a dark ragged flake with an ember rim), 3 smoke (an eroded
// fBm puff with fake lighting), 4 glow (a soft blob of light), 5 flare (a 4-ray star, for flashes).
// Premultiplied: rgb is light added, alpha is how much of the scene behind is covered. Light
// kinds keep their alpha low so overlapping sparks add up instead of turning into a white slab.

#include "res://addons/glyphlux_fx/shaders/glyphlux_noise.gdshaderinc"

uniform int mode: hint_range(0, 1) = 0;
uniform int shape: hint_range(0, 4) = 0;
uniform int kind: hint_range(0, 5) = 1;

uniform float sg_time = 0.0;
uniform float level: hint_range(0.0, 1.0) = 1.0;
uniform float age = -1.0;
uniform float seed = 0.0;

uniform vec3 origin = vec3(0.0);
uniform float shape_r = 0.3;
uniform float shape_inner = 0.0;
uniform float shape_h = 0.0;

// shape 3 (surface)
uniform float start_t = 1.0e9;
uniform float front_speed = 1.0;
uniform float reach = 1.0;
uniform float burn_edge = 1.0e9;
uniform float surf_life = 1.0e9;
// shape 4 (path)
uniform vec3 p_from = vec3(0.0);
uniform vec3 p_ctrl = vec3(0.0);
uniform vec3 p_to = vec3(0.0);
uniform float fire_t = 1.0e9;
uniform float flight = 1.0;
uniform float inherit = 0.3;

uniform float life_min = 0.6;
uniform float life_max = 1.2;
uniform float delay_spread = 0.0;
// 0 cone round emit_dir, 1 any direction, 2 the surface normal (shape 3) or outward (disc),
// 3 in toward `origin` (gathering; a speed of shape_r / life lands them on it)
uniform int dir_mode: hint_range(0, 3) = 0;
uniform vec3 emit_dir = vec3(0.0, 1.0, 0.0);
uniform float spread = 0.5;
uniform float speed_min = 0.5;
uniform float speed_max = 1.5;
uniform float drag = 1.0;
// Metres per second squared, downward. Negative rises.
uniform float gravity = 0.0;
uniform float turbulence = 0.0;
uniform float turb_freq = 2.0;
uniform float swirl = 0.0;
uniform float floor_y = -1.0e6;

uniform float size_start = 0.04;
uniform float size_end = 0.02;
// kind 0: seconds of motion drawn as the streak
uniform float streak = 0.04;
uniform float min_px = 1.5;
uniform float fade_in = 0.1;
uniform float fade_out = 0.35;
// Fraction of the life a spark stays white-hot.
uniform float hot_time = 0.25;
uniform float twinkle = 0.5;
uniform float spin = 0.6;

uniform vec4 col_core: source_color = vec4(1.0);
// k45 (10/22): how far the white-hot stage of sparks, motes and glow blobs leans to the school's
// colour (0 = white). Only the centre of an effect (the flare, the bolt and circle cores) is white.
uniform float white_mix: hint_range(0.0, 1.0) = 0.55;
uniform vec4 col_edge: source_color = vec4(0.55, 0.15, 0.75, 1.0);
uniform vec4 col_halo: source_color = vec4(0.4, 0.05, 0.55, 0.45);
uniform vec4 col_tint: source_color = vec4(0.03, 0.0, 0.05, 0.35);
uniform vec4 col_mote: source_color = vec4(0.8, 0.5, 0.95, 1.0);
uniform vec4 smoke_col: source_color = vec4(0.05, 0.03, 0.07, 1.0);
uniform float emission = 1.3;
uniform float glow_gain = 1.0;
uniform float intensity = 1.0;
// How far past 1.0 the hottest part goes (HDR: a WorldEnvironment glow blooms it; without
// glow the band structure still reads as light).
uniform float hdr = 2.0;
uniform float smoke_opacity = 0.45;
// Coloured light inside / under the smoke (kind 3).
uniform float smoke_glow = 0.35;
// Light kinds: how much they cover what is behind (0 = purely additive).
uniform float cover = 0.12;
// Step 7c: light kinds (0 spark, 1 mote, 4 glow, 5 flare) cool over their life through three
// steps - white core -> col_edge -> a deep shade of it (col_edge * deep_shift, DARK: indigo).
// 0 keeps the old colours (the marks, circles and auras leave it off).
uniform float ramp: hint_range(0.0, 1.0) = 0.0;
uniform vec3 deep_shift = vec3(0.35, 0.3, 0.8);
// This fraction of the sparks / motes burn as embers in `ember_col` instead (concept 01: the
// DARK bolt throws a few orange sparks among the violet ones).
uniform float ember_frac: hint_range(0.0, 1.0) = 0.0;
uniform vec4 ember_col: source_color = vec4(1.0, 0.45, 0.1, 1.0);
// kind 0: each spark's streak is this much longer or shorter than `streak` (0 = all the same),
// and its tail narrows to `1 - taper` of the head's width.
uniform float streak_var: hint_range(0.0, 1.0) = 0.0;
uniform float taper: hint_range(0.0, 1.0) = 0.0;

varying vec2 v_q;
varying float v_f;
varying float v_env;
varying float v_heat;
varying float v_ratio;
varying vec4 v_r;
varying vec2 v_up;
varying float v_ember;

vec3 sg_rand_dir(float a, float b) {
	float u = a * 2.0 - 1.0;
	float t = b * 6.2831853;
	float s = sqrt(max(1.0 - u * u, 0.0));
	return vec3(s * cos(t), u, s * sin(t));
}

vec3 sg_curl3(vec3 p) {
	return vec3(sg_value3(p), sg_value3(p + vec3(31.4, 7.7, 2.9)), sg_value3(p + vec3(5.1, 47.3, 13.7))) * 2.0 - 1.0;
}

// Life colour (ramp): h 1 = just born, 0 = about to die.
vec3 sg_life_col(float h, float ember) {
	if (ember > 0.5) {
		vec3 c = mix(ember_col.rgb * vec3(0.55, 0.25, 0.2), ember_col.rgb * 1.2, smoothstep(0.15, 0.55, h));
		return mix(c, vec3(1.0, 0.85, 0.55) * hdr, smoothstep(0.7, 0.95, h));
	}
	vec3 deep = col_edge.rgb * deep_shift;
	vec3 c = mix(deep * 0.85, col_edge.rgb * 1.25, smoothstep(0.15, 0.55, h));
	return mix(c, mix(col_core.rgb, col_edge.rgb * 1.25, white_mix) * hdr, smoothstep(0.68, 0.95, h));
}

vec3 sg_bez(float k) {
	vec3 a = mix(p_from, p_ctrl, k);
	vec3 b = mix(p_ctrl, p_to, k);
	return mix(a, b, k);
}

void vertex() {
	vec4 r = CUSTOM0;
	v_r = r;
	v_up = vec2(0.0, 1.0);
	v_ember = step(sg_hash11(r.x * 91.7 + r.w * 13.3 + 0.5), ember_frac);
	float s = (length(MODEL_MATRIX[0].xyz) + length(MODEL_MATRIX[1].xyz) + length(MODEL_MATRIX[2].xyz)) / 3.0;
	float idx = shape == 3 ? UV2.y : r.x * 997.0 + r.w * 131.0;
	vec4 h = vec4(sg_hash11(idx * 1.73 + seed), sg_hash11(idx * 2.51 + seed * 1.9 + 7.0), sg_hash11(idx * 3.89 + seed * 0.7 + 13.0), sg_hash11(idx * 5.11 + seed * 2.3 + 19.0));
	float life = mix(life_min, life_max, r.z);
	float t;
	float f;
	float alive;
	float birth;
	float key = idx;
	if (mode == 0) {
		float ph = sg_time / max(life, 0.01) + r.y;
		float cyc = floor(ph);
		f = fract(ph);
		t = f * life;
		birth = sg_time - t;
		key = idx * 7.919 + cyc * 0.6173;
		float gate = sg_hash11(key * 3.3 + seed);
		alive = smoothstep(gate - 0.08, gate + 0.02, level);
	} else {
		t = age - r.y * delay_spread;
		f = t / max(life, 0.001);
		birth = age - t;
		alive = (age >= 0.0 && t >= 0.0 && f < 1.0) ? 1.0 : 0.0;
	}
	vec4 hk = vec4(sg_hash11(key * 1.31 + seed + 3.0), sg_hash11(key * 2.17 + seed + 5.0), sg_hash11(key * 4.43 + seed + 11.0), sg_hash11(key * 6.07 + seed + 17.0));

	vec3 local0 = origin;
	vec3 n_local = emit_dir;
	vec3 inh = vec3(0.0);
	if (shape == 1) {
		local0 += sg_rand_dir(hk.x, hk.y) * shape_r * pow(hk.z, 0.33);
	} else if (shape == 2) {
		float a = hk.y * 6.2831853;
		float rr = mix(shape_inner, shape_r, sqrt(hk.x));
		local0 += vec3(cos(a) * rr, (hk.z - 0.5) * shape_h, sin(a) * rr);
		n_local = normalize(vec3(cos(a), 0.0, sin(a)));
	} else if (shape == 3) {
		local0 = VERTEX;
		n_local = NORMAL;
		float arrive = start_t + UV2.x / max(front_speed, 0.0001);
		alive *= step(arrive, birth) * step(UV2.x, reach) * step(UV2.x, burn_edge) * step(birth, arrive + surf_life);
	} else if (shape == 4) {
		float k = clamp((birth - fire_t) / max(flight, 0.001), 0.0, 1.0);
		local0 = sg_bez(k);
		vec3 tan_v = (sg_bez(min(k + 0.02, 1.0)) - sg_bez(max(k - 0.02, 0.0))) / max(flight * 0.04, 0.0001);
		inh = tan_v * inherit;
		alive *= step(fire_t, birth) * step(birth, fire_t + flight);
		n_local = normalize(tan_v + vec3(0.0, 0.0001, 0.0));
	}
	vec3 p0 = (MODEL_MATRIX * vec4(local0, 1.0)).xyz;
	vec3 n_w = normalize((MODEL_MATRIX * vec4(n_local, 0.0)).xyz + vec3(0.0, 0.00001, 0.0));
	vec3 rd = sg_rand_dir(hk.z, hk.w);
	vec3 dir;
	if (dir_mode == 1) {
		dir = rd;
	} else if (dir_mode == 3) {
		vec3 c0 = (MODEL_MATRIX * vec4(origin, 1.0)).xyz;
		dir = normalize(c0 - p0 + rd * 0.0001);
	} else if (dir_mode == 2) {
		dir = normalize(n_w + rd * spread);
	} else {
		vec3 ed = shape == 4 ? -n_w : normalize((MODEL_MATRIX * vec4(emit_dir, 0.0)).xyz + vec3(0.0, 0.00001, 0.0));
		dir = normalize(ed + rd * spread);
	}
	float spd = mix(speed_min, speed_max, h.w) * s;
	vec3 v0 = dir * spd + inh;
	float tt = max(t, 0.0);
	float dd = drag > 0.0001 ? (1.0 - exp(-drag * tt)) / drag : tt;
	vec3 up = vec3(0.0, 1.0, 0.0);
	vec3 p = p0 + v0 * dd - up * gravity * s * 0.5 * tt * tt;
	vec3 vel = v0 * exp(-drag * tt) - up * gravity * s * tt;
	if (turbulence > 0.0) {
		vec3 tq = p0 * turb_freq / max(s, 0.001) + vec3(0.0, -sg_time * turb_freq * 0.4, 0.0) + h.xyz * 11.0;
		p += sg_curl3(tq) * turbulence * s * tt;
		vel += sg_curl3(tq + 3.7) * turbulence * s;
	}
	if (swirl != 0.0) {
		vec3 c0 = (MODEL_MATRIX * vec4(origin, 1.0)).xyz;
		vec3 off = p - c0;
		float ang = swirl * tt;
		float ca = cos(ang);
		float sa = sin(ang);
		p = c0 + vec3(off.x * ca - off.z * sa, off.y, off.x * sa + off.z * ca);
	}
	v_f = clamp(f, 0.0, 1.0);
	// A smoke puff is a camera-facing disc: with only its centre held above the floor, its lower
	// half sank into the ground and the depth test cut it off in a hard line (step 7b, the DARK
	// pool round the feet). Hold smoke up by 40 % of its size; its soft edge fades below that.
	float lift = kind == 3 ? mix(size_start, size_end, v_f) * s * 0.4 : 0.01;
	p.y = max(p.y, floor_y + lift);
	v_heat = 1.0 - smoothstep(0.0, max(hot_time, 0.001), v_f);
	float env = alive * smoothstep(0.0, max(fade_in, 0.001), v_f) * (1.0 - smoothstep(1.0 - fade_out, 1.0, v_f));

	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 to_cam = cam - p;
	float dist = max(length(to_cam), 0.001);
	vec3 nrm = to_cam / dist;
	float px = 2.0 / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y) * dist;
	float sz = mix(size_start, size_end, v_f) * s * mix(0.7, 1.3, h.x);
	float w = max(sz, px * min_px);
	env *= clamp(sz / w, 0.2, 1.0);
	v_env = env;
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 vup = INV_VIEW_MATRIX[1].xyz;
	vec2 c = UV * 2.0 - 1.0;
	vec3 offs;
	v_ratio = 1.0;
	if (kind == 0) {
		float vl = length(vel);
		vec3 vd = vl > 0.0001 ? vel / vl : up;
		vec3 along = vd - nrm * dot(vd, nrm);
		float al = length(along);
		along = al > 0.001 ? along / al : vup;
		vec3 side = normalize(cross(along, nrm));
		float sv = mix(1.0 - streak_var, 1.0 + streak_var * 1.5, sg_hash11(r.y * 57.3 + r.z * 3.1));
		float len = max(vl * streak * sv * al, w);
		v_ratio = (len + w) / w;
		vec3 ctr = p - along * len * 0.5;
		offs = (ctr - p) + along * c.y * (len + w) * 0.5 + side * c.x * w * 0.5;
	} else {
		float ang = h.y * 6.2831853 + spin * tt * (h.z * 2.0 - 1.0);
		float ca = cos(ang);
		float sa = sin(ang);
		vec2 rc = vec2(c.x * ca - c.y * sa, c.x * sa + c.y * ca);
		offs = right * rc.x * w + vup * rc.y * w;
		vec2 wu = vec2(dot(up, right), dot(up, vup));
		v_up = vec2(wu.x * ca + wu.y * sa, -wu.x * sa + wu.y * ca);
	}
	v_q = c;
	vec3 wp = env > 0.0 ? p + offs : vec3(0.0, -1.0e5, 0.0);
	if (any(isnan(wp)) || any(isinf(wp)) || isnan(env) || isnan(v_ratio) || isinf(v_ratio)) {
		wp = vec3(0.0, -1.0e5, 0.0);
		v_env = 0.0;
		v_ratio = 1.0;
	}
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wp, 1.0);
}

void fragment() {
	float gain = emission * glow_gain * intensity;
	vec2 q = v_q;
	vec3 rgb = vec3(0.0);
	float a = 0.0;
	if (kind == 0) {
		// Capsule with a hot head (UV.y 1 = leading end).
		vec2 qq = vec2(q.x, q.y * v_ratio);
		qq.y = max(abs(qq.y) - max(v_ratio - 1.0, 0.0), 0.0);
		float hp = q.y * 0.5 + 0.5;
		qq.x /= mix(1.0 - taper, 1.0, hp);
		float d = length(qq);
		float m = exp(-d * d * 3.0) * (1.0 - smoothstep(0.75, 1.0, d));
		float head = mix(0.45, 1.0, hp);
		vec3 hot = mix(col_edge.rgb, mix(col_core.rgb, col_edge.rgb * 1.25, white_mix) * hdr, v_heat * 0.85 + pow(m, 4.0) * 0.4);
		if (ramp > 0.5 || v_ember > 0.5) {
			// White-hot while hot_time lasts, then the school's colour, then deep as it dies; the
			// filament's middle stays a step hotter than its edge.
			float h = clamp(mix(0.6, 1.0, v_heat) - v_f * 0.55 + pow(m, 4.0) * 0.15, 0.0, 1.0);
			hot = sg_life_col(h, v_ember);
		}
		rgb = hot * gain * m * head * 1.4;
		a = m * cover;
	} else if (kind == 1) {
		float d = length(q);
		float tw = mix(1.0, 0.45 + 0.55 * sin(sg_time * (7.0 + 6.0 * v_r.w) + v_r.x * 40.0), twinkle);
		float m = exp(-d * d * 7.0) * (1.0 - smoothstep(0.8, 1.0, d));
		float core = exp(-d * d * 30.0);
		float soft = exp(-d * d * 2.2) * (1.0 - smoothstep(0.7, 1.0, d));
		rgb = (col_mote.rgb * m + mix(col_core.rgb, col_mote.rgb, white_mix) * core * hdr * 0.6 + col_halo.rgb * soft * 0.35) * gain * tw;
		if (ramp > 0.5 || v_ember > 0.5) {
			float h = 1.0 - v_f;
			rgb = (sg_life_col(h * 0.85, v_ember) * m + sg_life_col(min(h + 0.3, 1.0), v_ember) * core * 0.6 + col_edge.rgb * deep_shift * soft * 0.35) * gain * tw;
		}
		a = m * cover;
	} else if (kind == 2) {
		// A flake: a ragged polygon from angular noise, dark, its rim still glowing early on.
		float ang = atan(q.y, q.x + 1e-7);
		float rr = 0.55 + 0.35 * sg_value3(vec3(cos(ang) * 1.6 + v_r.x * 9.0, sin(ang) * 1.6, v_r.y * 7.0));
		float d = length(q) / rr;
		float m = 1.0 - smoothstep(0.85, 1.0, d);
		float rim = smoothstep(0.55, 0.95, d) * m * (1.0 - v_f) * 0.8;
		rgb = col_tint.rgb * 0.5 * m + col_edge.rgb * gain * rim * 0.7;
		a = m * 0.9;
	} else if (kind == 3) {
		vec3 nc = vec3(q * 1.5 + v_r.xy * 9.0, v_r.z * 7.0 + sg_time * 0.3);
		vec2 warp = vec2(sg_value3(nc * 0.9), sg_value3(nc * 0.9 + 7.3)) - 0.5;
		vec2 qw = q + warp * 0.7;
		float n = sg_fbm3(nc + vec3(warp * 1.5, 0.0), 3);
		float d = length(qw);
		float base = smoothstep(0.0, 0.5, clamp(1.0 - d, 0.0, 1.0));
		float v = base * (0.25 + n * 1.25);
		float th = 0.22 + 0.45 * v_f;
		float dens = smoothstep(th, th + 0.55, v);
		// Fake light from above: the top of a puff is paler, its underside darker and lit by the
		// school's colour from the glow beneath it.
		vec3 nq = vec3(qw, sqrt(max(1.0 - d * d, 0.0)));
		float lit = clamp(dot(nq, normalize(vec3(v_up, 0.6))) * 0.5 + 0.5, 0.0, 1.0);
		vec3 sm = smoke_col.rgb * mix(0.55, 1.6, lit) * (0.7 + 0.6 * n);
		vec3 under = col_edge.rgb * gain * smoke_glow * (1.0 - lit) * (0.5 + n);
		float sa = dens * smoke_opacity;
		rgb = (sm + under) * sa;
		a = sa;
	} else if (kind == 4) {
		float d = length(q);
		float m = exp(-d * d * 3.5) * (1.0 - smoothstep(0.85, 1.0, d));
		float core = exp(-d * d * 18.0);
		rgb = (col_edge.rgb * m + mix(col_core.rgb, col_edge.rgb * 1.25, white_mix) * core * hdr * 0.5) * gain;
		if (ramp > 0.5) {
			rgb = (sg_life_col((1.0 - v_f) * 0.7, v_ember) * m + sg_life_col(1.0 - v_f, v_ember) * core * 0.5) * gain;
		}
		a = m * cover;
	} else {
		float d = length(q);
		float ang = atan(q.y, q.x + 1e-7) + v_r.x * 3.0;
		float rays = pow(abs(cos(ang * 2.0)), 40.0) * (1.0 - smoothstep(0.0, 1.0, d));
		float core = exp(-d * d * 22.0);
		float halo = exp(-d * 4.0) * 0.5;
		rgb = (col_core.rgb * hdr * (core + rays * 0.8) + col_edge.rgb * halo) * gain;
		if (ramp > 0.5) {
			rgb = (sg_life_col(1.0 - v_f * 0.6, v_ember) * (core + rays * 0.8) + sg_life_col((1.0 - v_f) * 0.6, v_ember) * halo) * gain;
		}
		a = (core * 0.5 + halo * 0.2) * cover * 3.0;
	}
	// A NaN or infinite pixel turns into a white disc under WorldEnvironment glow (step 7, first
	// glow capture: every spark streak had one). Checked on what is actually written.
	vec3 o_rgb = rgb * v_env;
	float o_a = a * v_env;
	if (any(isnan(o_rgb)) || any(isinf(o_rgb)) || isnan(o_a) || isinf(o_a)) {
		o_rgb = vec3(0.0);
		o_a = 0.0;
	}
	ALBEDO = sg_safe3(max(o_rgb, vec3(0.0)));
	ALPHA = sg_safe1(clamp(o_a, 0.0, 1.0));
}
