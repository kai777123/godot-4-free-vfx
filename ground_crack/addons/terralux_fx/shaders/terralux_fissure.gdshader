shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;

// TERRALUX: the floor splitting along a line (v1.1.0, SPEC_look_1128 section 2). One
// ribbon per live rip, lying on the ground and lifted out of the depth fight by tx_lift().
// The hit carries where the rip starts (position), which way it runs (yaw) and how long it
// is (size x `line_len`), so a node holds several rips in one draw call.
//
// The ribbon is a straight band; the crack is drawn inside it:
//   - the centre line runs straight and then steps (tx_kink, two scales), never a snake
//   - the width changes cell by cell, the two edges break separately, and chips are bitten
//     out of the edges as shallow shelves
//   - inside the mouth the view ray is traced down into the groove (terralux_groove): a wall
//     or the bottom, each with its own normal, lit in light() and shaded by the groove's own
//     lip; the sky the bottom still sees is its AO, so the dark comes from the light and not
//     from paint
//   - beside the mouth: the floor's edge broken into plates tipped a few degrees, and loose
//     clods of soil (`film`). There is no pale film or lit lip line any more.
// Sand, snow and ash do not open: a soft V-shaped trench, in the normal only.
// Quality 0 (Compatibility, or a LOW node) keeps the old colour mix: no parallax, no shade.

#include "res://addons/terralux_fx/shaders/terralux_noise.gdshaderinc"
#include "res://addons/terralux_fx/shaders/terralux_place.gdshaderinc"
#include "res://addons/terralux_fx/shaders/terralux_surfaces.gdshaderinc"
#include "res://addons/terralux_fx/shaders/terralux_look.gdshaderinc"
#include "res://addons/terralux_fx/shaders/terralux_groove.gdshaderinc"

// Length of a full-size rip in metres, and the width of the ribbon it is drawn in.
uniform float line_len = 8.0;
uniform float band_width = 1.6;
// Metres per second the tip runs along the line. 0 opens the whole rip at once.
uniform float line_speed = 7.0;
// Half width of the open groove, in metres.
uniform float rip_width = 0.3;
// How far the centre line wanders from straight, in metres.
uniform float rip_wobble = 0.5;
// Side cracks leaving the rip, 0 to turn them off.
uniform float rip_branch = 1.0;
// Multiplies the ground row's own crack depth.
uniform float depth_tint = 1.0;
// Clods of soil thrown out of the rip and left lying beside it (their density).
uniform float film = 0.8;
// Seconds the rip stays at full strength, and the fade after it.
uniform float linger = 6.0;
uniform float fade_out = 1.4;
// Light out of the open rip. 0 on soil: the ground does not glow.
uniform float glow = 0.0;

varying float v_t;
varying float v_alive;
varying float v_strength;
varying float v_sid;
varying float v_len;
varying float v_band;
varying vec3 v_world;
// the rip's own frame in view space: along, across, up
varying vec3 v_fwd_v;
varying vec3 v_side_v;
varying vec3 v_up_v;
// fragment -> light: where the point of the groove is, and the mouth around it
varying vec4 v_gp;     // u, z, half width -u side, half width +u side
varying float v_part;  // 0 floor, 1 wall, 2 bottom, 3 shelf, 4 soft trench
varying vec3 v_nl_v;   // the line's local across direction, view space
varying float v_rough;

// How far the groove's own frame may turn away from the straight band (tan of the angle).
const float TX_DC_MAX = 0.35;

// Linear between one hash per cell: a folded line (straight between the folds).
float tx_fold(float x, float seed) {
	float i = floor(x);
	float f = fract(x);
	return mix(tx_hash11(i * 1.37 + seed), tx_hash11((i + 1.0) * 1.37 + seed), f);
}

void vertex() {
	int slot = int(UV2.x + 0.5);
	float start = tx_hit_start(slot);
	float t = tx_since(start);
	float life = linger + fade_out;
	float len = line_len * tx_hit_size(slot);
	v_t = t;
	v_len = len;
	v_band = (band_width + 1.6 * rip_wobble) * tx_hit_size(slot);
	v_sid = float(tx_hit_surface(slot));
	v_strength = tx_hit_strength(slot) * tx_level;
	v_alive = (start > -900.0 && t >= 0.0 && t <= life) ? 1.0 : 0.0;
	vec3 hit = tx_hit_pos(slot);
	vec3 nrm = tx_hit_normal(slot);
	vec3 wp = hit;
	mat3 bas = tx_basis(nrm);
	float yaw = tx_hit_yaw(slot);
	vec2 fwd = vec2(cos(yaw), sin(yaw));
	vec2 side = vec2(-fwd.y, fwd.x);
	if (v_alive > 0.5) {
		// the ribbon: VERTEX.z 0..1 along the rip, VERTEX.x -0.5..0.5 across the band.
		// Straight: the crack bends inside it, in the fragment.
		float along = VERTEX.z * len;
		float across = VERTEX.x * v_band;
		vec2 fl = fwd * along + side * across;
		wp = hit + bas * vec3(fl.x, 0.0, fl.y);
		v_world = wp;
		wp = tx_lift(wp, nrm, INV_VIEW_MATRIX[3].xyz);
	} else {
		v_world = wp;
	}
	vec3 fw = normalize(bas * vec3(fwd.x, 0.0, fwd.y));
	vec3 sw = normalize(bas * vec3(side.x, 0.0, side.y));
	v_fwd_v = (VIEW_MATRIX * vec4(fw, 0.0)).xyz;
	v_side_v = (VIEW_MATRIX * vec4(sw, 0.0)).xyz;
	v_up_v = (VIEW_MATRIX * vec4(normalize(nrm), 0.0)).xyz;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
	NORMAL = normalize(nrm);
}

void fragment() {
	if (v_alive < 0.5) {
		discard;
	}
	int sid = int(v_sid + 0.5);
	int q = tx_q();
	// folded small: tx_seed can be large enough that a float keeps no fraction of it
	float seed = fract(float(tx_seed % 100003) * 0.013) * 100.0 + float(tx_seed % 97);
	float a = clamp(UV.y, 0.0, 1.0);
	float along = a * v_len;
	float across = (UV.x - 0.5) * v_band;
	float grown = line_speed > 0.0
		? clamp(v_t * line_speed / max(v_len, 0.001), 0.0, 1.0) : 1.0;
	if (a > grown + 0.002) {
		discard;
	}
	float amount = tx_surf_crack(sid);
	float style = tx_surf_crack_style(sid);
	int grp = tx_soil_group(tx_surf_row(sid), amount);

	// ---- the centre line: straight runs and steps, two scales
	float s1;
	float s2;
	float k1 = tx_kink(along / 0.8, seed, s1);
	float k2 = tx_kink(along / 0.16, seed + 31.0, s2);
	float amp1 = rip_wobble * 1.6;
	float amp2 = rip_wobble * 1.6 * 0.13;
	// a jointed floor (stone, planks) steps harder and runs straighter between the steps
	amp2 *= mix(1.0, 0.4, step(0.5, style));
	// The direction of the line over the next 8 cm either way, not its derivative at this
	// pixel: tx_kink's derivative is a step function (0 along a run, large inside a step),
	// so everything that follows the line - the frame, the width - snapped from one value
	// to another at the edge of a step, and the wall drawn there stood as a black fin with
	// a lit wall on both sides of it (look1128 1d, camera B).
	float sa;
	float dh = 0.09;
	float cm = amp1 * tx_kink((along - dh) / 0.8, seed, sa)
		+ amp2 * tx_kink((along - dh) / 0.16, seed + 31.0, sa);
	float cp = amp1 * tx_kink((along + dh) / 0.8, seed, sa)
		+ amp2 * tx_kink((along + dh) / 0.16, seed + 31.0, sa);
	float dc = (cp - cm) / (2.0 * dh);
	// the distance to the coarse line taken exactly, with the fine kinks laid on top of it
	float u = tx_kink_dist(along, across - amp2 * k2, 0.8, amp1, seed);

	// ---- the width: per cell 0.55..1.45, wider on a step, a hair at the tip
	// one width per 0.8 m cell, eased from cell to cell over its last 30 % (a hard step
	// in the width drew a dark fin down the wall)
	float wx = along / 0.8 + 0.37;
	float wcell = 1.0 + 0.9 * mix(tx_kink_h(floor(wx), seed + 5.0), tx_kink_h(floor(wx) + 1.0, seed + 5.0),
		smoothstep(0.7, 1.0, fract(wx)));
	float stepk = 1.0 + 0.5 * smoothstep(0.3, 1.2, abs(dc));
	float tip = 1.0 - smoothstep(max(grown - 0.22, 0.0), grown, a);
	float taper = smoothstep(0.0, 0.05, a) * mix(0.06, 1.0, tip * tip);
	// rip_width is the old band's half width; the open mouth is about a third of it (the old
	// shader drew the dark groove inside 0.5..1 of it, faded): 0.3 -> a 20 cm crack on soil
	float w = rip_width * 0.32 * (0.5 + 0.6 * amount) * wcell * stepk * taper;
	// the two edges break on their own, on a 7 cm folded line, +-0.18 w
	float hl = w * (1.0 + 0.36 * (tx_fold(along / 0.07, seed + 11.0) - 0.5));
	float hr = w * (1.0 + 0.36 * (tx_fold(along / 0.07, seed + 23.0) - 0.5));
	// chips: one cell in 0.2 m along the edge, a triangle bitten out of one side
	float ccell = floor(along / 0.2);
	float cf = fract(along / 0.2);
	float ch = tx_hash11(ccell * 3.17 + seed + 41.0);
	float chip = 0.0;
	if (ch > 0.55 && tip > 0.5) {
		float half_len = mix(0.25, 0.45, tx_hash11(ccell * 1.91 + seed));
		float tri = max(0.0, 1.0 - abs(cf - 0.5) / half_len);
		chip = tri * mix(0.3, 0.8, tx_hash11(ccell * 5.3 + seed + 2.0)) * w;
	}
	bool chip_left = tx_hash11(ccell * 7.7 + seed + 9.0) > 0.5;
	// a chip takes a bite out of the mouth itself as well as leaving a shelf beside it:
	// a chip that was all shelf left the open crack the same width all the way along
	float shl = chip_left ? chip * 0.6 : 0.0;
	float shr = chip_left ? 0.0 : chip * 0.6;
	hl += chip_left ? chip * 0.4 : 0.0;
	hr += chip_left ? 0.0 : chip * 0.4;
	if (q < 2) {
		// no shelf: the chip is part of the mouth
		hl += shl;
		hr += shr;
		shl = 0.0;
		shr = 0.0;
	}
	float depth_row = clamp(tx_surf_crack_depth(sid) * depth_tint, 0.0, 1.5);
	float dd = min(w * (1.6 + 1.2 * amount) * depth_row, 0.6);

	// ---- the view in the groove's frame (across follows the bent line)
	// The frame turns with the centre line. At a step the line's own slope runs to 5 (79
	// degrees) and the wall drawn there faced along the rip, away from the sun: one black
	// fin per step, with the wall either side of it still lit (look1128 1d, camera B).
	// tanh holds the turn to 27 degrees, so a step's wall keeps the normal - and so the
	// light - of the runs it joins, and the mouth itself still bends (the distance to the
	// line is taken from the line, not from this frame).
	float dcf = TX_DC_MAX * tanh(dc / TX_DC_MAX);
	vec3 nl_v = normalize(v_side_v - dcf * v_fwd_v);
	vec3 al_v = normalize(v_fwd_v + dcf * v_side_v);
	vec3 up_v = normalize(v_up_v);
	vec3 vf = vec3(dot(VIEW, nl_v), dot(VIEW, up_v), dot(VIEW, al_v));
	v_nl_v = nl_v;

	// ---- the floor this layer is laid on: the same pattern the ground shader draws
	float px = max(length(dFdx(v_world)), length(dFdy(v_world)));
	TxSoil soil = tx_soil(tx_surf_row(sid), grp, v_world.xz, px, 1.0, 0.0, q == 0 ? 3 : (q == 1 ? 4 : 5));
	vec3 ground = tx_col_ground.rgb * soil.shade;
	vec3 n_g = vec3(0.0, 1.0, 0.0);   // in the groove frame
	vec3 col = ground;
	float alpha = 0.0;
	float part = 0.0;
	float gz = 0.0;
	float gu = u;
	float ao = 1.0;
	float emis = 0.0;
	float lipw = 0.0;
	v_rough = soil.rough;

	bool soft = amount < 0.5;
	if (soft) {
		// sand, snow, ash: a soft V, no walls, the normal only
		float wv = w * 2.2;
		float x = tx_sat(1.0 - abs(u) / max(wv, 1e-4));
		float slope = dd * 1.5 * pow(x, 0.5) / max(wv, 1e-4) * sign(u);
		if (x > 0.0) {
			n_g = normalize(vec3(slope, 1.0, 0.0));
			col = ground * (1.0 - 0.18 * pow(x, 1.5));
			alpha = smoothstep(0.0, 0.25, x);
			part = 4.0;
			gz = dd * pow(x, 1.5);
			ao = 1.0 - 0.35 * pow(x, 1.5);
		}
	} else {
		TxGroove g = tx_groove(u, along, vf, hl, hr, shl, shr, dd, q > 0);
		// The lip is not a ruled line: the floor it is torn out of rises and falls by a
		// centimetre or so, and both the top of the wall and the shadow the lip throws
		// across it follow that. A level lip drew the wall as two flat tapes, a cream one
		// over a black one, with a razor between them (look1128 1d).
		lipw = 0.016 * (tx_noise5(vec2(g.along / 0.11, seed * 0.7 + 3.7)) - 0.5)
				+ 0.006 * (tx_noise5(vec2(g.along / 0.03, seed * 0.7 + 8.1)) - 0.5);
		float aa = max(px * 1.2, 1e-4);
		// how far inside the mouth this pixel is (for the anti-aliased edge)
		float inside = min(u + hl + shl, hr + shr - u);
		float edge_a = smoothstep(-aa, aa, inside);
		if (g.part > 0) {
			part = float(g.part);
			gz = g.z;
			gu = g.u;
			ao = g.ao;
			n_g = g.n;
			if (g.part == 1) {
				// a wall: topsoil for the top sixth, then the strata of the ground under it
				float zr = tx_sat((g.z - lipw) / max(dd, 1e-4));
				float band = tx_noise5(vec2(g.along * 1.3, g.z / 0.06 + seed));
				vec4 rk = tx_rock(vec3(g.along, g.z, 0.0) * 2.0, vec3(0.0, 0.0, 1.0), 1.0, q + 1);
				vec3 strata = tx_col_debris.rgb * 0.8 * (1.0 + 0.3 * (band - 0.5)) * rk.w;
				// The top of the wall is the floor seen edge on, so it carries the floor's
				// own grain and its damp and dry blotches. Without them the sunlit band
				// along the lip was one flat cream strip - a paper tape, not earth
				// (look1128 1d). Its foot is a wide crossfade, not the 6 % line it was.
				vec2 ts = vec2(0.0);
				float tn = 0.5;
				if (q > 1) {
					tn = tx_fbm5_d(vec2(g.along, g.z) / 0.045 + seed, 3, ts);
				} else {
					tn = tx_noise5(vec2(g.along, g.z) / 0.045 + seed);
				}
				vec3 topsoil = ground * (0.60 + 0.46 * tn);
				col = mix(topsoil, strata, smoothstep(0.06, 0.34, zr));
				n_g = normalize(n_g + vec3(0.0, rk.y * 2.0 - ts.y * 0.05,
						rk.x * 2.0 - ts.x * 0.05));
				emis = smoothstep(0.5, 0.9, zr);
			} else if (g.part == 2) {
				// the bottom: loose grains of 2..6 cm
				vec2 gp = vec2(g.along, g.u);
				vec2 gs;
				float gn = tx_noise_d(gp / 0.04 + seed, gs);
				col = ground * 0.45 * (0.8 + 0.4 * gn);
				n_g = normalize(vec3(-gs.y * 0.25, 1.0, -gs.x * 0.25));
				emis = 1.0;
			} else {
				// the shelf of a chip: a piece of the floor that dropped two or three
				// centimetres, so it keeps the floor's own grain and very nearly its
				// colour. At 0.75 and in the lip's full shade every chip read as a flat
				// grey card laid on the ground (look1128 1d).
				vec2 sg;
				float sn = tx_noise_d(vec2(g.along, g.u) / 0.03 + seed, sg);
				col = ground * (0.80 + 0.16 * sn);
				n_g = normalize(vec3(-sg.y * 0.3, 1.0, -sg.x * 0.3));
			}
			alpha = edge_a;
		}
		// ---- the edge plates: the floor just outside the mouth, tipped outward
		float out_d = u < 0.0 ? (-u - hl - shl) : (u - hr - shr);
		if (g.part == 0 && amount >= 0.5 && q > 0) {
			float pcell_len = 0.35 + 0.55 * tx_hash11(floor(along / 0.6) * 2.3 + seed);
			float pc = floor(along / pcell_len + (u < 0.0 ? 0.5 : 0.0));
			float pf = fract(along / pcell_len + (u < 0.0 ? 0.5 : 0.0));
			float reach = w * mix(0.6, 1.4, tx_hash11(pc * 4.1 + seed + (u < 0.0 ? 7.0 : 0.0)));
			// the back of a plate is a tear, not a ruled arc: it wanders by a third of
			// its own reach (a straight one drew a box round every plate, SPEC 11)
			reach *= 0.75 + 0.5 * tx_noise5(vec2(along / 0.09, seed + 4.0));
			if (out_d < reach) {
				// 3..9 degrees: under a sun 14 degrees up, a plate tipped 9 degrees away
				// from it keeps a third of the light the floor beside it gets, and every
				// one of them read as a pane of grey glass laid on the ground (look1128 1d)
				float tilt = radians(mix(1.5, 4.0, tx_hash11(pc * 6.7 + seed + 3.0)));
				float sgn = u < 0.0 ? -1.0 : 1.0;
				n_g = normalize(vec3(sgn * sin(tilt), cos(tilt), 0.0));
				// the 1 cm cut between two plates. The plate's own back line is gone: the
				// tilt is what says "a plate", and a line round it said "a sticker".
				float cut = 1.0 - smoothstep(0.004, 0.007 + px, min(pf, 1.0 - pf) * pcell_len);
				col = ground * (1.0 - 0.22 * cut);
				alpha = mix(0.62, 0.0, tx_sat(pow(out_d / max(reach, 1e-4), 0.7)))
						* (1.0 - edge_a);
				alpha = max(alpha, 0.6 * cut * (1.0 - tx_sat(out_d / max(reach, 1e-4))));
				part = 0.0;
			}
		}
		// ---- clods of soil lying beside the rip (`film` is their density)
		if (g.part == 0 && film > 0.0 && q > 0 && out_d >= 0.0) {
			vec2 cp = vec2(along, u) / 0.06;
			vec2 cid = floor(cp);
			float hc = tx_hash12(cid + vec2(seed * 17.0, 3.3));
			// they thin out again right at the lip: packed there they drew a dark
			// hairline along the whole crack (look1128 1d)
			float near = smoothstep(0.0, 0.05, out_d) * (1.0 - smoothstep(0.0, 0.6, out_d));
			// at most 12 % of the area: one clod in a cell, in a third of the cells at most
			if (hc < 0.32 * film * near * step(a, grown)) {
				vec2 cc = vec2(tx_hash12(cid + vec2(1.1, 5.7)), tx_hash12(cid + vec2(8.3, 2.9))) * 0.5 + 0.25;
				float rad = mix(0.005, 0.02, tx_hash12(cid + vec2(4.4, 4.4))) / 0.06;
				vec2 dm = fract(cp) - cc;
				float qd = length(dm) / rad;
				if (qd < 1.0) {
					float zc = sqrt(max(1.0 - qd * qd, 0.0));
					n_g = normalize(vec3(dm.y, zc + 0.15, dm.x));
					col = mix(ground * 0.92, tx_col_debris.rgb, 0.35);
					alpha = max(alpha, smoothstep(1.0, 0.75, qd) * clamp(1.0 - v_t * 0.05, 0.0, 1.0));
				}
			}
		}
		// ---- side cracks: hairlines leaving the rip at an angle, 0.3..0.6 m long
		float cells = 9.0;
		float ci = floor(a * cells);
		float hb = tx_hash11(ci * 3.77 + seed);
		float cfr = fract(a * cells) - (0.25 + 0.5 * tx_hash11(ci * 1.31 + 5.0));
		float run = cfr * v_len / cells;
		float slope_b = (hb > 0.5 ? 1.0 : -1.0) * (0.7 + 1.0 * fract(hb * 7.0));
		float bl = 0.3 + 0.3 * fract(hb * 13.0);
		float along_b = abs(run) * sqrt(1.0 + slope_b * slope_b);
		float bd = abs(u - run * slope_b) / sqrt(1.0 + slope_b * slope_b);
		float bw = max(0.006, w * 0.1) * (1.0 - smoothstep(0.0, bl, along_b));
		float breach = step(0.5, hb) * rip_branch * (1.0 - smoothstep(bw * 0.5, bw * 0.5 + px, bd))
			* step(a, grown) * step(0.001, bw) * (g.part == 0 ? 1.0 : 0.0) * sign(run * u) * step(0.0, run * u);
		if (breach > 0.0) {
			col = mix(col, ground * 0.3, breach);
			alpha = max(alpha, breach);
		}
	}
	if (q == 0 && !soft) {
		// Compatibility / LOW: the old colour mix, no parallax and no own shade
		float dark = part > 0.5 ? 1.0 : 0.0;
		col = mix(col, tx_col_shadow.rgb, dark * clamp(depth_row, 0.0, 1.0) * 0.85);
		col = tx_compat_col(col);
		alpha = tx_blend_alpha(alpha, col);
		ao = 1.0;
	}
	if (alpha <= 0.002) {
		discard;
	}
	float life_fade = 1.0 - tx_progress(v_t, linger, fade_out);
	v_gp = vec4(gu, max(gz - lipw, 0.0), hl, hr);
	v_part = part;
	// the normal: groove frame -> view space
	NORMAL = normalize(nl_v * n_g.x + up_v * n_g.y + al_v * n_g.z);
	ALBEDO = col;
	ROUGHNESS = part > 0.5 ? 0.95 : soil.rough;
	AO = ao;
	AO_LIGHT_AFFECT = 0.6;
	ALPHA = clamp(alpha * life_fade * v_strength, 0.0, 1.0);
	EMISSION = tx_col_light.rgb * (tx_emission + glow) * emis * (part > 0.5 && part < 2.5 ? 1.0 : 0.0);
	// the sunlit floor round the mouth throws a little warm light down into it, less the
	// deeper the point (the sky alone left the inside navy)
	if (part > 0.5 && part < 3.5 && q > 0) {
		EMISSION += col * 0.42 * (0.35 + 0.65 * (1.0 - tx_sat(gz / max(dd, 1e-3)))) * ao;
	} else if (q > 0) {
		// the same warm bounce terralux_ground gives the floor, so a plate or a clod laid
		// over the floor is the same colour as the floor under it (look1128 1d)
		EMISSION += col * 0.11;
	}
}

void light() {
	vec3 n = NORMAL;
	vec3 l = LIGHT;
	float ndl = dot(n, l);
	float sun = 1.0;
	if (LIGHT_IS_DIRECTIONAL && v_part > 0.5 && v_part < 3.5 && tx_q() > 0) {
		vec3 up_v = normalize(v_up_v);
		vec3 ll = vec3(dot(l, v_nl_v), dot(l, up_v), 0.0);
		sun = tx_groove_sun(ll, v_gp.x, v_gp.y, v_gp.z, v_gp.w);
		// the sky still reaches the shaded wall: a wall in the lip's shadow is dark, and
		// nothing in daylight is black (look1128 1d). A chip's shelf is a finger's width
		// down and keeps most of the sun.
		sun = max(sun, v_part > 2.5 ? 0.6 : 0.10);
	}
	float x = tx_sat(ndl) * ATTENUATION * sun;
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * x;
	vec3 h = normalize(l + VIEW);
	float ndh = tx_sat(dot(n, h));
	float ndv = clamp(dot(n, VIEW), 1e-4, 1.0);
	float sp = tx_ggx(ndh, tx_sat(ndl), ndv, v_rough) * tx_sat(ndl) * 0.04;
	SPECULAR_LIGHT += LIGHT_COLOR * sp * ATTENUATION * sun;
}
