// A splash. Splash rebuild (2026-10-19, user verdict on the hero frames): the fine white
// spray was the part that read as water; the big pieces - the crown's long white sheets, the
// three white lumps at the hit point and the crown itself - read as white blades and cotton
// stuck on the crate, and no amount of tuning was going to make them look natural. They are
// gone. The mass of an impact is now carried by the spray alone:
//   1  droplets: a dense fan of fine drops thrown on parabolas, a continuous size spread
//      with a long tail (mostly fine spray, a few fat drops), slightly streaked along their
//      own motion, gone when they fall back onto the ground they came from;
//   2  clumps: water that leaves the surface still together. One quad draws a tight knot
//      of several fine drops that drift apart as it flies, so at the moment of impact the
//      hit point is a bright, dense knot of spray that bursts open - the "mass" the lumps
//      used to fake, made of the same drops as everything else - and the drop count per
//      event is about twice the quad count;
//   3  mist: a thin, torn veil (noise, not round puffs) that hangs and drifts after the
//      drops have fallen. Never a ball of white on its own.
// One mesh of UD_MAX_EVENTS groups of UD_PER_EVENT quads covers every "something hit the
// water/ground" moment in the pack: UndaluxSplash3D's own splash() calls,
// UndaluxProjectile3D's impact, UndaluxStream3D's jet impact, UndaluxDrips3D's landings,
// UndaluxPuddle3D's step_at/rain ripples and the Pour landings all drive the
// same event array, just with different counts of it active at once and a different
// per-event strength.
// UndaluxSplash3D.QUADS_PER_EVENT must stay equal to UD_PER_EVENT below.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_opaque, cull_disabled, shadows_disabled, fog_disabled;

#include "res://addons/undalux_fx/shaders/undalux_drops.gdshaderinc"

const int UD_MAX_EVENTS = 8;
// v2 (user, 2026-10-19: "a little too much spray"): about a third fewer visible drops
// (166 -> 110). The cut comes out of the clumps' drop count and the far, fast fine drops;
// the density right around the hit point and the width of the fan stay. 63 quads, below
// the 75 the crown/lump version had.
// v3 (user: "still too many"): 110 -> 65 visible drops, 43 quads. Fewer loose drops, fewer
// clumps, the loose drops biased further toward the hit point and shorter-lived, so the
// scatter of small dots over the face below the hit thins out; the bright knot stays.
const int UD_DROPS = 29;
const int UD_CLUMPS = 6;
const int UD_MIST = 8;
const int UD_PER_EVENT = UD_DROPS + UD_CLUMPS + UD_MIST;
// Fine drops drawn inside one clump quad.
const int UD_CLUMP_DOTS = 6;

uniform int seed = 1;
uniform float level = 1.0;
uniform float ux_time = 0.0;
uniform vec3 em_origin;
uniform vec3 em_x = vec3(1.0, 0.0, 0.0);
uniform vec3 em_y = vec3(0.0, 1.0, 0.0);
uniform vec3 em_z = vec3(0.0, 0.0, 1.0);

// xyz = event point (emitter-local), w = trigger time. w < -500.0 = slot unused.
uniform vec4 ud_ev_pos_time[UD_MAX_EVENTS];
// xyz = event's "up" (emitter-local, surface normal / throw axis), w = strength (0..~2).
uniform vec4 ud_ev_normal_strength[UD_MAX_EVENTS];
uniform float speed_base = 1.6;
uniform float gravity = 7.0;
uniform float life_base = 0.5;
uniform vec4 col_body : source_color = vec4(0.22, 0.52, 0.62, 0.55);
uniform vec4 col_foam : source_color = vec4(0.85, 0.95, 0.97, 1.0);
uniform float emission = 0.3;
// Which way the air is moving, in world units per second of the mist's own life. Every
// wisp of an impact drifts the SAME way, so the mist of a sustained impact leans away from
// the hit as one veil. Zero for still air; the default is a slight breeze to the right.
uniform vec3 mist_wind = vec3(0.75, 0.15, 0.0);

varying float v_a;
// 0 = droplet, 1 = clump, 2 = mist.
varying float v_kind;
// Clump: how big one of its drops is, as a fraction of the quad's half-size (the quad grows
// while the drops keep their size, which is what spreads them apart). Mist: its age 0..1.
varying float v_param;
// Per-quad random number, for the clump's drop layout and the mist's noise.
varying float v_seed;
// The event's strength, so the fragment stage can tell a cannon's impact from a drip's.
varying float v_strength;

void vertex() {
	int elem = int(round(VERTEX.x));
	int ev = elem / UD_PER_EVENT;
	int part = elem - ev * UD_PER_EVENT;
	vec4 pt = ud_ev_pos_time[ev];
	vec4 ns = ud_ev_normal_strength[ev];
	vec2 c = UV - 0.5;
	vec3 out_v = em_origin;
	float a = 0.0;
	float kind = 0.0;
	float param = 0.0;
	float qseed = 0.0;
	float ev_strength = 0.0;
	if (pt.w > -500.0 && level >= 0.004) {
		vec3 origin = em_origin + em_x * pt.x + em_y * pt.y + em_z * pt.z;
		vec3 axis_l = ns.xyz;
		vec3 axis = normalize(em_x * axis_l.x + em_y * axis_l.y + em_z * axis_l.z);
		float strength = max(ns.w, 0.05);
		ev_strength = strength;
		float idx = float(ev * UD_PER_EVENT + part);
		float fs = float(seed % 131) + float(ev) * 17.0;
		qseed = ud_hash11(idx * 3.71 + fs * 1.13);
		vec3 right = INV_VIEW_MATRIX[0].xyz;
		vec3 up = INV_VIEW_MATRIX[1].xyz;
		vec3 view_fwd = -INV_VIEW_MATRIX[2].xyz;
		float t = ux_time - pt.w;
		// Drops that fall back to the height they were thrown from are on the ground again
		// when the event faces up (a floor, a pool, a vent): they end there instead of
		// sinking through it. A wall hit throws its drops down past the hit point, and the
		// floor in front of it hides the ones that reach it.
		float floorish = smoothstep(0.45, 0.8, axis.y);
		float land_y = mix(-1.0e5, origin.y - 0.03, floorish);
		if (part < UD_DROPS) {
			// 1. A droplet. Size: a power of the hash, so most are fine spray and a few are
			// fat; the fat ones are thrown slower (more water, less speed).
			kind = 0.0;
			float hsz = ud_hash11(idx * 2.17 + fs);
			float big = pow(hsz, 3.0);
			// Speed: a wide spread biased low, so the fan is dense near the hit point and
			// thins out toward its edge instead of being a ring of sparks at one radius.
			float hsp = ud_hash11(idx * 5.31 + fs + 2.0);
			// Round 3: topping out at 1.05x the fan stopped at half a crate's width and a water
			// cannon's impact read as a sparkler. The fast tail now reaches past the crate.
			// v2: pow 0.75 instead of sqrt - the top speed (the fan's width) is the same, but
			// fewer of the 44 drops are spent on the far edge and more stay near the hit.
			// v3: pow 1.1 - the top speed is still 1.4x, but most of the 29 stay close.
			float spd = speed_base * strength * mix(0.3, 1.4, pow(hsp, 1.1)) * (1.0 - big * 0.35);
			float da = 0.0;
			float dsize = 0.0;
			vec3 dpos = ud_drop(origin, axis, 128.0, spd, gravity,
				pt.w, life_base * 1.35, idx, fs, ux_time, da, dsize);
			float pa = 0.0;
			float psize = 0.0;
			vec3 ppos = ud_drop(origin, axis, 128.0, spd, gravity,
				pt.w, life_base * 1.35, idx, fs, ux_time - 0.022, pa, psize);
			// Round 2: a 0.016 tail drew the fat drops as 20 px white ovals once they flew
			// toward the camera - snowflakes, not water. The tail is shorter now.
			float sz = (0.0075 + big * 0.0095) * mix(0.75, 1.0, strength / (strength + 0.4)) * strength * dsize;
			sz = max(sz, 0.006 * dsize);
			// A short streak along its own screen-space motion (what a fast drop looks like
			// in one frame). Capped at 2.3x its width for the fine ones and 1.5x for the fat
			// ones: a drop, never a blade (the old crown sheets were 3x and 15 cm wide).
			vec3 mv = dpos - ppos;
			mv -= view_fwd * dot(mv, view_fwd);
			float ml = length(mv);
			vec3 along = ml > 0.0001 ? mv / ml : up;
			vec3 across = normalize(cross(view_fwd, along));
			float len = clamp(ml * 1.4, sz, sz * mix(2.3, 1.5, clamp(big * 3.0, 0.0, 1.0)));
			out_v = dpos - along * (0.5 * (len - sz)) + across * (c.x * sz) + along * (c.y * len);
			float land = 1.0 - smoothstep(land_y + 0.04, land_y, dpos.y);
			// Not every drop is a pure white bead: some are thinner water, which is what gives
			// a dense fan depth instead of reading as a sheet of identical confetti.
			float shade = mix(0.55, 1.0, ud_hash11(idx * 7.77 + fs + 4.0));
			a = level * da * land * shade;
		} else if (part < UD_DROPS + UD_CLUMPS) {
			// 2. A clump: several fine drops leaving together and drifting apart. Thrown in
			// a narrower cone and slower than the loose drops, so they are what fills the
			// hit point in the first tenth of a second.
			kind = 1.0;
			float hsp = ud_hash11(idx * 4.13 + fs + 9.0);
			float da = 0.0;
			float dsize = 0.0;
			vec3 dpos = ud_drop(origin, axis, 84.0, speed_base * strength * mix(0.25, 0.85, hsp), gravity,
				pt.w, life_base * 1.25, idx, fs, ux_time, da, dsize);
			float age = clamp(t / max(life_base * 1.25, 0.01), 0.0, 1.0);
			// Half-size of the quad: starts as a tight knot and opens up.
			float half_sz = strength * (0.022 + 0.19 * sqrt(age)) * mix(0.8, 1.2, qseed);
			float dot_r = 0.0075 * mix(0.75, 1.0, strength / (strength + 0.4)) * strength;
			dot_r = max(dot_r, 0.005);
			param = clamp(dot_r / half_sz, 0.02, 0.45);
			out_v = dpos + right * (c.x * 2.0 * half_sz) + up * (c.y * 2.0 * half_sz);
			float land = 1.0 - smoothstep(land_y + 0.06, land_y, dpos.y);
			a = level * da * land;
		} else {
			// 3. Mist: slow, barely falling, barely there, carried by the air.
			kind = 2.0;
			float da = 0.0;
			float dsize = 0.0;
			// Round 3: thrown at 0.24x and carried up by the wind, the mist rose off the crate as a
			// grey column - steam or smoke, not spray. It stays low around the hit now.
			vec3 dpos = ud_drop(origin, axis, 80.0, speed_base * strength * 0.14, gravity * 0.12,
				pt.w, life_base * 2.6, idx, fs, ux_time, da, dsize);
			float mt = clamp(t / max(life_base * 2.6, 0.01), 0.0, 1.0);
			float lean = (ud_hash11(idx * 1.91 + fs + 5.0) - 0.35);
			dpos += mist_wind * (mt * mt * (0.75 + 0.5 * lean) * strength * 0.35);
			float sz = 0.18 * strength * dsize * (0.45 + 1.1 * mt);
			out_v = dpos + right * (c.x * sz) + up * (c.y * sz);
			param = mt;
			a = level * da;
		}
	}
	VERTEX = out_v;
	v_a = a;
	v_kind = kind;
	v_param = param;
	v_seed = qseed;
	v_strength = ev_strength;
}

void fragment() {
	if (v_a < 0.004) {
		discard;
	}
	vec2 d = (UV - 0.5) * 2.0;
	float a = v_a;
	vec3 col = col_foam.rgb;
	float em = emission * 0.7;
	if (v_kind < 0.5) {
		// Droplet: solid almost to its rim, then stops - water has a hard edge. A bright
		// middle and a water-coloured rim keep it from reading as a flat white dot.
		float r = length(d);
		float core = 1.0 - smoothstep(0.62, 1.0, r);
		a *= core;
		col = mix(col_body.rgb * 1.4, col_foam.rgb, 0.35 + 0.6 * core * core);
	} else if (v_kind < 1.5) {
		// Clump: UD_CLUMP_DOTS hard drops at fixed places in a disc. The quad grows while
		// each drop keeps its size, so the knot opens into separate drops as it flies.
		float m = 0.0;
		for (int k = 0; k < UD_CLUMP_DOTS; k++) {
			float fk = float(k);
			vec2 h = ud_hash22(vec2(v_seed * 97.0 + fk * 7.13, fk * 3.37 + v_seed * 13.0));
			float rad = sqrt(h.x) * (1.0 - v_param);
			float ang = h.y * UD_TAU;
			vec2 p = vec2(cos(ang), sin(ang)) * rad;
			float rr = v_param * mix(0.65, 1.35, ud_hash11(v_seed * 41.0 + fk * 5.9));
			float dd = length(d - p);
			m = max(m, 1.0 - smoothstep(rr * 0.6, rr, dd));
		}
		a *= m;
		col = mix(col_body.rgb * 1.4, col_foam.rgb, 0.35 + 0.6 * m * m);
	} else {
		// Mist: a torn veil. Noise breaks the outline and the density so no single wisp is
		// ever a round puff; on its own a wisp is barely visible, and only a heavy impact's
		// dozen overlapping wisps add up to a pale haze.
		float r = length(d);
		float soft = 1.0 - smoothstep(0.15, 1.0, r);
		vec2 q = d * 1.6 + vec2(v_seed * 31.0, v_seed * 17.0) + vec2(v_param * 0.9, -v_param * 0.5);
		float n = ud_fbm2(q, 3);
		float torn = smoothstep(0.38, 0.78, n);
		a *= soft * torn * 0.05 * smoothstep(0.45, 1.3, v_strength);
		col = mix(col_body.rgb * 1.3, col_foam.rgb, 0.9);
		em = emission * 0.25;
	}
	if (a < 0.004) {
		discard;
	}
	ALBEDO = col;
	EMISSION = col * em;
	ALPHA = clamp(a, 0.0, 1.0);
}
