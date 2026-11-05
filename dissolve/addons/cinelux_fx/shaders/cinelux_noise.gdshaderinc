// CINELUX shared noise and math helpers.
// Deterministic on all renderers (Forward+, Mobile, Compatibility, Web).
// All arguments and local variables are prefixed with _ to avoid SHADOW findings in any shader.

const float CN_TAU = 6.2831853;

float cn_hash11(float _p) {
	_p = fract(_p * 0.1031);
	_p *= _p + 33.33;
	_p *= _p + _p;
	return fract(_p);
}

float cn_hash12(vec2 _p) {
	vec3 _p3 = fract(vec3(_p.x, _p.y, _p.x) * 0.1031);
	_p3 += dot(_p3, _p3.yzx + 33.33);
	return fract((_p3.x + _p3.y) * _p3.z);
}

float cn_hash13(vec3 _p) {
	vec3 _p3 = fract(_p * 0.1031);
	_p3 += dot(_p3, _p3.zyx + 31.32);
	return fract((_p3.x + _p3.y) * _p3.z);
}

vec2 cn_hash22(vec2 _p) {
	vec3 _p3 = fract(vec3(_p.x, _p.y, _p.x) * vec3(0.1031, 0.1030, 0.0973));
	_p3 += dot(_p3, _p3.yzx + 33.33);
	return fract((_p3.xx + _p3.yz) * _p3.zy);
}

vec3 cn_hash33(vec3 _p) {
	vec3 _p3 = fract(_p * vec3(0.1031, 0.1030, 0.0973));
	_p3 += dot(_p3, _p3.yxz + 33.33);
	return fract((_p3.xxy + _p3.yxx) * _p3.zyx);
}

// ---------------------------------------------------------------- value noise

float cn_vnoise2(vec2 _p) {
	vec2 _i = floor(_p);
	vec2 _f = fract(_p);
	_f = _f * _f * (3.0 - 2.0 * _f);
	float _a = cn_hash12(_i);
	float _b = cn_hash12(_i + vec2(1.0, 0.0));
	float _c = cn_hash12(_i + vec2(0.0, 1.0));
	float _d = cn_hash12(_i + vec2(1.0, 1.0));
	return mix(mix(_a, _b, _f.x), mix(_c, _d, _f.x), _f.y);
}

float cn_vnoise(vec3 _p) {
	vec3 _i = floor(_p);
	vec3 _f = fract(_p);
	_f = _f * _f * (3.0 - 2.0 * _f);
	float _a = mix(cn_hash13(_i), cn_hash13(_i + vec3(1.0, 0.0, 0.0)), _f.x);
	float _b = mix(cn_hash13(_i + vec3(0.0, 1.0, 0.0)), cn_hash13(_i + vec3(1.0, 1.0, 0.0)), _f.x);
	float _c = mix(cn_hash13(_i + vec3(0.0, 0.0, 1.0)), cn_hash13(_i + vec3(1.0, 0.0, 1.0)), _f.x);
	float _d = mix(cn_hash13(_i + vec3(0.0, 1.0, 1.0)), cn_hash13(_i + vec3(1.0, 1.0, 1.0)), _f.x);
	return mix(mix(_a, _b, _f.y), mix(_c, _d, _f.y), _f.z);
}

// ---------------------------------------------------------------- fBm

float cn_fbm(vec3 _p, int _octaves) {
	float _sum = 0.0;
	float _amp = 0.5;
	float _norm = 0.0;
	vec3 _q = _p;
	for (int _o = 0; _o < 6; _o++) {
		if (_o >= _octaves) {
			break;
		}
		_sum += cn_vnoise(_q) * _amp;
		_norm += _amp;
		_q *= 2.02;
		_amp *= 0.5;
	}
	return _sum / max(_norm, 0.0001);
}

float cn_fbm2(vec2 _p, int _octaves) {
	float _sum = 0.0;
	float _amp = 0.5;
	float _norm = 0.0;
	vec2 _q = _p;
	for (int _o = 0; _o < 6; _o++) {
		if (_o >= _octaves) {
			break;
		}
		_sum += cn_vnoise2(_q) * _amp;
		_norm += _amp;
		_q *= 2.02;
		_amp *= 0.5;
	}
	return _sum / max(_norm, 0.0001);
}

// Sharp ridges for cracked ember margins and stone fissures
float cn_ridged(vec3 _p, int _octaves) {
	float _sum = 0.0;
	float _amp = 0.5;
	float _norm = 0.0;
	vec3 _q = _p;
	for (int _o = 0; _o < 6; _o++) {
		if (_o >= _octaves) {
			break;
		}
		float _n = 1.0 - abs(cn_vnoise(_q) * 2.0 - 1.0);
		_sum += _n * _n * _amp;
		_norm += _amp;
		_q *= 2.13;
		_amp *= 0.5;
	}
	return _sum / max(_norm, 0.0001);
}

// ---------------------------------------------------------------- voronoi

// Returns (distance to nearest cell center, distance to second nearest cell center).
// (_v.y - _v.x) drawn dark creates crisp geometric cracks.
vec2 cn_voronoi2(vec2 _p) {
	vec2 _i = floor(_p);
	vec2 _f = _p - _i;
	float _f1 = 8.0;
	float _f2 = 8.0;
	for (int _y = -1; _y <= 1; _y++) {
		for (int _x = -1; _x <= 1; _x++) {
			vec2 _g = vec2(float(_x), float(_y));
			vec2 _o = cn_hash22(_i + _g);
			float _d = length(_g + _o - _f);
			if (_d < _f1) {
				_f2 = _f1;
				_f1 = _d;
			} else if (_d < _f2) {
				_f2 = _d;
			}
		}
	}
	return vec2(_f1, _f2 - _f1);
}

vec2 cn_voronoi(vec3 _p) {
	vec3 _i = floor(_p);
	vec3 _f = _p - _i;
	float _f1 = 8.0;
	float _f2 = 8.0;
	for (int _z = -1; _z <= 1; _z++) {
		for (int _y = -1; _y <= 1; _y++) {
			for (int _x = -1; _x <= 1; _x++) {
				vec3 _g = vec3(float(_x), float(_y), float(_z));
				vec3 _o = cn_hash33(_i + _g);
				float _d = length(_g + _o - _f);
				if (_d < _f1) {
					_f2 = _f1;
					_f1 = _d;
				} else if (_d < _f2) {
					_f2 = _d;
				}
			}
		}
	}
	return vec2(_f1, _f2 - _f1);
}

// ---------------------------------------------------------------- helpers

mat3 cn_basis_from_normal(vec3 _n) {
	vec3 _up = abs(_n.y) < 0.95 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
	vec3 _t = normalize(cross(_up, _n));
	vec3 _b = cross(_n, _t);
	return mat3(_t, _n, _b);
}

float cn_overshoot(float _t, float _amount) {
	_t = clamp(_t, 0.0, 1.0);
	float _s = 1.0 - pow(1.0 - _t, 3.0);
	return _s + _amount * sin(_t * 3.14159265) * (1.0 - _t);
}

mat3 cn_rot_axis(vec3 _axis, float _ang) {
	float _c = cos(_ang);
	float _s = sin(_ang);
	float _k = 1.0 - _c;
	vec3 _a = _axis;
	return mat3(
		vec3(_c + _a.x * _a.x * _k, _a.x * _a.y * _k + _a.z * _s, _a.x * _a.z * _k - _a.y * _s),
		vec3(_a.x * _a.y * _k - _a.z * _s, _c + _a.y * _a.y * _k, _a.y * _a.z * _k + _a.x * _s),
		vec3(_a.x * _a.z * _k + _a.y * _s, _a.y * _a.z * _k - _a.x * _s, _c + _a.z * _a.z * _k));
}

vec3 cn_unit_from_index(float _idx, float _salt) {
	vec3 _h = cn_hash33(vec3(_idx, _salt, _idx * 0.37 + _salt));
	vec3 _v = _h * 2.0 - 1.0;
	return length(_v) > 0.0001 ? normalize(_v) : vec3(0.0, 1.0, 0.0);
}
