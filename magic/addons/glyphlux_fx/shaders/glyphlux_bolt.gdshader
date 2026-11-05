shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled;
// GlyphluxBolt3D (and GlyphluxImpact3D's flash, GlyphluxCast3D's orb). Five parts (`part`):
//   0  head: a camera-facing quad - a solid white-hot body, violet round it, deep indigo at its
//      rim and in its halo (concept 01's bolt).
//   1  trail: a ribbon that GDScript rebuilds every frame from the head's recent positions
//      (ImmediateMesh, world space). VERTEX = a point on the path, NORMAL = the path's tangent,
//      UV.x = -1/+1 side, UV.y = 0 at the head .. 1 at the tail. The vertex shader turns it to
//      face the camera and tapers it to a point; the fragment breaks it up toward the tail.
//   2  impact: a camera-facing quad - a white flash that is gone in 0.06 s, a soft glow, and a
//      thin sharp ring that races out (ease-out) and thins and fades as it goes (`burst` 0..1).
//   3  floor impact: a quad lying on the struck floor - the same ring flat on the ground, and a
//      scorch: a ragged charred patch with a cooling ember rim, glowing cracks and a burnt rune
//      ring, which stays a moment after the flash (`age_s`).
//   4  tip spheres (GlyphluxCast3D tip_mode): real sphere meshes, not camera-facing - `style` 0
//      the shell round the stone (a fresnel rim and two thin rings lying on the sphere, turning),
//      1 the core (hottest where it faces the camera), 2 an orbiting mote. Step 8 (desk k46,
//      "where it comes out reads flat"): a ring facing the camera read as a board.
// Step 7c (blind audit m14): the head was a dark ring (read as an "O" / a hole) on a tube of even
// width, the impact a thick ring with a cross (read as a gun sight) that hung for a second and a
// half-disc cut by the floor. Everything now runs through one three-step heat ramp (`sg_heat`):
// white core -> the school's colour -> a deep shade of it (`deep_shift`, DARK: indigo).
// Per style (`style`):
//   0 ORB     a round churning plasma ball, a thick ragged trail with bright filaments
//   1 BOLT    a small hot teardrop, a thin trail that jitters sideways like an electric arc
//   2 LANCE   a long white-hot needle, a long straight trail with a hard bright thread
//   3 SEEKER  a small ball with two sparks circling it, two strands twisting round each other
// The hottest parts go past 1.0 (`hdr`) so a WorldEnvironment glow blooms them; the bands still
// read without glow. Premultiplied: rgb is the light added, alpha how much of what is behind is
// hidden - the solid core hides the courtyard behind it, the scorch darkens the floor.

#include "res://addons/glyphlux_fx/shaders/glyphlux_noise.gdshaderinc"

uniform int part: hint_range(0, 4) = 0;
uniform int style: hint_range(0, 3) = 0;
uniform vec4 col_core: source_color = vec4(1.0);
uniform vec4 col_edge: source_color = vec4(0.55, 0.15, 0.75, 1.0);
uniform vec4 col_halo: source_color = vec4(0.4, 0.05, 0.55, 0.45);
uniform vec4 col_tint: source_color = vec4(0.03, 0.0, 0.05, 0.35);
uniform float emission: hint_range(0.0, 8.0) = 1.3;
uniform float glow_gain = 1.0;
uniform float hdr = 2.2;
uniform float sg_time = 0.0;
uniform float trail_width = 0.2;
uniform float fade: hint_range(0.0, 1.0) = 1.0;
uniform float burst: hint_range(0.0, 1.0) = 0.0;
// DARK: 1. Kept for the smoke under the trail and the scorch's char (HOLY / ARCANE scorch less).
uniform float dark_core: hint_range(0.0, 1.0) = 1.0;
uniform float seed = 0.0;
// The outer step of the heat ramp: col_edge times this (DARK: deep indigo).
uniform vec3 deep_shift = vec3(0.35, 0.3, 0.8);
// Head only: travel direction in world space and how far the head is drawn out along it
// (1 = round ORB, 2-4 = BOLT / LANCE).
uniform vec3 vel_world = vec3(0.0, 0.0, -1.0);
uniform float stretch = 1.0;
// Trail only: how fast a point fixed in the world slides down the trail (trail lengths per
// second), so the breakup stays where it was left instead of crawling with the head.
uniform float trail_scroll = 2.0;
// Impact (part 2): pulled this far toward the camera so the struck surface does not cut it.
uniform float pull = 0.0;
// Impact: seconds the burst lasts (burst 0..1 spans it) and seconds since it started.
uniform float dur = 0.35;
uniform float age_s = 10.0;
// Impact: 1 when the floor quad (part 3) carries the ring, so the camera-facing quad keeps only
// the flash and a smaller glow.
uniform float ground = 0.0;

varying vec2 v_dir;
varying vec3 v_obj;
// Trail: 0 at its oldest end (the launch point while the trail is still growing) .. 1 once
// `tail_fade` metres in (UV2.x is the distance from that end). Head: 0..1 as it is born.
varying float v_tail;
uniform float tail_fade = 0.2;
uniform float head_grow = 1.0;

vec3 sg_heat(float h) {
	vec3 deep = col_edge.rgb * deep_shift;
	vec3 c = mix(deep * 0.85, col_edge.rgb * 1.3, smoothstep(0.18, 0.55, h));
	return mix(c, col_core.rgb * hdr, smoothstep(0.62, 0.93, h));
}

// A thin hard-edged band of half-width `w` round `x` = 0, antialiased over `aa`.
float sg_band(float x, float w, float aa) {
	return 1.0 - smoothstep(w, w + aa, abs(x));
}

void vertex() {
	v_dir = vec2(1.0, 0.0);
	v_obj = VERTEX;
	v_tail = 1.0;
	if (part == 1) {
		vec3 vp = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 vt = (MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
		vec3 side = cross(normalize(vt + vec3(0.00001)), normalize(vp));
		side = length(side) > 0.0001 ? normalize(side) : vec3(1.0, 0.0, 0.0);
		float t = UV.y;
		// Tapers to a point (it was a tube of even width); the first few percent swell into the head.
		float neck = 1.0 + 0.25 * (1.0 - smoothstep(0.0, 0.08, t));
		float w;
		if (style == 1) {
			// The arc: thin, and the whole ribbon jitters sideways, faster near the head.
			w = trail_width * pow(1.0 - t, 1.1) * neck;
			float j = sg_value3(vec3(t * 16.0, sg_time * 30.0, seed)) - 0.5;
			j += (sg_value3(vec3(t * 41.0, sg_time * 47.0, seed + 3.0)) - 0.5) * 0.5;
			vp += side * j * trail_width * 3.2 * smoothstep(0.0, 0.12, t);
		} else if (style == 2) {
			w = trail_width * pow(1.0 - t, 0.9) * neck;
		} else if (style == 3) {
			// k48: the SEEKER's head is small, so the wide ribbon ended beside it in a straight
			// cut; it now narrows into the head over its last 10 cm (UV2.y = metres from the head).
			w = trail_width * pow(1.0 - t, 0.8) * 1.6 * smoothstep(0.0, 0.1, UV2.y);
		} else {
			w = trail_width * pow(1.0 - t, 1.25) * neck * (0.92 + 0.08 * sin(t * 30.0 - sg_time * 25.0));
		}
		// Desk k48 ("a cut face - it just appears"): while the trail is shorter than its full
		// length its oldest end still had width, a flat section a little off the staff tip. It
		// now grows from nothing over the first `tail_fade` metres, in width and opacity.
		// The SEEKER's wide twisting pair needs twice the run-in, or its first twist reads as a
		// flat bow-tie beside the staff.
		v_tail = smoothstep(0.0, max(tail_fade * (style == 3 ? 2.0 : 1.0), 0.001), UV2.x);
		w *= v_tail * mix(0.25, 1.0, clamp(head_grow, 0.0, 1.0));
		vp += side * UV.x * w;
		POSITION = PROJECTION_MATRIX * vec4(vp, 1.0);
	} else if (part == 3 || part == 4) {
		// Part 3 lies on the struck surface, part 4 is a sphere: ordinary meshes in the node's space.
		POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	} else {
		// Camera-facing quad of the mesh's own size, centred on the node.
		vec4 vc = MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
		if (part == 2) {
			vc.xyz -= normalize(vc.xyz) * pull;
		}
		vec2 off = VERTEX.xy;
		if (part == 0) {
			vec2 dv = (VIEW_MATRIX * vec4(vel_world, 0.0)).xy;
			vec2 d = length(dv) > 0.00001 ? normalize(dv) : vec2(1.0, 0.0);
			v_dir = d;
			if (stretch > 1.001) {
				vec2 pp = vec2(-d.y, d.x);
				off = d * dot(off, d) * stretch + pp * dot(off, pp);
			}
		}
		if (part == 0) {
			// Born inside the cast's sphere: from nothing to full size over its first frames.
			off *= clamp(head_grow, 0.0, 1.0);
		}
		vc.xy += off;
		POSITION = PROJECTION_MATRIX * vc;
	}
}

// The expanding ring shared by parts 2 and 3: EDGEFLUX's 1-(1-t)^3 ease-out; thin, hard-edged,
// white-hot at first and cooling to the school's colour as it thins and fades.
void sg_ring(vec2 q, float t, float aa, inout vec3 rgb, inout float a) {
	float d = length(q);
	float k = 1.0 - pow(1.0 - t, 3.0);
	float r = mix(0.1, 0.92, k);
	float w = mix(0.022, 0.006, k);
	float life = pow(1.0 - t, 1.3) * smoothstep(0.0, 0.03, t);
	float ang = atan(q.y, q.x + 1e-7);
	float brk = 0.35 + 0.9 * sg_value3(vec3(cos(ang) * 2.6 + seed, sin(ang) * 2.6, seed * 0.3));
	float band = sg_band(d - r, w, aa);
	float soft = exp(-pow((d - r) / (w * 4.0 + 0.02), 2.0)) * 0.35;
	vec3 hot = sg_heat(mix(0.4, 0.86, pow(1.0 - t, 3.0)));
	// A fainter inner ring a beat behind, the "echo" EDGEFLUX's magic hit has.
	float t2 = clamp((t - 0.12) / 0.88, 0.0, 1.0);
	float k2 = 1.0 - pow(1.0 - t2, 3.0);
	float band2 = sg_band(d - mix(0.08, 0.7, k2), 0.004, aa) * pow(1.0 - t2, 2.0) * step(0.12, t);
	rgb += (hot * band + col_edge.rgb * soft + col_edge.rgb * band2 * 0.9) * brk * life;
	a += (band * 0.45 + soft * 0.08 + band2 * 0.2) * brk * life;
}

void fragment() {
	float gain = emission * glow_gain;
	vec3 rgb = vec3(0.0);
	float a = 0.0;
	if (part == 0) {
		vec2 q = UV * 2.0 - 1.0;
		// q in the head's own frame: x along the travel (front = +1), y across.
		// UV runs down the screen, the view-space travel direction runs up.
		vec2 dir = v_dir;
		vec2 qv = vec2(q.x, -q.y);
		vec2 qf = vec2(dot(qv, dir), dot(qv, vec2(-dir.y, dir.x)));
		// dn: 0 at the hottest point .. 1 at the body's edge; the body is solid inside it.
		float dn;
		float halo_k = 6.0;
		if (style == 0 || style == 3) {
			float rs = style == 3 ? 0.3 : 0.44;
			float d = length(q);
			// The rim churns (plasma), the middle stays round and hot.
			float n = sg_fbm3(vec3(q * 3.2, sg_time * 6.0 + seed), 3);
			dn = (d + (n - 0.5) * 0.16 * smoothstep(0.1, 0.4, d)) / rs;
			halo_k = style == 3 ? 7.0 : 5.0;
		} else {
			// BOLT: a teardrop; LANCE: a needle. Round cap at the front, tapering behind.
			float rr = style == 2 ? 0.2 : 0.4;
			float tl = style == 2 ? 1.25 : 0.95;
			vec2 p = qf - vec2(style == 2 ? 0.6 : 0.4, 0.0);
			if (p.x >= 0.0) {
				dn = length(p) / rr;
			} else {
				float rad = rr * max(1.0 + p.x / tl, 0.0) + 0.0001;
				dn = abs(p.y) / rad + max(-p.x - tl, 0.0) * 8.0;
				// The back of the drop is cooler.
				dn = mix(dn, max(dn, 0.35), smoothstep(0.0, -tl, p.x));
			}
			halo_k = 7.0;
		}
		float aa = fwidth(dn) * 1.2 + 0.01;
		float body = 1.0 - smoothstep(1.0 - aa, 1.0 + aa, dn);
		float h = pow(clamp(1.0 - dn, 0.0, 1.0), 0.55);
		float halo = exp(-max(dn - 1.0, 0.0) * halo_k) * (1.0 - body * 0.6) * (1.0 - smoothstep(0.75, 1.0, length(q)));
		vec3 deep = col_edge.rgb * deep_shift;
		rgb = (sg_heat(h) * body * 1.15 + mix(mix(col_edge.rgb, col_halo.rgb, 0.4), deep, smoothstep(1.0, 1.6, dn)) * halo * 0.55) * gain;
		a = clamp(body * 0.92 + halo * 0.18, 0.0, 1.0);
		if (style == 3) {
			// Two sparks circling the ball.
			for (int i = 0; i < 2; i++) {
				float ang = sg_time * 14.0 + float(i) * 3.14159;
				vec2 sp = vec2(cos(ang), sin(ang) * 0.45) * 0.62;
				float sd = length(q - sp);
				float s = exp(-sd * sd * 260.0);
				float sh = exp(-sd * sd * 30.0) * 0.35;
				rgb += (col_core.rgb * s * hdr + col_edge.rgb * sh) * gain;
				a = max(a, s * 0.5);
			}
		}
	} else if (part == 1) {
		float x = abs(UV.x);
		float t = UV.y;
		// u: a coordinate fixed in the world (the head moves on, the trail slides under it).
		float u = t - sg_time * trail_scroll;
		float fall = pow(1.0 - t, 0.7);
		if (style == 3) {
			float ph = t * 14.0 - sg_time * 18.0;
			float s1 = sin(ph) * 0.62;
			float d1 = abs(UV.x - s1);
			float d2 = abs(UV.x + s1);
			float str = exp(-d1 * d1 * 120.0) + exp(-d2 * d2 * 120.0);
			float glo = exp(-d1 * d1 * 14.0) + exp(-d2 * d2 * 14.0);
			float brk = smoothstep(0.0, 0.15, sg_fbm3(vec3(u * 9.0, seed, 1.0), 2) - smoothstep(0.2, 1.0, t) * 0.6);
			float h = clamp(str * 0.9, 0.0, 1.0) * fall * mix(1.0, 0.55, t);
			rgb = (sg_heat(h) * str + col_edge.rgb * glo * 0.6) * gain * fall * brk;
			a = clamp(str * 0.45 + glo * 0.12, 0.0, 1.0) * fall * brk;
		} else {
			// Ragged edge and holes toward the tail: the ribbon falls apart instead of ending as a tube.
			float rag = sg_fbm3(vec3(u * 7.0, UV.x * 1.8, seed + 5.0), 3);
			float thr = smoothstep(0.06, 0.9, t) * (style == 2 ? 0.45 : 0.8);
			float brk = smoothstep(thr, thr + 0.14, rag + 0.12);
			float xr = x + (rag - 0.5) * 0.45 * smoothstep(0.05, 0.5, t);
			float edge = 1.0 - smoothstep(0.78, 1.0, xr);
			float h;
			float cov;
			if (style == 1) {
				float flick = 0.65 + 0.35 * sg_value3(vec3(t * 9.0, sg_time * 40.0, seed));
				h = exp(-x * x * 9.0) * fall * flick;
				cov = 0.5;
			} else if (style == 2) {
				float thread = exp(-x * x * 70.0) * (1.0 - t * 0.5);
				h = max(thread, exp(-x * x * 3.0) * 0.55 * fall);
				cov = 0.55;
			} else {
				// ORB: bright filaments drawn out along the trail (concept 01).
				float fil = sg_value3(vec3(u * 2.5, UV.x * 7.0, seed + 2.0));
				fil = fil * 0.6 + 0.4 * sg_value3(vec3(u * 5.0, UV.x * 13.0, seed + 9.0));
				h = pow(clamp(1.0 - xr, 0.0, 1.0), 1.1) * fall * (0.35 + 1.1 * pow(fil, 1.6));
				cov = 0.6;
			}
			h *= mix(1.0, 0.6, smoothstep(0.0, 0.6, t));
			float m = edge * brk;
			rgb = sg_heat(clamp(h, 0.0, 1.0)) * smoothstep(0.02, 0.25, h) * gain * m;
			a = clamp(smoothstep(0.05, 0.6, h) * cov, 0.0, 1.0) * m;
		}
	} else if (part == 2) {
		vec2 q = UV * 2.0 - 1.0;
		float d = length(q);
		float sec = burst * dur;
		// 0.06 s white flash: up in a frame, gone by the third.
		float fl = smoothstep(0.0, 0.012, sec) * (1.0 - smoothstep(0.035, 0.085, sec));
		// Tighter than step 7c's (22 / 6 x 0.35): at the showcase's close camera the HDR flash
		// bloomed into a flat white disc over 5 % of the frame (step 7b GIF check).
		// Step 8 (#16): still ~2x EDGEFLUX's hit_magic_violet in white pixels under the stage Glow
		// (11.5k vs 6.1k px at the comparison camera) - a smaller core and a capped HDR.
		// On the floor the lit stone round it adds its own bloom: weaker again there (showcase
		// slot 5, the arcane floor hit was still a white ball 2.4x the sword's hit).
		float flash = (exp(-d * d * 60.0) + exp(-d * d * 14.0) * 0.14) * fl * mix(1.0, 0.55, ground);
		// The soft glow round it fades over the burst (EDGEFLUX's envelope(t, 0.02, 1, 0.85)).
		float genv = smoothstep(0.0, 0.02, burst) * pow(clamp((1.0 - burst) / 0.85, 0.0, 1.0), 2.0);
		// Narrower and gone before the quad's edge (step 7b: at the showcase's close camera the
		// glow filled the quad and read as a flat pale disc with a hard rim for two frames).
		float glow = exp(-d * d * mix(7.0, 14.0, ground)) * genv * mix(0.22, 0.1, ground) * (1.0 - smoothstep(0.65, 1.0, d));
		vec3 deep = col_edge.rgb * deep_shift;
		rgb = col_core.rgb * flash * min(hdr, 1.6) + mix(col_edge.rgb, deep, smoothstep(0.1, 0.8, d)) * glow;
		a = flash * 0.65 + glow * 0.12;
		if (ground < 0.5) {
			sg_ring(q, burst, fwidth(d) * 1.2 + 0.002, rgb, a);
		}
		rgb *= gain;
		a = clamp(a, 0.0, 1.0);
	} else if (part == 3) {
		vec2 q = UV * 2.0 - 1.0;
		float d = length(q);
		float aa = fwidth(d) * 1.2 + 0.002;
		vec3 ring_rgb = vec3(0.0);
		float ring_a = 0.0;
		if (burst < 0.999) {
			sg_ring(q, burst, aa, ring_rgb, ring_a);
		}
		// Scorch: a ragged charred patch, darkest in the middle, that holds then fades.
		float n = sg_fbm3(vec3(q * 3.2, seed * 1.7), 3);
		float dr = d + (n - 0.5) * 0.24;
		float rs = 0.4;
		float appear = smoothstep(0.0, 0.06, age_s);
		float hold = 1.0 - smoothstep(0.55, 1.15, age_s);
		float charr = (1.0 - smoothstep(rs - 0.12, rs + 0.03, dr)) * appear * hold;
		float heat = exp(-age_s * 2.4) * appear;
		// The ember rim cools white -> colour -> deep.
		float rim = exp(-pow((dr - rs) / 0.035, 2.0)) * heat;
		// Glowing cracks across the char, cooling faster than the rim.
		float rc = 1.0 - abs(sg_value3(vec3(q * 7.0, seed + 3.0)) * 2.0 - 1.0);
		float crack = smoothstep(0.86, 0.97, rc) * (1.0 - smoothstep(rs - 0.15, rs, dr)) * exp(-age_s * 3.2) * appear;
		// A burnt rune ring with short ticks, lit as the flat ring passes it, then left as a scar.
		float rr = 0.6;
		float ang = atan(q.y, q.x + 1e-7);
		float tick = step(fract(ang / 6.2831853 * 14.0 + seed * 0.1), 0.18) * sg_band(d - rr, 0.04, aa);
		float circ = max(sg_band(d - rr, 0.006, aa), tick * 0.8);
		float passed = smoothstep(rr - 0.05, rr + 0.05, mix(0.1, 0.92, 1.0 - pow(1.0 - burst, 3.0)));
		float rune_lit = passed * exp(-age_s * 2.8);
		float rune_burn = circ * passed * hold * 0.35;
		// Step 8 (#16): the rim started white-hot over HDR; seen edge-on on the floor the glow
		// filled the ellipse into a white ball 2.4x the sword's hit. It starts at the school's
		// colour with only a touch of white, and the floor ring is a little dimmer.
		rgb = ring_rgb * 0.7 + sg_heat(0.25 + 0.47 * heat) * rim * 0.9 + col_edge.rgb * crack * 1.3 + sg_heat(0.3 + 0.6 * rune_lit) * circ * rune_lit;
		rgb *= gain;
		rgb += col_tint.rgb * charr * 0.4 * dark_core;
		a = clamp(ring_a + charr * mix(0.4, 0.62, dark_core) + rim * 0.3 + crack * 0.3 + rune_burn + circ * rune_lit * 0.3, 0.0, 1.0);
	}
	if (part == 1) {
		rgb *= v_tail;
		a *= v_tail;
	}
	if (part == 4) {
		// Facing ratio; abs() so the far side of the shell (cull_disabled) draws a fainter rim
		// behind the stone - the depth cue that tells a sphere from a disc.
		float ndv = clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0);
		float face = FRONT_FACING ? 1.0 : 0.45;
		if (style == 0) {
			float rim = pow(1.0 - ndv, 2.2);
			vec3 o = normalize(v_obj + vec3(1e-6));
			float sw = sg_value3(o * 3.0 + vec3(0.0, sg_time * 1.4, seed));
			// Two thin rings on the sphere whose tilt wanders: they foreshorten like a gyroscope.
			vec3 ax1 = normalize(vec3(sin(sg_time * 0.9 + seed) * 0.55, 1.0, cos(sg_time * 0.9 + seed) * 0.55));
			vec3 ax2 = normalize(vec3(cos(sg_time * 1.3) * 1.0, sin(sg_time * 1.3) * 0.4, 0.6));
			float e1 = dot(o, ax1);
			float e2 = dot(o, ax2);
			float b1 = sg_band(e1, 0.03, fwidth(e1) * 1.2 + 0.002);
			float b2 = sg_band(e2, 0.022, fwidth(e2) * 1.2 + 0.002) * 0.7;
			float band = max(b1, b2);
			rgb = (sg_heat(0.3 + 0.35 * rim) * rim * (0.7 + 0.6 * sw) + col_edge.rgb * 1.4 * band) * face;
			a = (rim * 0.22 + band * 0.25 + 0.02) * face;
		} else if (style == 1) {
			float c = pow(ndv, 1.3);
			rgb = sg_heat(0.5 + 0.5 * c) * (0.55 + 0.45 * c);
			a = 0.9 * face;
		} else {
			rgb = sg_heat(0.72 + 0.28 * ndv);
			a = 0.7 * face;
		}
		rgb *= gain;
	}
	// A NaN pixel turns into a white disc under WorldEnvironment glow (step 7, first glow capture).
	if (any(isnan(rgb)) || any(isinf(rgb)) || isnan(a) || isinf(a)) {
		rgb = vec3(0.0);
		a = 0.0;
	}
	rgb = max(rgb, vec3(0.0));
	ALBEDO = sg_safe3(rgb * fade);
	ALPHA = sg_safe1(a * fade);
}
