shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

#define TX_COMPAT_SHARD_KEY 0.5
#define TX_COMPAT_SHARD_FILL 1.25

// TERRALUX: the rock that comes up out of the crack. Opaque and **lit**, which is the
// whole point: step 0's probe measured that the shadow pass runs this vertex shader on
// every renderer (_dev/probe/NOTES.md C2), so a shard that is pushed out of the floor by
// VERTEX also casts the contact shadow PASS.md S4 demands. Without that shadow a lifted
// shard reads as a floating card, and that is exactly the "cheap" the previous pack was
// told off for.
//
// A shard stands on a crack arm, never beside one: the angle comes from tx_arm_field()'s
// own tx_arm_angle() with the crack layer's seed, arm count and bend.
//
// Nothing fades: a shard that is finished **sinks back into the floor**, so the layer
// stays opaque (an alpha-blended shard cannot cast a shadow) and the ground hides it.

#include "res://addons/terralux_fx/shaders/terralux_noise.gdshaderinc"
#include "res://addons/terralux_fx/shaders/terralux_place.gdshaderinc"
#include "res://addons/terralux_fx/shaders/terralux_surfaces.gdshaderinc"
#include "res://addons/terralux_fx/shaders/terralux_look.gdshaderinc"

// Shards per hit slot. Round 3 of the look pass made them fewer and much thicker: a
// crowd of thin pieces reads as a patch of thorns, a handful of slabs reads as broken
// floor. Part of the count is spent on chips instead (chip_share).
uniform int per_hit = 10;
// Radius of the crack, in metres: shards are placed inside it.
uniform float radius = 4.0;
uniform int arm_count = 8;
uniform float arm_bend = 0.85;
// Longest edge of a shard in metres.
uniform float shard_size = 0.52;
// The last `chip_share` of the pieces in a slot are **chips**: a tenth of the size, flung
// out further and lying at any angle. A slab of floor never breaks off clean - what sells
// it is the rubble around its foot, and chips are also how the layer keeps enough
// separate blobs for PASS.md S4 to count once the slabs themselves got fewer.
uniform float chip_share = 0.0;
uniform float chip_scale = 0.3;
// Seconds a shard takes to come up.
uniform float rise_time = 0.3;
// How far out along an arm shards are placed, as a fraction of the radius.
uniform float spread_min = 0.16;
uniform float spread_max = 0.82;
// Radians of random lean away from the up direction.
uniform float tilt_spread = 0.5;
// Widens a shard across its own axis. The mesh is built narrow (core_test measures that
// 8 of 12 come out at least 1.4 : 1), and round 2 of the look pass found that at the demo
// distance a narrow wedge reads as a black spike: 1.6 keeps it above 1.4 : 1 and makes it
// a piece of rock - and no wider, or the standing wedge PASS.md S4 counts (1.4 : 1
// after the camera has squashed it) turns into a lump.
uniform float stout = 1.35;
// Darkens the underside of a piece. The underside is the one face that was never floor,
// and a slab with a black bottom edge is read as lifted even in a thumbnail.
uniform float under_dark = 0.3;
// How much of the floor's own colour the flat top face keeps. 1 is "this is the surface
// you were just looking at", 0 is "a new rock".
uniform float top_floor = 0.75;
// Seconds the shards stay up, and how long they take to sink back.
uniform float linger = 6.0;
uniform float fade_out = 1.4;
// ---- the switches the other nodes use. Every one of them is off by default, so the
// hero's twelve wedges stand exactly where they stood when the look gate passed.
// 1 stands a piece on a crack arm (the slam). 0 puts it anywhere in the ring, which is
// what a ring of stone spikes bursting through the floor needs.
uniform float arm_lock = 1.0;
// Multiplies the height only. A spike is a shard pulled upward, not a bigger shard:
// scaling the whole piece makes a boulder.
uniform float tall = 1.0;
// Stand the pieces along a line instead of in a ring: the lifted lip of a fissure.
// Metres of line, metres out to each side of it, and how fast the rip runs along it.
uniform float line_len = 0.0;
uniform float line_width = 0.0;
uniform float line_speed = 0.0;
// Draw only the hits whose `kind` matches, -1 for all of them.
uniform float kind_filter = -1.0;

varying float v_lit;
varying float v_sid;
varying float v_shade;
// Face kind out of the mesh: 0 the flat top (which used to be the floor), 1 a side of
// fresh rock, 2 the underside. TerraluxMeshes.shards() and .plates() both write it.
varying float v_face;
varying float v_chip;
// Computed in vertex() because in fragment() NORMAL and VERTEX are in view space: the
// face's angle to the ground and the grit pattern both have to stay put in the world.
varying float v_up;
varying float v_sun;
varying vec3 v_local;
// v1.1.0: the face's own normal in the piece's frame (for tx_rock), and how high above the
// floor this point stands (the 8 cm at the foot are in the floor's shade).
varying vec3 v_lnorm;
varying vec3 v_lw;
varying float v_h;

void vertex() {
	int idx = int(UV2.x + 0.5);
	v_face = UV2.y;
	int slot = idx / max(per_hit, 1);
	int sub = idx - slot * max(per_hit, 1);
	float start = tx_hit_start(slot);
	int sid = tx_hit_surface(slot);
	float fs = float(sub) + float(tx_seed) * 0.0071;
	float h1 = tx_hash11(fs * 1.37);
	float h2 = tx_hash11(fs * 2.71 + 11.3);
	float h3 = tx_hash11(fs * 3.19 + 23.7);
	float h4 = tx_hash11(fs * 4.53 + 37.1);
	float h5 = tx_hash11(fs * 5.77 + 51.9);
	// The tail of each slot is chips: a tenth of the size, thrown further out and lying
	// at any angle.
	float chip = step(float(per_hit) * (1.0 - clamp(chip_share, 0.0, 0.9)) - 0.5,
		float(sub));
	v_chip = chip;
	// How far along a line this piece stands, and when the rip reaches it.
	float u = h2;
	float delay = h5 * 0.1;
	if (line_len > 0.0 && line_speed > 0.0) {
		delay += u * line_len / line_speed;
	}
	float t = tx_since(start) - delay;
	float life = linger + fade_out;
	// how many of the shards this ground grows at all
	float keep = step(h1 * 0.98, tx_surf_shard(sid));
	v_sid = float(sid);
	v_lit = (start > -900.0 && t >= 0.0 && t <= life && keep > 0.5
		&& tx_hit_strength(slot) > 0.02) ? 1.0 : 0.0;
	if (kind_filter >= 0.0 && abs(tx_hit_kind(slot) - kind_filter) > 0.25) {
		v_lit = 0.0;
	}
	vec3 hit = tx_hit_pos(slot);
	vec3 nrm = tx_hit_normal(slot);
	vec3 wp = hit;
	vec3 wn = nrm;
	if (v_lit > 0.5) {
		mat3 bas = tx_basis(nrm);
		float rr = mix(spread_min, spread_max * (1.0 + 0.45 * chip), h2)
			* radius * tx_hit_size(slot);
		int k = int(h3 * float(arm_count)) % max(arm_count, 1);
		float ang = arm_lock > 0.5
			? tx_arm_angle(k, arm_count, rr / max(radius, 0.001), arm_bend, tx_seed)
				+ (h4 - 0.5) * 0.12
			: h3 * TX_TAU + tx_hit_yaw(slot);
		vec3 radial = vec3(cos(ang), 0.0, sin(ang));
		// On a line the piece does not stand on a radius at all: it stands beside the
		// rip, leaning away from it, as far along as the tip has run.
		vec3 offset = radial * rr;
		if (line_len > 0.0) {
			vec2 fwd = vec2(cos(tx_hit_yaw(slot)), sin(tx_hit_yaw(slot)));
			vec2 sid2 = vec2(-fwd.y, fwd.x) * (h3 > 0.5 ? 1.0 : -1.0);
			radial = vec3(sid2.x, 0.0, sid2.y);
			vec2 fl = fwd * (u * line_len * tx_hit_size(slot))
				+ sid2 * (line_width * (0.55 + 0.7 * h4) * tx_hit_size(slot));
			offset = vec3(fl.x, 0.0, fl.y);
		}
		float sc = shard_size * (0.40 + 1.15 * h2) * tx_hit_size(slot)
			* (0.6 + 0.6 * tx_hit_strength(slot));
		sc *= mix(1.0, chip_scale * (0.6 + 0.8 * h5), chip);
		// lean away from the middle, turned on its own axis
		// 0.18 to 1.0 of the spread, not 0.35 to 1.0: a floor that breaks up leaves some
		// pieces standing nearly on end and tips others right over, and PASS.md S4 counts
		// the standing ones. All of them tipped the same amount is a row of sails.
		float tilt = mix((0.18 + 0.82 * h4) * tilt_spread,
			0.7 + 0.8 * h4, chip);
		float yaw = h3 * TX_TAU;
		float cy = cos(yaw);
		float sy = sin(yaw);
		float up_mul = max(tall, 0.01);
		// 1.0.1: tx_basis() is a mirror (its determinant is -1), and a mirror turns a
		// clockwise triangle anticlockwise. Up to 1.0 that drew every slab inside out:
		// cull_back hid the faces looking at the camera and showed the far walls from
		// inside, lit from behind (the Reddit report of 2026-10-15). Mirroring the piece
		// once more here, in its own space, makes the whole transform a rotation again,
		// so the mesh's clockwise-outside winding and outward normals (TerraluxMeshes)
		// arrive in the world the way they were built.
		vec3 mv = VERTEX * vec3(1.0, 1.0, -1.0);
		vec3 mn = NORMAL * vec3(1.0, 1.0, -1.0);
		vec3 lv = vec3(mv.x * cy - mv.z * sy, mv.y * up_mul,
			mv.x * sy + mv.z * cy);
		vec3 ln = vec3(mn.x * cy - mn.z * sy, mn.y / up_mul,
			mn.x * sy + mn.z * cy);
		// tilt around the tangent, so the shard leans outward along the arm
		vec3 axis = normalize(vec3(-radial.z, 0.0, radial.x));
		float ct = cos(tilt);
		float st = sin(tilt);
		lv = lv * ct + cross(axis, lv) * st + axis * dot(axis, lv) * (1.0 - ct);
		ln = ln * ct + cross(axis, ln) * st + axis * dot(axis, ln) * (1.0 - ct);
		lv *= sc;
		lv.x *= stout;
		lv.z *= stout;
		// a normal goes through the inverse of a stretch, or the widened sides lean wrong
		ln.x /= stout;
		ln.z /= stout;
		// Up, then back down into the floor when it is done. The base finishes **below**
		// the floor, never above it: round 2 of the look pass ended with every shard
		// showing the camera its underside, which is the floating-card look PASS.md S4
		// exists to catch. Buried by a tenth of its own size also puts the contact
		// shadow exactly where the rock meets the ground.
		float up_t = tx_ease_out(tx_progress(t, 0.0, rise_time), 2.6);
		float sink = tx_progress(t, linger, fade_out);
		float buried = sc * 1.35;
		float y = -buried + (buried - sc * (0.08 + 0.12 * h2)) * up_t - buried * sink;
		wp = hit + bas * (offset + vec3(0.0, y, 0.0) + lv);
		wn = bas * ln;
		v_shade = 0.75 + 0.5 * h2;
		v_up = dot(normalize(wn), normalize(tx_gy));
		v_sun = clamp(dot(normalize(wn), normalize(tx_sun)), 0.0, 1.0);
		v_local = lv / max(sc, 0.0001);
		v_lnorm = bas * ln;
		v_lw = bas * (lv / max(sc, 0.0001));
		v_h = dot(wp - hit, normalize(nrm));
	} else {
		v_lnorm = vec3(0.0, 1.0, 0.0);
		v_lw = vec3(0.0);
		v_h = 1.0;
	}
	VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
	// World to model space for a normal is the transpose of the model matrix (Godot then
	// applies MODEL_NORMAL_MATRIX, its inverse transpose).
	NORMAL = normalize(transpose(mat3(MODEL_MATRIX)) * wn);
}

void fragment() {
	if (v_lit < 0.5) {
		discard;
	}
	int sid = int(v_sid + 0.5);
	int q = tx_q();
	// v1.1.0 (SPEC_look_1128 section 3): the piece is lit by the scene's own sun and sky - no
	// painted lit side any more. What the shader gives it is the stuff it is made of:
	//   the top face   the floor the buyer was looking at a moment ago (its colour)
	//   a broken face  the floor's colour x0.8..1.15 in patches, with the layers of the ground
	//                  across it (stone, gravel) or darker toward the bottom (soil, mud)
	//   the rim        a little brighter: the edge is worn, and its normal already leans out
	//   the foot       the last 8 cm in the floor's shade
	// and three steps of unevenness in the normal (tx_rock).
	int grp = tx_soil_group(tx_surf_row(sid), tx_surf_crack(sid));
	vec3 floor_col = tx_col_ground.rgb;
	vec3 rock = mix(tx_col_debris.rgb, tx_surf_ground(sid), 0.55) * 0.95;
	vec4 rk = tx_rock(v_lw, v_lnorm, 1.0, q + 1);
	float is_top = (1.0 - smoothstep(0.25, 0.75, v_face)) * (1.0 - v_chip);
	float is_under = smoothstep(1.25, 1.75, v_face);
	float patch = tx_noise5(v_local.xz * 3.1 + v_local.y * 1.7 + float(tx_seed) * 0.01);
	vec3 broken = mix(floor_col, rock, 0.5) * 0.8 * mix(0.8, 1.15, patch) * rk.w;
	if (grp == 1) {
		// the layers of the ground, along the piece's own height
		float band = tx_noise5(vec2(v_local.y * 9.0, float(tx_seed) * 0.07));
		broken *= 0.85 + 0.3 * band;
	} else {
		// soil: darker toward the bottom of the piece (it came from deeper)
		broken *= mix(0.6, 1.0, smoothstep(0.0, 0.9, v_local.y));
	}
	// top_floor: how much of the top face is still the floor (1) rather than rock (0)
	vec3 col = mix(broken, mix(rock, floor_col, clamp(top_floor, 0.0, 1.0)) * rk.w, is_top);
	col = mix(col, rock * clamp(under_dark, 0.0, 1.0), is_under);
	// the worn rim
	col *= COLOR.r < 0.15 ? 1.12 : 1.0;
	ALBEDO = col * mix(1.0, v_shade, 0.4);
	// the bent normal: tx_rock's slope is in world orientation (v_lw, v_lnorm), taken to view space
	vec3 bend_v = (VIEW_MATRIX * vec4(rk.xyz, 0.0)).xyz;
	NORMAL = normalize(NORMAL + bend_v * (q > 0 ? 1.0 : 0.0));
	// the foot stands in the floor's shade
	AO = mix(0.5, 1.0, smoothstep(0.0, 0.08, v_h));
	AO_LIGHT_AFFECT = 0.3;
	EMISSION = vec3(0.0);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// QA of 2026-10-14: on Compatibility the slabs came out as black faces with white edges
	// (the shaded side gets far less of the cool fill there). Kept for v1.1.0: a little
	// emission of the rock's own colour on the faces turned from the sun.
	float facet = smoothstep(0.10, 0.60, v_sun);
	ALBEDO *= TX_COMPAT_SHARD_KEY;
	EMISSION += col * v_shade * TX_COMPAT_SHARD_FILL * (1.0 - 0.9 * facet);
#endif
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	EMISSION += tx_col_light.rgb * tx_emission * 0.25;
}
