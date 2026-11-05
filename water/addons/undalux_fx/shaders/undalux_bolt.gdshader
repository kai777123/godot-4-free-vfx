// Water bolt / lance / orb / bubble: one piece of water flying from a shot's start to its
// end point, a wisp of mist and a fine spray of drops trailing behind. One mesh of
// UD_MAX_SHOTS groups of (1 core + 1 mist wisp + UD_SPRAY drops), so several shots fired close
// together each keep their own trail (UndaluxProjectile3D's shot slots).
//
// Step 27 (work desk k28, 10/20: "the flying water looks too much like an anime") took out the
// game-style bolt - an opaque saturated blue core in flat bands with a white highlight dot,
// five evenly spaced dots and a flat line behind it. Step 29 (desk k29, the user chose "B"):
// the core is aerated water - a whitish, milky see-through mass with air bubbles streaming back
// through it, a softly breathing edge, a brighter fresnel rim and a soft glint. It reads no
// screen or depth texture, so it looks the same on Forward+, Mobile and Compatibility. The
// shapes keep the four styles apart (PASS.md P1): BOLT a round drop, LANCE a slender spear,
// ORB a heavy wobbling ball, BUBBLE a skin with nothing inside. The impact splash and the wet
// mark are separate shaders. Step 27's clear, refracting version ("A") is in git (18cc10e)
// and in project/_dev/boltlook/.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_opaque, cull_disabled, shadows_disabled, fog_disabled;

#include "res://addons/undalux_fx/shaders/undalux_drops.gdshaderinc"

const int UD_MAX_SHOTS = 6;
// One core, one mist wisp and UD_SPRAY drops per shot (UndaluxProjectile3D.BOLT_QUADS = 16).
const int UD_SPRAY = 14;
const int UD_PER_SHOT = UD_SPRAY + 2;

uniform int seed = 1;
uniform float level = 1.0;
uniform float ux_time = 0.0;
uniform vec3 em_origin;
uniform vec3 em_x = vec3(1.0, 0.0, 0.0);
uniform vec3 em_y = vec3(0.0, 1.0, 0.0);
uniform vec3 em_z = vec3(0.0, 0.0, 1.0);
uniform vec4 ud_shot_start[UD_MAX_SHOTS];
uniform vec4 ud_shot_end[UD_MAX_SHOTS];
uniform float core_radius = 0.26;
uniform float core_stretch = 3.0;
uniform float core_shape = 0.0;
uniform float tail_gravity = 3.0;
uniform vec4 col_body : source_color = vec4(0.22, 0.52, 0.62, 0.55);
uniform vec4 col_foam : source_color = vec4(0.85, 0.95, 0.97, 1.0);
uniform float emission = 0.3;


varying float v_a;
// 0 spray drop, 1 core, 2 mist wisp.
varying float v_part;
varying float v_stretch;
// The quad's width / length axes on screen: (width.right, width.up, length.right, length.up).
varying vec4 v_axes;
// Screen UV per unit of the quad's half-width (x, y).
varying vec2 v_uv_per;
varying vec3 v_wp;
varying float v_rand;

bool ud_screen_axis() {
	return core_shape < 1.5 || core_shape > 2.5;
}

// Mist wisp length behind the core, in core radii, per style (BUBBLE drifts and leaves none).
float ud_wisp_len() {
	return core_shape < 0.5 ? 5.0 : (core_shape < 1.5 ? 7.0 : (core_shape < 2.5 ? 3.5 : 0.0));
}

void vertex() {
	int elem = int(round(VERTEX.x));
	int shot = elem / UD_PER_SHOT;
	int part = elem - shot * UD_PER_SHOT;
	vec4 st = ud_shot_start[shot];
	vec4 en = ud_shot_end[shot];
	float start_t = st.w;
	float travel = max(en.w, 0.05);
	vec3 start_w = em_origin + em_x * st.x + em_y * st.y + em_z * st.z;
	vec3 end_w = em_origin + em_x * en.x + em_y * en.y + em_z * en.z;
	vec3 travel_dir = normalize(end_w - start_w + vec3(0.0, 0.0001, 0.0));
	float t = ux_time - start_t;
	float u = clamp(t / travel, 0.0, 1.0);
	vec3 core_pos = mix(start_w, end_w, u);
	vec2 c = UV - 0.5;
	vec3 out_v = core_pos;
	float a = 0.0;
	v_stretch = 1.0;
	v_part = part == 0 ? 1.0 : (part == 1 ? 2.0 : 0.0);
	v_rand = ud_hash11(float(elem) * 1.71 + float(seed % 97));
	vec3 cam_r = INV_VIEW_MATRIX[0].xyz;
	vec3 cam_u = INV_VIEW_MATRIX[1].xyz;
	vec3 view_fwd = -INV_VIEW_MATRIX[2].xyz;
	vec3 width_axis = cam_r;
	vec3 stretch_axis = cam_u;
	float persp = 1.0 - PROJECTION_MATRIX[3][3];
	float half_w = core_radius;
	if (t >= 0.0 && t <= travel * 1.02 && level >= 0.004) {
		if (part <= 1) {
			stretch_axis = travel_dir - view_fwd * dot(travel_dir, view_fwd);
			stretch_axis = length(stretch_axis) > 0.05 ? normalize(stretch_axis) : cam_u;
			float stretch = core_stretch;
			vec3 centre = core_pos;
			float keep = 1.0;
			vec3 to_cam = INV_VIEW_MATRIX[3].xyz - core_pos;
			float cam_dist = max(length(to_cam), 0.001);
			if (ud_screen_axis()) {
				// Step 21/22: laid along the motion on screen; foreshortened near the lens.
				vec3 p_v = (VIEW_MATRIX * vec4(core_pos, 1.0)).xyz;
				vec3 d_v = (VIEW_MATRIX * vec4(travel_dir, 0.0)).xyz;
				vec2 scr = d_v.xy - persp * p_v.xy * (d_v.z / min(p_v.z, -0.05));
				float across = length(scr);
				if (across > 0.05) {
					stretch_axis = normalize(mat3(INV_VIEW_MATRIX) * vec3(scr, 0.0));
				}
				float near_lens = persp > 0.5 ? cam_dist / 3.0 : 1.0;
				stretch = mix(1.0, core_stretch, clamp(max(across, near_lens), 0.4, 1.0));
				if (core_shape < 0.5 && part == 0) {
					float pull = min(core_radius, cam_dist * 0.5);
					centre = core_pos + (persp > 0.5 ? to_cam / cam_dist : -view_fwd) * pull;
					keep = persp > 0.5 ? (cam_dist - pull) / cam_dist : 1.0;
				}
			}
			width_axis = normalize(cross(view_fwd, stretch_axis));
			if (part == 0) {
				out_v = centre + (width_axis * (c.x * core_radius) + stretch_axis * (c.y * core_radius * stretch)) * keep;
				half_w = core_radius * keep;
				v_stretch = stretch;
				a = level * (1.0 - smoothstep(0.92, 1.02, u));
			} else {
				// The mist wisp: from the middle of the core back along the flight, never longer
				// than the way it has come, fading near the lens like the spray.
				float back = core_radius * (stretch + ud_wisp_len());
				back = min(back, distance(core_pos, start_w) + core_radius);
				float wide = core_radius * (core_shape < 1.5 && core_shape > 0.5 ? 1.25 : 0.85);
				centre = core_pos - stretch_axis * back * 0.5;
				out_v = centre + width_axis * (c.x * wide * 2.0) + stretch_axis * (c.y * back);
				half_w = wide * 2.0;
				v_stretch = back / max(half_w, 0.0001);
				a = level * (1.0 - smoothstep(0.85, 1.02, u)) * smoothstep(0.0, 0.12, t)
					* smoothstep(1.1, 2.4, cam_dist) * (ud_wisp_len() > 0.0 ? 1.0 : 0.0);
			}
		} else {
			// Fine spray: many small drops of every size, shed at random points of the flight
			// (not one every so often), thrown back and out, falling.
			float idx = float(shot * UD_SPRAY + part);
			float fs = float(seed % 97) + float(shot) * 13.0;
			float stagger = pow(ud_hash11(idx * 1.31 + fs), 0.8) * travel * 0.92;
			float lat = ud_hash11(idx * 2.17 + fs + 5.0) - 0.5;
			vec3 drop_origin = mix(start_w, end_w, clamp(stagger / travel, 0.0, 1.0));
			float da = 0.0;
			float dsize = 0.0;
			float spd = core_shape > 2.5 ? 0.15 : 0.55;
			vec3 dpos = ud_drop(drop_origin, -travel_dir, 80.0, spd, tail_gravity,
				start_t + stagger, 0.42, idx, fs, ux_time, da, dsize);
			float big = ud_hash11(idx * 3.73 + fs + 1.0);
			// Mostly mist-fine, a few larger drops.
			float sz = min(core_radius, 0.26) * mix(0.05, 0.22, big * big * big) * dsize;
			dpos += width_axis * lat * core_radius * 0.6;
			out_v = dpos + cam_r * (c.x * sz * 2.0) + cam_u * (c.y * sz * 2.0);
			half_w = sz;
			a = level * da * mix(0.55, 0.9, big) * (core_shape > 2.5 && part > 4 ? 0.0 : 1.0);
			a *= smoothstep(1.1, 2.2, length(INV_VIEW_MATRIX[3].xyz - dpos));
			width_axis = cam_r;
			stretch_axis = cam_u;
		}
	}
	VERTEX = out_v;
	v_a = a;
	v_wp = out_v;
	v_axes = vec4(dot(width_axis, cam_r), dot(width_axis, cam_u), dot(stretch_axis, cam_r), dot(stretch_axis, cam_u));
	float depth = persp > 0.5 ? max(-(VIEW_MATRIX * vec4(out_v, 1.0)).z, 0.05) : 1.0;
	v_uv_per = vec2(PROJECTION_MATRIX[0][0], PROJECTION_MATRIX[1][1]) * 0.5 * half_w / depth;
}

// An uneven capsule (iq): head radius rh at y = head_y, tail radius rt h behind it. q in
// units of the quad's half-width, +y forward. Signed distance, < 0 inside.
float ud_capsule(vec2 q, float head_y, float h, float rh, float rt) {
	vec2 p = vec2(abs(q.x), head_y - q.y);
	if (h < rh - rt + 0.02) {
		return length(p) - rh;
	}
	float b = (rh - rt) / h;
	float k_a = sqrt(1.0 - b * b);
	float k = dot(p, vec2(-b, k_a));
	if (k < 0.0) {
		return length(p) - rh;
	}
	if (k > k_a * h) {
		return length(p - vec2(0.0, h)) - rt;
	}
	return dot(p, vec2(k_a, b)) - rh;
}

// The shape of the core for this style, in q (isotropic units). Returns the signed distance;
// `half_w` is the shape's half-width at this q.y (for the curvature of the fake normal).
float ud_core_sd(vec2 q, float stretch, out float half_w) {
	if (core_shape < 0.5) {
		// BOLT: a round drop with a short blunt tail.
		float h = clamp(1.25 * stretch - 1.0, 0.0, 0.8);
		float head_y = (h + 0.52 - 0.9) * 0.5;
		half_w = max(-ud_capsule(vec2(0.0, q.y), head_y, h, 0.9, 0.52), 0.05);
		return ud_capsule(q, head_y, h, 0.9, 0.52);
	} else if (core_shape < 1.5) {
		// LANCE: a slender spear of water - a rounded point at the front, thinning to nothing.
		float rh = 0.62;
		float rt = 0.06;
		float head_y = stretch - rh - 0.05;
		float h = max(2.0 * stretch - rh - rt - 0.15, 0.0);
		half_w = max(-ud_capsule(vec2(0.0, q.y), head_y, h, rh, rt), 0.03);
		return ud_capsule(q, head_y, h, rh, rt);
	} else if (core_shape < 2.5) {
		// ORB: a heavy ball that wobbles as it flies.
		float ph = ux_time * 11.0 + float(seed % 13);
		float w = 0.08 * sin(ph);
		vec2 e = q * vec2(1.0 + w, 1.0 - w) + vec2(0.0, 0.04 * sin(ph * 1.7 + atan(q.y, q.x) * 3.0));
		half_w = 0.88;
		return length(e) - 0.88;
	}
	// BUBBLE: a round skin.
	half_w = 0.9;
	return length(q) - 0.9;
}

void fragment() {
	if (v_a < 0.004) {
		discard;
	}
	vec2 d = (UV - 0.5) * 2.0;
	// Screen <-> quad frame.
	vec2 ax_w = v_axes.xy;
	vec2 ax_s = v_axes.zw;
	vec2 light_scr = normalize(vec2(-0.5, 0.85));
	vec2 light_q = vec2(dot(light_scr, ax_w), dot(light_scr, ax_s));
	vec3 tint_dir = col_body.rgb / max(max(col_body.r, col_body.g), max(col_body.b, 0.001));
	vec3 col = col_foam.rgb;
	float alpha = 0.0;

	if (v_part < 0.5) {
		// A spray drop: a tiny bead, brighter at its rim than in its middle.
		float r = length(d);
		float m = 1.0 - smoothstep(0.35, 1.0, r);
		col = mix(mix(vec3(1.0), tint_dir, 0.2), col_foam.rgb, 0.6);
		alpha = m * m * 0.75 * v_a;
		alpha *= 1.1;
		col = mix(col, vec3(1.0), 0.25);
	} else if (v_part > 1.5) {
		// The mist wisp: a soft, broken plume of spray left hanging in the air (the noise is
		// anchored in the world, so the quad slides forward through it).
		float along = d.y * 0.5 + 0.5;
		float w = mix(1.0, 0.32, along);
		float across = exp(-pow(d.x / w, 2.0) * 3.2);
		float ends = smoothstep(0.0, 0.45, along) * (1.0 - smoothstep(0.78, 1.0, along));
		float n = ud_fbm(v_wp * (2.2 / max(core_radius, 0.05)) + vec3(float(seed % 31)), 4);
		float wisp = smoothstep(0.3, 0.75, n);
		float dens = across * ends * mix(0.15, 1.0, wisp);
		col = mix(col_foam.rgb, vec3(1.0), 0.3);
		alpha = dens * 0.24 * v_a;
	} else {
		// The core.
		vec2 q = vec2(d.x, d.y * v_stretch);
		float hw;
		float sd = ud_core_sd(q, v_stretch, hw);
		// Aerated water has no clean edge: the outline breathes a little.
		float edge_n = ud_vnoise(vec3(q * 2.2, ux_time * 6.0 + v_rand * 9.0)) - 0.5;
		sd += edge_n * (core_shape > 2.5 ? 0.02 : 0.12);
		float aa = max(fwidth(sd), 0.002) * 1.2;
		float mask = 1.0 - smoothstep(-aa, aa, sd);
		if (mask < 0.004) {
			discard;
		}
		// Fake normal: outward along the gradient of the outline, curving like a tube/ball.
		float e = 0.02;
		float h_dummy;
		vec2 g = vec2(ud_core_sd(q + vec2(e, 0.0), v_stretch, h_dummy) - sd,
			ud_core_sd(q + vec2(0.0, e), v_stretch, h_dummy) - sd);
		g = length(g) > 0.00001 ? normalize(g) : vec2(0.0, 1.0);
		float s = clamp(1.0 + sd / hw, 0.0, 1.0);
		vec3 n = vec3(g * s, sqrt(max(1.0 - s * s, 0.0)));
		float thick = n.z;
		float fres = pow(1.0 - n.z, core_shape > 2.5 ? 4.5 : 3.0);
		vec3 l3 = normalize(vec3(light_q * 0.75, 0.66));
		vec3 hv = normalize(l3 + vec3(0.0, 0.0, 1.0));
		float spec = pow(max(dot(n, hv), 0.0), 38.0);
		// Light focused through the drop lands on its far side, just inside the rim.
		float focus = pow(max(dot(-g, light_q), 0.0), 2.0) * smoothstep(0.35, 0.8, s) * (1.0 - smoothstep(0.88, 1.0, s));
		// What a curved water surface reflects: a pale sky above, the dark ground below.
		float up_n = dot(g, vec2(ax_w.y, ax_s.y)) * 0.5 + 0.5;
		vec3 env = mix(col_foam.rgb * 0.5, col_foam.rgb * 1.0, smoothstep(0.2, 0.9, up_n));
		vec3 pale = mix(vec3(1.0), tint_dir, 0.3);
		float bubble = core_shape > 2.5 ? 1.0 : 0.0;
		float orb = core_shape > 1.5 && core_shape < 2.5 ? 1.0 : 0.0;
		// Thick water is a little more cyan; the bubble is a skin with nothing in it.
		float absorb = mix(0.35, 0.95, orb) * thick * (1.0 - bubble);

		// B: aerated water - whitish and milky, the scene showing through faintly; bubbles of
		// air streaming back through it, a softer rim.
		vec2 flow = q - vec2(0.0, -ux_time * 4.0);
		float foam_n = ud_fbm(vec3(flow * 2.6, v_rand * 7.0 + ux_time * 1.5), 3);
		float aer = smoothstep(0.35, 0.75, foam_n);
		vec3 milk = mix(pale, vec3(1.0), 0.2 + aer * 0.35);
		col = milk * (0.62 + 0.3 * thick);
		alpha = (mix(0.18, 0.03, bubble) + (0.2 + 0.15 * orb) * thick * (1.0 - bubble)) * mix(0.7, 1.2, aer);
		col = mix(col, env + vec3(0.12), clamp(fres * 1.1, 0.0, 1.0));
		alpha = mix(alpha, mix(0.7, 0.75, bubble), fres * 0.85);
		col = mix(col, vec3(1.0), clamp(spec * 0.6 + focus * 0.4, 0.0, 1.0));
		alpha += spec * 0.3 * (0.6 + emission * 1.3) + focus * 0.15;
		alpha *= mask;
		if (bubble > 0.5) {
			// A skin of water shows faint thin-film colours where it is seen edge-on.
			vec3 film = 0.5 + 0.5 * cos(UD_TAU * (fres * 1.3 + up_n * 0.4 + vec3(0.0, 0.33, 0.67)));
			col = mix(col, col * (0.7 + 0.6 * film), clamp(fres * 1.5, 0.0, 1.0) * 0.5);
		}
		// The LANCE's thin back end breaks into the mist rather than ending in a point.
		if (core_shape > 0.5 && core_shape < 1.5) {
			float back = clamp((q.y + v_stretch) / max(2.0 * v_stretch, 0.001), 0.0, 1.0);
			alpha *= smoothstep(0.0, 0.45, back);
		}
		alpha *= v_a;
	}
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// Compatibility blends in sRGB, where the same alpha reads thinner and greyer on a dark
	// stage than it does on Forward+ / Mobile: a little more of everything there.
	alpha *= v_part > 1.5 ? 1.4 : 1.25;
	col = mix(col, vec3(1.0), 0.1);
#endif
	if (alpha < 0.004) {
		discard;
	}
	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
