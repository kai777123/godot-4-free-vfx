// Shared droplet ballistics. Every flying or falling bit of water this pack draws that is
// not a flat shell or a continuous ribbon - a bolt's tail, a splash's crown and foam, a
// drip letting go of a line, a jet's spray - is one of these, thrown once from a point and
// never touched again. One function, reused by undalux_bolt.gdshader, undalux_splash.gdshader,
// undalux_drip_line.gdshader and undalux_jet.gdshader so their droplets share one look.

#include "res://addons/undalux_fx/shaders/undalux_noise.gdshaderinc"

// Droplet `idx` of a burst, thrown from `origin` along a cone of `spread_deg` around `axis`
// (0 deg = straight along axis, 180 deg = any direction) at `speed0` metres/second, falling
// under `gravity` for up to `life` seconds (+/- a hashed variation) starting at `start`.
// `salt` tells two bursts on the same node apart (one per concurrent shot/event) so they do
// not repeat the same pattern. Returns the current position (same space as `origin`/`axis`);
// writes `alpha` (0 before birth and after death, eased in/out) and `size` (its current
// billboard scale, 0.8..1.15, slightly growing as it falls).
// Parameters are all "drop_"-prefixed on purpose (shader_audit.py SHADOW check): every
// shader that calls this also declares its own `gravity`/`size`/`life`/`start` uniforms, and
// a same-named local parameter would silently shadow those instead of erroring.
vec3 ud_drop(vec3 drop_origin, vec3 drop_axis, float drop_spread_deg, float drop_speed0, float drop_gravity,
		float drop_start, float drop_life, float drop_idx, float drop_salt, float drop_now,
		out float drop_alpha, out float drop_size) {
	vec3 h = ud_hash33(vec3(drop_idx, drop_salt, drop_idx * 0.37 + drop_salt + 11.0));
	float cos_min = cos(radians(clamp(drop_spread_deg, 0.0, 180.0)));
	float cz = mix(1.0, cos_min, h.x);
	float s2 = sqrt(max(1.0 - cz * cz, 0.0));
	float ang = h.y * UD_TAU;
	vec3 up = length(drop_axis) > 0.0001 ? normalize(drop_axis) : vec3(0.0, 1.0, 0.0);
	vec3 side = normalize(abs(up.y) < 0.95 ? cross(vec3(0.0, 1.0, 0.0), up) : cross(vec3(1.0, 0.0, 0.0), up));
	vec3 other = cross(up, side);
	vec3 dir = up * cz + side * (cos(ang) * s2) + other * (sin(ang) * s2);
	float spd = drop_speed0 * mix(0.7, 1.3, h.z);
	float dur = max(drop_life * mix(0.75, 1.3, h.x), 0.05);
	float t = drop_now - drop_start;
	if (t < 0.0 || t > dur) {
		drop_alpha = 0.0;
		drop_size = 0.0;
		return drop_origin;
	}
	vec3 pos = drop_origin + dir * spd * t;
	pos.y -= 0.5 * drop_gravity * t * t;
	float u = t / dur;
	drop_alpha = smoothstep(0.0, 0.08, u) * (1.0 - smoothstep(0.7, 1.0, u));
	drop_size = mix(0.8, 1.15, u);
	return pos;
}
