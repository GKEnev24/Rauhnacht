// Shared by every surface that can carry snow.
global uniform vec3 lantern_pos;
global uniform float lantern_range;
global uniform float wind_strength;

float hash12(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

vec3 hash33(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1, 0)), f.x), mix(hash12(i + vec2(0, 1)), hash12(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	return vnoise(p) * 0.5 + vnoise(p * 2.03 + 7.1) * 0.27 + vnoise(p * 4.1 + 3.7) * 0.15 + vnoise(p * 8.3) * 0.08;
}

// Ice crystals that glint as the camera moves. view is the world-space direction to the camera.
float glints(vec3 wpos, vec3 view, float dist) {
	vec3 cell = floor(wpos * 38.0);
	vec3 dir = normalize(hash33(cell) * 2.0 - 1.0);
	vec3 off = fract(wpos * 38.0) - 0.5;
	float spark = pow(max(dot(dir, view), 0.0), 90.0) * smoothstep(0.5, 0.1, length(off));
	return spark * smoothstep(16.0, 3.0, dist);
}

float lantern_glow(vec3 wpos) {
	float d = distance(wpos, lantern_pos) / max(lantern_range, 0.01);
	return clamp(1.0 - d, 0.0, 1.0);
}
