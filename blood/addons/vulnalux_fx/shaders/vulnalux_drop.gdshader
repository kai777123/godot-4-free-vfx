// Drops in flight (VulnaluxSpray3D, the drops that fall from a wound's drips, VulnaluxDrip3D).
// A world-space batch of quads (VulnaluxMeshes.batch, top_level at the origin): quad i reads
// its start from d_p0[i] = (position, start second) and d_v0[i] = (velocity, size in metres;
// a negative size is a soft puff: blood mist, or dust when bloodless).
// No physics: the flight is a parabola; the floor is the plane y = floor_y and up to two walls
// are planes walls[k] = (normal, d) with dot(normal, p) = d. The first moment a drop meets one
// is solved here (VulnaluxSpray3D solves the same on the CPU) and the drop is gone from this
// batch: VulnaluxStain3D draws the splat it made from then on, flat on that surface.
// A drop can also hang before it falls (VulnaluxDrip3D's bead on a blade tip): its size is
// stored as size + 10 * (tenths of a second it hangs), and it swells at its start point.
// Bloodless (blood = false): sparks that streak, bounce once off the floor and burn out; dust.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://addons/vulnalux_fx/shaders/vulnalux_common.gdshaderinc"

uniform float vx_time = 0.0;
uniform bool blood = true;
uniform vec4 d_p0[64];
uniform vec4 d_v0[64];
uniform int d_n = 0;
uniform float floor_y = 0.0;
uniform vec4 walls[2];
uniform int wall_n = 0;
uniform float gravity = 9.8;
uniform float spark_life = 0.7;
// How thick the blood mist is (1 = as made in step 3a).
uniform float mist = 1.0;
uniform vec3 col_fresh : source_color = vec3(0.40, 0.035, 0.028);
uniform vec3 col_dark : source_color = vec3(0.16, 0.012, 0.01);
uniform vec3 col_dry : source_color = vec3(0.11, 0.03, 0.02);
uniform vec3 col_core : source_color = vec3(1.0, 0.86, 0.74);
uniform vec3 col_edge : source_color = vec3(1.0, 0.3, 0.1);
uniform vec3 col_halo : source_color = vec3(0.5, 0.03, 0.02);
uniform float glow_gain = 2.4;

// 0 drop in flight (or hanging), 2 puff, 3 spark, -1 hidden.
varying float v_kind;
varying vec2 v_q;
varying float v_age;
varying float v_rnd;
// A drop in flight: its width and length in metres (v_len < 0 = a hanging bead, drawn round).
varying float v_sz;
varying float v_len;

// Seconds until a parabola from p with velocity v first reaches the plane (n, d) from its
// front side; a large number if never.
float plane_t(vec3 p, vec3 v, vec4 pl) {
	float c = dot(pl.xyz, p) - pl.w;
	if (c <= 0.0) {
		return 1e6;
	}
	float a = -0.5 * gravity * pl.y;
	float b = dot(pl.xyz, v);
	if (abs(a) < 1e-5) {
		return b < -1e-5 ? -c / b : 1e6;
	}
	float disc = b * b - 4.0 * a * c;
	if (disc < 0.0) {
		return 1e6;
	}
	float sq = sqrt(disc);
	float t1 = (-b - sq) / (2.0 * a);
	float t2 = (-b + sq) / (2.0 * a);
	float lo = min(t1, t2);
	float hi = max(t1, t2);
	return lo > 1e-4 ? lo : (hi > 1e-4 ? hi : 1e6);
}

void vertex() {
	int i = int(CUSTOM0.x + 0.5);
	int ic = clamp(i, 0, 63);
	vec4 P = d_p0[ic];
	vec4 V = d_v0[ic];
	float t = vx_time - P.w;
	vec2 q = UV * 2.0 - 1.0;
	v_q = q;
	v_rnd = CUSTOM0.y;
	v_kind = -1.0;
	v_age = t;
	v_sz = 0.0;
	v_len = -1.0;
	vec3 wp = vec3(0.0, -1000.0, 0.0);
	vec3 nw = vec3(0.0, 1.0, 0.0);
	vec3 cam_r = INV_VIEW_MATRIX[0].xyz;
	vec3 cam_u = INV_VIEW_MATRIX[1].xyz;
	float hang = V.w > 0.0 ? floor(V.w / 10.0) * 0.1 : 0.0;
	float sz = V.w > 0.0 ? V.w - floor(V.w / 10.0) * 10.0 : -V.w;
	if (i < d_n && t < 0.0 && t > -hang && sz > 0.0) {
		// Hanging: a bead swelling at its start point before it lets go.
		float f = 1.0 + t / max(hang, 1e-3);
		float r = sz * (0.35 + 0.65 * f);
		vec3 c = P.xyz - vec3(0.0, r * 0.7, 0.0);
		vec3 view = normalize(c - CAMERA_POSITION_WORLD);
		vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), view) + vec3(1e-5, 0.0, 0.0));
		wp = c + side * q.x * r * 0.55 + vec3(0.0, 1.0, 0.0) * q.y * r * (0.6 + 0.25 * f);
		nw = -view;
		v_kind = 0.0;
	} else if (i < d_n && t >= 0.0 && sz > 0.0) {
		if (V.w < 0.0) {
			// A soft puff: drag-slowed, growing, fading.
			float k = 3.0;
			vec3 p = P.xyz + V.xyz * (1.0 - exp(-k * t)) / k + vec3(0.0, blood ? -0.05 * t * t : 0.1 * t, 0.0);
			float r = sz * (0.4 + 1.4 * (1.0 - exp(-3.0 * t)));
			wp = p + (cam_r * q.x + cam_u * q.y) * r;
			nw = -normalize(p - CAMERA_POSITION_WORLD);
			v_kind = t < 3.0 ? 2.0 : -1.0;
		} else {
			float th = plane_t(P.xyz, V.xyz, vec4(0.0, 1.0, 0.0, floor_y));
			bool wall_first = false;
			for (int k = 0; k < 2; k++) {
				if (k >= wall_n) {
					break;
				}
				float tw = plane_t(P.xyz, V.xyz, walls[k]);
				if (tw < th) {
					th = tw;
					wall_first = true;
				}
			}
			vec3 p = P.xyz + V.xyz * t + vec3(0.0, -0.5 * gravity * t * t, 0.0);
			vec3 vel = V.xyz + vec3(0.0, -gravity * t, 0.0);
			bool flying = t < th;
			if (!blood && !flying && !wall_first) {
				// A spark bounces once off the floor, losing most of its speed, and slides on.
				vec3 vel_l = V.xyz + vec3(0.0, -gravity * th, 0.0);
				vec3 p_l = P.xyz + V.xyz * th + vec3(0.0, -0.5 * gravity * th * th, 0.0);
				float tb = t - th;
				vec3 vb = vec3(vel_l.x * 0.45, -vel_l.y * 0.28, vel_l.z * 0.45);
				p = p_l + vb * tb + vec3(0.0, -0.5 * gravity * tb * tb, 0.0);
				p.y = max(p.y, floor_y + 0.004);
				vel = vb + vec3(0.0, -gravity * tb, 0.0);
				flying = true;
			}
			if (flying) {
				float spd = length(vel);
				vec3 along = vel / max(spd, 1e-4);
				vec3 view = normalize(p - CAMERA_POSITION_WORLD);
				vec3 side = cross(along, view);
				side = length(side) > 1e-4 ? normalize(side) : cam_r;
				// Step 7 (blind check: drops read as needles): a blood drop is a round head with
				// a thin tail; the speed stretches the tail, at most to 3.2 x the drop's size,
				// and the drops vary in size. Sparks keep their long motion streak.
				float len;
				float w = sz;
				if (blood) {
					w = sz * (0.55 + 0.9 * fract(v_rnd * 7.31 + 0.13));
					len = w + min(spd * 0.012, w * 2.2);
				} else {
					len = sz + spd * 0.05;
				}
				v_sz = w;
				v_len = len;
				wp = p + side * q.x * w * 0.5 + along * q.y * len * 0.5;
				nw = -view;
				v_kind = blood ? 0.0 : (t < spark_life * (0.6 + 0.8 * v_rnd) ? 3.0 : -1.0);
			}
		}
	}
	VERTEX = wp;
	NORMAL = nw;
}

void fragment() {
	if (v_kind < -0.5) {
		discard;
	}
	vec3 alb = col_fresh;
	float alpha = 0.0;
	float rough = 0.12;
	vec3 emit = vec3(0.0);
	vec3 nrm = NORMAL;
	if (v_kind < 0.5) {
		// Drop: a glossy round head leading, a thin tail behind it (a hanging bead is round).
		float r = length(v_q);
		alpha = 1.0 - smoothstep(0.55, 1.0, r);
		vec2 hq = v_q;
		if (v_len > 0.0) {
			float hr = v_sz * 0.5;
			vec2 wq = vec2(v_q.x * hr, v_q.y * v_len * 0.5);
			float hy = v_len * 0.5 - hr;
			float dh = length(vec2(wq.x, wq.y - hy)) - hr * 0.86;
			float tt = clamp((hy - wq.y) / max(hy + v_len * 0.5, 1e-5), 0.0, 1.0);
			float dt = abs(wq.x) - hr * 0.42 * pow(1.0 - tt, 1.3);
			dt = wq.y > hy ? 1.0 : dt;
			float d = vx_smin(dh, dt, hr * 0.25);
			float aa = max(fwidth(d), 1e-5);
			alpha = 1.0 - smoothstep(-aa, aa, d);
			hq = vec2(wq.x, wq.y - hy) / max(hr, 1e-5);
		}
		alb = col_fresh * 0.85;
		nrm = normalize(vec3(clamp(hq, vec2(-1.0), vec2(1.0)) * 0.8, 1.0));
		emit = col_fresh * 0.16;
		// A small glint on the head (up-left of its centre) so a drop reads as liquid on a
		// dark background too; below 1, blood never blooms.
		emit += vec3(1.0, 0.9, 0.85) * 0.55 * exp(-pow(length(hq - vec2(-0.3, 0.35)) / 0.28, 2.0)) * alpha;
		rough = 0.14;
	} else if (v_kind < 2.5) {
		float r = length(v_q);
		float soft = pow(max(1.0 - r, 0.0), 1.6);
		float n = vx_fbm(v_q * 2.2 + v_rnd * 9.0 + vec2(0.0, v_age * 0.6));
		if (blood) {
			// Mist: a fine red haze, thick for an instant, thinning as it spreads.
			alpha = soft * (0.45 + 0.55 * n) * 0.95 * mist * exp(-v_age * 2.2);
			alb = col_fresh * 0.7;
			emit = col_fresh * 0.05 * exp(-v_age * 3.0);
		} else {
			alpha = soft * (0.3 + 0.6 * n) * 0.45 * exp(-v_age * 1.1) * smoothstep(0.0, 0.05, v_age);
			alb = col_fresh * 1.4;
		}
		rough = 1.0;
	} else {
		// Spark: a white-hot head cooling to orange and dark amber as it dies.
		float r = length(v_q);
		float life = clamp(v_age / max(spark_life * (0.6 + 0.8 * v_rnd), 0.01), 0.0, 1.0);
		vec3 band = vx_band3(r, 0.25, 0.55, 0.45);
		// Cools to a dark amber, never to blood red (the palette's halo leans red).
		vec3 amber_d = mix(col_edge, col_halo, 0.25) * 0.8;
		vec3 c = mix(vx_compose(col_core, col_edge, amber_d, band), vx_compose(col_edge, amber_d, amber_d * 0.5, band), life);
		alpha = band.z * (1.0 - life * life);
		emit = c * glow_gain * 1.6 * (1.0 - life * 0.7);
		alb = vec3(0.0);
		rough = 1.0;
	}
	NORMAL = nrm;
	ALBEDO = vx_safe(alb);
	ROUGHNESS = rough;
	SPECULAR = 0.6;
	EMISSION = vx_safe(emit);
	ALPHA = vx_safe1(alpha);
}
