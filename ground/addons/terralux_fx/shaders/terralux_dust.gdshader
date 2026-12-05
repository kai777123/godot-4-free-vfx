shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

// TERRALUX: everything airborne. One shader for the crawling ring, the middle column and
// a footstep's single puff - they are the same cloud with different numbers (how far out,
// how high, how flat), which is why the ring and the column of a slam cost one shader and
// two materials instead of two shaders.
//
// The elements are quads turned to face the camera. The first build crossed three quads
// around the puff's own axis instead, to make a volume rather than a card - and at the
// 24 degree overhead angle PASS.md fixes, a flattened cross of quads reads as exactly
// that: a star of flat blades (see _dev/review/, round 4 of the step 2 look pass). A
// screen-aligned quad with a soft, torn edge is what a cloud of soil looks like, and it
// costs a quarter of the triangles, so there is room for more puffs.
//
// Where a quad cuts into the floor it is faded out: with the depth texture where there is
// one, and with the quad's own height on Compatibility, which has none (NOTES.md C3).
// These meshes put UV.y = 0 at the bottom (TerraluxMeshes._quad), the opposite end from a
// QuadMesh.

#include "res://addons/terralux_fx/shaders/terralux_noise.gdshaderinc"
#include "res://addons/terralux_fx/shaders/terralux_place.gdshaderinc"
#include "res://addons/terralux_fx/shaders/terralux_surfaces.gdshaderinc"
#include "res://addons/terralux_fx/shaders/terralux_look.gdshaderinc"

// Puffs per hit slot.
uniform int per_hit = 12;
// Where the cloud starts and how far out it crawls, in metres.
uniform float start_radius = 0.35;
uniform float spread = 1.8;
// How high it climbs, in metres, before the ground row's own dust_rise is applied.
uniform float rise = 0.5;
// Squashes a puff across the screen's up direction: 0.35 is a cloud that hugs the floor.
uniform float flatten = 1.0;
// Size of one puff in metres, at the start and at the end of its life.
uniform float puff_size = 0.8;
uniform float grow = 2.1;
// Seconds a puff lasts, before the ground row's dust_life is applied.
uniform float life = 1.5;
// Fraction of its life a puff spends coming up (the rest is the fade).
uniform float peak_at = 0.26;
// Multiplies the ground row's dust_amount.
uniform float density = 1.0;
// Spin, radians per second.
uniform float roll = 0.7;
// Metres over which a quad fades out where it cuts the floor.
uniform float soft_metres = 0.4;
// Extra turn, so a second cloud on the same hit is not the first one again.
uniform float angle_offset = 0.0;
// How solid one puff is. Round 2 of the step 2 look pass: at 1.0 the overlapping quads
// of a column saturate into a white cauliflower, which is the single most "cheap"-looking
// thing a dust effect can do.
uniform float opacity = 0.45;
// How far apart the lit side and the shadow side of a puff are pulled. 0 is the flat
// cloud this shader drew before the second look round, where every puff was the same
// value all over and a ring of them read as a ring of discs.
uniform float shade_depth = 1.0;
// How hard the noise bites into the silhouette. 0 is a round blob with a soft edge.
uniform float billow = 1.0;
// How much a puff rolls outward and over itself as it climbs, in puff radii.
uniform float curl = 0.55;
// ---- the three switches the other nodes use (all off by default, so the hero's own
// ring and column are the same cloud they were when the step 2 look gate passed)
// A cloud laid along a line instead of out of a point: a fissure's rip and a skid both
// want it. Metres of line, metres the puffs scatter sideways, and how fast the tip runs
// along it (0 = the whole line at once). The hit's yaw is the direction.
uniform float line_len = 0.0;
uniform float line_width = 0.0;
uniform float line_speed = 0.0;
// Draw only the hits whose `kind` matches, -1 for all of them. TerraluxFootfall3D keeps
// a step, a landing and a skid in one hit ring and gives each layer its own kind.
uniform float kind_filter = -1.0;
// 0 = a puff lives once and is gone (every one-shot). 1 = the puffs cycle for ever, each
// on its own phase: a drifting haze that never has a start or an end.
uniform float loop_phase = 0.0;
// Metres above the floor a puff starts at, if it comes **down** instead of up: the sand
// an earthquake shakes out of a ceiling (TerraluxQuake3D). 0 is every other effect in the
// pack, where dust is thrown up off the floor, and at 0 the branch below is not taken at
// all, so the hero's cloud is the one the look gate passed.
uniform float fall_from = 0.0;
// Seconds over which the puffs of one hit start, spread evenly: 0 is all of them at
// once (every layer but one). The slam's column uses 0.5, so it keeps feeding from the
// floor while its first puffs are already high - the root of a column of thrown soil
// stays on the ground until the last of it has gone up.
uniform float stagger = 0.0;

#define TX_COMPAT_DUST_LAYERS 3.6
#define TX_COMPAT_DUST_GAIN 1.2

#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
uniform sampler2D tx_depth : hint_depth_texture, repeat_disable, filter_nearest;
#endif

// fbm with every octave turned 37 degrees against the one before it. See the same
// function in terralux_crack: without the turn the octaves pile up on one square
// lattice and a hard-edged shape cut out of them shows that lattice as blocks.
float tx_dust_fbm(vec2 p, int octaves) {
	mat2 turn = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	float sum = 0.0;
	float amp = 0.5;
	for (int i = 0; i < octaves; i++) {
		sum += amp * tx_vnoise2(p);
		p = turn * p * 2.07 + vec2(11.3, 7.9);
		amp *= 0.52;
	}
	return sum / 0.96;
}

varying float v_a;
varying float v_sid;
varying float v_seedf;
// The key light in the puff's own quad space: x and y across the quad, z towards the
// camera. Worked out in vertex() because the quad is spun on its own axis and the
// fragment only knows the unspun UV.
varying vec3 v_light;
// How big this puff is against the others of its layer, 0..1, and how far through its
// life it is. The first keeps the small ones crisp and the big ones soft, the second
// turns a tight clod into a loose one.
varying float v_big;
varying float v_age;
// v1.1.0: the quad's spin (cos, sin), to turn the made-up ball normal into view space;
// fragment -> light: the density and the cover of this pixel
varying vec2 v_spin;
varying float v_dens;
varying float v_cover;
// 0 in the middle of the cloud, 1 on its outside. Per puff, never per pixel: with the sun
// behind it a cloud is dark in the middle and bright at the edge, and 1c learnt that doing
// that **inside** one puff draws a bright ring round every puff (SPEC_look_1128 section 11's
// "sticker"). This is the same gradient taken across the cloud as a whole.
varying float v_out;
// Which way is "out of the cloud" on this card, in the card's own unspun frame, and how
// much this pixel faces that way. Light comes into a cloud from the outside, so only the
// outward half of a puff's rim is lit from behind; lighting the whole rim draws a closed
// ring on every puff, which is what 1c and step 5's sixth try both did.
varying vec2 v_outdir;
varying float v_face;

void vertex() {
	int idx = int(UV2.x + 0.5);
	int slot = idx / max(per_hit, 1);
	int sub = idx - slot * max(per_hit, 1);
	float start = tx_hit_start(slot);
	int sid = tx_hit_surface(slot);
	float fs = float(sub) + float(tx_seed) * 0.0091 + angle_offset;
	float h1 = tx_hash11(fs * 1.17);
	float h2 = tx_hash11(fs * 2.37 + 7.7);
	float h3 = tx_hash11(fs * 3.53 + 19.1);
	float h4 = tx_hash11(fs * 4.91 + 31.3);
	// Where this puff sits along its layer: the angle around the ring, or how far along
	// the line. Both modes read the same number, so the hero's ring is unchanged.
	float u = (float(sub) + 0.35 + 0.3 * h1) / float(max(per_hit, 1));
	float h5 = tx_hash11(fs * 6.13 + 43.7);
	float delay = h4 * 0.18 + stagger * h5;
	// On a line the tip has to reach a puff before it goes off, so the puff's own clock
	// starts when the rip passes it.
	if (line_len > 0.0 && line_speed > 0.0) {
		delay += u * line_len / line_speed;
	}
	float dur = max(life * mix(0.7, 1.3, tx_surf_dust_life(sid) * 0.35), 0.05);
	float t = tx_since(start) - delay;
	float p = t / dur;
	if (loop_phase > 0.5) {
		// A haze has no beginning: every puff is at its own point of its own cycle.
		p = fract(max(tx_since(start), 0.0) / dur + h1);
		t = p * dur;
	}
	float amount = tx_surf_dust_amount(sid) * density;
	float on = (start > -900.0 && p >= 0.0 && p <= 1.0 && amount > 0.01
		&& tx_hit_strength(slot) > 0.02) ? 1.0 : 0.0;
	if (kind_filter >= 0.0 && abs(tx_hit_kind(slot) - kind_filter) > 0.25) {
		on = 0.0;
	}
	v_sid = float(sid);
	v_seedf = fs;
	vec3 hit = tx_hit_pos(slot);
	vec3 nrm = tx_hit_normal(slot);
	vec3 wp = hit;
	if (on > 0.5) {
		mat3 bas = tx_basis(nrm);
		float str = tx_hit_strength(slot);
		// Stratified, not random: ten puffs at ten random angles leave holes in the ring
		// and PASS.md S6 counts how much of the circle is covered.
		float ang = u * TX_TAU + angle_offset + tx_hit_yaw(slot);
		// outward: fast at first, then it stops - dust does not drift on for ever
		float out_t = tx_ease_out(clamp(p, 0.0, 1.0), 2.2);
		// The spread between one puff and the next is kept narrow: at +-30 % only a
		// third of the puffs are at any one radius and the ring stops being a ring
		// (PASS.md S6 counts how much of the circle it covers).
		float rr = (start_radius + spread * out_t * (0.82 + 0.36 * h2)
			* (0.6 + 0.8 * tx_surf_dust_drift(sid) * 0.5)) * tx_hit_size(slot);
		float climb = rise * (0.35 + 1.3 * tx_surf_dust_rise(sid))
			* pow(clamp(p, 0.0, 1.0), 0.7) * (0.6 + 0.8 * h3) * tx_hit_size(slot);
		if (stagger > 0.0) {
			// The late starters have less of the blow behind them: they climb to a
			// third of the height, so the column tapers and its foot stays on the floor
			// until the last of it has gone, instead of a second cloud floating up on
			// its own at 1.5 s.
			climb *= mix(1.0, 0.35, h5);
		}
		if (fall_from > 0.0) {
			// Falling, not rising: the puff starts up near the ceiling and sinks,
			// slowly at first (it is the air that carries it, not gravity), and the
			// `climb` above is kept as the small puff it makes where it lands.
			climb = fall_from * tx_hit_size(slot) * (0.7 + 0.6 * h3)
				* (1.0 - pow(clamp(p, 0.0, 1.0), 1.5)) + climb * 0.15;
		}
		// Size: squared, not flat, so the layer is mostly small puffs with a few big
		// ones among them. A ring of same-sized puffs is a ring of discs however good
		// the shape of one of them is (PASS.md N2 counts how round they are).
		float big = h4 * h4;
		float sz = puff_size * tx_hit_size(slot) * (0.52 + 1.25 * big)
			* mix(0.55, grow, clamp(p * 1.3, 0.0, 1.0)) * (0.7 + 0.5 * str);
		// where the middle of the puff is, on the floor's own frame
		vec3 air = (tx_wind + tx_velocity * 0.25) * t;
		vec2 along = vec2(cos(ang), sin(ang)) * rr;
		if (line_len > 0.0) {
			// A line, not a ring: forward along the hit's yaw, scattered sideways. The
			// sideways spread grows with the puff's age, so a rip's dust rolls off the
			// crack instead of staying in a pipe.
			vec2 fwd = vec2(cos(tx_hit_yaw(slot)), sin(tx_hit_yaw(slot)));
			vec2 side = vec2(-fwd.y, fwd.x);
			along = fwd * (u * line_len * tx_hit_size(slot))
				+ side * ((h2 - 0.5) * 2.0 * (line_width + spread * out_t * 0.6)
					* tx_hit_size(slot));
		}
		// Rolling, not flying: a cloud of soil turns over as it climbs, so the puff is
		// pushed further out the higher it gets and lifted where it is furthest out.
		// This is the difference between dust that billows and dust that slides.
		float roll_t = sin(clamp(p, 0.0, 1.0) * TX_TAU * 0.5) * curl;
		vec2 outward = length(along) > 0.0001 ? normalize(along) : vec2(1.0, 0.0);
		along += outward * roll_t * sz * 0.9;
		float lift = climb + roll_t * sz * 0.45 * flatten;
		vec3 mid = hit + bas * vec3(along.x, lift + sz * 0.3 * flatten, along.y) + air;
		// ... and the quad turned to face the camera, spinning on its own axis
		float turn = roll * t * (h3 - 0.5) * 2.0 + h1 * TX_TAU;
		float cs = cos(turn);
		float ss = sin(turn);
		vec2 q = vec2(VERTEX.x * cs - VERTEX.y * ss, VERTEX.x * ss + VERTEX.y * cs);
		vec3 right = INV_VIEW_MATRIX[0].xyz;
		vec3 up = INV_VIEW_MATRIX[1].xyz;
		wp = mid + (right * q.x + up * q.y * flatten) * sz;
		// The light, turned into the quad's own unspun frame.
		vec2 lb = vec2(dot(tx_sun, right), dot(tx_sun, up));
		v_light = vec3(lb.x * cs + lb.y * ss, -lb.x * ss + lb.y * cs,
			dot(tx_sun, INV_VIEW_MATRIX[2].xyz));
		v_big = big;
		v_out = tx_sat(length(vec2(length(along), lift))
			/ max((start_radius + spread) * tx_hit_size(slot), 0.05));
		vec3 radial = mid - hit;
		vec2 rb = vec2(dot(radial, right), dot(radial, up));
		vec2 rq = vec2(rb.x * cs + rb.y * ss, -rb.x * ss + rb.y * cs);
		v_outdir = length(rq) > 0.0001 ? normalize(rq) : vec2(0.0, 1.0);
		v_spin = vec2(cs, ss);
		v_age = clamp(p, 0.0, 1.0);
		// v1.1.0 (step 5): a puff the camera is standing in. Once a puff is wider than
		// the distance to it, the only part of its ball still on the frame is the slice
		// next to where the card is tangent to it, and a tangent arc of a circle that
		// wide is a **straight line**: the 1c gate's vertical cut at x = 230 was one
		// puff 8 times wider than its own distance, its edge running 500 px down the
		// frame. Faded out over the last stretch, by how big it is against how far off
		// it is, so a small puff may still come close.
		float cam_d = length(mid - INV_VIEW_MATRIX[3].xyz);
		float near = smoothstep(0.55, 1.35, cam_d / max(sz, 0.02));
		v_a = tx_bump(clamp(p, 0.0, 1.0), clamp(peak_at, 0.05, 0.9))
			* clamp(amount, 0.0, 1.5) * str * tx_level * near;
	} else {
		v_a = 0.0;
		v_out = 1.0;
		v_outdir = vec2(0.0, 1.0);
		v_light = vec3(0.0, 0.0, 1.0);
		v_big = 0.0;
		v_spin = vec2(1.0, 0.0);
		v_age = 0.0;
	}
	VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
}

void fragment() {
	if (v_a <= 0.002) {
		discard;
	}
	int sid = int(v_sid + 0.5);
	int q = tx_q();
	vec2 c = UV * 2.0 - 1.0;
	float d = length(c);
	if (d >= 1.0) {
		discard;
	}
	// v1.1.0 (SPEC_look_1128 section 4): the puff is a density, not a cut-out. A ball
	// sat(1 - d^2)^1.5 times a turbulent fbm (quintic, each octave turned 37 degrees, its
	// coordinates pushed about by a second noise - `curl` is how far), and the edge is where
	// that density runs out: there is no threshold, so there is no line and no corner.
	// `billow` is how much the fbm bites. The edge eats inward with age (e 0.15 -> 0.6), so an
	// old puff thins out and tears instead of shrinking as a disc.
	// the puff's own offset into the noise, folded small: v_seedf carries the node's seed and
	// can run into the millions, where a float has no fraction left and the noise went to
	// flat squares (look1128 1c)
	vec2 sp = vec2(fract(v_seedf * 0.1031), fract(v_seedf * 0.0713)) * 61.0;
	vec2 uvp = UV * 3.4 + sp;
	float warp = 0.35 * curl / 0.55;
	vec2 wsl;
	float wx = tx_fbm5_d(uvp * 0.9 + vec2(5.2, 1.3) + vec2(v_age * 0.4), 2, wsl);
	float wy = tx_noise5(uvp * 0.9 + vec2(1.7, 9.2) - vec2(v_age * 0.3));
	vec2 wp2 = uvp + (vec2(wx, wy) - 0.5) * 2.0 * warp * 2.6;
	vec2 fsl;
	// 4 octaves at most (5 put a slam's peak over SPEC_look_1128's 1.5 ms)
	int oct = q == 0 ? 2 : (q == 1 ? 3 : 4);
	float fb = tx_fbm5_d(wp2 + vec2(v_age * 0.6), oct, fsl);
	// ... and a second fbm in metres, so a big puff tears as finely as a small one: in the
	// puff's own UV a 4 m puff tore in 1 m pieces and its edge ran straight across the
	// frame for hundreds of pixels (look1128 1c)
	vec3 wq = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// step 5: 3 octaves where 1c had 2. The finest is 8 cm, which is what tears the
	// faint outer skin of a big puff; with 2 the skin's 10 % line followed the ball's
	// own circle and ran straight for 25 px (SPEC_look_1128 section 9: 18).
	float fw = tx_fbm5(vec2(wq.x + 0.7 * wq.y, wq.z - 0.5 * wq.y) * 3.0 + sp, q == 0 ? 2 : 3);
	fb = mix(fb, fw, 0.45);
	// kept before the stretch below, so it still has the fine detail the stretch flattens:
	// this is what the floor's cut is roughened with (see `jit`)
	float fmix = fb;
	// value-noise fbm sits in about 0.3..0.7: stretched to 0..1 so it can tear the edge
	fb = tx_sat((fb - 0.5) * 2.6 + 0.5);
	float ball = pow(tx_sat(1.0 - d * d), 1.5);
	float dens = ball * (0.35 + 1.3 * mix(0.5, fb, clamp(billow, 0.0, 2.0)));
	// step 5: the faint outer skin. Out there the density runs out so slowly that its
	// 10 % line follows the ball's own circle for 30 px at a time; one fine octave, worth
	// nothing in the middle and +-80 % at the rim, tears that skin into the threads a
	// cloud's edge is made of. 15 px across at the close camera, so it breaks a run
	// shorter than the 18 px the gate allows.
	float rim_t = tx_sat((d - 0.2) / 0.8);
	float rim_n = (tx_vnoise2(wp2 * 11.0 + vec2(31.7, 5.1)) - 0.5)
		+ (tx_vnoise2(wp2 * 23.0 + vec2(7.3, 41.9)) - 0.5) * 0.5;
	dens *= 1.0 + rim_t * rim_n * 1.45;
	// ... and nothing at all in the card's outer 15 %. The tear above lifts the density
	// right out to d = 1, where `discard` then chops it along the card's own circle, and
	// on a card wider than the frame that circle is **straight** where it is tangent to
	// the screen - the wedges with square corners the slam's backlit column showed. Out
	// here the ball is worth 0.01 anyway, so nothing visible is lost.
	dens *= smoothstep(1.0, 0.82, d);
	float e = mix(0.15, 0.6, v_age);
	float cover = tx_sat((dens - e) / (1.0 - e));
	if (cover <= 0.0) {
		discard;
	}
	// step 5: where a card meets the floor - either of the two ways below - the fade is
	// a plane cut across a card that faces the camera, which on the screen is a
	// **straight line**, and the 1c gate measured 40 px of it. The same noise that tears
	// the cloud is worth +-12 cm of floor here, so the cut is as ragged as the cloud is.
	// -1..1, fine in pixels whatever the puff's size (the puff's own fbm) and fine in
	// metres whatever the screen (the world fbm): the two together break the cut at both
	// ends of the frame.
	float jit = (fmix - 0.5) * 1.4 + (fw - 0.5) * 0.6;
	float soft = 1.0;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	float raw = texture(tx_depth, SCREEN_UV).r;
	vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	vec4 view = INV_PROJECTION_MATRIX * ndc;
	view.xyz /= view.w;
	float gap = -view.z - (-VERTEX.z);
	// The fade is **at least 10 px wide**, not 40 cm deep. A card faces the camera, so the
	// floor cuts it along a line of equal depth - a straight line across the screen - and
	// at the bottom of the frame, where a metre of floor is a few pixels, 40 cm of fade is
	// a hard edge (the 1c gate measured 33 to 40 px of it). Roughened by the same noise
	// that tears the cloud, by most of the band's own width, so the cut is never a line.
	float band = max(soft_metres, fwidth(gap) * 10.0);
	soft = clamp((gap + jit * band * 0.8) / band, 0.0, 1.0);
#else
	soft = clamp(0.35 + UV.y * 3.0 + jit * 0.25, 0.0, 1.0);
#endif
	// and the floor itself: the cloud thins out over its last 25 cm above it. SPEC_look_1128
	// had 6 cm; at the demo's grazing angles a fade that short drew the floor's line straight
	// across every quad standing in it (look1128 1c)
	vec3 wpos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float above = dot(wpos - tx_origin, normalize(tx_gy));
	float hband = max(0.25, fwidth(above) * 10.0);
	soft *= smoothstep(0.0, hband, above + jit * hband * 0.8);
	// the colour: the floor's dust, pulled 30 % toward grey
	vec3 col = mix(tx_col_dust.rgb, tx_surf_dust(sid), 0.5);
	float lum = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col = mix(col, vec3(lum), 0.3);
	// the normal: the ball, bent by the fbm's slope, turned from the quad's spin into view space
	vec2 nb = c * 0.95 - fsl * 0.5 * 0.35;
	vec3 nq = normalize(vec3(nb, sqrt(max(1.0 - min(dot(nb, nb), 1.0), 0.04))));
	vec3 nv = vec3(nq.x * v_spin.x - nq.y * v_spin.y, nq.x * v_spin.y + nq.y * v_spin.x, nq.z);
	NORMAL = normalize(nv);
	// the underside takes a quarter of the floor's colour (the light bounced off it)
	vec3 nw = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	col = mix(col, tx_col_ground.rgb * 1.4, 0.25 * tx_sat(-dot(nw, normalize(tx_gy))));
	// step 5: with the sun behind it the deep middle of a cloud goes dark, and most of
	// what lights it here is the sky's ambient, which light() never sees. Taken off the
	// colour so the ambient goes with it (light() does the key light's half).
	vec3 to_cam = normalize(INV_VIEW_MATRIX[3].xyz - wpos);
	float bl_f = tx_sat(-dot(to_cam, normalize(tx_sun)));
	col *= 1.0 - 0.55 * bl_f * (1.0 - v_out) * (1.0 - 0.5 * tx_sat(dot(normalize(c + vec2(0.0001)), v_outdir)));
	v_dens = dens;
	v_cover = cover;
	v_face = tx_sat(dot(normalize(c + vec2(0.0001)), v_outdir));
	// x3 where the old cut-out had x2: a density thins its own edge, so the same opacity
	// read as half the cloud (look1128 1c); the 0.55 ceiling below still holds
	float a = (1.0 - exp(-2.2 * cover)) * v_a * soft * tx_col_dust.a * opacity * 3.0;
	// young lumps at most 0.55
	a = min(a, 0.55);
	col = tx_compat_col(col);
	float near_floor = 1.0;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// Every Compatibility correction below assumes the floor is what is behind the puff
	// (README, Known limitations); faded out between 1.2 m and 2.4 m above the floor.
	near_floor = 1.0 - smoothstep(1.2, 2.4, above);
	float over = clamp((tx_screen_l(col) - tx_screen_l(tx_col_ground.rgb)) * 6.0, 0.0, 1.0)
		* (1.0 - smoothstep(0.62, 0.76, tx_lin_to_srgb(tx_screen_l(tx_col_ground.rgb))))
		* near_floor;
	a = 1.0 - pow(1.0 - a, mix(1.0, TX_COMPAT_DUST_LAYERS, over));
	col *= mix(1.0, TX_COMPAT_DUST_GAIN, over);
#endif
	a = mix(a, tx_blend_alpha_stack(a, col), near_floor);
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	ALPHA = a;
}

void light() {
	// SPEC_look_1128 section 4: wrapped 0.6 round the terminator, the dense core a third
	// darker (light does not get through it), and the thin edge lit from behind
	float ndl = dot(NORMAL, LIGHT);
	float thick = tx_sat(v_dens);
	float bl = tx_sat(dot(VIEW, -LIGHT));
	// v1.1.0 (step 5): with the sun behind it, the deep middle of a cloud is the darkest
	// thing in the frame - the light has to come the whole way through it - while the
	// thin edge is the brightest. 1c raised the edge alone and every puff turned into a
	// glowing ring; this lowers the **middle**, which has no edge of its own to draw, and
	// only while the sun is behind (a side-lit puff keeps the shape it had). Squared, so
	// it is the densest core and not the whole cloud that goes dark.
	float core_block = 1.0 - 0.75 * bl * (1.0 - v_out);
	float wrap = tx_wrap_diffuse(ndl, 0.6) * (1.0 - 0.35 * thick) * core_block;
	// SPEC_look_1128 as written: pow(., 4) * 1.2 * (1 - a). Taken per unit of cover (brighter
	// thin edges) it met the backlit-rim number but drew every puff as a glowing ring (1c)
	// wider in angle and twice as strong as 1c's, because what has to come out of it is
	// the **difference** between the thin edge and the middle, and the middle is now being
	// held down (above) instead of the edge being pushed up on its own
	// Per puff, not per pixel. Anything here that reads `v_cover` is brightest exactly
	// where a puff thins out, which is its own rim, and a heap of puffs with lit rims is
	// a heap of rings - 1c drew that, and so did step 5's sixth and seventh tries. What
	// is left is the one thing that is true of a cloud and not of a puff: the light gets
	// in from the outside, so the puffs out there are the bright ones.
	float back = pow(bl, 3.0) * 2.1 * (1.0 - v_cover) * (0.2 + 1.2 * v_out)
		* (0.2 + 1.0 * v_face);
	// shade_depth 0 is the flat cloud of before: the same light all over
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * mix(0.55, wrap + back, clamp(shade_depth, 0.0, 1.0)) * ATTENUATION;
}
